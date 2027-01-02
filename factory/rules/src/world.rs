//! The state of the whole game, and questions about it.
use crate::{
    flap,
    ground,
    goods::{IRON, furnace_ore, in_chest},
    history::HistoryEntry,
    layout::Layout,
    maths::{Bounds, Pose, Vec3, overlap},
    parts::*,
    recipes,
    spin::Spins,
    wiring::Wiring,
};
use factory_land::{Cell, Land, Tool};
use std::collections::{BTreeMap, BTreeSet, HashMap};

#[derive(Clone, Debug)]
pub struct Machine {
    pub id: Id,
    pub part: Part,
    pub state: State,
}

#[derive(Clone, Debug, PartialEq)]
pub struct Worker {
    pub id: i64,
    pub name: String,
    pub look_seed: i64,
    pub pos: [f64; 3],
    /// 0 = Idle, 1 = Cranker, 2 = Porter, 3 = Stoker, 4 = Watchman
    pub role: i64,
    pub src: Id,
    pub dst: Id,
    pub cargo: i64,
    /// How many are in its basket, all of one kind.
    pub carried: i64,
    /// The only kind of cargo a porter takes, or -1 for whatever fits where it goes.
    pub want: i64,
    /// Still filling its basket. Not saved: a porter goes on with what it has.
    pub loading: bool,
    /// Seconds since something last went in or out of the basket. Not saved.
    pub wait: f64,
    pub nap: f64,
    pub status: String,
}

/// Everything that is counted once for the whole world.
#[derive(Clone, Debug, PartialEq)]
pub struct Stock {
    /// The id the next part gets.
    pub next: Id,
    pub ore: i64,
    /// Ore taken from seams that never run out.
    pub drawn: i64,
    pub raw_ore: i64,
    pub charcoal: i64,
    pub salvage: i64,
    pub iron: i64,
    /// What a thieving creature has carried off, and which cargo it is.
    pub loot: i64,
    pub loot_cargo: i64,
    /// Ingots collected specifically from Quarry upper receiving chests (scoreboard isolation).
    pub quarry_iron: i64,
    /// The order being filled, or 0. See orders.rs.
    pub order: i64,
    /// One bit for each order that is filled.
    pub orders_done: i64,
    /// Ingots that came up in the last minute with no hands on anything.
    pub order_steady: i64,
    pub order_planks: i64,
    pub order_ingots: i64,
    pub order_fittings: i64,
    pub order_mechanisms: i64,
    pub silk: i64,
    /// Rock dug and not yet used, in litres.
    pub stone: i64,
    pub wood: i64,
    pub timber_spent: i64,
    pub spent: i64,
    pub sticks: i64,
    pub flint: i64,
    pub fiber: i64,
    pub rope: i64,
    pub fittings: i64,
    pub mechanisms: i64,
    pub frames: i64,
    pub pitch: i64,
    pub torches: i64,
    pub canvas: i64,
    pub slime: i64,
    pub coal: i64,
    pub limestone: i64,
    pub steel: i64,
    pub slag: i64,
    pub clay: i64,
    pub brick: i64,
    pub cut_stone: i64,
    pub copper_ore: i64,
    pub copper: i64,
    pub rock_oil: i64,
    pub brass: i64,
    pub braided_cable: i64,
    pub raw_crystal: i64,
    pub crystal: i64,
    pub silver_ore: i64,
    pub silver: i64,
    pub motherlode_tier: i64,
    pub pick_tier: i64,
    pub axe_tier: i64,
    pub shovel_tier: i64,
    pub mallet_tier: i64,
    pub wrench_tier: i64,
    pub candle_cap_tier: i64,
    pub goggles_tier: i64,
    pub pot_hat_tier: i64,
    pub rag_chute_tier: i64,
    /// Weapons. The jars and kegs are used up.
    pub skillet_tier: i64,
    pub boot_tier: i64,
    pub kettle_tier: i64,
    pub slime_jars: i64,
    pub kegs: i64,
    pub unlocked: bool,
    pub gated: bool,
    /// False in a save from before belts had a price.
    pub belts_paid: bool,
    /// Which changes to the groups of parts this save has been through. See unlocks.rs.
    pub unlock_rules: i64,
    /// Ingots taken out of smelters and chests by hand, ever.
    pub picked_up: i64,
    /// Ore that crushers worked with nobody cranking, ever.
    pub crushed_alone: i64,
    /// What selling brought in. See market.rs.
    pub coin: i64,
    /// Goblins hired for coin.
    pub hired: i64,
    /// One bit for each offer that empties the chests on the rim by itself.
    pub selling: i64,
    /// How many of each offer were sold lately, which wears its price down.
    pub glut: [i64; crate::market::ROOM],
    pub power: bool,
}

