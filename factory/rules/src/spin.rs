//! Turning: which parts turn together, how fast, which way, and how strongly.
//!
//! Parts that touch or mesh turn as one, always at the same ratio, so they are worked out as a
//! set when the build changes. Belts, clutches and driveshafts join sets, and can let go as
//! the factory runs. Every speed is in turns of a waterwheel, about the part's own line.
use crate::{
    commands::Place,
    maths::{Pose, Vec3},
    parts::*,
    world::World,
};
use std::f64::consts::PI;

/// How far out of line two parts may be and still turn together.
const SLACK: f32 = 0.06;
/// Both ends of a driveshaft may bend about 45 degrees as it is built, and a bit more as it moves.
const BEND: f32 = 0.69;
const BEND_MOVING: f32 = 0.6;

pub(crate) const STUCK: &str = "stuck, its gears fight each other";

/// One end of a turning part. Only a clutch has two that differ, so others use just the first.
type End = usize;

enum Hold {
    /// Always, because nothing can part them.
    Fixed,
    /// While they are placed as they were built. One of them is carried by something.
    Touch,
    Belt,
    Driveshaft,
    Clutch,
}

/// Two ends that turn each other, `b` this many times as fast as `a`.
struct Join {
    a: End,
    b: End,
    ratio: f64,
    hold: Hold,
    /// For two gears, how `b` must be turned for its teeth to fit when `a` is turned this far.
    fit: Option<Fit>,
}

#[derive(Clone, Copy)]
struct Fit {
    /// The angle at which each has the other, the number of its teeth, and which way those go past.
    a: (f64, f64, f64),
    b: (f64, f64, f64),
}

impl Fit {
    fn turn_b(&self, turned: f64) -> f64 {
        let (angle, teeth, way) = self.a;
        let past = (turned - angle) * teeth / (2.0 * PI) * way;
        let (angle, teeth, way) = self.b;
        angle + 2.0 * PI / teeth * way * (past + 0.5)
    }

    fn swapped(self) -> Fit {
        Fit { a: self.b, b: self.a }
    }
}

/// Worked out when the build changes.
#[derive(Default)]
pub(crate) struct Gearing {
    joins: Vec<Join>,
    /// For each end: its set, its speed in that set, and how far it is turned at the start.
    set: Vec<usize>,
    rate: Vec<f64>,
    start: Vec<f64>,
    /// For each set: the joins that lead out of it, its first part, and whether it can turn at all.
    ways: Vec<Vec<usize>>,
    first: Vec<usize>,
    stuck: Vec<bool>,
    /// For each part: does it touch what turns it, and could a waterwheel ever turn it?
    coupled: Vec<bool>,
    fed: Vec<bool>,
}

/// Everything that one or more prime movers turn together right now.
#[derive(Clone, Copy, Debug, Default)]
pub(crate) struct Net {
    /// The power that everything on it needs at the speed it is geared to, and what the prime movers give.
    pub(crate) needs: f64,
    pub(crate) gives: f64,
    stuck: bool,
    /// The share of its geared speed that everything turns at: less than 1 if overloaded.
    pace: f64,
}

/// What the player is told about a part's turning. All of it is known with the waterwheels stopped.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Power {
    /// Turns a minute now, and if its waterwheels were not stopped or overloaded.
    pub rpm: f64,
    pub geared: f64,
    /// What this takes, what everything turned with it takes, and what the waterwheels give.
    pub takes: f64,
    pub needs: f64,
    pub gives: f64,
}

#[derive(Default)]
pub(crate) struct Spins {
    /// The speed each set is geared to, and the net it is in.
    sets: Vec<(f64, Option<usize>)>,
    nets: Vec<Net>,
}

/// A part's shape as far as turning goes.
struct Axle {
    kind: Kind,
    at: Vec3,
    /// Its own axle, and the same line pointed the way that every part near it agrees on.
    own: Vec3,
    line: Vec3,
    /// Half its length along the line, and its radius if it is a gear.
    half: f32,
    radius: f32,
    teeth: f64,
}

/// One of the two ways along a line, the same for every part on it however that is turned.
fn agreed(axis: Vec3) -> Vec3 {
    if axis.x + axis.z * 0.6 + axis.y * 0.3 >= 0.0 { axis } else { -axis }
}

