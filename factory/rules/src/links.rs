//! How parts connect: what a link does, when it is refused, and what joins by touching as you build.
use crate::{
    goods::{COAL, LIMESTONE, plural},
    recipes,
    commands::{Change, Outcome, ensure},
    history::Way,
    maths::{Vec3, overlap, segment_hits, vec3},
    parts::*,
    world::World,
};

/// How far a ram may be from a hinge that it moves.
const RAM_REACH: f64 = 4.0;
/// How far a hanging rope may be from the middle of what it lifts.
const ROPE_LEAN: f64 = 1.0;
/// How far out from a hinge a ram pushes, in metres.
const RAM_GRIP: f32 = 0.9;

type Plan = Result<Vec<Change>, String>;

impl World {
    /// Why these two cannot be linked, if they can't.
    pub fn link_problem(&self, from: Id, to: Id) -> Outcome {
        self.can_pay(&self.plan_link(from, to)?, Way::Forward)
    }

    /// The edits that link two parts. Either may be named first.
    pub(crate) fn plan_link(&self, from: Id, to: Id) -> Plan {
        let two = "Connect two different parts.";
        let (Some(a), Some(b)) = (self.part(from), self.part(to)) else { return Err(two.into()) };
        ensure(from != to, two)?;
        if let Some((puller, pulled)) = self.plan_rod(from, to) {
            return self.plan_pull(puller, pulled);
        }
        if let Some(plan) = self.plan_rails(from, to) {
            return plan;
        }
        if a.kind == Kind::Joint && b.kind == Kind::Joint {
            return self.plan_driveshaft(from, to);
        }
        // Hydraulic pipe links: Pump -> WaterPipe, WaterPipe -> WaterPipe, WaterPipe -> SteamEngine.
        let pipe_pair = |x: Kind, y: Kind| {
            matches!(
                (x, y),
                (Kind::Pump, Kind::WaterPipe)
                    | (Kind::WaterPipe, Kind::WaterPipe)
                    | (Kind::WaterPipe, Kind::SteamEngine)
            )
        };
        if pipe_pair(a.kind, b.kind) || pipe_pair(b.kind, a.kind) {
            let (src, dst) = if pipe_pair(a.kind, b.kind) { (from, to) } else { (to, from) };
            let (Some(sa), Some(da)) = (self.find(src), self.find(dst)) else { return Err(two.into()) };
            ensure(
                f64::from(self.place_of(sa).distance_to(self.place_of(da))) <= 8.0,
                "Water pipes link within 8 m.",
            )?;
            return Ok(vec![self.change(src, |part| part.to = dst)]);
        }
        // Forced-draft bellows link: Bellows -> BlastFurnace or Smelter.
        let draft_pair = |x: Kind, y: Kind| {
            x == Kind::Bellows && matches!(y, Kind::BlastFurnace | Kind::Smelter)
        };
        if draft_pair(a.kind, b.kind) || draft_pair(b.kind, a.kind) {
            let (src, dst) = if draft_pair(a.kind, b.kind) { (from, to) } else { (to, from) };
            let (Some(sa), Some(da)) = (self.find(src), self.find(dst)) else { return Err(two.into()) };
            ensure(
                f64::from(self.place_of(sa).distance_to(self.place_of(da))) <= 4.0,
                "Place bellows within 4 m of the furnace.",
            )?;
            return Ok(vec![self.change(src, |part| part.to = dst)]);
        }
        if let Some((source, user)) = self.belt_between(from, to) {
            return self.plan_belt(source, user);
        }
        let ropes = |kind: Kind| matches!(kind, Kind::Winch | Kind::Sheave);
        let moves = |kind: Kind| kind.drives() || kind == Kind::Sheave;
        let fits = |a: &Part, b: &Part| {
            a.kind.feeds().contains(&b.kind)
                || moves(a.kind) && !moves(b.kind)
                || ropes(a.kind) && matches!(b.kind, Kind::Hinge | Kind::Sheave)
                || a.kind == Kind::Ram && b.kind == Kind::Hinge
        };
        let (from, to, a, b) = if !fits(a, b) && fits(b, a) { (to, from, b, a) } else { (from, to, a, b) };
        if b.kind == Kind::Sheave && ropes(a.kind) {
            return self.plan_rope(from, to);
        }
        if a.kind == Kind::Sheave && self.winch_over(from) == 0 {
            return self.plan_hook(from, to);
        }
        if moves(a.kind) {
            let driver = if a.kind == Kind::Sheave { self.winch_over(from) } else { from };
            return self.plan_drive(driver, from, to);
        }
        if a.kind.feeds().is_empty() {
            return Err(format!("A {} and a {} do not connect.", a.kind.title(), b.kind.title()));
        }
        if !a.kind.feeds().contains(&b.kind) {
            let wanted: Vec<&str> = a.kind.feeds().iter().map(|kind| kind.name()).collect();
            return Err(format!("A {} feeds: {}.", a.kind.name(), wanted.join(", ")));
        }
        if a.kind == Kind::Miner
            && let Some(at) = self.find(from)
            && !self.miner_feeds(at, b.kind)
        {
            let ore = self.ore_at(self.place_of(at));
            return Err(match ore {
                0 => format!("Iron ore has to be crushed before a {} can use it.", b.kind.title()),
                _ => format!("A {} has no use for {}.", b.kind.title(), plural(ore)),
            });
        }
        if a.kind == Kind::FlapGate {
            return self.plan_outlet(from, to);
        }
        if a.kind != Kind::Bin && b.kind != Kind::Bin {
            let (Some(a_at), Some(b_at)) = (self.find(from), self.find(to)) else { return Err(two.into()) };
            self.route(a_at, b_at).map_err(|why| capitalized(&why.to_string()) + ".")?;
        }
        Ok(vec![self.change(from, |part| part.to = to)])
    }