/// Everything that is saved, and sent to co-op players, apart from the land.
#[derive(Clone, Debug)]
pub struct Save {
    /// In the order they were built, which is also the order they run in.
    pub machines: Vec<Machine>,
    pub stock: Stock,
    /// Parts that stood on ground which was then dug away.
    pub loose: BTreeSet<Id>,
    /// Machines that a creature has wedged. They keep their cargo and stop until freed.
    pub jammed: BTreeSet<Id>,
    pub webs: BTreeSet<i64>,
    pub scraps: BTreeSet<i64>,
    pub rescued: BTreeSet<i64>,
    pub workers: Vec<Worker>,
    pub trees: BTreeSet<i64>,
    /// Encoded as `tree * 8` (felled) and `tree * 8 + seg` (`seg` 1..=3 chopped).
    pub tree_logs: BTreeSet<i64>,
    /// Authoritative axe hit counts: `tree * 8` (1..=3) for standing oaks, `tree * 8 + seg` (1) for fallen logs.
    pub tree_hits: BTreeMap<i64, i64>,
    /// The machine groups that are unlocked. See unlocks.rs.
    pub kits: BTreeSet<i64>,
    /// Inside a blueprint, `to` and `on` are positions in its list, counted from 1.
    pub blueprints: Vec<(String, Vec<Part>)>,
}

impl Save {
    /// The braced frames in everything that stands. A save from before there were any is given these, or
    /// its carts would owe them.
    pub fn built_frames(&self) -> i64 {
        self.machines.iter().map(|m| m.part.campaign_cost().frames).sum()
    }
}

impl Default for Save {
    fn default() -> Save {
        Save {
            machines: Vec::new(),
            stock: Stock {
                next: 1,
                ore: ORE,
                drawn: 0,
                raw_ore: 0,
                charcoal: CHARCOAL,
                salvage: 0,
                iron: 0,
                loot: 0,
                loot_cargo: 0,
                quarry_iron: 0,
                order: 0,
                orders_done: 0,
                order_steady: 0,
                order_planks: 0,
                order_ingots: 0,
                order_fittings: 0,
                order_mechanisms: 0,
                silk: 0,
                stone: 0,
                wood: 0,
                timber_spent: 0,
                spent: 0,
                sticks: 0,
                flint: 0,
                fiber: 0,
                rope: 0,
                fittings: 0,
                mechanisms: 0,
                frames: 0,
                pitch: 0,
                torches: 0,
                canvas: 0,
                slime: 0,
                coal: 0,
                limestone: 0,
                steel: 0,
                slag: 0,
                clay: 0,
                brick: 0,
                cut_stone: 0,
                copper_ore: 0,
                copper: 0,
                rock_oil: 0,
                brass: 0,
                braided_cable: 0,
                raw_crystal: 0,
                crystal: 0,
                silver_ore: 0,
                silver: 0,
                motherlode_tier: 0,
                pick_tier: 0,
                axe_tier: 0,
                shovel_tier: 0,
                mallet_tier: 0,
                wrench_tier: 0,
                candle_cap_tier: 0,
                goggles_tier: 0,
                pot_hat_tier: 0,
                rag_chute_tier: 0,
                skillet_tier: 0,
                boot_tier: 0,
                kettle_tier: 0,
                slime_jars: 0,
                kegs: 0,
                unlocked: false,
                gated: false,
                belts_paid: true,
                unlock_rules: crate::unlocks::RULES,
                picked_up: 0,
                crushed_alone: 0,
                coin: 0,
                hired: 0,
                selling: 0,
                glut: [0; crate::market::ROOM],
                power: true,
            },
            loose: BTreeSet::new(),
            jammed: BTreeSet::new(),
            webs: BTreeSet::new(),
            scraps: BTreeSet::new(),
            rescued: BTreeSet::new(),
            workers: Vec::new(),
            trees: BTreeSet::new(),
            tree_logs: BTreeSet::new(),
            tree_hits: BTreeMap::new(),
            kits: BTreeSet::new(),
            blueprints: Vec::new(),
        }
    }
}

