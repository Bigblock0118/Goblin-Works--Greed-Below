//! How parts connect: what a link does, when it is refused, and the links made for you as you build.
use crate::{
    commands::{Change, Outcome, ensure},
    maths::{Pose, Vec3, overlap, vec3},
    parts::*,
    world::World,
};

/// How far a ram or winch may be from a hinge that it moves.
const RAM_REACH: f64 = 4.0;
const WINCH_REACH: f64 = 15.0;
/// How far to the side of a winch its load may be.
const ROPE_LEAN: f64 = 4.0;

type Plan = Result<Vec<Change>, String>;

impl World {
    /// Why these two cannot be linked, if they can't.
    pub fn link_problem(&self, from: Id, to: Id) -> Outcome {
        self.plan_link(from, to).map(|_| ())
    }

    /// The edits that link two parts. Either may be named first.
    pub(crate) fn plan_link(&self, from: Id, to: Id) -> Plan {
        let two = "Connect two different parts.";
        let (Some(a), Some(b)) = (self.part(from), self.part(to)) else { return Err(two.into()) };
        ensure(from != to, two)?;
        let fits = |a: &Part, b: &Part| {
            a.kind.feeds().contains(&b.kind)
                || a.kind.drives() && !b.kind.drives()
                || a.kind.is_motor() && b.kind == Kind::Hinge
        };
        let (from, to, a, b) = if !fits(a, b) && fits(b, a) { (to, from, b, a) } else { (from, to, a, b) };
        if a.kind.drives() {
            return match self.hinge_to_power(from, to) {
                Some(hinge) => self.plan_motor(from, hinge),
                None => self.plan_load(from, to),
            };
        }
        if a.kind.feeds().is_empty() {
            return Err(format!("A {} and a {} do not connect.", a.kind.name(), b.kind.name()));
        }
        if !a.kind.feeds().contains(&b.kind) {
            let wanted: Vec<&str> = a.kind.feeds().iter().map(|kind| kind.name()).collect();
            return Err(format!("A {} feeds: {}.", a.kind.name(), wanted.join(", ")));
        }
        if a.kind != Kind::Bin && b.kind != Kind::Bin {
            let (Some(a_at), Some(b_at)) = (self.find(from), self.find(to)) else { return Err(two.into()) };
            self.route(a_at, b_at).map_err(|why| capitalized(&why.to_string()) + ".")?;
        }
        Ok(vec![self.change(from, |part| part.to = to)])
    }

    /// A ram or winch on a hinge, or on something a hinge already holds, powers that hinge.
    fn hinge_to_power(&self, motor: Id, to: Id) -> Option<Id> {
        let is_hinge = |id: Id| self.part(id).is_some_and(|part| part.kind == Kind::Hinge);
        let wanted = self.part(motor)?.kind.is_motor();
        [to, self.driver_of(to)].into_iter().find(|&id| wanted && is_hinge(id))
    }

    fn plan_motor(&self, motor: Id, hinge: Id) -> Plan {
        let (Some(from), Some(to)) = (self.find(motor), self.find(hinge)) else { return Ok(Vec::new()) };
        ensure([0, motor].contains(&self.motor_of(hinge)), "That hinge already has a ram or winch.")?;
        let apart = f64::from(self.place_of(from).distance_to(self.place_of(to)));
        if self.part_at(from).kind == Kind::Ram {
            ensure(apart <= RAM_REACH, "A ram must be within 4 m of the hinge.")?;
        } else {
            ensure(apart <= WINCH_REACH, "A winch must be within 15 m of the hinge.")?;
        }
        ensure(!self.wiring.drivers(from).any(|driver| driver == to), "It cannot sit on what it moves.")?;
        Ok(vec![self.change(motor, |part| part.to = hinge)])
    }