    /// True if this kind of machine can use what a miner digs where it stands.
    fn miner_feeds(&self, miner: usize, kind: Kind) -> bool {
        let ore = self.ore_at(self.place_of(miner));
        match kind {
            Kind::Crusher | Kind::CamHammer | Kind::CrushingRollers => ore == 0,
            Kind::Smelter => recipes::smelts(ore).is_some() || ore == COAL,
            Kind::BlastFurnace => recipes::smelts(ore).is_some() || matches!(ore, COAL | LIMESTONE),
            Kind::SteamEngine => ore == COAL,
            Kind::Chest => ore != 0,
            _ => true,
        }
    }

    /// Gives a flap gate its first or second outlet.
    fn plan_outlet(&self, gate: Id, to: Id) -> Plan {
        let (Some(at), Some(end), Some(part)) = (self.find(gate), self.find(to), self.part(gate)) else {
            return Ok(Vec::new());
        };
        let near = self.route(at, end).is_ok();
        ensure(near, "A flap gate drops things into what is within 3 m and no higher. Put a belt or chute there.")?;
        if [part.to, part.alt].contains(&to) {
            return Ok(vec![self.change(gate, |_| ())]);
        }
        ensure(part.to == 0 || part.alt == 0, "Both outlets are in use. Press O on the flap gate to clear them.")?;
        Ok(vec![self.change(gate, |part| if part.to == 0 { part.to = to } else { part.alt = to })])
    }

    /// Which of two parts would turn the other, if a belt can run between them.
    fn belt_between(&self, a: Id, b: Id) -> Option<(Id, Id)> {
        let turns = |source: Id, user: Id| {
            self.part(source).is_some_and(|part| part.kind.gives_power())
                && self.part(user).is_some_and(|part| part.kind.takes_power())
        };
        let from = |id: Id| self.part(id).map_or(0, |part| part.from);
        let is_wheel = |id: Id| self.part(id).is_some_and(|part| part.kind.is_prime_mover());
        // Another prime mover adds its strength to what already turns, and takes nothing over.
        let adds = |wheel: Id, other: Id| is_wheel(wheel) && from(wheel) == 0 && from(other) != 0;
        match (turns(a, b), turns(b, a)) {
            (true, true) if from(a) == b => Some((b, a)),
            (true, true) if from(b) == a => Some((a, b)),
            (true, true) if adds(a, b) => Some((b, a)),
            (true, true) if adds(b, a) => Some((a, b)),
            (true, true) if !self.fed(a) && self.fed(b) => Some((b, a)),
            (true, _) => Some((a, b)),
            (_, true) => Some((b, a)),
            _ => None,
        }
    }

    fn plan_pull(&self, puller: Id, pulled: Id) -> Plan {
        let (Some(a), Some(b)) = (self.find(puller), self.find(pulled)) else { return Ok(Vec::new()) };
        let (from, to) = (self.place_of(a), self.place_of(b));
        let near = f64::from(from.distance_to(to)) <= ROD_REACH;
        ensure(near, "A rod reaches 10 m. Put a linkage in between.")?;
        if let Some(what) = self.between(from, to) {
            return Err(format!("The rod would hit {what}. Lead it around with a linkage."));
        }
        let add = |part: &mut Part| {
            if !part.rods.contains(&puller) {
                part.rods.push(puller);
            }
        };
        Ok(vec![self.change(pulled, add)])
    }

