//! Goblins who carry. A porter fills a basket with one kind of cargo, walks, and empties it. By
//! default they only pick up what the other end can use, so nobody is left holding the wrong thing.
use crate::{
    commands::{Outcome, ensure, refuse},
    flap,
    goods::{has_room, plural, put_in},
    meters,
    parts::{Id, Kind, State},
    world::{Worker, World},
};

/// How many items a basket holds.
pub const BASKET: i64 = 5;
/// `Worker::want` for whatever fits where it goes.
pub const ANYTHING: i64 = -1;
/// The highest cargo number there is.
const LAST: i64 = crate::goods::PLANKS;
/// Seconds to put one thing in the basket or take one out.
const EACH: f64 = 0.25;
/// Seconds a porter waits for more before leaving with a basket that isn't full.
const PATIENCE: f64 = 3.0;

impl Worker {
    /// Where it has to be for its job.
    pub(crate) fn bound_for(&self) -> Id {
        if self.role == 2 && (self.carried == 0 || self.loading) { self.src } else { self.dst }
    }
}

/// These keep to what they hold, so a porter shouldn't come with anything else.
fn stores(kind: Kind) -> bool {
    matches!(kind, Kind::Chest | Kind::Bin | Kind::Hopper | Kind::Tipper)
}

fn furnace(kind: Kind) -> bool {
    matches!(kind, Kind::Smelter | Kind::BlastFurnace)
}

impl World {
    /// One moment of a porter's work at the machine it has walked to.
    pub(crate) fn porter(&mut self, w: &mut Worker, at: usize, delta: f64) {
        w.wait += delta;
        if w.carried == 0 || w.loading {
            self.fill_basket(w, at);
        } else if !self.accepts_cargo(at, w.cargo) {
            w.status = "destination full".into();
        } else if w.wait >= EACH {
            self.deliver(at, w.cargo);
            w.carried -= 1;
            w.wait = 0.0;
            w.status = "delivered cargo".into();
        }
    }

    fn fill_basket(&mut self, w: &mut Worker, at: usize) {
        if !w.loading {
            (w.loading, w.wait) = (true, 0.0);
        }
        let Some(to) = self.find(w.dst) else {
            w.status = "target missing".into();
            return;
        };
        let full = w.carried >= BASKET || w.carried > 0 && !self.worth_taking(to, w.cargo, w.carried);
        if full || w.carried > 0 && w.wait >= PATIENCE {
            (w.loading, w.wait) = (false, 0.0);
            w.status = "hauling cargo".into();
            return;
        }
        if w.wait < EACH {
            return;
        }
        let wanted = |cargo: i64| {
            if w.carried > 0 { cargo == w.cargo } else { w.want == ANYTHING || cargo == w.want }
        };
        let ready = self.ready_at(at);
        let pick = ready.iter().position(|&cargo| wanted(cargo) && self.worth_taking(to, cargo, w.carried));
        if let Some(place) = pick {
            w.cargo = self.take_out(at, place);
            w.carried += 1;
            w.wait = 0.0;
            w.status = format!("filling the basket, {} of {BASKET}", w.carried);
        } else if w.carried == 0 {
            w.status = if ready.is_empty() || w.want != ANYTHING && !ready.contains(&w.want) {
                "waiting for output"
            } else {
                "waiting for room at the other end"
            }
            .into();
        }
    }

    /// What can be lifted out of a machine now, next to leave first.
    fn ready_at(&self, at: usize) -> Vec<i64> {
        let (kind, state) = (self.part_at(at).kind, self.state_at(at));
        if flap::mixes(kind) {
            // What is on the belt itself moves too fast to catch.
            return state.mixture().skip(state.belt.len()).take(state.output as usize).collect();
        }
        let count = if matches!(kind, Kind::Chest | Kind::Bin) { state.input } else { state.output };
        // One of each is enough to choose from.
        vec![self.out_cargo(at); count.clamp(0, 1) as usize]
    }

    /// Lifts out one of the things that `ready_at` lists.
    fn take_out(&mut self, at: usize, place: usize) -> i64 {
        let (kind, cargo) = (self.part_at(at).kind, self.out_cargo(at));
        let state = self.state_mut(at);
        if flap::mixes(kind) {
            let cargo = state.step_out(state.belt.len() + place);
            state.output -= 1;
            return cargo;
        }
        *(if matches!(kind, Kind::Chest | Kind::Bin) { &mut state.input } else { &mut state.output }) -= 1;
        cargo
    }

    /// True if one more of this cargo, on top of `carried`, will find a place at the other end.
    fn worth_taking(&self, to: usize, cargo: i64, carried: i64) -> bool {
        let (part, state) = (self.part_at(to), self.state_at(to));
        if !furnace(part.kind) {
            return self.uses(to, cargo);
        }
        // A furnace needs fuel as well as ore, so nobody stands there with more of what it has enough of.
        let mut state = state.clone();
        for _ in 0..carried {
            if !has_room(part, &state, cargo) {
                return false;
            }
            put_in(part.kind, &mut state, cargo);
        }
        has_room(part, &state, cargo)
    }

    /// True if a machine takes this cargo at all, even if it is full now.
    fn uses(&self, at: usize, cargo: i64) -> bool {
        let (part, state) = (self.part_at(at), self.state_at(at));
        if stores(part.kind) && state.input + state.output > 0 && self.out_cargo(at) != cargo {
            return false;
        }
        has_room(part, &State { goal: state.goal, ..State::default() }, cargo)
    }

    /// What a porter could be told to carry, if there is a choice.
    pub fn porter_choices(&self, worker_id: i64) -> Vec<i64> {
        let Some(w) = self.save.workers.iter().find(|w| w.id == worker_id && w.role == 2) else {
            return Vec::new();
        };
        let (Some(from), Some(to)) = (self.find(w.src), self.find(w.dst)) else { return Vec::new() };
        // A machine that makes one thing leaves nothing to choose.
        if !meters::carries(self.part_at(from).kind) {
            return Vec::new();
        }
        (0..=LAST).filter(|&cargo| self.uses(to, cargo)).collect()
    }

    pub(crate) fn porter_load(&mut self, worker_id: i64, want: i64) -> Outcome {
        ensure((ANYTHING..=LAST).contains(&want), "Nobody knows what that is.")?;
        let Some(w) = self.save.workers.iter_mut().find(|w| w.id == worker_id) else {
            return refuse("Worker not found.");
        };
        ensure(w.role == 2, "Only a porter carries things. Give them that job first.")?;
        w.want = want;
        Ok(())
    }
}

/// What a porter carries, as players read it.
pub fn says(want: i64) -> &'static str {
    match want {
        ANYTHING => "whatever fits there",
        0 => "raw ore",
        cargo => plural(cargo),
    }
}