/// These look for what they touch and turn with it. A prime mover does that only with another.
fn couples(kind: Kind) -> bool {
    kind.is_gearing() || kind.is_prime_mover()
}

fn is_gear(kind: Kind) -> bool {
    matches!(kind, Kind::Gear | Kind::Bevel)
}

impl Axle {
    fn of(part: &Part) -> Option<Axle> {
        Axle::at(part, &part.base())
    }

    fn at(part: &Part, pose: &Pose) -> Option<Axle> {
        let axle = part.kind.axle()?;
        let own = (pose.basis * axle).normalized();
        let size = part.size();
        Some(Axle {
            kind: part.kind,
            at: pose.origin,
            own,
            line: agreed(own),
            half: size.dot(axle) * 0.5,
            radius: if is_gear(part.kind) { size.x * 0.5 } else { 0.0 },
            teeth: part.kind.teeth(part.len),
        })
    }

    fn parallel(&self, b: &Axle) -> bool {
        self.own.dot(b.own).abs() > 0.996
    }

    /// From this to the other: how far along this line, and the rest.
    fn split(&self, to: Vec3) -> (f32, Vec3) {
        let apart = to - self.at;
        let along = apart.dot(self.own);
        (along, apart - self.own * along)
    }

    fn in_line(&self, b: &Axle) -> bool {
        self.parallel(b) && self.split(b.at).1.length() < SLACK
    }

    /// Are they end to end, or is one around the other?
    fn joined(&self, b: &Axle) -> bool {
        self.in_line(b) && self.split(b.at).0.abs() <= self.half + b.half + SLACK
    }

    /// Where the teeth of two gears meet, if they do.
    fn meets(&self, b: &Axle) -> Option<Vec3> {
        let near = |a: f32, b: f32| (a - b).abs() < SLACK;
        let (along, rest) = self.split(b.at);
        match (self.kind, b.kind) {
            (Kind::Gear, Kind::Gear) => {
                let fits = self.parallel(b) && along.abs() < GEAR_THICK * 0.6;
                let meets = fits && near(rest.length(), self.radius + b.radius);
                meets.then(|| self.at + rest.normalized() * self.radius)
            }
            (Kind::Bevel, Kind::Bevel) => {
                let out = (b.at - self.at).dot(b.own);
                let corner = self.at + self.own * along + b.own * out;
                let meets = self.own.dot(b.own).abs() < 0.09
                    && near(along.abs(), b.radius)
                    && near(out.abs(), self.radius)
                    && corner.distance_to(b.at) < SLACK;
                meets.then(|| self.at + b.own * out)
            }
            _ => None,
        }
    }

    /// May these two be in each other's box? A box is a poor match for a gear.
    fn slots_into(&self, b: &Axle) -> bool {
        let gears = is_gear(self.kind) && is_gear(b.kind);
        if gears && self.meets(b).is_some() {
            return true;
        }
        let threads = |a: &Axle, b: &Axle| {
            a.kind == Kind::Shaft && (is_gear(b.kind) || b.kind == Kind::Governor) && a.in_line(b)
        };
        if threads(self, b) || threads(b, self) {
            return true;
        }
        let thin = |axle: &Axle| is_gear(axle.kind) || matches!(axle.kind, Kind::Shaft | Kind::Joint);
        if !thin(self) || !thin(b) || !self.parallel(b) {
            return false;
        }
        let round = |axle: &Axle| match axle.kind {
            Kind::Shaft => 0.06,
            Kind::Joint => 0.15,
            _ => axle.radius,
        };
        self.split(b.at).1.length() > round(self) + round(b) - 0.03
    }
}

/// How fast each of two meshed gears turns against the other, and how their teeth fit.
fn mesh(a: &Axle, b: &Axle, (a_pose, b_pose): (&Pose, &Pose), meet: Vec3) -> (f64, Fit) {
    let (out_a, out_b) = (meet - a.at, meet - b.at);
    let same = a.line.cross(out_a).dot(b.line.cross(out_b)) > 0.0;
    let ratio = a.teeth / b.teeth * if same { 1.0 } else { -1.0 };
    let past = a.own.cross(out_a).normalized();
    let side = |axle: &Axle, pose: &Pose, out: Vec3| {
        let [x, y, _] = pose.basis.columns();
        let way = if axle.own.cross(out).dot(past) > 0.0 { 1.0 } else { -1.0 };
        (f64::from(out.dot(y)).atan2(f64::from(out.dot(x))), axle.teeth, way)
    };
    (ratio, Fit { a: side(a, a_pose, out_a), b: side(b, b_pose, out_b) })
}