    fn plan_driveshaft(&self, from: Id, to: Id) -> Plan {
        let (Some(a), Some(b)) = (self.find(from), self.find(to)) else { return Ok(Vec::new()) };
        self.driveshaft_problem(a, b)?;
        if let Some(what) = self.between(self.place_of(a), self.place_of(b)) {
            return Err(format!("The driveshaft would hit {what}."));
        }
        let back = self.wiring.nodes[a].from == Some(b);
        Ok(vec![if back { self.change(from, |_| ()) } else { self.change(to, |part| part.from = from) }])
    }

    fn plan_belt(&self, source: Id, user: Id) -> Plan {
        let (Some(a), Some(b)) = (self.find(source), self.find(user)) else { return Ok(Vec::new()) };
        ensure(!self.wiring.belts(a).any(|at| at == b), "Those would turn each other in a circle.")?;
        let (from, to) = (self.place_of(a), self.place_of(b));
        let near = f64::from(from.distance_to(to)) <= BELT_REACH;
        ensure(near, "A belt reaches 15 m. Put a pulley in between.")?;
        let twists = self.belt_twists(a, b);
        ensure(!twists, "A belt runs across a driveshaft, not along it. Use bevel gears to turn a corner.")?;
        if let Some(what) = self.between(from, to) {
            return Err(format!("The belt would hit {what}. Lead it around with a pulley."));
        }
        Ok(vec![self.change(user, |part| part.from = source)])
    }

    /// The first part of the map between two points, a little above both.
    fn between(&self, a: Vec3, b: Vec3) -> Option<String> {
        let (a, b) = (a + Vec3::UP * 0.3, b + Vec3::UP * 0.3);
        let solids = &self.wiring.solids[self.layout.site_at(a)];
        let solid =
            solids.iter().find(|solid| segment_hits(solid.inverse * a, solid.inverse * b, solid.half));
        let ground = || self.line_hits_ground(a, b).then(|| "the ground".into());
        solid.map(|solid| format!("the {}", solid.name)).or_else(ground)
    }

    /// Leads a rope over a pulley, from a winch or from another pulley.
    fn plan_rope(&self, from: Id, sheave: Id) -> Plan {
        let (Some(a), Some(b)) = (self.find(from), self.find(sheave)) else { return Ok(Vec::new()) };
        let machines = &self.save.machines;
        let used = (0..machines.len()).any(|at| {
            let part = &machines[at].part;
            at != a && part.to == sheave && matches!(part.kind, Kind::Winch | Kind::Sheave)
        });
        ensure(!used, "That rope pulley already has a rope on it.")?;
        let (over, end) = self.wiring.rope(machines, b);
        ensure(!over.contains(&a), "The rope would run in a circle.")?;
        let (here, there) = (self.place_of(a), self.place_of(b));
        ensure(f64::from(here.distance_to(there)) <= ROPE_REACH, "A rope reaches 15 m between pulleys.")?;
        if let Some(what) = self.between(here, there) {
            return Err(format!("The rope would hit {what}. Lead it around with a rope pulley."));
        }
        let winch = if self.part_at(a).kind == Kind::Winch { from } else { self.winch_over(from) };
        let mut changes = Vec::new();
        if let Some(end) = end.filter(|_| winch != 0) {
            // The last pulley may already hold something. The winch has to be able to move that.
            let tail = machines[over.last().copied().unwrap_or(b)].id;
            changes = self.plan_drive(winch, tail, machines[end].id)?;
        }
        changes.retain(|change| change.id != from);
        changes.push(self.change(from, |part| part.to = sheave));
        Ok(changes)
    }

    /// Ties something to a rope pulley that no winch pulls on yet.
    fn plan_hook(&self, sheave: Id, to: Id) -> Plan {
        let to = self.hinge_to_power(Kind::Winch, to).unwrap_or_else(|| self.foot_of(to, 0));
        let (Some(at), Some(load)) = (self.find(sheave), self.find(to)) else { return Ok(Vec::new()) };
        if self.part_at(load).kind != Kind::Hinge {
            let lean = sideways(self.place_of(at), self.place_of(load));
            ensure(lean <= ROPE_LEAN, "Put the rope pulley above the middle of what it lifts.")?;
        }
        Ok(vec![self.change(sheave, |part| part.to = to)])
    }

    /// What a hinge, winch or ram moves. `tail` is the driver, or the last pulley on its rope.
    fn plan_drive(&self, driver: Id, tail: Id, to: Id) -> Plan {
        let Some(part) = self.part(driver) else { return Ok(Vec::new()) };
        match self.hinge_to_power(part.kind, to) {
            Some(hinge) => self.plan_motor(driver, tail, hinge),
            None => self.plan_load(driver, tail, to),
        }
    }

