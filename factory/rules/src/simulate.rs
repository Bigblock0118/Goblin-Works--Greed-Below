//! What happens as time passes.
use crate::{
    maths::Vec3,
    parts::*,
    recipes,
    spin::STUCK,
    walk::{DROP, Gait, Ground, PER_STEP, Search, Trip},
    wiring::{Path, Route},
    world::World,
};

/// Shown on a machine whose ground was dug away. It keeps everything it holds.
const NO_GROUND: &str = "ground dug away";
const GRAVITY: f64 = 9.8;
/// How quickly a swinging load comes to rest.
const AIR: f64 = 0.9;
/// How far a loose hinge can go either way from where it was built, in radians.
const SWING_LIMIT: f64 = 3.0;
/// Weight that can be pushed by hand, and how fast, in radians a second.
const PUSH_LIMIT: i64 = 12;
const PUSH_SPEED: f64 = 0.8;
/// How fast a worker drops when the ground goes from under it, in metres a second.
const FALL: f32 = 6.0;

impl World {
    /// Runs the factory for `delta` seconds: everything that moves, then everything that works.
    pub fn step(&mut self, delta: f64) {
        self.pull_rods(delta);
        self.respin();
        self.step_hydraulics_and_boilers(delta);
        for at in 0..self.save.machines.len() {
            if self.part_at(at).kind.drives() {
                self.drive(at, delta);
            }
        }
        for at in 0..self.save.machines.len() {
            self.work(at, delta);
        }
        self.step_workers(delta);
    }

    fn step_hydraulics_and_boilers(&mut self, delta: f64) {
        let count = self.save.machines.len();
        if count == 0 {
            return;
        }
        let has_hydraulic = self
            .save
            .machines
            .iter()
            .any(|m| matches!(m.part.kind, Kind::Pump | Kind::WaterPipe | Kind::SteamEngine));
        if !has_hydraulic {
            return;
        }
        let mut psi = vec![0i64; count];
        for at in 0..count {
            if self.part_at(at).kind == Kind::Pump && !self.ungrounded(at) && self.runs_at(at).abs() > 0.0 {
                psi[at] = 100;
            }
        }
        // Snapshot pipe/pump geometry to avoid borrow conflicts while mutating state.
        let adj: Vec<Vec<usize>> = (0..count)
            .map(|a| {
                let (aid, ato) = (self.save.machines[a].id, self.part_at(a).to);
                let na = &self.wiring.nodes[a];
                (0..count)
                    .filter(|&b| {
                        if a == b {
                            return false;
                        }
                        let (bid, bto) = (self.save.machines[b].id, self.part_at(b).to);
                        if ato == bid || bto == aid {
                            return true;
                        }
                        let nb = &self.wiring.nodes[b];
                        na.pose.origin.distance_to(nb.pose.origin)
                            <= na.half.length() + nb.half.length() + 0.35
                    })
                    .collect()
            })
            .collect();
        // Propagate pressure through WaterPipes from Pumps.
        for _ in 0..count.min(24) {
            let mut changed = false;
            for at in 0..count {
                if self.part_at(at).kind != Kind::WaterPipe || self.ungrounded(at) {
                    continue;
                }
                let mut best_in = 0i64;
                for &src in &adj[at] {
                    if psi[src] > 0 && matches!(self.part_at(src).kind, Kind::Pump | Kind::WaterPipe) {
                        best_in = best_in.max(psi[src]);
                    }
                }
                let loss = match self.part_at(at).tier {
                    0 => 18,
                    1 => 6,
                    _ => 0,
                };
                let out_psi = (best_in - loss).max(0);
                if out_psi > psi[at] {
                    psi[at] = out_psi;
                    changed = true;
                }
            }
            if !changed {
                break;
            }
        }
        let mut boiler_changed = false;
        for at in 0..count {
            match self.part_at(at).kind {
                Kind::WaterPipe => {
                    let out_p = psi[at];
                    let tier = self.part_at(at).tier;
                    let st = self.state_mut(at);
                    st.output = out_p;
                    st.goal = i64::from(out_p > 0 && tier == 0);
                }
                Kind::SteamEngine => {
                    let mut in_p = 0i64;
                    for &src in &adj[at] {
                        if psi[src] > 0 && matches!(self.part_at(src).kind, Kind::WaterPipe | Kind::Pump) {
                            in_p = in_p.max(psi[src]);
                        }
                    }
                    let (old_job, old_cargo, old_input) = {
                        let st = self.state_at(at);
                        (st.job, st.cargo, st.input)
                    };
                    let was_active = old_job > 0.0 && old_cargo >= 20;
                    let mut new_job = old_job;
                    let mut new_input = old_input;
                    if in_p >= 20 {
                        if new_job <= 0.0 {
                            if new_input > 0 {
                                new_input -= 1;
                                new_job = 30.0;
                            } else if self.save.stock.charcoal > 0 {
                                self.save.stock.charcoal -= 1;
                                new_job = 30.0;
                            }
                        }
                        if new_job > 0.0 {
                            new_job = (new_job - delta).max(0.0);
                        }
                    }
                    let st = self.state_mut(at);
                    st.cargo = in_p;
                    st.job = new_job;
                    st.input = new_input;
                    let now_active = new_job > 0.0 && in_p >= 20;
                    if was_active != now_active {
                        boiler_changed = true;
                    }
                }
                _ => {}
            }
        }
        if boiler_changed {
            self.respin();
        }
        for at in 0..count {
            if self.part_at(at).kind == Kind::SteamEngine {
                let whistle = self.net_at(at).is_some_and(|n| n.gives > 0.0 && n.needs >= n.gives * 0.85);
                self.state_mut(at).goal = i64::from(whistle);
            }
        }
    }