/// The power a machine takes at this speed, whether it is busy or not.
fn takes(kind: Kind, speed: f64) -> f64 {
    kind.needs().map_or(0.0, |needs| needs.per_rpm * speed.abs() * WHEEL_RPM)
}

impl World {
    // ------------------------------------------------------------ When the build changes

    pub(crate) fn wire_gearing(&mut self) {
        let machines = &self.save.machines;
        let count = machines.len();
        let axles: Vec<Option<Axle>> = machines.iter().map(|m| Axle::of(&m.part)).collect();
        let mut joins: Vec<Join> = Vec::new();
        let mut gearing = Gearing { coupled: vec![false; count], ..Gearing::default() };
        // Which ends of each clutch have something in line with them.
        let mut clutch_ends = vec![[false; 2]; count];
        for (at, axle) in axles.iter().enumerate() {
            let Some(a) = axle.as_ref().filter(|axle| couples(axle.kind)) else { continue };
            for other in 0..count {
                let Some((ratio, fit)) = self.coupling(at, a, other, axles[other].as_ref()) else { continue };
                // Two pieces of gearing find each other twice.
                if other == at || couples(machines[other].part.kind) && other < at {
                    continue;
                }
                let mut end = other * 2;
                if let Some(clutch) = axles[other].as_ref().filter(|b| b.kind == Kind::Clutch) {
                    let far = usize::from(clutch.split(a.at).0 > 0.0);
                    clutch_ends[other][far] = true;
                    end += if machines[other].part.from != 0 { 1 } else { far };
                }
                (gearing.coupled[at], gearing.coupled[other]) = (true, true);
                let together = self.wiring.nodes[at].driver == self.wiring.nodes[other].driver;
                let hold = if together { Hold::Fixed } else { Hold::Touch };
                joins.push(Join { a: at * 2, b: end, ratio, hold, fit });
            }
        }
        for at in 0..count {
            let kind = machines[at].part.kind;
            if kind == Kind::Clutch {
                joins.push(Join { a: at * 2, b: at * 2 + 1, ratio: 1.0, hold: Hold::Clutch, fit: None });
            }
            let Some(from) = self.wiring.nodes[at].from else { continue };
            let mut source = from * 2;
            let (mut ratio, mut hold) = (1.0, Hold::Belt);
            if machines[from].part.kind == Kind::Clutch {
                // A belt leaves from the free end.
                source += usize::from(clutch_ends[from] != [false, true]);
            }
            if let (Some(a), Some(b)) = (&axles[from], &axles[at])
                && kind == Kind::Joint
            {
                let way = b.at - a.at;
                ratio = if a.line.dot(way) * b.line.dot(way) >= 0.0 { 1.0 } else { -1.0 };
                hold = Hold::Driveshaft;
            }
            joins.push(Join { a: source, b: at * 2, ratio, hold, fit: None });
        }
        gearing.joins = joins;
        gearing.gather(count);
        gearing.find_fed(|at| machines[at].part.kind.is_prime_mover());
        self.wiring.gearing = gearing;
    }

    /// Does this gearing turn that part, and at what ratio?
    fn coupling(&self, at: usize, a: &Axle, other: usize, b: Option<&Axle>) -> Option<(f64, Option<Fit>)> {
        let node = &self.wiring.nodes[other];
        let reach = self.wiring.nodes[at].half.length() + node.half.length() + 0.2;
        if other == at || a.at.distance_to(node.base.origin) > reach {
            return None;
        }
        let Some(b) = b else {
            let fits = a.kind == Kind::Shaft && self.part_at(other).kind.has_socket();
            let inverse = node.base.inverse();
            let enters = |way: f32| {
                let tip = a.at + a.own * (a.half * way);
                let local = inverse * tip;
                let gap = local.distance_to(local.clamp(-node.half, node.half));
                gap < SLACK && (node.base.origin - tip).dot(a.own * way) > 0.0
            };
            return (fits && (enters(1.0) || enters(-1.0))).then_some((1.0, None));
        };
        if !a.kind.is_gearing() && !couples(b.kind) {
            return None;
        }
        if let Some(meet) = a.meets(b) {
            let (ratio, fit) = mesh(a, b, (&self.wiring.nodes[at].base, &node.base), meet);
            return Some((ratio, Some(fit)));
        }
        let same = if a.line.dot(b.line) > 0.0 { 1.0 } else { -1.0 };
        a.joined(b).then_some((same, None))
    }