    /// A ram or winch on a hinge, or on something a hinge already holds, moves that hinge.
    fn hinge_to_power(&self, motor: Kind, to: Id) -> Option<Id> {
        let is_hinge = |id: Id| self.part(id).is_some_and(|part| part.kind == Kind::Hinge);
        [to, self.driver_of(to)].into_iter().find(|&id| motor.is_motor() && is_hinge(id))
    }

    fn plan_motor(&self, motor: Id, tail: Id, hinge: Id) -> Plan {
        let (Some(from), Some(to)) = (self.find(motor), self.find(hinge)) else { return Ok(Vec::new()) };
        let Some(last) = self.find(tail) else { return Ok(Vec::new()) };
        ensure([0, motor].contains(&self.motor_of(hinge)), "That hinge already has a ram or winch.")?;
        let here = self.place_of(last);
        let apart = f64::from(here.distance_to(self.place_of(to)));
        if self.part_at(from).kind == Kind::Ram {
            ensure(apart <= RAM_REACH, "A ram must be within 4 m of the hinge.")?;
        } else {
            ensure(apart <= ROPE_REACH, "A winch or rope pulley must be within 15 m of the hinge.")?;
            if let Some(grip) = self.grip(to, here, None) {
                let far = |progress| self.grip_at(to, grip, progress).map_or(0.0, |at| at.distance_to(here));
                let pulls = far(1.0) < far(0.0) - 0.2;
                ensure(pulls, "From there the rope can't pull it open. Go higher, or use a rope pulley.")?;
            }
        }
        ensure(!self.wiring.drivers(from).any(|driver| driver == to), "It cannot sit on what it moves.")?;
        Ok(vec![self.change(tail, |part| part.to = hinge)])
    }

    /// Where a rope or ram from `here` takes hold of what a hinge swings: the part, and the
    /// place on it, from its middle. A rope takes the far edge; a ram, a point `out` metres from the hinge.
    fn grip(&self, hinge: usize, here: Vec3, out: Option<f32>) -> Option<(usize, Vec3)> {
        let load = self.wiring.nodes[hinge].load?;
        let node = &self.wiring.nodes[load];
        let local = node.base.inverse();
        let pivot = local * self.wiring.nodes[hinge].base.origin;
        let axis = node.base.basis.columns();
        let along = self.wiring.nodes[hinge].base.basis.columns()[2].normalized();
        // The way out from the hinge, and the way along it, among the sides of the part.
        let (x, z) = (axis[0].normalized().dot(along).abs(), axis[2].normalized().dot(along).abs());
        let eye = (self.shift(load, None) * node.base).inverse() * here;
        let half = node.half;
        let reach = |pivot: f32, half: f32| {
            let way = if pivot > 0.0 { -1.0 } else { 1.0 };
            match out {
                Some(out) => (pivot + way * out).clamp(-half, half),
                None => way * half,
            }
        };
        let side = if out.is_some() { half.y.copysign(eye.y) } else { half.y };
        let edge = |eye: f32, half: f32| if out.is_some() { eye.clamp(-half, half) } else { 0.0 };
        let at = if z >= x {
            vec3(reach(pivot.x, half.x), side, edge(eye.z, half.z))
        } else {
            vec3(edge(eye.x, half.x), side, reach(pivot.z, half.z))
        };
        Some((load, at))
    }

    /// Where a place on a hinge's load is, now or with the hinge at some progress.
    fn grip_at(&self, hinge: usize, (load, at): (usize, Vec3), progress: f64) -> Option<Vec3> {
        let suppose = Some((hinge, progress));
        self.wiring.nodes[hinge].drive.as_ref()?;
        Some(self.shift(load, suppose) * self.wiring.nodes[load].base * at)
    }