    fn drive(&mut self, at: usize, delta: f64) {
        if self.is_hauler(at) {
            self.roll_hauler(at, delta);
            return;
        }
        if self.ungrounded(at) || self.track_undermined(at) {
            self.state_mut(at).status = Status::Says(NO_GROUND);
            return;
        }
        if self.is_jammed(self.save.machines[at].id) {
            let state = self.state_mut(at);
            state.status = Status::Says(GRUB_JAM);
            state.speed = 0.0;
            return;
        }
        let Part { kind, .. } = *self.part_at(at);
        let node = &self.wiring.nodes[at];
        let Some(drive) = &node.drive else {
            self.state_mut(at).status = match (node.load, node.to) {
                _ if kind == Kind::Rail => Status::Blank, // Nothing starts here.
                (Some(hinge), _) => self.state_at(hinge).status.clone(), // It works as one with that.
                (None, Some(_)) => Status::Says("its rope holds nothing"),
                _ => Status::Says("not connected"),
            };
            return;
        };
        if drive.track.is_some() {
            let bins: Vec<usize> =
                drive.carried.iter().copied().filter(|&member| self.part_at(member).kind == Kind::Bin).collect();
            if self.stay_docked(at, &bins, delta) {
                let state = self.state_mut(at);
                (state.speed, state.hand) = (0.0, (state.hand - delta).max(0.0));
                state.status = Status::Says("docked");
                return;
            }
            if let Some(goal) = self.cart_goal(at, &bins).filter(|_| self.motor_rods_free(at)) {
                self.state_mut(at).goal = goal;
            }
        }
        let Some(drive) = &self.wiring.nodes[at].drive else { return };
        let State { progress, mut goal, hand, free, .. } = *self.state_at(at);
        let engine = drive.motor.unwrap_or(at);
        let engine_part = self.part_at(engine);
        if kind == Kind::Hinge && !free {
            self.state_mut(at).status = Status::Says("locked");
            return;
        }
        if engine_part.kind == Kind::Hinge && !self.wired(engine) {
            self.swing(at, delta);
            return;
        }
        for &member in &drive.carried {
            let bin = self.part_at(member);
            if bin.kind == Kind::Bin && engine_part.rods.is_empty() && drive.track.is_none() {
                let held = self.state_at(member).input;
                let ready = held >= bin.set as i64 || held > 0 && self.runs_dry(member);
                if progress == 0.0 && ready {
                    goal = 1;
                } else if progress == 1.0 && held == 0 {
                    goal = 0;
                }
            }
        }
        let spin = self.spin_at(engine);
        let turning = spin != 0.0;
        let pace = if turning { spin.abs() } else { 1.0 };
        // Turned backwards, it goes the other way.
        let end = if spin < 0.0 { 1 - goal } else { goal } as f64;
        let by_hand = matches!(engine_part.kind, Kind::Winch | Kind::Rail);
        let cranked = by_hand && !turning && hand > 0.0;
        let silk = engine_part.silk;
        let capacity = match engine_part.kind {
            Kind::Winch => Some(self.capacity_at(engine)),
            Kind::Rail => Some(PUSH_LIMIT),
            _ => None,
        };
        // Metres a second, or degrees a second for a hinge.
        let rate = match kind {
            Kind::Hinge if cranked => 10.0,
            Kind::Hinge => 20.0,
            Kind::Ram => 0.5,
            Kind::Rail if engine == at => 2.0,
            Kind::Rail if cranked => 1.0,
            Kind::Rail if silk => 5.0,
            Kind::Rail => 3.0,
            _ if cranked => 0.75,
            _ if silk => 2.5,
            _ => 1.5,
        } * pace;
        let mut moved = None;
        let mut stay = 0.0;
        let status = if let Some(why) = self.out_of_range(engine) {
            why
        } else if progress == end {
            Status::Says(if spin < 0.0 { "ready, turned backwards" } else { "ready" })
        } else if !turning && !cranked {
            Status::Says(match engine_part.kind {
                _ if self.stuck(engine) => STUCK,
                _ if self.wired(engine) => "no power",
                Kind::Winch => "waiting to be cranked",
                Kind::Rail => "waiting for a push",
                _ => "no belt",
            })
        } else {
            let weight = self.weigh(&drive.moves);
            let load = drive.track.as_ref().map_or(weight, |track| track.drag(weight, end > progress));
            match capacity {
                Some(capacity) if load > capacity => Status::Overloaded { load, capacity },
                _ => {
                    let next = move_toward(progress, end, delta * rate / drive.travel().max(0.01));
                    let stop = Self::stop_between(drive, progress, next);
                    let next = stop.map_or(next, |(stop, _)| stop);
                    match self.jam(at, drive, next) {
                        Some(blocker) => Status::Jammed(blocker),
                        None => {
                            moved = Some(next);
                            stay = stop.map_or(0.0, |(_, clamp)| Self::stay(self.part_at(clamp)));
                            Status::Says("moving")
                        }
                    }
                }
            }
        };
        let state = self.state_mut(at);
        state.goal = goal;
        state.hand = (hand - delta).max(0.0);
        state.speed = 0.0;
        state.status = status;
        if let Some(next) = moved {
            state.progress = next;
            if kind == Kind::Rail {
                state.job = stay;
            }
            state.cycles += i64::from(next == 0.0);
            self.repose(at);
        }
    }