#[derive(Default)]
pub struct World {
    pub(crate) save: Save,
    pub(crate) layout: Layout,
    pub(crate) land: Land,
    /// For the view and the other players, until they ask for them.
    pub(crate) remake: BTreeSet<Cell>,
    pub(crate) digs: Vec<Tool>,
    /// Set when Undo/Redo restores land chunks so callers can bump `land_epoch` and resync peers.
    pub land_rewound: bool,
    /// Goes up whenever the build changes.
    pub revision: i64,
    pub last_id: Id,
    pub(crate) current_actor: i64,
    /// The ore that each guest carries. See packs.rs.
    pub(crate) packs: BTreeMap<i64, i64>,
    /// Who rides each mine cart. See ride.rs. Not saved.
    pub(crate) riders: BTreeMap<Id, Vec<crate::ride::Rider>>,
    pub(crate) undo: Vec<HistoryEntry>,
    pub(crate) redo: Vec<HistoryEntry>,
    /// Parts that stood on the ground when they were removed, for if undo or redo brings them back.
    pub(crate) stood: BTreeSet<Id>,
    pub(crate) index: HashMap<Id, usize>,
    pub(crate) wiring: Wiring,
    pub(crate) spins: Spins,
    /// The way each worker is walking, by its id. Worked out again after a load.
    pub(crate) trips: HashMap<i64, crate::walk::Trip>,
    /// Where creatures are. Only the host tells this, and it is not saved.
    pub(crate) creatures: Vec<Vec3>,
    /// Trip plates that creatures trod on, and the seconds until each springs back.
    pub(crate) trodden: HashMap<Id, f64>,
    /// What each machine did in the last minute, and the seconds since anyone looked.
    pub(crate) meters: HashMap<Id, crate::meters::Meter>,
    pub(crate) since_look: f64,
    /// Seconds since each ingot of the steady order came up. Not saved.
    pub(crate) load: std::collections::VecDeque<f64>,
    /// Seconds since prices climbed, and since the buyers' carts loaded. Not saved.
    pub(crate) market_wait: (f64, f64),
    /// What machines gave back to the stock as the last command took them away. Undo leaves it be.
    pub(crate) given_back: Vec<(&'static str, i64)>,
}

impl World {
    pub fn new(layout: Layout) -> World {
        let land = ground::land_of(&layout);
        let mut world = World { layout, land, ..World::default() };
        world.rewire();
        world
    }

    pub fn save(&self) -> &Save {
        &self.save
    }

    pub fn layout(&self) -> &Layout {
        &self.layout
    }

    /// Replaces the whole saved state. Returns true if the placed parts list changed (requiring a rewire),
    /// false if only machine states/stock changed.
    pub fn restore(&mut self, save: Save) -> bool {
        let (new, old) = (&save.machines, &self.save.machines);
        let same = new.len() == old.len()
            && new.iter().zip(old).all(|(new, old)| new.id == old.id && new.part == old.part);
        self.save = save;
        self.packs.clear();
        self.riders.clear();
        self.load.clear();
        self.revision += 1;
        if same {
            self.repose_all();
        } else {
            self.rewire();
        }
        self.settle_old_belts();
        self.split_old_kits();
        self.respin();
        !same
    }

    pub fn set_stock(&mut self, stock: Stock) {
        self.save.stock = stock;
        self.respin();
    }

    /// Replaces one machine's state, for tools and tests.
    pub fn set_state(&mut self, at: usize, state: State) {
        self.save.machines[at].state = state;
        self.repose(at);
        self.respin();
    }

    /// Replaces several machines' states at once, for co-op guests.
    pub fn set_states(&mut self, states: Vec<(usize, State)>) {
        let changed: Vec<usize> = states.iter().map(|(at, _)| *at).collect();
        for (at, state) in states {
            self.save.machines[at].state = state;
        }
        for at in changed {
            self.repose(at);
        }
        self.respin();
    }

    /// Replaces the crew, for co-op guests.
    pub fn set_workers(&mut self, workers: Vec<Worker>) {
        self.save.workers = workers;
    }

    pub fn forget_history(&mut self) {
        self.undo.clear();
        self.redo.clear();
        self.stood.clear();
    }

    /// Where a machine is in the list.
    pub fn find(&self, id: Id) -> Option<usize> {
        self.index.get(&id).copied()
    }

    pub fn part(&self, id: Id) -> Option<&Part> {
        self.find(id).map(|at| &self.save.machines[at].part)
    }

    pub(crate) fn part_at(&self, at: usize) -> &Part {
        &self.save.machines[at].part
    }

    pub(crate) fn state_at(&self, at: usize) -> &State {
        &self.save.machines[at].state
    }

    pub(crate) fn state_mut(&mut self, at: usize) -> &mut State {
        &mut self.save.machines[at].state
    }

    /// Where a part is right now, including the movement of whatever drives it.
    pub fn pose(&self, id: Id) -> Option<Pose> {
        self.find(id).map(|at| self.wiring.nodes[at].pose)
    }