    /// The line of a winch's rope or a ram's rod, from the machine to what it holds, and the
    /// corners that a hanging load is slung by.
    pub fn line(&self, id: Id) -> (Vec<Vec3>, Vec<Vec3>) {
        let nothing = (Vec::new(), Vec::new());
        let Some(at) = self.find(id) else { return nothing };
        let kind = self.part_at(at).kind;
        if !matches!(kind, Kind::Winch | Kind::Ram | Kind::Sheave) {
            return nothing;
        }
        if kind == Kind::Sheave && self.winch_over(id) != 0 {
            return nothing; // Part of the winch's own rope.
        }
        let (over, end) = self.wiring.rope(&self.save.machines, at);
        if let Some(start) = end.filter(|&end| self.part_at(end).kind == Kind::Rail) {
            return (self.haul_line(at, start), Vec::new());
        }
        let top = if kind == Kind::Ram { self.wiring.nodes[at].half.y } else { 0.0 };
        let mut line = vec![self.wiring.nodes[at].pose * (Vec3::UP * top)];
        line.extend(over.iter().map(|&at| self.place_of(at)));
        let Some(end) = end else { return (line, Vec::new()) };
        let last = line[line.len() - 1];
        let node = &self.wiring.nodes[end];
        if self.part_at(end).kind == Kind::Hinge {
            let out = (kind == Kind::Ram).then_some(RAM_GRIP);
            if let Some((load, place)) = self.grip(end, last, out) {
                line.push(self.wiring.nodes[load].pose * place);
            }
            return (line, Vec::new());
        }
        if kind == Kind::Ram {
            let local = (node.pose.inverse() * last).clamp(-node.half, node.half);
            line.push(node.pose * local);
            return (line, Vec::new());
        }
        // A hook over the middle, and a sling to each corner.
        let middle = node.pose * (Vec3::UP * node.half.y);
        let room = last.y - middle.y;
        line.push(middle + Vec3::UP * (1.5f32).min(room * 0.6).max(0.1));
        let corner = |x: f32, z: f32| node.pose * vec3(node.half.x * x, node.half.y, node.half.z * z);
        let slings = [(-0.95, -0.95), (0.95, -0.95), (0.95, 0.95), (-0.95, 0.95)];
        (line, slings.map(|(x, z)| corner(x, z)).to_vec())
    }

    fn plan_load(&self, driver: Id, tail: Id, to: Id) -> Plan {
        let machines = &self.save.machines;
        let Some(at) = self.find(driver) else { return Ok(Vec::new()) };
        let Some(last) = self.find(tail) else { return Ok(Vec::new()) };
        let load_of =
            |id: Id| self.find(id).map_or(Vec::new(), |target| self.wiring.assembly(machines, target));
        // Move the whole thing that this part belongs to, unless the driver stands on that.
        let whole = self.foot_of(to, driver);
        let to = if load_of(whole).contains(&at) { to } else { whole };
        let mut load = load_of(to);
        // A driver built against what it should move lets go of it, and stays where it is.
        let detach = load.contains(&at);
        if detach {
            let riding = self.wiring.assembly(machines, at);
            load.retain(|member| !riding.contains(member));
            ensure(self.find(to).is_some_and(|to| load.contains(&to)), "It cannot move itself.")?;
        }
        let kind = self.part_at(at).kind;
        let here = self.place_of(last);
        let gap = load.iter().map(|&member| self.gap(here, member)).fold(f64::INFINITY, f64::min);
        match kind {
            Kind::Hinge => ensure(gap <= 0.6, "Put the hinge against the edge of what it swings.")?,
            Kind::Ram => ensure(gap <= 1.5, "Put the ram against what it pushes.")?,
            _ => {
                let Some(hook) = self.find(to).map(|to| self.place_of(to)) else { return Ok(Vec::new()) };
                let above = sideways(here, hook) <= ROPE_LEAN && here.y > hook.y;
                ensure(above, "A rope lifts straight up. Put the winch or a rope pulley above the middle.")?;
                let hangs = load.contains(&last) && last != at;
                ensure(!hangs, "A rope pulley can't hang from what it lifts.")?;
            }
        }
        for &member in &load {
            let Some(other) = self.wiring.nodes[member].driver.filter(|&other| other != at) else { continue };
            // One driver may ride on another's load. Two may not pull on the same part.
            let other_rides = load.contains(&other);
            let this_rides = !detach && self.wiring.drivers(at).any(|above| above == other);
            ensure(other_rides || this_rides, "Something else already moves that.")?;
        }
        let circle = self.wiring.drivers(at).any(|above| load.contains(&above));
        ensure(!circle, "Those would move each other in a circle.")?;
        let mut changes = vec![self.change(tail, |part| part.to = to)];
        if detach {
            changes.push(self.change(driver, |part| {
                (part.on, part.group) = (0, 0);
                if driver == tail {
                    part.to = to;
                }
            }));
            if driver == tail {
                changes.remove(0);
            }
        }
        Ok(changes)
    }

    /// Follows what a part was built on down to the first piece, stopping at anything that moves it.
    fn foot_of(&self, id: Id, driver: Id) -> Id {
        let mut foot = id;
        for _ in 0..self.save.machines.len() {
            let below = self.part(foot).map_or(0, |part| part.on);
            match self.part(below) {
                Some(part) if below != driver && !part.kind.drives() => foot = below,
                _ => break,
            }
        }
        foot
    }

