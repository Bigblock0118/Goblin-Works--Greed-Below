//! What belts, bins, carts and porters carry, and the fuel that furnaces keep beside their ore.
//! Every item is in one place: on a belt, in a machine, in a porter's hands, or in the shared stock.
use crate::flap;
use crate::joins;
use crate::parts::{Id, Kind, Part, State};
use crate::recipes;
use crate::wiring::Node;
use crate::world::{Stock, World};

pub const IRON: i64 = 2;
pub const STEEL: i64 = 5;
pub const CHARCOAL: i64 = 8;
pub const COAL: i64 = 9;
pub const LIMESTONE: i64 = 10;
pub const TIMBER: i64 = 11;
pub const FITTINGS: i64 = 12;
pub const MECHANISMS: i64 = 13;
/// Sawn timber. A kiln burns it, but a sawmill won't saw it twice.
pub const PLANKS: i64 = 14;
/// Planks and fittings put together on a joining bench.
pub const FRAMES: i64 = 15;
/// The highest cargo number there is.
pub const LAST: i64 = FRAMES;

/// How much charcoal and coal together, and how much limestone, a furnace keeps by it.
const FURNACE_KEEPS: i64 = 4;
/// How many finished items a kiln, sawmill, forge or bench keeps before it stops.
const SHELF: i64 = 6;

/// What players read on a bin.
pub fn plural(cargo: i64) -> &'static str {
    match cargo {
        1 => "crushed ore",
        IRON => "ingots",
        3 => "copper ore",
        4 => "copper ingots",
        STEEL => "steel ingots",
        6 => "silver ore",
        7 => "silver ingots",
        CHARCOAL => "charcoal",
        COAL => "coal",
        LIMESTONE => "limestone",
        TIMBER => "timber",
        FITTINGS => "fittings",
        MECHANISMS => "mechanisms",
        PLANKS => "planks",
        FRAMES => "braced frames",
        _ => "ore",
    }
}

/// Which ore a furnace has in it. Old saves don't say, and those could only hold iron.
pub(crate) fn furnace_ore(state: &State) -> i64 {
    if matches!(state.cargo, IRON | 3 | 6) { state.cargo } else { 1 }
}

/// The place in `State::hold` where a furnace keeps something it doesn't smelt.
fn shelf(kind: Kind, cargo: i64) -> Option<usize> {
    match (kind, cargo) {
        (Kind::Smelter | Kind::BlastFurnace, CHARCOAL) => Some(0),
        (Kind::Smelter | Kind::BlastFurnace, COAL) => Some(1),
        (Kind::BlastFurnace, LIMESTONE) => Some(2),
        _ => None,
    }
}

/// These make things that go into the shared stock, unless something takes them away.
fn stocks(kind: Kind) -> bool {
    matches!(kind, Kind::Kiln | Kind::Sawmill | Kind::TripHammer | Kind::JoiningBench)
}

/// What a chest holds. Old saves don't say, and those could only hold ingots.
pub(crate) fn in_chest(state: &State) -> i64 {
    if state.cargo < IRON { IRON } else { state.cargo }
}

impl Stock {
    /// Puts items into the shared stock.
    pub(crate) fn store(&mut self, cargo: i64, count: i64) {
        *match cargo {
            0 => &mut self.raw_ore,
            1 => &mut self.salvage,
            IRON => &mut self.iron,
            3 => &mut self.copper_ore,
            4 => &mut self.copper,
            STEEL => &mut self.steel,
            6 => &mut self.silver_ore,
            7 => &mut self.silver,
            CHARCOAL => &mut self.charcoal,
            COAL => &mut self.coal,
            LIMESTONE => &mut self.limestone,
            TIMBER | PLANKS => &mut self.wood,
            FITTINGS => &mut self.fittings,
            MECHANISMS => &mut self.mechanisms,
            FRAMES => &mut self.frames,
            _ => return,
        } += count;
    }
}

