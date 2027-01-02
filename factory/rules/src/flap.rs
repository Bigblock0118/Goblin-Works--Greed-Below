//! The flap gate, which shares or sorts what runs through it between two outlets, and the loads of
//! mixed items that belts and chutes carry to it.
use crate::{
    goods::plural,
    parts::{Id, Kind, State, Status},
    recipes,
    world::World,
};

/// What `Part::set` means for a flap gate: shares evenly, fills the first outlet before the second,
/// or from here up, sends one kind of cargo to the first outlet and the rest to the second.
pub const SHARE: f64 = 0.0;
pub const FIRST: f64 = 1.0;
pub const SORT: i64 = 2;

/// Seconds for an item to drop through.
const DROP: f64 = 0.25;
pub(crate) const HOLDS: i64 = 2;

/// True for what carries a mixture, each item in its turn.
pub(crate) fn mixes(kind: Kind) -> bool {
    matches!(kind, Kind::Chute | Kind::SlatBelt | Kind::FlapGate)
}

impl State {
    fn held(&self) -> usize {
        (self.input + self.output) as usize + self.belt.len()
    }

    /// The kind of the item that is this far back, 0 being the next to leave.
    pub(crate) fn kind_of(&self, place: usize) -> i64 {
        self.line.get(place).copied().unwrap_or(self.cargo)
    }

    /// Everything it holds, if it carries mixtures, next to leave first. Old saves have no list.
    pub(crate) fn mixture(&self) -> impl Iterator<Item = i64> {
        (0..self.held()).map(|place| self.kind_of(place))
    }

    /// Notes one more item, before it is counted.
    pub(crate) fn line_up(&mut self, cargo: i64) {
        self.line = self.mixture().chain([cargo]).collect();
        self.cargo = self.line[0];
    }

    /// Forgets the item this far back, before it is taken off the count.
    pub(crate) fn step_out(&mut self, place: usize) -> i64 {
        self.line = self.mixture().collect();
        let cargo = if place < self.line.len() { self.line.remove(place) } else { self.cargo };
        // When empty it still shows what went last.
        self.cargo = self.line.first().copied().unwrap_or(cargo);
        cargo
    }

    /// The iron in a mixture, in ore.
    pub(crate) fn mixed_iron(&self) -> i64 {
        self.mixture().map(recipes::cargo_iron_equiv).sum()
    }
}

/// What a flap gate does, for the panel and for blueprints of the setting.
pub fn says(set: f64) -> String {
    match set as i64 {
        0 => "shares evenly".into(),
        1 => "fills the first outlet first".into(),
        sort => format!("sends {} to the first outlet, the rest to the second", sorted(sort - SORT)),
    }
}

fn sorted(cargo: i64) -> &'static str {
    if cargo == 0 { "raw ore" } else { plural(cargo) }
}

impl World {
    /// Lets one item through a flap gate, and says what it is doing.
    pub(crate) fn tip_flap(&mut self, at: usize, delta: f64) -> Status {
        let held = self.state_at(at).input;
        let node = &self.wiring.nodes[at];
        let outlets = [node.to, node.alt];
        if outlets == [None, None] {
            return Status::Says("leads nowhere");
        }
        if held == 0 {
            return Status::Says("ready");
        }
        let part = self.part_at(at);
        let last = (self.state_at(at).goal != 0) as usize;
        let cargo = self.state_at(at).kind_of(0);
        // A rod holds the flap over to one side, and `rods` sets the goal.
        let held_over = !part.rods.is_empty();
        let tries = match part.set as i64 {
            _ if held_over => [last, last],
            0 => [1 - last, last],
            1 => [0, 1],
            sort if sort - SORT == cargo => [0, 0],
            _ => [1, 1],
        };
        if tries.iter().all(|&side| outlets[side].is_none()) {
            return Status::Says("that outlet leads nowhere");
        }
        let open = tries.iter().copied().find_map(|side| {
            let to = outlets[side]?;
            (self.accepts_cargo(to, cargo) && self.route(at, to).is_ok()).then_some((side, to))
        });
        let Some((side, to)) = open else {
            return Status::Says("full — the next item has nowhere to go");
        };
        let state = self.state_mut(at);
        state.wait += delta;
        if state.wait >= DROP {
            state.wait = 0.0;
            state.goal = side as i64;
            state.step_out(0);
            state.input -= 1;
            self.deliver(to, cargo);
            self.hold_cart(to);
        }
        Status::Says("carrying")
    }

    /// The setting that sorts out what went through a flap gate last, or shares again if it has that.
    pub(crate) fn sample(&self, at: usize) -> Result<f64, String> {
        let (part, state) = (self.part_at(at), self.state_at(at));
        if part.set as i64 >= SORT {
            return Ok(SHARE);
        }
        if state.made == 0 {
            return Err("Nothing has gone through it yet. Pick what to sort with [ and ].".into());
        }
        Ok((state.cargo + SORT) as f64)
    }

    /// True if material from `start` can come to `end`, however many parts lie between.
    pub(crate) fn leads_to(&self, start: usize, end: usize) -> bool {
        let mut seen = vec![false; self.wiring.nodes.len()];
        let mut next = vec![start];
        while let Some(at) = next.pop() {
            if at == end {
                return true;
            }
            if !std::mem::replace(&mut seen[at], true) && !self.part_at(at).kind.feeds().is_empty() {
                let node = &self.wiring.nodes[at];
                next.extend(node.to.into_iter().chain(node.alt));
            }
        }
        false
    }

    /// The kind of each item that a part is moving, next to leave first.
    pub fn loads(&self, id: Id) -> Vec<i64> {
        let Some(at) = self.find(id) else { return Vec::new() };
        if mixes(self.part_at(at).kind) { self.state_at(at).mixture().collect() } else { Vec::new() }
    }
}