    pub(crate) fn change(&self, id: Id, edit: impl FnOnce(&mut Part)) -> Change {
        let before = self.part(id).cloned();
        let mut after = before.clone();
        if let Some(part) = &mut after {
            edit(part);
        }
        Change { id, before, after }
    }

    fn place_of(&self, at: usize) -> Vec3 {
        self.wiring.nodes[at].pose.origin
    }

    /// From a point to the nearest side of a part.
    fn gap(&self, from: Vec3, to: usize) -> f64 {
        let node = &self.wiring.nodes[to];
        let local = node.pose.inverse() * from;
        local.distance_to(local.clamp(-node.half, node.half)).into()
    }

    // ------------------------------------------------------------ Links made as you build

    /// Connects a part just placed to whatever it plainly belongs with. Undone along with it.
    pub(crate) fn connect_new(&mut self, id: Id) {
        let Some(part) = self.part(id).cloned() else { return };
        match part.kind {
            Kind::Rail => return self.connect_rail(id),
            Kind::Cart => return self.connect_cart(id),
            Kind::Dock => return, // Standing on the rail is enough.
            _ => {}
        }
        // Gears that mesh and shafts in line turn each other by touching. Belts are for the player to run.
        if part.kind.is_gearing() {
            return;
        }
        let support = self.part(part.on).cloned();
        let idle = |part: &Part| part.kind.drives() && !matches!(part.kind, Kind::Rail | Kind::Hauler) && part.to == 0;
        let on_idle = support.as_ref().filter(|support| idle(support) && support.kind != Kind::Winch);
        if let Some(support) = on_idle {
            let powers = part.kind.is_motor() && support.kind == Kind::Hinge;
            let (from, to) = if powers { (id, part.on) } else { (part.on, id) };
            self.join(from, to);
        } else if part.kind == Kind::Ram {
            let hinge = self.nearest(id, |world, at| {
                let Machine { id: hinge, part } = world.machine(at);
                part.kind == Kind::Hinge && world.motor_of(hinge) == 0
            });
            if let Some(hinge) = hinge {
                self.join(id, hinge);
            }
        } else if part.kind == Kind::Hinge {
            self.connect_hinge(id, &part);
        }
        if !part.kind.drives() && self.driver_of(id) == 0 {
            let hinge = self.nearest(id, |world, other| {
                let Machine { part, .. } = world.machine(other);
                part.kind == Kind::Hinge && part.to == 0 && world.touching(other, id)
            });
            if let Some(hinge) = hinge {
                self.join(hinge, id);
            }
        }
        if part.kind == Kind::Winch {
            self.connect_winch(id);
        } else if part.kind == Kind::Sheave {
            self.connect_sheave(id);
        } else if part.kind == Kind::Deck && part.on == 0 && self.driver_of(id) == 0 {
            let winch = self.nearest(id, |world, at| {
                let Machine { part, .. } = world.machine(at);
                matches!(part.kind, Kind::Winch | Kind::Sheave) && part.to == 0 && world.under(at, id)
            });
            if let Some(winch) = winch {
                self.hang(winch, id);
            }
        }
        self.connect_flow(id, &[], true);
    }

    /// A hinge placed where it already touches something free swings that.
    fn connect_hinge(&mut self, id: Id, hinge: &Part) {
        let Some(at) = self.find(id) else { return };
        let foot = self.foot_of(hinge.on, id);
        let touching = self.nearest(id, |world, other| {
            let Machine { id: other_id, part } = world.machine(other);
            !part.kind.drives()
                && !part.kind.is_gearing()
                && world.foot_of(other_id, id) != foot
                && world.driver_of(other_id) == 0
                && world.touching(at, other_id)
        });
        if let Some(touching) = touching {
            self.join(id, touching);
        }
    }

    /// A new winch takes a rope pulley with nothing to pull it, or else whatever is right below.
    fn connect_winch(&mut self, id: Id) {
        let sheave = self.nearest(id, |world, at| {
            let Machine { id: sheave, part } = world.machine(at);
            part.kind == Kind::Sheave
                && world.winch_over(sheave) == 0
                && world.link_problem(id, sheave).is_ok()
        });
        match sheave {
            Some(sheave) => self.hang(id, sheave),
            None => self.connect_below(id),
        }
        if self.part(id).is_some_and(|part| part.to == 0) {
            self.connect_hauler(id);
        }
    }

    fn connect_sheave(&mut self, id: Id) {
        self.connect_below(id);
        let winch = self.nearest(id, |world, at| {
            let Machine { id: winch, part } = world.machine(at);
            part.kind == Kind::Winch && part.to == 0 && world.link_problem(winch, id).is_ok()
        });
        if let Some(winch) = winch {
            self.hang(winch, id);
        }
    }