    /// The winch, hinge or ram that moves this part, or 0.
    pub fn driver_of(&self, id: Id) -> Id {
        let driver = self.find(id).and_then(|at| self.wiring.nodes[at].driver);
        driver.map_or(0, |at| self.save.machines[at].id)
    }

    /// A part's group, or the part plus everything built on top of it.
    pub fn assembly(&self, id: Id) -> Vec<Id> {
        let Some(at) = self.find(id) else { return Vec::new() };
        self.wiring
            .assembly(&self.save.machines, at)
            .into_iter()
            .map(|at| self.save.machines[at].id)
            .collect()
    }

    /// What turns when this moves: a hinge's ram or winch if it has one, or else itself.
    pub(crate) fn motor_at(&self, at: usize) -> Option<usize> {
        Some(self.wiring.nodes[at].drive.as_ref()?.motor.unwrap_or(at))
    }

    /// The ram or winch that powers a hinge, or 0.
    pub fn motor_of(&self, hinge: Id) -> Id {
        let drive = self.find(hinge).and_then(|at| self.wiring.nodes[at].drive.as_ref());
        let hinge = self.find(hinge);
        let motor = drive.and_then(|drive| drive.motor).or_else(|| {
            let links = |&at: &usize| hinge.is_some() && self.wiring.nodes[at].load == hinge;
            (0..self.save.machines.len()).filter(|&at| self.part_at(at).kind.is_motor()).find(links)
        });
        motor.map_or(0, |at| self.save.machines[at].id)
    }

    /// What a hinge, winch or ram moves, past any pulleys its rope goes over, or 0.
    pub fn load_of(&self, id: Id) -> Id {
        let load = self.find(id).and_then(|at| self.wiring.nodes[at].load);
        load.map_or(0, |at| self.save.machines[at].id)
    }

    /// The winch whose rope goes over this pulley, or 0.
    pub fn winch_over(&self, sheave: Id) -> Id {
        let Some(sheave) = self.find(sheave) else { return 0 };
        let machines = &self.save.machines;
        let winch = (0..machines.len()).find(|&at| {
            machines[at].part.kind == Kind::Winch && self.wiring.rope(machines, at).0.contains(&sheave)
        });
        winch.map_or(0, |at| machines[at].id)
    }

    /// Does a running waterwheel turn this, through belts, shafts and gears?
    pub fn turning(&self, id: Id) -> bool {
        self.find(id).is_some_and(|at| self.spin_at(at) != 0.0)
    }

    /// How far a linked hinge opens.
    pub fn swing_angle(&self, hinge: Id) -> f64 {
        let drive = self.find(hinge).and_then(|at| self.wiring.nodes[at].drive.as_ref());
        drive.map_or(0.0, |drive| drive.travel().to_radians())
    }

    /// Everything a driver moves, including what its load moves in turn.
    pub fn moves(&self, driver: Id) -> Vec<Id> {
        let drive = self.find(driver).and_then(|at| self.wiring.nodes[at].drive.as_ref());
        let moves = drive.map_or(&[][..], |drive| &drive.moves);
        moves.iter().map(|&at| self.save.machines[at].id).collect()
    }

    /// Where a part would be if this driver were at progress 0 to 1.
    pub fn pose_if(&self, id: Id, driver: Id, progress: f64) -> Option<Pose> {
        let (at, driver) = (self.find(id)?, self.find(driver)?);
        Some(self.shift(at, Some((driver, progress))) * self.wiring.nodes[at].base)
    }

    /// Weight on a winch or hinge. Cargo in a bin or hopper counts.
    pub(crate) fn weigh(&self, members: &[usize]) -> i64 {
        let weight = |&at: &usize| {
            let Machine { part, state, .. } = &self.save.machines[at];
            let each = crate::recipes::cargo_iron_equiv(state.cargo).max(1);
            let held = match part.kind {
                Kind::Bin | Kind::Hopper => (state.input + state.output) * each,
                _ => 0,
            };
            part.cost().max(1) + held
        };
        members.iter().map(weight).sum()
    }

    pub fn capacity_of(&self, winch: Id) -> i64 {
        self.find(winch).map_or(0, |at| self.capacity_at(at))
    }

    pub(crate) fn capacity_at(&self, at: usize) -> i64 {
        let basic = if self.part_at(at).silk { 18.0 } else { 12.0 };
        // Turned by hand if nothing else turns it.
        let speed = Some(self.spin_at(at).abs()).filter(|&speed| speed > 0.0).unwrap_or(1.0);
        (basic / speed + 0.001) as i64
    }