    /// A winch worked by a rod goes when the rod says, and not when its cart is full.
    fn motor_rods_free(&self, rail: usize) -> bool {
        self.motor_at(rail).is_none_or(|motor| self.part_at(motor).rods.is_empty())
    }

    /// An unlocked hinge with nothing holding it: its load falls, swings and comes to rest.
    fn swing(&mut self, at: usize, delta: f64) {
        let Some(drive) = &self.wiring.nodes[at].drive else { return };
        let State { progress, goal, hand, mut speed, .. } = *self.state_at(at);
        let load = self.weigh(&drive.moves);
        let carried = self.shift(at, None);
        let axis = carried.basis * drive.axis;
        let pivot = (carried * drive.pivot).origin;
        // The middle of the load's weight, as an arm standing out from the hinge.
        let middle = drive.moves.iter().fold(Vec3::default(), |sum, &member| {
            sum + (self.wiring.nodes[member].pose.origin - pivot) * self.weigh(&[member]) as f32
        }) * (1.0 / load.max(1) as f32);
        let arm = middle - axis * middle.dot(axis);
        let long = f64::from(arm.length()).max(0.05);
        let pull = -GRAVITY * f64::from(axis.cross(arm).y) / (long * long * 4.0 / 3.0);
        let pushed = hand > 0.0;
        let overloaded = pushed && load > PUSH_LIMIT;
        let (mut next, mut blocker) = (progress, None);
        if pushed && !overloaded {
            next = move_toward(progress, goal as f64, delta * PUSH_SPEED / drive.turn.abs());
            speed = 0.0;
            blocker = self.jam(at, drive, next);
        } else {
            speed = (speed + pull * delta) * (1.0 - AIR * delta).max(0.0);
            // In steps short enough that it can't pass through anything thin.
            let tip = long * 2.0 + 0.5;
            let steps = (speed.abs() * delta * tip / 0.1).ceil().clamp(1.0, 20.0);
            for _ in 0..steps as usize {
                let by = (next * drive.turn + speed * delta / steps).clamp(-SWING_LIMIT, SWING_LIMIT);
                let tried = by / drive.turn;
                blocker = self.jam(at, drive, tried);
                if blocker.is_some() {
                    speed = 0.0;
                    break;
                }
                next = tried;
            }
            if next.abs() * drive.turn.abs() >= SWING_LIMIT || speed.abs() < 0.01 && pull.abs() < 0.05 {
                speed = 0.0;
            }
        }
        let status = match blocker {
            Some(blocker) if pushed => {
                next = progress;
                Status::Jammed(blocker)
            }
            Some(blocker) => Status::Resting(blocker),
            None if overloaded => Status::Overloaded { load, capacity: PUSH_LIMIT },
            None if pushed => Status::Says("being pushed"),
            None if speed.abs() > 0.05 => Status::Says("swinging"),
            None => Status::Says("unlocked"),
        };
        let state = self.state_mut(at);
        (state.hand, state.speed, state.status) = ((hand - delta).max(0.0), speed, status);
        if next != progress {
            state.progress = next;
            self.repose(at);
        }
    }

    fn out_cargo(&self, at: usize) -> i64 {
        let kind = self.part_at(at).kind;
        if let Some(recipe) = recipes::machine_recipe(kind) {
            return recipe.output_cargo;
        }
        match kind {
            Kind::Miner => 0,
            Kind::BlastFurnace => {
                if self.state_at(at).goal == 1 {
                    5
                } else {
                    2
                }
            }
            _ => self.state_at(at).cargo,
        }
    }