/// True if a machine in this state has room for one more of this cargo. A bin may also have to be at
/// its stop: ask `World::accepts_cargo`.
pub(crate) fn has_room(part: &Part, state: &State, cargo: i64) -> bool {
    let held = state.input;
    if let Some(shelf) = shelf(part.kind, cargo) {
        let steel = state.goal == 1;
        return match cargo {
            // Steel takes coal and limestone. Charcoal doesn't burn hot enough.
            CHARCOAL if part.kind == Kind::BlastFurnace && steel => false,
            LIMESTONE => steel && state.hold[shelf] < FURNACE_KEEPS,
            _ => state.hold[0] + state.hold[1] < FURNACE_KEEPS,
        };
    }
    let same_or_empty =
        (state.input == 0 && state.output == 0 && state.belt.is_empty()) || state.cargo == cargo;
    if matches!(part.kind, Kind::Smelter | Kind::BlastFurnace) {
        let room = held < if part.kind == Kind::Smelter { 4 } else { 8 };
        if state.goal == 1 && part.kind == Kind::BlastFurnace {
            return cargo == IRON && room;
        }
        // One kind at a time, until the last of its ingots has left.
        let empty = held == 0 && state.output == 0 && state.belt.is_empty();
        return room && recipes::smelts(cargo).is_some() && (empty || furnace_ore(state) == cargo);
    }
    if let Some(recipe) = recipes::machine_recipe(part.kind) {
        return cargo == recipe.input_cargo && held < recipe.max_input;
    }
    match part.kind {
        // These take a mixture.
        Kind::Chute | Kind::SlatBelt => held + state.output < 4,
        Kind::FlapGate => held < flap::HOLDS,
        Kind::Chest => {
            cargo >= IRON && (held == 0 || in_chest(state) == cargo) && held < part.set as i64
        }
        Kind::TripHammer => cargo == IRON && held < 4,
        Kind::JoiningBench => joins::has_room(state, cargo),
        Kind::Kiln => matches!(cargo, TIMBER | PLANKS) && held < 4,
        Kind::Sawmill => cargo == TIMBER && held < 6,
        Kind::SteamEngine => matches!(cargo, CHARCOAL | COAL) && held < 4,
        Kind::Bin => same_or_empty && held < part.set as i64,
        Kind::Hopper => same_or_empty && held < part.set as i64,
        Kind::Tipper => same_or_empty && held + state.output < 4,
        _ => false,
    }
}

/// Puts one item into a machine in this state.
pub(crate) fn put_in(kind: Kind, state: &mut State, cargo: i64) {
    if let Some(shelf) = shelf(kind, cargo) {
        state.hold[shelf] += 1;
        return;
    }
    if kind == Kind::JoiningBench {
        if let Some(side) = joins::tray(state, cargo) {
            state.hold[side] += 1;
        }
        return;
    }
    if kind == Kind::SteamEngine {
        // Its `cargo` is the water pressure. Coal burns twice as long.
        state.input += if cargo == COAL { 2 } else { 1 };
        return;
    }
    if flap::mixes(kind) {
        state.line_up(cargo);
    } else if state.input == 0 && state.output == 0 && state.belt.is_empty() || kind == Kind::Chest {
        state.cargo = cargo;
    }
    state.input += 1;
    if crate::meters::carries(kind) {
        state.made += 1;
    }
}

impl World {
    /// True if the crew has one of these that isn't part of something they built.
    pub(crate) fn have(&self, cargo: i64) -> bool {
        let stock = &self.save.stock;
        let left = match cargo {
            TIMBER | PLANKS => self.timber_left(),
            0 => stock.raw_ore,
            IRON => stock.iron,
            CHARCOAL => stock.charcoal,
            COAL => stock.coal,
            LIMESTONE => stock.limestone,
            FITTINGS => self.fittings_left(),
            MECHANISMS => self.mechanisms_left(),
            FRAMES => self.frames_left(),
            _ => 0,
        };
        left >= 1
    }

    /// Takes one item out of the shared stock to load by hand. False if there is none.
    fn fetch(&mut self, cargo: i64) -> bool {
        if !self.have(cargo) {
            return false;
        }
        let stock = &mut self.save.stock;
        if matches!(cargo, TIMBER | PLANKS) {
            stock.timber_spent += 1;
            return true;
        }
        *match cargo {
            0 => &mut stock.raw_ore,
            IRON => &mut stock.iron,
            CHARCOAL => &mut stock.charcoal,
            COAL => &mut stock.coal,
            LIMESTONE => &mut stock.limestone,
            FITTINGS => &mut stock.fittings,
            MECHANISMS => &mut stock.mechanisms,
            FRAMES => &mut stock.frames,
            _ => return false,
        } -= 1;
        true
    }