    pub fn timber_left(&self) -> i64 {
        if self.save.stock.gated {
            let built: i64 = self.save.machines.iter().map(|m| m.part.campaign_cost().timber).sum();
            let built = built + self.wiring.belts_cost.timber;
            self.save.stock.wood - self.save.stock.timber_spent - built
        } else {
            TIMBER + self.save.stock.wood - self.save.stock.timber_spent
        }
    }

    pub fn flint_left(&self) -> i64 {
        let built: i64 = if self.save.stock.gated {
            self.save.machines.iter().map(|m| m.part.campaign_cost().flint).sum()
        } else {
            0
        };
        self.save.stock.flint - built
    }

    pub fn rope_left(&self) -> i64 {
        let built: i64 = if self.save.stock.gated {
            self.save.machines.iter().map(|m| m.part.campaign_cost().rope).sum()
        } else {
            0
        };
        self.save.stock.rope - built
    }

    pub fn fittings_left(&self) -> i64 {
        let built: i64 = if self.save.stock.gated {
            self.save.machines.iter().map(|m| m.part.campaign_cost().fittings).sum::<i64>()
                + self.wiring.belts_cost.fittings
        } else {
            0
        };
        self.save.stock.fittings - built
    }

    pub fn mechanisms_left(&self) -> i64 {
        let built: i64 = if self.save.stock.gated {
            self.save.machines.iter().map(|m| m.part.campaign_cost().mechanisms).sum()
        } else {
            0
        };
        self.save.stock.mechanisms - built
    }

    pub fn frames_left(&self) -> i64 {
        let built = if self.save.stock.gated { self.save.built_frames() } else { 0 };
        self.save.stock.frames - built
    }

    pub fn components_left(&self) -> PartCost {
        PartCost {
            timber: self.timber_left(),
            flint: self.flint_left(),
            rope: self.rope_left(),
            fittings: self.fittings_left(),
            mechanisms: self.mechanisms_left(),
            frames: self.frames_left(),
        }
    }

    /// Checks whether the player can afford `extra` parts. In Free-Build, parts use nothing up.
    pub fn need_part_cost(&self, extra: PartCost) -> Result<(), String> {
        if !self.save.stock.gated {
            return Ok(());
        }
        let mut missing: Vec<String> = Vec::new();
        if extra.timber > self.timber_left().max(0) {
            missing.push(format!("{} timber", extra.timber - self.timber_left().max(0)));
        }
        if extra.flint > self.flint_left().max(0) {
            missing.push(format!("{} flint/cobble", extra.flint - self.flint_left().max(0)));
        }
        if extra.rope > self.rope_left().max(0) {
            missing.push(format!("{} rope", extra.rope - self.rope_left().max(0)));
        }
        if extra.fittings > self.fittings_left().max(0) {
            missing.push(format!("{} iron fittings", extra.fittings - self.fittings_left().max(0)));
        }
        if extra.mechanisms > self.mechanisms_left().max(0) {
            missing.push(format!("{} iron mechanism", extra.mechanisms - self.mechanisms_left().max(0)));
        }
        if extra.frames > self.frames_left() {
            missing.push(format!("{} braced frame", extra.frames - self.frames_left()));
        }
        if missing.is_empty() { Ok(()) } else { Err(format!("Need {}.", missing.join(", "))) }
    }

    pub fn scrap_gathered(&self, scrap: i64) -> bool {
        self.save.scraps.contains(&scrap)
    }

    pub fn tool_tier(&self, key: &str) -> i64 {
        let s = &self.save.stock;
        match key {
            "pick" => s.pick_tier,
            "axe" => s.axe_tier,
            "shovel" => s.shovel_tier,
            "mallet" => s.mallet_tier,
            "wrench" => s.wrench_tier,
            "candle_cap" => s.candle_cap_tier,
            "goggles" => s.goggles_tier,
            "pot_hat" => s.pot_hat_tier,
            "rag_chute" => s.rag_chute_tier,
            "skillet" => s.skillet_tier,
            "boot" => s.boot_tier,
            "kettle" => s.kettle_tier,
            _ => 0,
        }
    }

    pub fn set_tool_tier(&mut self, key: &str, tier: i64) {
        let s = &mut self.save.stock;
        match key {
            "pick" => s.pick_tier = tier,
            "axe" => s.axe_tier = tier,
            "shovel" => s.shovel_tier = tier,
            "mallet" => s.mallet_tier = tier,
            "wrench" => s.wrench_tier = tier,
            "candle_cap" => s.candle_cap_tier = tier,
            "goggles" => s.goggles_tier = tier,
            "pot_hat" => s.pot_hat_tier = tier,
            "rag_chute" => s.rag_chute_tier = tier,
            "skillet" => s.skillet_tier = tier,
            "boot" => s.boot_tier = tier,
            "kettle" => s.kettle_tier = tier,
            _ => {}
        }
    }