    fn connect_below(&mut self, id: Id) {
        let Some(at) = self.find(id) else { return };
        let load = self.nearest(id, |world, other| {
            let Machine { id: load, part } = world.machine(other);
            matches!(part.kind, Kind::Deck | Kind::Bin) && world.driver_of(load) == 0 && world.under(at, load)
        });
        if let Some(load) = load {
            self.hang(id, load);
        }
    }

    /// Runs every belt and conveyor that a part just built could have, as part of building it. Players
    /// run their own. This is for designs that are laid out whole, such as the examples.
    pub fn wire_up(&mut self, id: Id) {
        if self.part(id).is_some_and(|part| !part.kind.is_gearing() && !matches!(part.kind, Kind::Rail | Kind::Cart | Kind::Dock)) {
            self.connect_flow(id, &[], false);
        }
        self.connect_belts(id);
        self.respin();
    }

    /// Runs belts to whatever the new part lets turn: itself, or others that have been waiting.
    pub(crate) fn connect_belts(&mut self, id: Id) {
        let count = self.save.machines.len();
        for _ in 0..count {
            let mut found = None;
            for at in 0..count {
                let Machine { id: user, part } = self.machine(at);
                if part.from != 0 || !part.kind.wants_power() || self.coupled(at) {
                    continue;
                }
                let source = self.nearest(user, |world, at| {
                    let source = world.save.machines[at].id;
                    let gives = world.part_at(at).kind.gives_power() && world.fed(source);
                    // Only what the new part makes possible. Others may be unbelted on purpose.
                    let new = user == id
                        || gives && world.wiring.belts(at).any(|at| world.save.machines[at].id == id);
                    gives && new && world.plan_belt(source, user).is_ok()
                });
                if let Some(source) = source {
                    found = Some((source, user));
                    break;
                }
            }
            let Some((source, user)) = found else { return };
            let Ok(changes) = self.plan_belt(source, user) else { return };
            self.extend_last(changes);
        }
    }

    fn touching(&self, a: usize, b: Id) -> bool {
        self.within(a, b, 0.05)
    }

    /// Is there less than about `gap` metres between them?
    fn within(&self, a: usize, b: Id, gap: f32) -> bool {
        let Some(b) = self.find(b) else { return false };
        let (a, b) = (&self.wiring.nodes[a], &self.wiring.nodes[b]);
        overlap(&a.pose, a.half + Vec3::ONE * gap, &b.pose, b.half)
    }

    /// Is this right below a winch or rope pulley, and near enough to hang from it?
    fn under(&self, top: usize, load: Id) -> bool {
        let Some(load) = self.find(load) else { return false };
        let (top, low) = (self.place_of(top), self.place_of(load));
        let drop = f64::from(top.y - low.y);
        sideways(top, low) <= ROPE_LEAN && (1.0..=ROPE_REACH).contains(&drop)
    }

    /// Links a rope and measures it.
    fn hang(&mut self, from: Id, to: Id) {
        if !self.join(from, to) {
            return;
        }
        self.measure_rope(from);
    }

    /// Sets a winch to lift what it has just been given as high as there is room for.
    pub(crate) fn measure_rope(&mut self, from: Id) {
        let is_sheave = self.part(from).is_some_and(|part| part.kind == Kind::Sheave);
        let winch = if is_sheave { self.winch_over(from) } else { from };
        let at = self.find(winch).filter(|&at| self.part_at(at).kind == Kind::Winch);
        let (Some(at), Some(setting)) = (at, Kind::Winch.setting()) else { return };
        let (over, end) = self.wiring.rope(&self.save.machines, at);
        let Some(end) = end.filter(|&end| !self.part_at(end).kind.takes_motor()) else { return };
        let (top, low) = (&self.wiring.nodes[over.last().copied().unwrap_or(at)], &self.wiring.nodes[end]);
        // Leave room for what rides on it.
        let room = top.pose.origin.y - top.half.y - low.pose.origin.y - low.half.y - 2.0;
        let set = (f64::from(room) / setting.step).round() * setting.step;
        let set = set.clamp(setting.min, setting.max);
        self.extend_last(vec![self.change(winch, |part| part.set = set)]);
    }

    /// Do things pass from one to the other without a belt? They do where a bin tips out, and between
    /// pieces of a line that touch: a chute's end over a hopper, or slat belts laid end to end.
    pub fn hands_over(&self, from: Id, to: Id) -> bool {
        let (Some(a), Some(b)) = (self.find(from), self.find(to)) else { return false };
        let (from_kind, to_kind) = (self.part_at(a).kind, self.part_at(b).kind);
        let carries = |kind: Kind| {
            matches!(kind, Kind::Chute | Kind::SlatBelt | Kind::Hopper | Kind::Tipper | Kind::FlapGate | Kind::WaterPipe)
        };
        let bin = from_kind == Kind::Bin || to_kind == Kind::Bin;
        bin || (carries(from_kind) || carries(to_kind)) && self.within(a, to, 0.15)
    }