    pub(crate) fn accepts_cargo(&self, at: usize, cargo: i64) -> bool {
        let (part, state) = (self.part_at(at), self.state_at(at));
        let held = state.input;
        let same_or_empty =
            (state.input == 0 && state.output == 0 && state.belt.is_empty()) || state.cargo == cargo;
        if let Some(recipe) = recipes::machine_recipe(part.kind) {
            return cargo == recipe.input_cargo && held < recipe.max_input;
        }
        match part.kind {
            Kind::Chest => (cargo == 2 || cargo == 5) && same_or_empty && held < part.set as i64,
            Kind::BlastFurnace => {
                if state.goal == 1 {
                    cargo == 2 && held < 8
                } else {
                    cargo == 1 && held < 8
                }
            }
            Kind::TripHammer => cargo == 2 && held < 4,
            Kind::Bin => {
                same_or_empty && held < part.set as i64 && self.can_load(at)
            }
            Kind::Hopper => same_or_empty && held < part.set as i64,
            Kind::Chute | Kind::SlatBelt | Kind::Tipper => same_or_empty && held + state.output < 4,
            _ => false,
        }
    }

    fn work(&mut self, at: usize, delta: f64) {
        let kind = self.part_at(at).kind;
        if self.ungrounded(at) {
            if !kind.drives() {
                self.state_mut(at).status = Status::Says(NO_GROUND);
            }
            return;
        }
        if self.is_jammed(self.save.machines[at].id) {
            if !kind.drives() {
                self.state_mut(at).status = Status::Says(GRUB_JAM);
            }
            return;
        }
        let room = self.part_at(at).set as i64;
        let State { input, output, .. } = *self.state_at(at);
        let status = match kind {
            Kind::Miner => {
                let spot = self.wiring.nodes[at].pose.origin;
                if !self.layout.has_ore(spot) {
                    Status::Says("no ore here")
                } else if let Some(why) = self.stopped(at) {
                    why
                } else if !self.ore_left(spot) {
                    Status::Says("seam empty")
                } else if output >= 4 {
                    Status::Says("output full")
                } else {
                    let pace = self.layout.seam_at(spot).map_or(1.0, |seam| seam.pace);
                    if self.job_done(at, delta * self.runs_at(at).abs() * pace, 5.0) {
                        self.take_ore(spot);
                        self.state_mut(at).output += 1;
                    }
                    Status::Says("mining")
                }
            }
            Kind::Crusher => {
                let recipe = recipes::machine_recipe(Kind::Crusher).unwrap();
                let hand = self.state_at(at).hand;
                let turning = self.runs_at(at).abs();
                if hand > 0.0 && turning == 0.0 {
                    self.state_mut(at).hand = (hand - delta).max(0.0);
                    if input < recipe.input_count {
                        Status::Says("waiting for ore")
                    } else if output >= recipe.max_output {
                        Status::Says("output full")
                    } else {
                        if self.job_done(at, delta, recipe.seconds - 0.001) {
                            let state = self.state_mut(at);
                            state.input -= recipe.input_count;
                            state.output += recipe.output_count;
                        }
                        Status::Says("crushing (by hand)")
                    }
                } else if let Some(why) = self.stopped(at) {
                    why
                } else if input < recipe.input_count {
                    Status::Says("waiting for ore")
                } else if output >= recipe.max_output {
                    Status::Says("output full")
                } else {
                    if self.job_done(at, delta * turning, recipe.seconds - 0.001) {
                        let state = self.state_mut(at);
                        state.input -= recipe.input_count;
                        state.output += recipe.output_count;
                    }
                    Status::Says("crushing")
                }
            }
            Kind::Smelter => {
                let recipe = recipes::machine_recipe(Kind::Smelter).unwrap();
                if self.save.stock.charcoal < recipe.fuel_charcoal {
                    Status::Says("out of charcoal")
                } else if input < recipe.input_count {
                    Status::Says("waiting for ore")
                } else if output >= recipe.max_output {
                    Status::Says("output full")
                } else {
                    if self.job_done(at, delta, recipe.seconds - 0.001) {
                        let state = self.state_mut(at);
                        state.input -= recipe.input_count;
                        state.output += recipe.output_count;
                        self.save.stock.charcoal -= recipe.fuel_charcoal;
                    }
                    Status::Says("smelting")
                }
            }
            Kind::Chest if input >= room => Status::Says("full"),
            Kind::Chest => Status::Ingots(input),
            Kind::SoupCauldron => {
                let job = self.state_at(at).job;
                if job > 0.0 {
                    self.state_mut(at).job = (job - delta).max(0.0);
                    Status::Says("bubbling hot soup")
                } else {
                    Status::Says("empty pot — E to add rations")
                }
            }
            Kind::Kiln => {
                if input <= 0 {
                    Status::Says("empty — press E to load timber")
                } else {
                    if self.job_done(at, delta, 8.0 - 0.001) {
                        self.state_mut(at).input -= 1;
                        self.save.stock.charcoal += 2;
                    }
                    Status::Says("baking charcoal")
                }
            }
            Kind::Sawmill => {
                if let Some(why) = self.stopped(at) {
                    why
                } else if input <= 0 {
                    Status::Says("waiting for timber (E)")
                } else {
                    if self.job_done(at, delta * self.runs_at(at).abs(), 5.0 - 0.001) {
                        self.state_mut(at).input -= 1;
                        self.save.stock.wood += 2;
                    }
                    Status::Says("sawing planks")
                }
            }
            Kind::TripHammer => {
                let make_mech = self.state_at(at).goal != 0;
                if let Some(why) = self.stopped(at) {
                    why
                } else if input <= 0 {
                    Status::Says(if make_mech {
                        "waiting for iron (mechanism)"
                    } else {
                        "waiting for iron (fittings)"
                    })
                } else {
                    if self.job_done(at, delta * self.runs_at(at).abs(), 6.0 - 0.001) {
                        self.state_mut(at).input -= 1;
                        self.save.stock.spent += 1;
                        if make_mech {
                            self.save.stock.mechanisms += 1;
                        } else {
                            self.save.stock.fittings += 3;
                        }
                    }
                    Status::Says(if make_mech { "forging mechanism" } else { "forging fittings" })
                }
            }
            Kind::Cart => match self.wiring.nodes[at].driver {
                Some(driver) => self.state_at(driver).status.clone(),
                None => Status::Says("not on a track"),
            },
            Kind::Dock => Status::Says(self.dock_status(at)),
            Kind::Bin if room == 0 && self.parked_out_of_reach(at) => {
                Status::Says("full. Park it within 3 m of where it tips out")
            }
            Kind::Bin => Status::Holding { ore: input, room, cargo: self.state_at(at).cargo },
            Kind::Hopper => {
                if input > 0 && output < room {
                    let take = input.min(room - output);
                    let s = self.state_mut(at);
                    s.output += take;
                    s.input -= take;
                }
                let total = self.state_at(at).input + self.state_at(at).output;
                Status::Holding { ore: total, room, cargo: self.state_at(at).cargo }
            }
            Kind::Chute | Kind::Tipper => {
                if input > 0 && output < 4 {
                    let s = self.state_mut(at);
                    s.output += 1;
                    s.input -= 1;
                }
                let total = self.state_at(at).input + self.state_at(at).output;
                if total == 0 {
                    Status::Says("ready")
                } else {
                    Status::Holding { ore: total, room: 4, cargo: self.state_at(at).cargo }
                }
            }
            Kind::SlatBelt => {
                if let Some(why) = self.stopped(at) {
                    why
                } else {
                    if input > 0 && output < 4 {
                        let s = self.state_mut(at);
                        s.output += 1;
                        s.input -= 1;
                    }
                    if self.state_at(at).belt.is_empty() && self.state_at(at).output == 0 {
                        Status::Says("turning")
                    } else {
                        Status::Says("carrying")
                    }
                }
            }
            Kind::CamHammer | Kind::CrushingRollers => {
                let recipe = recipes::machine_recipe(kind).unwrap();
                if let Some(why) = self.stopped(at) {
                    why
                } else if input < recipe.input_count {
                    Status::Says("waiting for ore")
                } else if output + recipe.output_count > recipe.max_output {
                    Status::Says("output full")
                } else {
                    if self.job_done(at, delta * self.runs_at(at).abs(), recipe.seconds - 0.001) {
                        let state = self.state_mut(at);
                        state.input -= recipe.input_count;
                        state.output += recipe.output_count;
                    }
                    Status::Says(if kind == Kind::CamHammer { "hammer-crushing" } else { "roller-crushing" })
                }
            }
            Kind::Bellows => {
                if let Some(why) = self.stopped(at) {
                    why
                } else {
                    Status::Says("blowing forced draft")
                }
            }
            Kind::BlastFurnace => {
                let has_bellows = self.has_bellows(at);
                if self.state_at(at).goal == 1 {
                    if !has_bellows {
                        Status::Says("needs powered bellows")
                    } else if self.save.stock.coal < 1 || self.save.stock.limestone < 1 {
                        Status::Says("out of coal or limestone")
                    } else if input < 2 {
                        Status::Says("waiting for iron")
                    } else if output + 2 > 4 {
                        Status::Says("output full")
                    } else {
                        if self.job_done(at, delta, 6.0 - 0.001) {
                            let state = self.state_mut(at);
                            state.input -= 2;
                            state.output += 2;
                            self.save.stock.coal -= 1;
                            self.save.stock.limestone -= 1;
                            self.save.stock.slag += 1;
                        }
                        Status::Says("smelting steel")
                    }
                } else if self.save.stock.coal < 1 && self.save.stock.charcoal < 1 {
                    Status::Says("out of charcoal")
                } else if input < 2 {
                    Status::Says("waiting for ore")
                } else if output >= 4 {
                    Status::Says("output full")
                } else {
                    let secs = if has_bellows { 5.0 } else { 10.0 };
                    if self.job_done(at, delta, secs - 0.001) {
                        let state = self.state_mut(at);
                        state.input -= 2;
                        state.output += 1;
                        if self.save.stock.coal >= 1 {
                            self.save.stock.coal -= 1;
                        } else {
                            self.save.stock.charcoal -= 1;
                        }
                    }
                    Status::Says(if has_bellows { "blast-smelting iron (2x)" } else { "smelting" })
                }
            }
            Kind::Windmill => {
                if self.is_underground(self.wiring.nodes[at].pose.origin) {
                    Status::Says("no wind underground")
                } else {
                    self.turning_status(at)
                }
            }
            Kind::Pump => {
                if let Some(why) = self.stopped(at) {
                    why
                } else {
                    Status::Says("pumping water")
                }
            }
            Kind::WaterPipe => {
                if self.state_at(at).output <= 0 {
                    Status::Says("dry — connect to water pump")
                } else if self.part_at(at).tier == 0 {
                    Status::Says("leaking joint — E with slime to caulk")
                } else if self.part_at(at).tier == 1 {
                    Status::Says("pressurized (slime-caulked)")
                } else {
                    Status::Says("pressurized (leak-free)")
                }
            }
            Kind::SteamEngine => {
                if self.state_at(at).cargo < 20 {
                    Status::Says("low water pressure")
                } else if self.state_at(at).job <= 0.0 {
                    Status::Says("out of charcoal")
                } else {
                    self.turning_status(at)
                }
            }
            Kind::Clutch if self.state_at(at).goal != 0 => Status::Says("let out"),
            Kind::Wheel
            | Kind::Pulley
            | Kind::Clutch
            | Kind::Gear
            | Kind::Bevel
            | Kind::Shaft
            | Kind::Joint => self.turning_status(at),
            kind if kind.pulls() => self.pull_status(at),
            _ => return,
        };
        self.state_mut(at).status = status;
        if let Some(to) = self.wiring.nodes[at].to
            && !kind.feeds().is_empty()
        {
            self.feed(at, to, delta);
        }
    }