    pub fn chopped(&self, tree: i64) -> bool {
        self.save.trees.contains(&tree)
    }

    pub fn tree_felled(&self, tree: i64) -> bool {
        self.save.trees.contains(&tree) || self.save.tree_logs.contains(&(tree * 8))
    }

    pub fn log_chopped(&self, tree: i64, seg: i64) -> bool {
        self.save.trees.contains(&tree) || self.save.tree_logs.contains(&(tree * 8 + seg))
    }

    pub fn tree_hit_count(&self, tree: i64) -> i64 {
        self.save.tree_hits.get(&(tree * 8)).copied().unwrap_or(0)
    }

    pub fn log_hit_count(&self, tree: i64, seg: i64) -> i64 {
        self.save.tree_hits.get(&(tree * 8 + seg)).copied().unwrap_or(0)
    }

    pub fn machine_state(&self, id: Id) -> &'static str {
        self.find(id).map_or("Idle", |at| self.state_at(at).status.canonical())
    }

    /// A creature wedges a machine. False if it can't be wedged, or already is.
    pub fn wedge(&mut self, id: Id) -> bool {
        self.find(id).is_some_and(|at| self.part_at(at).kind.can_wedge()) && self.save.jammed.insert(id)
    }

    /// Frees a wedged machine, which carries on with the cargo it had.
    pub fn free_jam(&mut self, id: Id) -> bool {
        self.save.jammed.remove(&id)
    }

    pub fn is_jammed(&self, id: Id) -> bool {
        self.save.jammed.contains(&id)
    }

    pub fn kit_unlocked(&self, kit: i64) -> bool {
        !self.save.stock.gated || kit <= 0 || self.save.kits.contains(&kit)
    }

    pub fn kind_unlocked(&self, kind: Kind) -> bool {
        self.kit_unlocked(kind.kit())
    }

    /// How many other parts would lose their support if `targets` were removed.
    pub fn unanchored_if_removed(&self, targets: &[Id]) -> i64 {
        let mut gone: BTreeSet<Id> = targets.iter().copied().collect();
        let mut changed = true;
        while changed {
            changed = false;
            for m in &self.save.machines {
                if !gone.contains(&m.id) && m.part.on != 0 && gone.contains(&m.part.on) {
                    gone.insert(m.id);
                    changed = true;
                }
            }
        }
        gone.into_iter().filter(|id| !targets.contains(id) && self.find(*id).is_some()).count() as i64
    }

    /// Live quarry summary: (crushed_ore_total, in_flight_iron_equivalents, bottleneck_hint).
    pub fn quarry_report(&self) -> (i64, i64, String) {
        let (_delivered, crushed, in_flight, _active, bottleneck) = self.quarry_scoreboard();
        (crushed, in_flight, bottleneck)
    }