    /// What a machine passes on.
    pub(crate) fn out_cargo(&self, at: usize) -> i64 {
        let (kind, state) = (self.part_at(at).kind, self.state_at(at));
        match kind {
            Kind::BlastFurnace if state.goal == 1 => STEEL,
            Kind::Smelter | Kind::BlastFurnace => recipes::smelts(furnace_ore(state)).unwrap_or(IRON),
            Kind::Kiln => CHARCOAL,
            Kind::Sawmill => PLANKS,
            Kind::TripHammer => if state.goal == 1 { MECHANISMS } else { FITTINGS },
            Kind::JoiningBench => joins::join(state).makes,
            Kind::Chest => in_chest(state),
            kind if flap::mixes(kind) => state.kind_of(0),
            // A miner notes what its seam gives.
            _ => recipes::machine_recipe(kind).map_or(state.cargo, |recipe| recipe.output_cargo),
        }
    }

    pub(crate) fn accepts_cargo(&self, at: usize, cargo: i64) -> bool {
        let part = self.part_at(at);
        (part.kind != Kind::Bin || self.can_load(at)) && has_room(part, self.state_at(at), cargo)
    }

    /// Puts one item into a machine that accepts it.
    pub(crate) fn deliver(&mut self, to: usize, cargo: i64) {
        let kind = self.part_at(to).kind;
        put_in(kind, self.state_mut(to), cargo);
        self.note_arrival(to, cargo);
    }

    /// True if something takes what this makes: a belt, a chute or a porter. Otherwise whatever it
    /// makes goes into the shared stock, as it always did.
    pub(crate) fn keeps_output(&self, at: usize) -> bool {
        let id = self.save.machines[at].id;
        self.wiring.nodes[at].to.is_some() || self.save.workers.iter().any(|w| w.role == 2 && w.src == id)
    }

    /// True if a kiln, sawmill, forge or bench has room for one more job's worth.
    pub(crate) fn has_shelf(&self, at: usize) -> bool {
        let batch = crate::meters::batch(self.part_at(at).kind, self.state_at(at));
        !self.keeps_output(at) || self.state_at(at).output + batch <= SHELF
    }

    /// Where a finished job of a kiln, sawmill, forge or bench goes.
    pub(crate) fn shelve(&mut self, at: usize) {
        self.state_mut(at).output += crate::meters::batch(self.part_at(at).kind, self.state_at(at));
        self.clear_shelf(at);
    }

    /// Empties the shelf of a kiln, sawmill, forge or bench into the shared stock if nothing else will.
    pub(crate) fn clear_shelf(&mut self, at: usize) {
        if stocks(self.part_at(at).kind) && self.state_at(at).output > 0 && !self.keeps_output(at) {
            let cargo = self.out_cargo(at);
            let count = std::mem::take(&mut self.state_mut(at).output);
            self.save.stock.store(cargo, count);
        }
    }

    /// True if a furnace has fuel, its own or in the shared stock.
    pub(crate) fn has_fuel(&self, at: usize) -> bool {
        let (hold, stock) = (self.state_at(at).hold, &self.save.stock);
        let blast = self.part_at(at).kind == Kind::BlastFurnace;
        hold[0] + hold[1] > 0 || stock.charcoal > 0 || blast && stock.coal > 0
    }

    /// Burns what was brought to the furnace first, and only then the shared stock.
    pub(crate) fn burn(&mut self, at: usize) {
        let blast = self.part_at(at).kind == Kind::BlastFurnace;
        let machine = &mut self.save.machines[at];
        let (hold, stock) = (&mut machine.state.hold, &mut self.save.stock);
        *if hold[1] > 0 {
            &mut hold[1]
        } else if hold[0] > 0 {
            &mut hold[0]
        } else if blast && stock.coal > 0 {
            &mut stock.coal
        } else {
            &mut stock.charcoal
        } -= 1;
    }

    /// True if there is coal and limestone for steel.
    pub(crate) fn has_steel_mix(&self, at: usize) -> bool {
        let (hold, stock) = (self.state_at(at).hold, &self.save.stock);
        hold[1] + stock.coal > 0 && hold[2] + stock.limestone > 0
    }