    // ------------------------------------------------------------ As it runs

    fn holds(&self, join: &Join) -> bool {
        let (a, b) = (join.a / 2, join.b / 2);
        let (from, to) = (&self.wiring.nodes[a], &self.wiring.nodes[b]);
        if matches!(join.hold, Hold::Belt | Hold::Driveshaft | Hold::Touch) && from.driver == to.driver {
            return true;
        }
        let apart = to.pose.origin - from.pose.origin;
        match join.hold {
            Hold::Fixed => true,
            Hold::Clutch => self.state_at(a).goal == 0,
            // Something carried off too far drops its belt until it comes back.
            Hold::Belt => f64::from(apart.length()) <= BELT_REACH * 1.2,
            Hold::Driveshaft => {
                let bend = |node: &Pose| (node.basis * Vec3::RIGHT).dot(apart.normalized()).abs();
                let straight = bend(&from.pose).min(bend(&to.pose)) >= BEND_MOVING;
                straight && f64::from(apart.length()) <= DRIVESHAFT_REACH * 1.2
            }
            Hold::Touch => {
                let now = from.pose.inverse() * to.pose;
                let built = from.base.inverse() * to.base;
                let turned = now.basis.columns()[1].dot(built.basis.columns()[1]);
                now.origin.distance_to(built.origin) < SLACK && turned > 0.99
            }
        }
    }

    /// True if there is solid rock/terrain overhead (used by Windmill & underground fear checks).
    pub(crate) fn is_underground(&self, pos: Vec3) -> bool {
        self.land.distance([pos.x, pos.y + 3.5, pos.z]) < 0.25
            || self.land.distance([pos.x, pos.y + 7.5, pos.z]) < 0.25
    }

    /// Returns `(speed_in_wheel_units, power_given)` if `at` is an active prime mover.
    pub(crate) fn power_source_at(&self, at: usize) -> Option<(f64, f64)> {
        match self.part_at(at).kind {
            Kind::Wheel => Some((1.0, WHEEL_POWER)),
            Kind::Windmill => {
                let pos = self.wiring.nodes[at].pose.origin;
                if self.is_underground(pos) {
                    return None;
                }
                let sidx = self.layout.site_at(pos);
                let base_y = self.layout.sites.get(sidx).map_or(0.0, |s| s.origin.y);
                let elev = f64::from((pos.y - base_y).max(0.0));
                Some((1.0, (60.0 + elev * 2.0).clamp(60.0, 130.0)))
            }
            Kind::SteamEngine => {
                let st = self.state_at(at);
                if st.job > 0.0 && st.cargo >= 20 {
                    Some((1.5, 300.0))
                } else {
                    None
                }
            }
            _ => None,
        }
    }