    /// Full quarry scoreboard: (delivered_ingots, crushed_ore_total, in_flight_iron_equivalents, active, bottleneck_hint).
    pub fn quarry_scoreboard(&self) -> (i64, i64, i64, bool, String) {
        let mut delivered = self.save.stock.quarry_iron;
        let mut crushed = 0;
        let mut in_flight = 0;
        let mut any_powered = false;
        let mut bottleneck = String::new();
        let quarry_idx = self.layout.site_named("quarry");
        let quarry_origin = quarry_idx.map(|idx| self.layout.sites[idx].origin).unwrap_or_default();
        let pick_hint = |cur: &mut String, rank: i32, best: &mut i32, msg: &str| {
            if rank > *best {
                *best = rank;
                *cur = msg.to_string();
            }
        };
        let mut best_rank = 0;
        if !self.save.stock.power {
            pick_hint(&mut bottleneck, 100, &mut best_rank, "Wheels stopped — press P to turn power on");
        }
        for (idx, m) in self.save.machines.iter().enumerate() {
            let pose_origin = self.wiring.nodes[idx].pose.origin;
            if let Some(q) = quarry_idx
                && self.layout.site_at(pose_origin) != q
            {
                continue;
            }
            let k = m.part.kind;
            let s = &m.state;
            let belt = s.belt.len() as i64;
            if s.status.canonical() == "Powered" {
                any_powered = true;
            }
            if k == Kind::Chest && (pose_origin.y - quarry_origin.y) >= 6.0 {
                delivered += if matches!(in_chest(s), 2 | 5) { s.input } else { 0 };
            }
            match k {
                Kind::Crusher | Kind::CamHammer | Kind::CrushingRollers => {
                    crushed += s.output + belt;
                    in_flight += s.input + s.output + belt;
                }
                Kind::Smelter | Kind::BlastFurnace => {
                    if furnace_ore(s) == 1 {
                        crushed += s.input;
                    }
                    in_flight += iron_in(k, s);
                }
                Kind::Miner => in_flight += iron_in(k, s),
                kind if flap::mixes(kind) => {
                    crushed += s.mixture().filter(|&cargo| cargo == 1).count() as i64;
                    in_flight += s.mixed_iron();
                }
                Kind::Bin | Kind::Hopper | Kind::Tipper => {
                    let count = s.input + s.output + belt;
                    if s.cargo == 1 {
                        crushed += count;
                    }
                    let each = crate::recipes::cargo_iron_equiv(s.cargo);
                    in_flight += count * each;
                }
                _ => {}
            }
            if self.save.loose.contains(&m.id) {
                pick_hint(&mut bottleneck, 95, &mut best_rank, &format!("{} ground dug away", k.title()));
                continue;
            }
            if self.save.jammed.contains(&m.id) {
                let what = if m.part.is_plain_oak() { "knocked loose" } else { "jammed by a creature" };
                pick_hint(&mut bottleneck, 94, &mut best_rank, &format!("{} {what}", k.title()));
                continue;
            }
            match &s.status {
                Status::Jammed(what) => {
                    pick_hint(&mut bottleneck, 92, &mut best_rank, &format!("{} jammed by {}", k.title(), what));
                }
                Status::Overloaded { .. } => {
                    pick_hint(&mut bottleneck, 90, &mut best_rank, &format!("{} overloaded", k.title()));
                }
                Status::Driving { needs, gives, .. } if needs > gives => {
                    pick_hint(&mut bottleneck, 85, &mut best_rank, "Waterwheels overloaded — add another wheel");
                }
                Status::TooSlow { .. } => {
                    pick_hint(&mut bottleneck, 82, &mut best_rank, &format!("{} turning too slow", k.title()));
                }
                Status::TooFast { .. } => {
                    pick_hint(&mut bottleneck, 82, &mut best_rank, &format!("{} turning too fast", k.title()));
                }
                Status::NoRoute(why) => {
                    pick_hint(&mut bottleneck, 80, &mut best_rank, &format!("{}: {}", k.title(), why));
                }
                Status::Says(txt) => match *txt {
                    "full" if k == Kind::Chest => {
                        pick_hint(&mut bottleneck, 88, &mut best_rank, "Chest full — press E to collect ingots");
                    }
                    "out of charcoal" => {
                        pick_hint(&mut bottleneck, 86, &mut best_rank, "Smelter out of charcoal");
                    }
                    "output full" => {
                        pick_hint(&mut bottleneck, 75, &mut best_rank, &format!("{} output full", k.title()));
                    }
                    "no belt" | "no power" | "conveyor is not turning" => {
                        pick_hint(&mut bottleneck, 70, &mut best_rank, &format!("{}: {}", k.title(), txt));
                    }
                    "seam empty" => {
                        pick_hint(&mut bottleneck, 60, &mut best_rank, "Ore seam exhausted");
                    }
                    "waiting for ore" if k == Kind::Smelter => {
                        pick_hint(&mut bottleneck, 40, &mut best_rank, "Smelter waiting for crushed ore");
                    }
                    "waiting for ore" if k == Kind::Crusher => {
                        pick_hint(&mut bottleneck, 35, &mut best_rank, "Crusher waiting for raw ore");
                    }
                    _ => {}
                },
                _ => {}
            }
        }
        let active = self.save.stock.power && (delivered > 0 || in_flight > 0 || any_powered);
        if bottleneck.is_empty() {
            bottleneck = if self.save.machines.is_empty() {
                "No quarry line built yet".to_string()
            } else {
                "Line running smoothly".to_string()
            };
        }
        (delivered, crushed, in_flight, active, bottleneck)
    }

    /// Chests within 30 m of `near`, or all of them if `None`.
    fn chests_near(&self, near: Option<Vec3>) -> Vec<usize> {
        let close = |at: usize| near.is_none_or(|p| self.wiring.nodes[at].pose.origin.distance_to(p) <= 30.0);
        (0..self.save.machines.len()).filter(|&at| self.part_at(at).kind == Kind::Chest && close(at)).collect()
    }

    /// Iron ingots sitting inside chests within 30 m of `near` (or all chests if `None`). Steel does not count.
    pub fn nearby_chest_iron(&self, near: Option<Vec3>) -> i64 {
        self.chests_near(near).into_iter().map(|at| self.chest_iron(at)).sum()
    }

