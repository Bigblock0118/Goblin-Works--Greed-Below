//! Mechanical logic. A rod is either pulled or not, and every part that one works reacts to that.
//!
//! Each part reads its rods as they were a moment ago, so a pull passes one part per step.
//! That lets rods run in a circle: two linkages can remember something, and one can tick.
use crate::{
    maths::{Basis, Bounds, Pose, Vec3, vec3},
    parts::*,
    world::World,
};

/// How near something must come to press a trip plate, in metres.
const TRIP_REACH: f32 = 0.1;
/// Half the size of a creature, legs included, and how long a plate stays down after it.
const TREAD: Vec3 = vec3(0.45, 0.8, 0.45);
const TRIP_SPRING: f64 = 1.5;
/// How far a rod gives before it lets go of something that moves.
const ROD_GIVE: f32 = 0.25;

impl World {
    /// Is this pulling on its rods?
    fn pulls(&self, at: usize) -> bool {
        let (part, state) = (self.part_at(at), self.state_at(at));
        match part.kind {
            Kind::Bin | Kind::Chest => state.input >= part.set as i64,
            kind => kind.pulls() && state.goal != 0,
        }
    }

    /// Is the rod from one part to another pulled? One that has come apart is not.
    fn rod_pulled(&self, from: usize, to: usize) -> bool {
        let (a, b) = (&self.wiring.nodes[from], &self.wiring.nodes[to]);
        let length = |a: Vec3, b: Vec3| a.distance_to(b);
        let given = length(a.pose.origin, b.pose.origin) - length(a.base.origin, b.base.origin);
        self.pulls(from) && given.abs() <= ROD_GIVE
    }

    /// Is the rod between these two parts pulled?
    pub fn rod_is_pulled(&self, from: Id, to: Id) -> bool {
        let (Some(from), Some(to)) = (self.find(from), self.find(to)) else { return false };
        self.rod_pulled(from, to)
    }

    fn pressed(&self, trip: usize, near: &[usize]) -> bool {
        let node = &self.wiring.nodes[trip];
        let half = node.half + Vec3::ONE * TRIP_REACH;
        let bounds = Bounds::around(node.pose.origin, Vec3::ONE * half.length());
        near.iter().any(|&other| self.wiring.touches(other, &node.pose, half, &bounds))
    }

    /// Is a creature on this trip plate?
    fn trodden_by(&self, trip: usize, creature: Vec3) -> bool {
        let pose = Pose { basis: Basis::IDENTITY, origin: creature };
        let bounds = Bounds::around(creature, TREAD);
        self.wiring.touches(trip, &pose, TREAD, &bounds)
    }