    /// Works out every speed. Call after anything that could start, stop or part something.
    pub(crate) fn respin(&mut self) {
        let gearing = &self.wiring.gearing;
        let mut sets: Vec<(f64, Option<usize>)> = vec![(0.0, None); gearing.ways.len()];
        let mut nets: Vec<Net> = Vec::new();
        let differ = |a: f64, b: f64| (a - b).abs() > 0.001 * a.abs().max(b.abs());
        for at in 0..self.save.machines.len() {
            let Some((src_speed, src_gives)) = self.power_source_at(at) else {
                continue;
            };
            let set = gearing.set[at * 2];
            let speed = src_speed / gearing.rate[at * 2];
            if let (known, Some(net)) = sets[set] {
                nets[net].gives += src_gives;
                nets[net].stuck |= differ(known, speed);
                continue;
            }
            let net = nets.len();
            let mut found = Net { gives: src_gives, ..Net::default() };
            sets[set] = (speed, Some(net));
            let mut next = vec![set];
            while let Some(set) = next.pop() {
                found.stuck |= gearing.stuck[set];
                for join in gearing.ways[set].iter().map(|&join| &gearing.joins[join]) {
                    if !self.holds(join) {
                        continue;
                    }
                    let (a, b) = (gearing.set[join.a], gearing.set[join.b]);
                    // Out through this join, whichever end of it is ours.
                    let pass = |from: End, to: End, ratio: f64| {
                        sets[gearing.set[from]].0 * gearing.rate[from] * ratio / gearing.rate[to]
                    };
                    let (to, speed) = if a == set {
                        (b, pass(join.a, join.b, join.ratio))
                    } else {
                        (a, pass(join.b, join.a, 1.0 / join.ratio))
                    };
                    match sets[to] {
                        (known, Some(_)) => found.stuck |= differ(known, speed),
                        _ => {
                            sets[to] = (speed, Some(net));
                            next.push(to);
                        }
                    }
                }
            }
            nets.push(found);
        }
        for (at, machine) in self.save.machines.iter().enumerate() {
            let end = at * 2;
            if let (speed, Some(net)) = sets[gearing.set[end]] {
                nets[net].needs += takes(machine.part.kind, speed * gearing.rate[end]);
            }
        }
        for net in &mut nets {
            net.pace = if net.stuck || !self.save.stock.power {
                0.0
            } else if net.needs > net.gives {
                net.gives / net.needs
            } else {
                1.0
            };
        }
        self.spins = Spins { sets, nets };
    }

    /// The end that a part's own speed is read from: for a clutch, the one after it.
    fn end_of(&self, at: usize) -> End {
        at * 2 + usize::from(self.part_at(at).kind == Kind::Clutch)
    }

    /// How fast a part turns, in turns of a waterwheel. Negative is backwards.
    pub(crate) fn spin_at(&self, at: usize) -> f64 {
        if self.part_at(at).kind == Kind::Clutch && self.state_at(at).goal != 0 {
            return 0.0;
        }
        let end = self.end_of(at);
        self.geared(end) * self.set_of(end).map_or(0.0, |set| self.pace(set))
    }

    fn set_of(&self, end: End) -> Option<usize> {
        self.wiring.gearing.set.get(end).copied()
    }

    /// How fast an end turns if the waterwheels are neither stopped nor overloaded.
    fn geared(&self, end: End) -> f64 {
        let set = self.set_of(end).and_then(|set| self.spins.sets.get(set));
        set.map_or(0.0, |(speed, _)| speed * self.wiring.gearing.rate[end])
    }

    fn pace(&self, set: usize) -> f64 {
        let net = self.spins.sets.get(set).and_then(|(_, net)| *net);
        net.map_or(0.0, |net| self.spins.nets[net].pace)
    }

    /// How fast a machine works: as it turns, or not at all if that is too slow or too fast for it.
    pub(crate) fn runs_at(&self, at: usize) -> f64 {
        if self.out_of_range(at).is_some() { 0.0 } else { self.spin_at(at) }
    }

    pub(crate) fn out_of_range(&self, at: usize) -> Option<Status> {
        let Needs { min, max, .. } = self.part_at(at).kind.needs()?;
        let lubed_max = if self.part_at(at).tier >= 1 { max * 1.5 } else { max };
        let rpm = self.spin_at(at).abs() * WHEEL_RPM;
        if rpm == 0.0 {
            None
        } else if rpm < min - 0.01 {
            Some(Status::TooSlow { rpm, min })
        } else {
            (rpm > lubed_max + 0.01).then_some(Status::TooFast { rpm, max: lubed_max })
        }
    }

    /// The numbers behind a part's turning, or nothing if no waterwheel is joined to it.
    pub fn power(&self, id: Id) -> Option<Power> {
        let at = self.find(id)?;
        let Net { needs, gives, .. } = self.net_at(at)?;
        let geared = self.geared(at * 2) * WHEEL_RPM;
        let takes = takes(self.part_at(at).kind, self.geared(at * 2));
        Some(Power { rpm: self.spin_at(at) * WHEEL_RPM, geared, takes, needs, gives })
    }