    /// True if bellows that turn blow into this furnace.
    pub(crate) fn has_bellows(&self, at: usize) -> bool {
        let my_id = self.save.machines[at].id;
        let my_pos = self.wiring.nodes[at].pose.origin;
        (0..self.save.machines.len()).any(|b| {
            self.part_at(b).kind == Kind::Bellows
                && !self.ungrounded(b)
                && self.runs_at(b).abs() > 0.0
                && (self.part_at(b).to == my_id
                    || self.wiring.nodes[b].pose.origin.distance_to(my_pos) <= 2.5)
        })
    }

    /// Spends time on a machine's current job. True when it finishes, which counts as made.
    fn job_done(&mut self, at: usize, delta: f64, length: f64) -> bool {
        let batch = crate::meters::batch(self.part_at(at).kind, self.state_at(at));
        let state = self.state_mut(at);
        state.job += delta;
        let done = state.job >= length;
        if done {
            state.job = 0.0;
            state.made += batch;
        }
        done
    }

    /// Counts an item that arrived at a part that only carries things.
    fn brought(&mut self, at: usize) {
        if crate::meters::carries(self.part_at(at).kind) {
            self.state_mut(at).made += 1;
        }
    }

    fn feed(&mut self, at: usize, to: usize, delta: f64) {
        let is_bin = self.part_at(at).kind == Kind::Bin;
        let route = match &self.wiring.nodes[at].route {
            Route::Fixed(route) => route.clone(),
            Route::Live => self.route(at, to),
        };
        let Path { chute, length } = match route {
            Ok(path) => path,
            Err(why) => {
                // A bin on a lift only reaches its pit feeder at the bottom and its outlet at the top.
                let to_lifted_bin = self.part_at(to).kind == Kind::Bin
                    && self.wiring.nodes[to].driver.is_some_and(|d| self.state_at(d).progress > 0.0);
                if !is_bin && !to_lifted_bin {
                    self.state_mut(at).status = Status::NoRoute(why);
                }
                return;
            }
        };
        if is_bin && !self.can_tip(at) {
            return;
        }
        let cargo = self.out_cargo(at);
        let accepts = self.accepts_cargo(to, cargo);
        if chute && self.state_at(at).belt.is_empty() {
            let state = self.state_mut(at);
            let stock = if is_bin { &mut state.input } else { &mut state.output };
            state.wait += delta;
            if state.wait >= 0.25 && *stock > 0 && accepts {
                state.wait = 0.0;
                *stock -= 1;
                let dest = self.state_mut(to);
                if dest.input == 0 && dest.output == 0 && dest.belt.is_empty() {
                    dest.cargo = cargo;
                }
                dest.input += 1;
                self.brought(to);
                self.hold_cart(at);
                self.hold_cart(to);
            }
            return;
        }
        let pace = self.runs_at(at).abs();
        if pace == 0.0 {
            let why = self.out_of_range(at).unwrap_or(Status::Says("conveyor is not turning"));
            self.state_mut(at).status = why;
            return;
        }
        let state = self.state_mut(at);
        let mut ahead = length + 1.0;
        for item in &mut state.belt {
            *item = (*item + delta * pace).min(length.min(ahead - 1.0));
            ahead = *item;
        }
        let arrived = accepts && state.belt.first().is_some_and(|&front| front >= length);
        if arrived {
            state.belt.remove(0);
        }
        let stock = if is_bin { &mut state.input } else { &mut state.output };
        if *stock > 0 && state.belt.last().is_none_or(|&back| back >= 1.0) {
            *stock -= 1;
            state.belt.push(0.0);
        }
        if arrived {
            let dest = self.state_mut(to);
            if dest.input == 0 && dest.output == 0 && dest.belt.is_empty() {
                dest.cargo = cargo;
            }
            dest.input += 1;
            self.brought(to);
        }
    }