    /// Passes every pull on by one part.
    pub(crate) fn pull_rods(&mut self, delta: f64) {
        let mut changes: Vec<(usize, State)> = Vec::new();
        for (trip, near) in &self.wiring.near_trips {
            let goal = i64::from(self.pressed(*trip, near));
            changes.push((*trip, State { goal, ..self.state_at(*trip).clone() }));
        }
        // A creature's weight holds a plate down a little longer than it stands there.
        for (at, _) in &self.wiring.near_trips {
            if self.creatures.iter().any(|&creature| self.trodden_by(*at, creature)) {
                self.trodden.insert(self.save.machines[*at].id, TRIP_SPRING);
            }
        }
        self.trodden.retain(|_, left| {
            *left -= delta;
            *left > 0.0
        });
        for (at, state) in &mut changes {
            if self.trodden.contains_key(&self.save.machines[*at].id) {
                state.goal = 1;
            }
        }
        let mut hinges: Vec<(usize, bool)> = Vec::new();
        // Wireless Act 5 RunicRelay channels: any pulled relay on channel C triggers all on C.
        let mut runic_on = [false; 9];
        for (at, machine) in self.save.machines.iter().enumerate() {
            if machine.part.kind == Kind::RunicRelay {
                let any_in = machine
                    .part
                    .rods
                    .iter()
                    .filter_map(|&id| self.find(id))
                    .any(|rod| self.rod_pulled(rod, at));
                let ch = (machine.part.set.round() as usize).clamp(1, 8);
                if any_in {
                    runic_on[ch] = true;
                }
            }
        }
        for (at, machine) in self.save.machines.iter().enumerate() {
            let (part, state) = (&machine.part, &machine.state);
            let pulled =
                || part.rods.iter().filter_map(|&id| self.find(id)).map(|rod| self.rod_pulled(rod, at));
            let any = || pulled().any(|pulled| pulled);
            match part.kind {
                Kind::RunicRelay => {
                    let ch = (part.set.round() as usize).clamp(1, 8);
                    changes.push((at, State { goal: i64::from(runic_on[ch]), ..state.clone() }));
                }
                Kind::Governor => {
                    let goal = i64::from(self.spin_at(at).abs() >= part.set - 0.001);
                    changes.push((at, State { goal, ..state.clone() }));
                }
                Kind::Linkage if part.set == FLIP => {
                    // `input` remembers whether it was pulled already.
                    let input = i64::from(any());
                    let goal = if input > state.input { 1 - state.goal } else { state.goal };
                    changes.push((at, State { input, goal, ..state.clone() }));
                }
                Kind::Linkage => {
                    let pull = match part.set {
                        NONE => !any(),
                        ALL => !part.rods.is_empty() && pulled().all(|pulled| pulled),
                        _ => any(),
                    };
                    changes.push((at, State { goal: pull.into(), input: 0, ..state.clone() }));
                }
                Kind::Timer => {
                    let job = if any() { (state.job + delta).min(part.set) } else { 0.0 };
                    let goal = i64::from(job >= part.set - 1e-6);
                    changes.push((at, State { job, goal, ..state.clone() }));
                }
                Kind::Hinge if !part.rods.is_empty() => hinges.push((at, any())),
                Kind::Clutch | Kind::FlapGate if !part.rods.is_empty() => {
                    changes.push((at, State { goal: any().into(), ..state.clone() }));
                }
                Kind::Winch | Kind::Ram if !part.rods.is_empty() => {
                    // What moves is the hinge, if it holds one.
                    let load = self.wiring.nodes[at].load;
                    let moves = load.filter(|&to| self.part_at(to).kind == Kind::Hinge).unwrap_or(at);
                    let goal = any().into();
                    changes.push((moves, State { goal, ..self.state_at(moves).clone() }));
                }
                _ => {}
            }
        }
        for (at, state) in changes {
            *self.state_mut(at) = state;
        }
        for (at, free) in hinges {
            self.set_free(at, free);
        }
    }

    /// The line shown on a part that pulls.
    pub(crate) fn pull_status(&self, at: usize) -> Status {
        let pulled = self.state_at(at).goal != 0;
        Status::Says(match (self.part_at(at).kind, pulled) {
            (Kind::Trip, true) => "pressed",
            (Kind::Trip, false) => "waiting for something to touch it",
            (Kind::Timer, false) if self.state_at(at).job > 0.0 => "counting",
            (_, true) => "pulled",
            (_, false) => "not pulled",
        })
    }

    pub(crate) fn plan_rod(&self, from: Id, to: Id) -> Option<(Id, Id)> {
        let fits = |from: Id, to: Id| {
            let (Some(a), Some(b)) = (self.part(from), self.part(to)) else { return false };
            // A winch or hinge with a bin lifts the bin.
            let carries = matches!(a.kind, Kind::Bin | Kind::Chest) && b.kind.drives();
            // Between these and a flap gate it is cargo that runs, not a rod.
            let holds = matches!(a.kind, Kind::Bin | Kind::Hopper | Kind::Chest) && b.kind == Kind::FlapGate;
            a.kind.pulls() && b.kind.is_pulled() && !carries && !holds
        };
        if fits(from, to) {
            Some((from, to))
        } else if fits(to, from) {
            Some((to, from))
        } else {
            None
        }
    }
}
