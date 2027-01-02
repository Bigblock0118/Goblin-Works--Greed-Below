//! The joining bench, where a goblin puts two goods together into one. The goblin comes with the bench and
//! needs no belt, except to send things off on a conveyor. Each good has a tray of its own, so the bench
//! always shows which of the two it is waiting for.
use crate::{
    goods::{FITTINGS, FRAMES, PLANKS, plural},
    parts::{Id, Kind, State, Status},
    world::World,
};

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Join {
    pub makes: i64,
    /// What goes in the left tray and in the right one, and how many of it each job takes.
    pub takes: [(i64, i64); 2],
    pub seconds: f64,
    /// What it says while a tray is short.
    waits: [&'static str; 2],
}

/// What a bench can be set to make, by `State::goal`. Add new ones at the end, because saves hold the number.
pub const JOINS: [Join; 1] = [Join {
    makes: FRAMES,
    takes: [(PLANKS, 2), (FITTINGS, 2)],
    seconds: 12.0,
    waits: ["waiting for planks", "waiting for fittings"],
}];

/// How many jobs' worth each tray holds.
const JOBS: i64 = 3;

pub fn join(state: &State) -> &'static Join {
    JOINS.get(state.goal.max(0) as usize).unwrap_or(&JOINS[0])
}

/// The tray that this cargo goes in, if the bench uses it for what it makes now.
pub(crate) fn tray(state: &State, cargo: i64) -> Option<usize> {
    join(state).takes.iter().position(|&(takes, _)| takes == cargo)
}

pub(crate) fn has_room(state: &State, cargo: i64) -> bool {
    tray(state, cargo).is_some_and(|side| state.hold[side] < join(state).takes[side].1 * JOBS)
}

/// What lies in the two trays.
pub(crate) fn in_trays(state: &State) -> [(i64, i64); 2] {
    let takes = join(state).takes;
    [(takes[0].0, state.hold[0]), (takes[1].0, state.hold[1])]
}

/// A joining bench as a player sees it.
pub struct Bench {
    pub makes: i64,
    pub seconds: f64,
    pub wants: Option<i64>,
    /// Cargo, how much of it lies there, and how much fits.
    pub trays: [(i64, i64, i64); 2],
}

impl World {
    pub fn bench(&self, id: Id) -> Option<Bench> {
        let at = self.find(id).filter(|&at| self.part_at(at).kind == Kind::JoiningBench)?;
        let state = self.state_at(at);
        let Join { makes, takes, seconds, .. } = *join(state);
        let tray = |side: usize| (takes[side].0, state.hold[side], takes[side].1 * JOBS);
        Some(Bench { makes, seconds, wants: self.bench_wants(at), trays: [tray(0), tray(1)] })
    }

    pub(crate) fn work_bench(&mut self, at: usize, delta: f64) -> Status {
        let state = self.state_at(at);
        let Join { takes, seconds, waits, .. } = *join(state);
        let short = (0..2).find(|&side| state.hold[side] < takes[side].1);
        if let Some(side) = short {
            return Status::Says(waits[side]);
        }
        if !self.has_shelf(at) {
            return Status::Says("output full");
        }
        if self.job_done(at, delta * self.hustle(), seconds - 0.001) {
            let state = self.state_mut(at);
            state.hold[0] -= takes[0].1;
            state.hold[1] -= takes[1].1;
            self.shelve(at);
        }
        Status::Says("joining")
    }

    /// How fast a goblin at a machine works. Hot soup helps.
    pub(crate) fn hustle(&self) -> f64 {
        if self.soup_is_on() { 1.25 } else { 1.0 }
    }

    /// What a player would load by hand: what the emptier tray takes, if the crew has any.
    pub(crate) fn bench_wants(&self, at: usize) -> Option<i64> {
        let state = self.state_at(at);
        let mut sides = [0, 1];
        let jobs = |side: usize| state.hold[side] / join(state).takes[side].1;
        sides.sort_by_key(|&side| jobs(side));
        sides.into_iter().map(|side| join(state).takes[side].0).find(|&cargo| has_room(state, cargo) && self.have(cargo))
    }

    pub(crate) fn feed_bench(&mut self, at: usize) -> Result<(), String> {
        debug_assert!(self.part_at(at).kind == Kind::JoiningBench);
        match self.bench_wants(at) {
            Some(cargo) => self.load_by_hand(at, cargo),
            None => {
                let state = self.state_at(at);
                let missing: Vec<_> = in_trays(state).into_iter().filter(|&(cargo, _)| has_room(state, cargo)).collect();
                match missing.first() {
                    None => Err("Both trays are full.".into()),
                    Some(&(cargo, _)) => Err(format!("You have no {} to load.", plural(cargo))),
                }
            }
        }
    }
}