    /// Underground with no light near.
    fn unlit(&self, at: Vec3, lights: &[Vec3]) -> bool {
        self.land.distance([at.x, at.y + 3.5, at.z]) < 0.3
            && !lights.iter().any(|l| l.distance_to(at) <= 14.0)
    }

    /// Walks every worker who has somewhere to go, and drops any who have nothing underfoot.
    /// Says for each whether it is at its post.
    fn move_workers(&mut self, stride: f32, delta: f64, lights: &[Vec3]) -> Vec<bool> {
        let mut trips = std::mem::take(&mut self.trips);
        let ground = Ground::new(self);
        let mut moved = Vec::with_capacity(self.save.workers.len());
        for w in &self.save.workers {
            let mut at = Vec3 { x: w.pos[0] as f32, y: w.pos[1] as f32, z: w.pos[2] as f32 };
            let id = if w.role == 2 && w.carried == 0 { w.src } else { w.dst };
            let target = self.find(id).map(|i| {
                let size = self.part_at(i).size();
                (self.wiring.nodes[i].pose.origin, size.x.max(size.z) * 0.5 + 0.9)
            });
            let there = |p: Vec3| {
                target.is_some_and(|(to, near)| {
                    let flat = Vec3 { x: to.x - p.x, y: 0.0, z: to.z - p.z };
                    flat.length() <= near && (-1.2..=2.2).contains(&(to.y - p.y))
                })
            };
            let climbing = trips
                .get(&w.id)
                .and_then(|trip| trip.points.get(trip.next))
                .is_some_and(|point| point.1 == Gait::Climb);
            let arrived = !climbing && there(at);
            let staying = w.nap > 0.0
                || arrived
                || target.is_none_or(|(to, _)| self.save.stock.gated && self.unlit(to, lights));
            if staying {
                trips.remove(&w.id);
            } else if let Some((to, _)) = target {
                let stale = trips.get(&w.id).is_none_or(|trip| {
                    trip.target != id
                        || trip.revision != self.revision
                        || if trip.points.is_empty() {
                            trip.search.is_none() && trip.retry <= 0.0
                        } else {
                            trip.next >= trip.points.len()
                        }
                });
                if stale {
                    let trip = Trip {
                        target: id,
                        revision: self.revision,
                        search: Some(Search::new(at, to)),
                        lost: trips.get(&w.id).is_some_and(|old| old.target == id && old.lost),
                        points: Vec::new(),
                        next: 0,
                        retry: 3.0,
                    };
                    trips.insert(w.id, trip);
                }
                let trip = trips.get_mut(&w.id).unwrap();
                if let Some(points) =
                    trip.search.as_mut().and_then(|search| ground.look(search, there, PER_STEP))
                {
                    trip.search = None;
                    trip.lost = points.is_empty();
                    trip.points = points;
                }
                trip.retry -= delta;
                let (mut left, mut how) = (stride, Gait::Walk);
                while left > 0.0 && trip.next < trip.points.len() {
                    let (point, gait) = trip.points[trip.next];
                    how = gait;
                    let far = at.distance_to(point);
                    if far <= left {
                        at = point;
                        left -= far;
                        trip.next += 1;
                    } else {
                        at = at + (point - at) * (left / far);
                        left = 0.0;
                    }
                }
                if !trip.points.is_empty() && how != Gait::Climb {
                    match ground.floor(at.x, at.y, at.z, DROP) {
                        Some(floor) => at.y = floor,
                        // Dug away or filled in since the route was found.
                        None => {
                            trips.remove(&w.id);
                        }
                    }
                }
            }
            // Nothing holds up a goblin who isn't on its way somewhere.
            if trips.get(&w.id).is_none_or(|trip| trip.points.is_empty()) {
                if let Some(floor) = ground.floor(at.x, at.y, at.z, 60.0) {
                    at.y = floor.max(at.y - FALL * delta as f32);
                }
            }
            moved.push((at, arrived));
        }
        self.trips = trips;
        for (w, (at, _)) in self.save.workers.iter_mut().zip(&moved) {
            w.pos = [at.x.into(), at.y.into(), at.z.into()];
        }
        moved.into_iter().map(|(_, arrived)| arrived).collect()
    }