    pub(crate) fn net_at(&self, at: usize) -> Option<Net> {
        let set = *self.wiring.gearing.set.get(at * 2)?;
        self.spins.sets.get(set)?.1.map(|net| self.spins.nets[net])
    }

    /// Why something that could turn does not, or how it turns.
    pub(crate) fn turning_status(&self, at: usize) -> Status {
        self.stopped(at).unwrap_or_else(|| match (self.part_at(at).kind, self.net_at(at)) {
            (kind, Some(Net { needs, gives, .. })) if kind.is_prime_mover() => {
                Status::Driving { rpm: self.spin_at(at) * WHEEL_RPM, needs, gives }
            }
            _ => Status::Turning(self.spin_at(at)),
        })
    }

    /// Why something that needs turning is not, if it isn't.
    pub(crate) fn stopped(&self, at: usize) -> Option<Status> {
        if self.spin_at(at) != 0.0 {
            return self.out_of_range(at);
        }
        Some(Status::Says(if self.stuck(at) {
            STUCK
        } else if self.wired(at) || self.part_at(at).kind.is_prime_mover() {
            "no power"
        } else if self.part_at(at).kind.is_gearing() {
            "not connected"
        } else {
            "no belt"
        }))
    }

    pub(crate) fn stuck(&self, at: usize) -> bool {
        self.net_at(at).is_some_and(|net| net.stuck)
    }

    /// Is there a belt, shaft or gear to turn this?
    pub(crate) fn wired(&self, at: usize) -> bool {
        self.wiring.nodes[at].from.is_some() || self.coupled(at)
    }

    /// Does this touch gearing that turns with it?
    pub(crate) fn coupled(&self, at: usize) -> bool {
        self.wiring.gearing.coupled.get(at).is_some_and(|&coupled| coupled)
    }

    /// Does anything lead from this to a waterwheel, running or not?
    pub(crate) fn fed(&self, id: Id) -> bool {
        self.find(id).is_some_and(|at| self.wiring.gearing.fed[at])
    }

    /// For drawing: what a part turns with, how many times as fast about its own axle, how far it
    /// is turned to begin with, and how fast that first part's set turns.
    pub fn spin_of(&self, id: Id) -> Option<(Id, f64, f64, f64)> {
        let at = self.find(id)?;
        let gearing = &self.wiring.gearing;
        let end = self.end_of(at);
        let set = *gearing.set.get(end)?;
        let own =
            Axle::of(self.part_at(at)).map_or(1.0, |a| if a.own.dot(a.line) > 0.0 { 1.0 } else { -1.0 });
        // A clutch that is let out may still be turned from its other end.
        let speed = self.spins.sets.get(set).map_or(0.0, |(speed, _)| *speed) * self.pace(set);
        let first = gearing.first[set];
        let first = self.save.machines[first / 2].id * 2 + (first % 2) as Id;
        Some((first, gearing.rate[end] * own, gearing.start[end], speed))
    }

    /// How fast a part turns, in turns of a waterwheel. Negative is backwards.
    pub fn speed(&self, id: Id) -> f64 {
        self.find(id).map_or(0.0, |at| self.spin_at(at))
    }

    // ------------------------------------------------------------ Driveshafts and placing

    /// Runs a driveshaft between two universal joints.
    pub(crate) fn driveshaft_problem(&self, a: usize, b: usize) -> Result<(), String> {
        let (from, to) = (&self.wiring.nodes[a], &self.wiring.nodes[b]);
        if to.from == Some(a) || from.from == Some(b) {
            return Ok(());
        }
        let taken = |at: usize| {
            self.wiring.nodes[at].from.is_some() || self.wiring.nodes.iter().any(|node| node.from == Some(at))
        };
        if taken(a) || taken(b) {
            return Err("That joint already has a driveshaft. Press O on it to take it off.".into());
        }
        let way = to.pose.origin - from.pose.origin;
        if f64::from(way.length()) > DRIVESHAFT_REACH {
            return Err("A driveshaft reaches 8 m between joints.".into());
        }
        for (at, way) in [(a, way), (b, -way)] {
            let node = &self.wiring.nodes[at];
            let Some(axle) = Axle::at(self.part_at(at), &node.pose) else { continue };
            let bend = axle.own.dot(way.normalized());
            if bend.abs() < BEND {
                return Err("A universal joint bends up to 45 degrees. Turn it, or use bevel gears.".into());
            }
            let behind = self.wiring.nodes.iter().enumerate().any(|(other, node)| {
                let Some(b) = Axle::at(self.part_at(other), &node.pose) else { return false };
                other != at && axle.joined(&b) && axle.split(b.at).0 * bend > 0.0
            });
            if behind {
                return Err("The driveshaft would run into what that joint is already on.".into());
            }
        }
        Ok(())
    }