    fn plan_load(&self, driver: Id, to: Id) -> Plan {
        let machines = &self.save.machines;
        let Some(at) = self.find(driver) else { return Ok(Vec::new()) };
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
        let here = self.place_of(at);
        let gap = load.iter().map(|&member| self.gap(here, member)).fold(f64::INFINITY, f64::min);
        match kind {
            Kind::Hinge => ensure(gap <= 0.6, "Put the hinge against the edge of what it swings.")?,
            Kind::Ram => ensure(gap <= 1.5, "Put the ram against what it pushes.")?,
            _ => {
                let lean = |&member: &usize| sideways(here, self.place_of(member));
                let near = load.iter().map(lean).fold(f64::INFINITY, f64::min);
                ensure(near <= ROPE_LEAN, "The winch is more than 4 m to the side of its load.")?;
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
        Ok(vec![self.change(driver, |part| {
            part.to = to;
            if detach {
                (part.on, part.group) = (0, 0);
            }
        })])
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

    fn change(&self, id: Id, edit: impl FnOnce(&mut Part)) -> Change {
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
        let support = self.part(part.on).cloned();
        let idle = |part: &Part| part.kind.drives() && part.to == 0;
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
        } else if part.kind == Kind::Deck && part.on == 0 && self.driver_of(id) == 0 {
            let winch = self.nearest(id, |world, at| {
                let Machine { part, .. } = world.machine(at);
                part.kind == Kind::Winch && part.to == 0 && world.under(at, id)
            });
            if let Some(winch) = winch {
                self.hang(winch, id);
            }
        }
        self.connect_flow(id);
    }

    /// A hinge placed where it already touches something free swings that.
    fn connect_hinge(&mut self, id: Id, hinge: &Part) {
        let Some(at) = self.find(id) else { return };
        let foot = self.foot_of(hinge.on, id);
        let touching = self.nearest(id, |world, other| {
            let Machine { id: other_id, part } = world.machine(other);
            !part.kind.drives()
                && world.foot_of(other_id, id) != foot
                && world.driver_of(other_id) == 0
                && world.touching(at, other_id)
        });
        if let Some(touching) = touching {
            self.join(id, touching);
        }
    }

    fn connect_winch(&mut self, id: Id) {
        let Some(at) = self.find(id) else { return };
        let load = self.nearest(id, |world, other| {
            let Machine { id: load, part } = world.machine(other);
            matches!(part.kind, Kind::Deck | Kind::Bin) && world.driver_of(load) == 0 && world.under(at, load)
        });
        if let Some(load) = load {
            self.hang(id, load);
        }
    }

    fn touching(&self, a: usize, b: Id) -> bool {
        let Some(b) = self.find(b) else { return false };
        let (a, b) = (&self.wiring.nodes[a], &self.wiring.nodes[b]);
        overlap(&a.pose, a.half + Vec3::ONE * 0.05, &b.pose, b.half)
    }

    /// Is this close enough below a winch to hang from it?
    fn under(&self, winch: usize, load: Id) -> bool {
        let Some(load) = self.find(load) else { return false };
        let (top, low) = (self.place_of(winch), self.place_of(load));
        let drop = f64::from(top.y - low.y);
        sideways(top, low) <= ROPE_LEAN && (1.0..=WINCH_REACH).contains(&drop)
    }

    /// Ties a load to a winch, with just enough rope to bring it level with the winch's foot.
    fn hang(&mut self, winch: Id, load: Id) {
        if !self.join(winch, load) {
            return;
        }
        let Some(setting) = Kind::Winch.setting() else { return };
        let Some(at) = self.find(winch) else { return };
        let Some(to) = self.wiring.nodes[at].to else { return };
        let (top, low) = (&self.wiring.nodes[at], &self.wiring.nodes[to]);
        let mut rise = f64::from(top.pose.origin.y - top.half.y - low.pose.origin.y - low.half.y);
        let below = low.pose.inverse() * vec3(top.pose.origin.x, low.pose.origin.y, top.pose.origin.z);
        if below.x.abs() < low.half.x + top.half.x && below.z.abs() < low.half.z + top.half.z {
            rise -= 2.0; // Straight above: leave room for what rides on it.
        }
        let set = ((rise / setting.step).round() * setting.step).clamp(setting.min, setting.max);
        self.extend_last(vec![self.change(winch, |part| part.set = set)]);
    }

    /// Passes material along to the nearest machine that takes it.
    fn connect_flow(&mut self, id: Id) {
        let count = self.save.machines.len();
        let fresh = self.find(id);
        let lifted = self.moves(id);
        for from in 0..count {
            let Machine { id: source, part } = self.machine(from);
            // Only links that the new part makes possible. Others may be missing on purpose.
            let concerns = |to: usize| {
                Some(from) == fresh || Some(to) == fresh || part.kind == Kind::Bin && lifted.contains(&source)
            };
            if part.to != 0 || part.kind.feeds().is_empty() {
                continue;
            }
            let target = self.nearest(source, |world, to| {
                let kind = world.part_at(to).kind;
                let takes = part.kind.feeds().contains(&kind) && part.kind != kind;
                takes && concerns(to) && world.will_reach(from, to)
            });
            if let Some(target) = target {
                self.join(source, target);
            }
        }
    }

    /// Is there a way from one machine to the other, at the end of the lift if there is one?
    fn will_reach(&self, from: usize, to: usize) -> bool {
        let carried = self.part_at(from).kind == Kind::Bin;
        let end = self.wiring.nodes[from].driver.filter(|_| carried);
        let a: Pose = self.shift(from, end.map(|driver| (driver, 1.0))) * self.wiring.nodes[from].base;
        self.route_between(from, a.origin, to, self.place_of(to)).is_ok()
    }

    /// The nearest other part that passes the test.
    fn nearest(&self, id: Id, wanted: impl Fn(&World, usize) -> bool) -> Option<Id> {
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
    fn join(&mut self, from: Id, to: Id) -> bool {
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