    /// Spends `needed` iron ingots, pulling any shortfall beyond personal `stock.iron` from chests within 30 m.
    /// Returns what came out of each chest.
    pub(crate) fn spend_iron_with_pull(&mut self, needed: i64, near: Option<Vec3>) -> Vec<(Id, i64)> {
        let from_self = self.save.stock.iron.min(needed);
        self.save.stock.iron -= from_self;
        self.save.stock.spent += needed;
        let mut remain = needed - from_self;
        let mut pulled = Vec::new();
        for at in self.chests_near(near) {
            let take = self.chest_iron(at).min(remain);
            if take > 0 {
                self.state_mut(at).input -= take;
                remain -= take;
                pulled.push((self.save.machines[at].id, take));
            }
        }
        pulled
    }

    /// Iron in the whole world, counted in ore units (an ingot or steel ingot is two). Should stay at ORE.
    /// Ore from endless seams is left out, so this never changes however much is mined.
    pub fn iron_total(&self) -> i64 {
        let stock = &self.save.stock;
        let held: i64 = self.save.machines.iter().map(|m| iron_in(m.part.kind, &m.state)).sum();
        let worker_held: i64 = self
            .save
            .workers
            .iter()
            .map(|w| w.carried * recipes::cargo_iron_equiv(w.cargo))
            .sum();
        stock.ore
            + stock.raw_ore
            + stock.salvage
            + 2 * (stock.iron + stock.steel + stock.spent)
            + held
            + worker_held
            + stock.loot * recipes::cargo_iron_equiv(stock.loot_cargo)
            - stock.drawn
    }

    /// Relative underground tremor noise emitted by a running machine (used by Phase 7 M5b).
    /// A hammer that pounds with nothing under it is as loud as one at work, so it makes a lure.
    pub fn machine_noise(&self, id: Id) -> f64 {
        let Some(at) = self.find(id) else { return 0.0 };
        if self.beats(id) > 0.0 {
            return if self.part_at(at).kind == Kind::CamHammer { 18.0 } else { 8.0 };
        }
        if self.state_at(at).status.canonical() != "Powered" {
            return 0.0;
        }
        match self.part_at(at).kind {
            Kind::CamHammer => 18.0,
            Kind::Miner => 10.0,
            Kind::Crusher | Kind::TripHammer => 8.0,
            Kind::BlastFurnace | Kind::SteamEngine => 5.0,
            Kind::CrushingRollers => 2.0,
            _ => 1.0,
        }
    }

    /// Whatever a box would collide with, or nothing if the space is free.
    pub fn blocker(&self, pose: &Pose, half: Vec3, ignore: &[Id]) -> Option<Blocker> {
        let bounds = Bounds::around(pose.origin, Vec3::ONE * half.length());
        let site = self.layout.site_at(pose.origin);
        let solid = self.wiring.solids[site]
            .iter()
            .find(|solid| solid.bounds.near(&bounds) && overlap(pose, half, &solid.pose, solid.half));
        if let Some(solid) = solid {
            return Some(Blocker::Ground(solid.name.clone()));
        }
        if self.in_ground(pose, half) {
            return Some(Blocker::Ground("ground".into()));
        }
        let part = (0..self.save.machines.len()).find(|&at| {
            self.wiring.touches(at, pose, half, &bounds) && !ignore.contains(&self.save.machines[at].id)
        });
        part.map(|at| Blocker::Part(self.part_at(at).kind))
    }
}

pub(crate) fn iron_in(kind: Kind, state: &State) -> i64 {
    let belt = state.belt.len() as i64;
    match kind {
        Kind::Miner => (state.output + belt) * recipes::cargo_iron_equiv(state.cargo),
        Kind::Crusher | Kind::CamHammer | Kind::CrushingRollers => {
            state.input + state.output + belt
        }
        kind if flap::mixes(kind) => state.mixed_iron(),
        Kind::Bin | Kind::Hopper | Kind::Tipper => {
            let each = recipes::cargo_iron_equiv(state.cargo);
            (state.input + state.output + belt) * each
        }
        Kind::Smelter | Kind::BlastFurnace => {
            let ore = furnace_ore(state);
            // Steel has as much iron in it as the ingots it is made of.
            let ingot = recipes::smelts(ore).unwrap_or(IRON);
            recipes::cargo_iron_equiv(ore) * state.input + recipes::cargo_iron_equiv(ingot) * (state.output + belt)
        }
        Kind::Chest => recipes::cargo_iron_equiv(in_chest(state)) * state.input,
        Kind::TripHammer => 2 * state.input,
        _ => 0,
    }
}