    /// A belt runs across an axle, not along it. It goes around the nearest bit of a driveshaft.
    pub(crate) fn belt_twists(&self, a: usize, b: usize) -> bool {
        let nearest = |at: usize, to: Vec3| {
            let node = &self.wiring.nodes[at];
            let axis = node.pose.basis * Vec3::RIGHT;
            let room = (node.half.x - 0.1).max(0.0);
            node.pose.origin + axis * (to - node.pose.origin).dot(axis).clamp(-room, room)
        };
        [(a, b), (b, a)].into_iter().filter(|&(at, _)| self.part_at(at).kind == Kind::Shaft).any(
            |(at, other)| {
                let to = self.wiring.nodes[other].pose.origin;
                let to = if self.part_at(other).kind == Kind::Shaft {
                    nearest(other, nearest(at, to))
                } else {
                    to
                };
                let way = (to - nearest(at, to)).normalized();
                (self.wiring.nodes[at].pose.basis * Vec3::RIGHT).dot(way).abs() > 0.5
            },
        )
    }

    /// The parts that a new one may be inside the box of: a shaft through a gear, or gears that mesh.
    pub(crate) fn slots_into(&self, part: &Part) -> Vec<Id> {
        let Some(new) = Axle::of(part).filter(|axle| axle.kind.is_gearing()) else { return Vec::new() };
        let machines = self.save.machines.iter().zip(&self.wiring.nodes);
        let fits = machines.filter(|(machine, node)| {
            machine.part.kind.is_gearing()
                && Axle::at(&machine.part, &node.pose).is_some_and(|old| new.slots_into(&old))
        });
        fits.map(|(machine, _)| machine.id).collect()
    }

    /// Where a new part would turn together with the one it is pointed at, best first: gears with
    /// their teeth meshed, or gears and machines in line on a shaft. Empty if they don't go together.
    pub fn mounts(&self, place: &Place, hit: Vec3, normal: Vec3) -> Vec<Place> {
        if matches!(place.kind, Kind::Cart | Kind::Dock) {
            return self.settle(&Place { at: hit, ..place.clone() }).into_iter().collect();
        }
        let Some(at) = self.find(place.on) else { return Vec::new() };
        let part = place.part();
        let node = &self.wiring.nodes[at];
        let old_kind = self.part_at(at).kind;
        let Some(new) = Axle::of(&part) else { return Vec::new() };
        // The new part with its middle here and its axle along this.
        let set = |middle: Vec3, axis: Vec3| {
            let up = axis.y.abs() > 0.9;
            let angle = if part.kind.axle() == Some(Vec3::RIGHT) {
                (-axis.z).atan2(axis.x)
            } else {
                axis.x.atan2(axis.z)
            };
            let yaw = if up { place.yaw } else { angle.to_degrees().round() as i64 };
            Place { at: middle, yaw, up, ..place.clone() }
        };
        let Some(old) = Axle::at(self.part_at(at), &node.pose) else {
            if !old_kind.has_socket() || new.kind != Kind::Shaft {
                return Vec::new();
            }
            let local = node.pose.basis.columns().map(|side| side.normalized().dot(normal).abs());
            let out = local[0] * node.half.x + local[1] * node.half.y + local[2] * node.half.z;
            return vec![set(node.pose.origin + normal * (out + new.half), normal)];
        };
        let (along, rest) = old.split(hit);
        let facing = normal.dot(old.own);
        let on_end = facing.abs() > 0.5;
        let wheels = old.kind.is_prime_mover() && new.kind.is_prime_mover() && on_end;
        if !old.kind.is_gearing() && !new.kind.is_gearing() && !wheels {
            return Vec::new();
        }
        let side = if on_end { facing.signum() } else { 1f32.copysign(along) };
        let outward = set(old.at + old.own * (side * (old.half + new.half)), old.own);
        if is_gear(new.kind) && new.kind == old.kind {
            // Pointed at the middle, it goes on the same axle. Nearer the rim, the teeth mesh.
            if on_end && rest.length() < old.radius * 0.4 {
                return vec![outward];
            }
            let [x, y, _] = node.pose.basis.columns();
            let steps = if new.kind == Kind::Gear { PI / 4.0 } else { PI / 2.0 };
            let angle = (f64::from(rest.dot(y)).atan2(f64::from(rest.dot(x))) / steps).round() * steps;
            let out = x * angle.cos() as f32 + y * angle.sin() as f32;
            if new.kind == Kind::Gear {
                return vec![set(old.at + out * (old.radius + new.radius), old.own), outward];
            }
            let corner = |side: f32| set(old.at + out * old.radius + old.own * (side * new.radius), out);
            return vec![corner(side), corner(-side)];
        }
        let threads = is_gear(new.kind) || new.kind == Kind::Governor;
        if old.kind == Kind::Shaft && threads {
            let room = old.half - new.half;
            let to = if on_end { side * room } else { ((along * 4.0).round() / 4.0).clamp(-room, room) };
            return vec![set(old.at + old.own * to, old.own)];
        }
        vec![outward]
    }
}