    fn step_workers(&mut self, delta: f64) {
        if self.save.workers.is_empty() {
            return;
        }
        let soup_active =
            self.save.machines.iter().any(|m| m.part.kind == Kind::SoupCauldron && m.state.job > 0.0);
        let pace = if soup_active { 1.25 } else { 0.75 };
        let lights: Vec<Vec3> = self
            .save
            .machines
            .iter()
            .enumerate()
            .filter(|(_, m)| {
                matches!(
                    m.part.kind,
                    Kind::Torch
                        | Kind::PostLantern
                        | Kind::WorkLamp
                        | Kind::Kiln
                        | Kind::Smelter
                        | Kind::SoupCauldron
                )
            })
            .map(|(i, _)| self.wiring.nodes[i].pose.origin)
            .collect();
        let gated = self.save.stock.gated;
        let arrived = self.move_workers((2.4 * pace * delta) as f32, delta, &lights);

        for wi in 0..self.save.workers.len() {
            let mut w = self.save.workers[wi].clone();
            if w.nap > 0.0 {
                w.nap = (w.nap - delta).max(0.0);
                w.status = "sneaking a union nap (ring Bell!)".into();
                self.save.workers[wi] = w;
                continue;
            }
            let target_id = if w.role == 2 && w.carried == 0 { w.src } else { w.dst };
            let Some(target_at) = self.find(target_id) else {
                w.status =
                    if w.role == 0 { "idle — press E to assign".into() } else { "target missing".into() };
                self.save.workers[wi] = w;
                continue;
            };
            if !arrived[wi] {
                let target_pos = self.wiring.nodes[target_at].pose.origin;
                w.status = if gated && self.unlit(target_pos, &lights) {
                    "scared of the dark — place a torch!"
                } else if self.trips.get(&w.id).is_some_and(|trip| trip.lost) {
                    "can't find a way there"
                } else if w.carried > 0 {
                    "hauling cargo"
                } else {
                    "walking to post"
                }
                .into();
                self.save.workers[wi] = w;
                continue;
            }
            if gated && self.unlit(self.wiring.nodes[target_at].pose.origin, &lights) {
                w.status = "scared of the dark — place a torch!".into();
                self.save.workers[wi] = w;
                continue;
            }
            match w.role {
                1 => {
                    let kind = self.part_at(target_at).kind;
                    if kind == Kind::Crusher || kind == Kind::Winch {
                        self.state_mut(target_at).hand = HAND_TIME * pace;
                        w.status = if soup_active { "cranking (soup hustle!)" } else { "cranking" }.into();
                    } else {
                        w.status = "nothing to crank".into();
                    }
                }
                2 => {
                    if w.carried == 0 {
                        let skind = self.part_at(target_at).kind;
                        let out_c = self.out_cargo(target_at);
                        let took = if matches!(skind, Kind::Chest | Kind::Bin) {
                            let s = self.state_mut(target_at);
                            if s.input > 0 {
                                s.input -= 1;
                                Some(if skind == Kind::Chest && s.cargo != 5 { 2 } else { s.cargo })
                            } else {
                                None
                            }
                        } else {
                            let s = self.state_mut(target_at);
                            if s.output > 0 {
                                s.output -= 1;
                                Some(out_c)
                            } else {
                                None
                            }
                        };
                        if let Some(cargo) = took {
                            w.cargo = cargo;
                            w.carried = 1;
                            w.status = "picked up cargo".into();
                        } else {
                            w.status = "waiting for output".into();
                        }
                    } else if self.accepts_cargo(target_at, w.cargo) {
                        let dest = self.state_mut(target_at);
                        if dest.input == 0 && dest.output == 0 && dest.belt.is_empty() {
                            dest.cargo = w.cargo;
                        }
                        dest.input += 1;
                        self.brought(target_at);
                        w.carried = 0;
                        w.status = "delivered cargo".into();
                    } else {
                        w.status = "destination full".into();
                    }
                }
                3 => {
                    let kind = self.part_at(target_at).kind;
                    if kind == Kind::Kiln && self.state_at(target_at).input < 2 && self.timber_left() >= 1 {
                        self.save.stock.timber_spent += 1;
                        self.state_mut(target_at).input += 1;
                        w.status = "stoking kiln".into();
                    } else if kind == Kind::SteamEngine
                        && self.state_at(target_at).input < 4
                        && self.save.stock.charcoal >= 1
                    {
                        self.save.stock.charcoal -= 1;
                        self.state_mut(target_at).input += 1;
                        w.status = "stoking steam boiler".into();
                    } else {
                        w.status = "watching fire".into();
                    }
                }
                4 => {
                    w.status = "watching for deep tremors".into();
                }
                _ => {
                    w.status = "idle".into();
                }
            }
            self.save.workers[wi] = w;
        }
    }
}

fn move_toward(from: f64, to: f64, by: f64) -> f64 {
    if (to - from).abs() <= by { to } else { from + (to - from).signum() * by }
}