    /// Joins the new part to what it passes things to, unless both are of the same `kin`: only `by_touch`,
    /// as every conveyor and drive belt is the player's to run, or with conveyors too.
    pub(crate) fn connect_flow(&mut self, id: Id, kin: &[Id], by_touch: bool) {
        let count = self.save.machines.len();
        let fresh = self.find(id);
        let lifted = self.moves(id);
        for from in 0..count {
            let Machine { id: source, part } = self.machine(from);
            // Only links that the new part makes possible. Others may be missing on purpose.
            let concerns = |to: usize| {
                Some(from) == fresh || Some(to) == fresh || part.kind == Kind::Bin && lifted.contains(&source)
            };
            // What these make goes into the shared stock until a player links them to something.
            let by_choice = |kind: Kind| matches!(kind, Kind::Kiln | Kind::Sawmill | Kind::SteamEngine);
            let stocks = by_choice(part.kind) || part.kind == Kind::TripHammer;
            let full = part.to != 0 && (part.kind != Kind::FlapGate || part.alt != 0);
            if full || part.kind.feeds().is_empty() || stocks {
                continue;
            }
            let target = self.nearest(source, |world, to| {
                let kind = world.part_at(to).kind;
                let auto_ok =
                    !(part.kind == Kind::Bin && matches!(kind, Kind::Smelter | Kind::BlastFurnace | Kind::Chest));
                // Belts laid end to end run on the way that they were laid.
                let other = part.kind != kind || by_touch && Some(to) == fresh;
                let takes = part.kind.feeds().contains(&kind) && other && auto_ok && !by_choice(kind);
                let used = part.kind != Kind::Miner || world.miner_feeds(from, kind);
                let again = part.to == world.save.machines[to].id;
                // A gate must not send things back to what fills it.
                let gate = part.kind == Kind::FlapGate || kind == Kind::FlapGate;
                let apart = kin.contains(&source) && kin.contains(&world.save.machines[to].id);
                takes && used && !again && !apart && concerns(to)
                    && (!by_touch || world.hands_over(source, world.save.machines[to].id))
                    && world.will_reach(from, to) && !((gate || by_touch) && world.leads_to(to, from))
            });
            if let Some(target) = target {
                self.join(source, target);
            }
        }
    }

    /// Is there a way from one machine to the other, at the end of the lift or at a clamp if it has one?
    fn will_reach(&self, from: usize, to: usize) -> bool {
        let bin = |at: usize| self.part_at(at).kind == Kind::Bin;
        let tips = if bin(from) { self.meeting_points(from, true) } else { vec![self.place_of(from)] };
        let takes = if bin(to) { self.meeting_points(to, false) } else { vec![self.place_of(to)] };
        tips.iter().any(|&a| takes.iter().any(|&b| self.route_between(from, a, to, b).is_ok()))
    }

    /// The nearest other part that passes the test.
    pub(crate) fn nearest(&self, id: Id, wanted: impl Fn(&World, usize) -> bool) -> Option<Id> {
        let here = self.place_of(self.find(id)?);
        let apart = |at: usize| here.distance_to(self.place_of(at));
        (0..self.save.machines.len())
            .filter(|&at| self.save.machines[at].id != id && wanted(self, at))
            .min_by(|&a, &b| apart(a).total_cmp(&apart(b)))
            .map(|at| self.save.machines[at].id)
    }

    fn machine(&self, at: usize) -> Machine<'_> {
        Machine { id: self.save.machines[at].id, part: &self.save.machines[at].part }
    }

    /// Links two parts as a piece of the last command. False, with nothing changed, if refused.
    pub(crate) fn join(&mut self, from: Id, to: Id) -> bool {
        if self.moved(from) || self.moved(to) {
            return false;
        }
        let Ok(changes) = self.plan_link(from, to) else { return false };
        self.extend_last(changes);
        true
    }
}

struct Machine<'a> {
    id: Id,
    part: &'a Part,
}

fn sideways(a: Vec3, b: Vec3) -> f64 {
    vec3(a.x - b.x, 0.0, a.z - b.z).length().into()
}

fn capitalized(text: &str) -> String {
    let mut letters = text.chars();
    letters.next().map_or(String::new(), |first| first.to_uppercase().chain(letters).collect())
}