impl Gearing {
    /// Sorts the ends into sets that always turn together.
    fn gather(&mut self, count: usize) {
        let ends = count * 2;
        let mut touching: Vec<Vec<usize>> = vec![Vec::new(); ends];
        for (at, join) in self.joins.iter().enumerate() {
            if matches!(join.hold, Hold::Fixed) {
                touching[join.a].push(at);
                touching[join.b].push(at);
            }
        }
        const NONE: usize = usize::MAX;
        self.set = vec![NONE; ends];
        self.rate = vec![1.0; ends];
        self.start = vec![0.0; ends];
        for end in 0..ends {
            if self.set[end] != NONE {
                continue;
            }
            let set = self.first.len();
            self.first.push(end);
            self.stuck.push(false);
            self.set[end] = set;
            let mut next = vec![end];
            while let Some(from) = next.pop() {
                for &at in &touching[from] {
                    let join = &self.joins[at];
                    let forward = join.a == from;
                    let (to, ratio, fit) = if forward {
                        (join.b, join.ratio, join.fit)
                    } else {
                        (join.a, 1.0 / join.ratio, join.fit.map(Fit::swapped))
                    };
                    let rate = self.rate[from] * ratio;
                    if self.set[to] == NONE {
                        self.set[to] = set;
                        self.rate[to] = rate;
                        self.start[to] = fit.map_or(0.0, |fit| fit.turn_b(self.start[from]));
                        next.push(to);
                    } else if (self.rate[to] - rate).abs() > 0.001 * rate.abs() {
                        self.stuck[set] = true;
                    }
                }
            }
        }
        self.ways = vec![Vec::new(); self.first.len()];
        for (at, join) in self.joins.iter().enumerate() {
            let (a, b) = (self.set[join.a], self.set[join.b]);
            if !matches!(join.hold, Hold::Fixed) {
                self.ways[a].push(at);
                if b != a {
                    self.ways[b].push(at);
                }
            }
        }
    }

    /// Follows every join from the waterwheels, as if each clutch were let in.
    fn find_fed(&mut self, is_wheel: impl Fn(usize) -> bool) {
        let count = self.coupled.len();
        let mut reached = vec![false; self.ways.len()];
        let mut next: Vec<usize> = (0..count).filter(|&at| is_wheel(at)).map(|at| self.set[at * 2]).collect();
        while let Some(set) = next.pop() {
            if !std::mem::replace(&mut reached[set], true) {
                let ends = self.ways[set].iter().flat_map(|&join| [self.joins[join].a, self.joins[join].b]);
                next.extend(ends.map(|end| self.set[end]));
            }
        }
        self.fed = (0..count).map(|at| reached[self.set[at * 2]] || reached[self.set[at * 2 + 1]]).collect();
    }
}