    pub(crate) fn burn_steel_mix(&mut self, at: usize) {
        let machine = &mut self.save.machines[at];
        let (hold, stock) = (&mut machine.state.hold, &mut self.save.stock);
        *(if hold[1] > 0 { &mut hold[1] } else { &mut stock.coal }) -= 1;
        *(if hold[2] > 0 { &mut hold[2] } else { &mut stock.limestone }) -= 1;
    }

    /// What a part passes on, or 0 if there is no such part.
    pub fn part_cargo(&self, id: Id) -> i64 {
        self.find(id).map_or(0, |at| self.out_cargo(at))
    }

    /// What a player loads by hand here: what it already holds, or what the line it feeds runs on.
    pub fn hand_cargo(&self, id: Id) -> i64 {
        let Some(at) = self.find(id) else { return 0 };
        let state = self.state_at(at);
        if state.input + state.output + state.belt.len() as i64 > 0 {
            return state.cargo;
        }
        let mut next = self.wiring.nodes[at].to;
        for _ in 0..32 {
            let Some(at) = next else { break };
            let Node { to, .. } = self.wiring.nodes[at];
            let hold = self.state_at(at).hold;
            match self.part_at(at).kind {
                Kind::Kiln | Kind::Sawmill => return TIMBER,
                Kind::TripHammer => return IRON,
                Kind::JoiningBench => return self.bench_wants(at).unwrap_or(0),
                Kind::BlastFurnace if self.state_at(at).goal == 1 => {
                    return if hold[2] < hold[1] { LIMESTONE } else { COAL };
                }
                Kind::Smelter | Kind::BlastFurnace | Kind::SteamEngine => {
                    return if self.save.stock.charcoal > 0 { CHARCOAL } else { COAL };
                }
                Kind::Bin | Kind::Hopper | Kind::Chute | Kind::SlatBelt | Kind::Tipper | Kind::FlapGate => next = to,
                _ => break,
            }
        }
        0
    }

    /// Loads one item by hand. Ask `accepts_cargo` first.
    pub(crate) fn load_by_hand(&mut self, at: usize, cargo: i64) -> Result<(), String> {
        if cargo == 0 {
            self.need_carried_ore()?;
        }
        if !self.fetch(cargo) {
            return Err(match cargo {
                0 => "No raw ore carried. Mine the quarry floor with your Pickaxe.".into(),
                _ => format!("You have no {} to load.", plural(cargo)),
            });
        }
        self.deliver(at, cargo);
        // Only what belts and porters bring counts as arrived.
        if crate::meters::carries(self.part_at(at).kind) {
            self.state_mut(at).made -= 1;
        }
        Ok(())
    }

    /// Everything in a machine that has no iron in it. Iron becomes salvage when a machine goes.
    pub(crate) fn loose_goods(&self, at: usize) -> Vec<(i64, i64)> {
        let (kind, state) = (self.part_at(at).kind, self.state_at(at));
        let out = self.out_cargo(at);
        let mut goods = vec![(out, state.belt.len() as i64)];
        match kind {
            _ if flap::mixes(kind) => goods = state.mixture().map(|cargo| (cargo, 1)).collect(),
            Kind::Kiln | Kind::Sawmill => goods.extend([(TIMBER, state.input), (out, state.output)]),
            Kind::TripHammer => goods.push((out, state.output)),
            Kind::JoiningBench => {
                goods.push((out, state.output));
                goods.extend(joins::in_trays(state));
            }
            Kind::Miner => goods.push((out, state.output)),
            Kind::SteamEngine => goods = vec![(CHARCOAL, state.input)],
            Kind::Smelter | Kind::BlastFurnace => {
                goods.extend([(furnace_ore(state), state.input), (out, state.output)]);
                goods.extend([(CHARCOAL, state.hold[0]), (COAL, state.hold[1]), (LIMESTONE, state.hold[2])]);
            }
            _ if crate::meters::carries(kind) => goods.push((out, state.input + state.output)),
            _ => return Vec::new(),
        }
        goods.retain(|&(cargo, count)| count > 0 && recipes::cargo_iron_equiv(cargo) == 0);
        goods
    }
}
