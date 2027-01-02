//! What is linked to what. Worked out once when the build changes, so that running the
//! factory never has to search through every part.
use crate::{
    layout::Solid,
    maths::{Basis, Bounds, Pose, Vec3, overlap, segment_hits, vec3},
    parts::*,
    rails::{Track, solid_of},
    spin::Gearing,
    world::{Machine, World},
};
use std::{
    collections::{HashMap, HashSet},
    f64::consts::PI,
};

/// A short downhill chute, or a powered belt.
#[derive(Clone, Copy, Debug)]
pub(crate) struct Path {
    pub chute: bool,
    pub length: f64,
}

pub(crate) enum Route {
    Fixed(Result<Path, NoRoute>),
    /// One end moves, so look again each step.
    Live,
}

pub(crate) struct Node {
    pub base: Pose,
    pub half: Vec3,
    /// Where it is right now.
    pub pose: Pose,
    pub to: Option<usize>,
    /// The second outlet of a flap gate.
    pub alt: Option<usize>,
    /// What a winch's rope ends at, past any pulleys. For other parts, the same as `to`.
    pub load: Option<usize>,
    /// What its belt comes from.
    pub from: Option<usize>,
    pub driver: Option<usize>,
    pub drive: Option<Box<Drive>>,
    pub route: Route,
    /// True if it gets its ore from a seam that never runs out.
    pub endless: bool,
}

/// A linked winch, hinge or ram.
pub(crate) struct Drive {
    pub pivot: Pose,
    /// How far a winch or ram moves its load, or the axis and full turn of a hinge.
    slide: Option<Vec3>,
    /// The way a rail's cart runs.
    pub track: Option<Track>,
    /// Where clamps hold that cart on the way.
    pub stops: Vec<(f64, usize)>,
    /// A hauler goes anywhere, and takes itself along.
    pub wanders: bool,
    pub axis: Vec3,
    pub turn: f64,
    /// The ram or winch that moves a hinge. Without one it is only a pivot.
    pub motor: Option<usize>,
    /// The parts it holds itself, and those plus everything they move in turn.
    pub carried: Vec<usize>,
    pub moves: Vec<usize>,
    /// The only things its load could ever bump into: (site, solid) and parts.
    near_solids: Vec<(usize, usize)>,
    near_parts: Vec<usize>,
}

impl Drive {
    /// Movement of the load at this progress, leaving out whatever moves the driver.
    pub fn motion(&self, progress: f64) -> Pose {
        if let Some(track) = &self.track {
            return track.motion(progress);
        }
        if let Some(slide) = self.slide {
            return Pose::at(slide * progress as f32);
        }
        let turn = Basis::turn(self.axis, (self.turn * progress) as f32);
        Pose { basis: turn, origin: self.pivot.origin - turn * self.pivot.origin }
    }

    /// Winch, ram or rail: metres. Hinge: degrees.
    pub fn travel(&self) -> f64 {
        if let Some(track) = &self.track {
            return track.length().into();
        }
        self.slide.map_or(self.turn.abs() * (180.0 / PI), |slide| slide.length().into())
    }

    /// A ball that holds `radius` around `centre` at any point of the movement.
    fn sweep(&self, (centre, radius): (Vec3, f32)) -> (Vec3, f32) {
        if let Some(track) = &self.track {
            return track.sweep((centre, radius));
        }
        match self.slide {
            Some(slide) => (centre + slide * 0.5, radius + slide.length() * 0.5),
            None => (self.pivot.origin, radius + centre.distance_to(self.pivot.origin)),
        }
    }
}

/// How far a hinge opens with no ram to set it: a quarter turn.
const BY_HAND: f64 = PI / 2.0;

pub(crate) fn ram_swing(stroke: f64) -> f64 {
    2.0 * (stroke / (2.0 * RAM_ARM)).min(1.0).asin()
}

#[derive(Default)]
pub(crate) struct Wiring {
    pub nodes: Vec<Node>,
    /// What is built into each site's map.
    pub solids: Vec<Vec<Solid>>,
    groups: HashMap<Id, Vec<usize>>,
    on_top: HashMap<Id, Vec<usize>>,
    /// The one or two rails that each rail is joined to.
    pub joined_rails: HashMap<usize, Vec<usize>>,
    pub gearing: Gearing,
    /// What the belts use up in a campaign.
    pub belts_cost: PartCost,
    /// What could press each trip plate.
    pub near_trips: Vec<(usize, Vec<usize>)>,
    /// Where the trees of each lumberjack camp stand.
    pub stands: crate::lumber::Stands,
}

impl Wiring {
    /// A part, its group, and everything built on top of those.
    pub fn assembly(&self, machines: &[Machine], at: usize) -> Vec<usize> {
        let mut out = vec![at];
        let mut seen = HashSet::from([at]);
        let mut next = 0;
        while next < out.len() {
            let Machine { id, part, .. } = &machines[out[next]];
            let (group, above) = (self.groups.get(&part.group), self.on_top.get(id));
            for &joined in group.into_iter().chain(above).flatten() {
                if seen.insert(joined) {
                    out.push(joined);
                }
            }
            next += 1;
        }
        out
    }

    /// What moves a part, then what moves that, and so on.
    pub fn drivers(&self, at: usize) -> impl Iterator<Item = usize> {
        std::iter::successors(self.nodes[at].driver, |&driver| self.nodes[driver].driver)
    }

    /// Everywhere a part can ever be.
    fn reach(&self, at: usize) -> Bounds {
        let node = &self.nodes[at];
        let wanders = |at: usize| self.nodes[at].drive.as_ref().is_some_and(|drive| drive.wanders);
        if wanders(at) || self.drivers(at).any(wanders) {
            return Bounds::around(node.base.origin, Vec3::ONE * 1e5);
        }
        let drives = self.drivers(at).filter_map(|driver| self.nodes[driver].drive.as_ref());
        let (centre, radius) =
            drives.fold((node.base.origin, node.half.length()), |ball, drive| drive.sweep(ball));
        Bounds::around(centre, Vec3::ONE * radius)
    }

    pub fn touches(&self, at: usize, pose: &Pose, half: Vec3, bounds: &Bounds) -> bool {
        let node = &self.nodes[at];
        Bounds::around(node.pose.origin, Vec3::ONE * node.half.length()).near(bounds)
            && overlap(pose, half, &node.pose, node.half)
    }

    /// The pulleys that a rope from here passes over, in order, and where it ends.
    pub fn rope(&self, machines: &[Machine], from: usize) -> (Vec<usize>, Option<usize>) {
        let mut over = Vec::new();
        let mut next = self.nodes[from].to;
        while let Some(at) = next.filter(|&at| machines[at].part.kind == Kind::Sheave) {
            if at == from || over.contains(&at) {
                return (over, None);
            }
            over.push(at);
            next = self.nodes[at].to;
        }
        (over, next)
    }

    /// A part, then what its belt comes from, and so on towards the waterwheel.
    pub fn belts(&self, at: usize) -> impl Iterator<Item = usize> {
        std::iter::successors(Some(at), |&at| self.nodes[at].from).take(self.nodes.len() + 1)
    }
}

impl World {
    /// Call after any change to the land.
    pub(crate) fn ground_changed(&mut self) {
        self.wire_routes();
        self.wire_stands();
    }

    /// Call after any change to the build.
    pub(crate) fn rewire(&mut self) {
        let machines = &self.save.machines;
        self.index = machines.iter().enumerate().map(|(at, m)| (m.id, at)).collect();
        let solids = self.layout.sites.iter().map(|site| site.solids.clone()).collect();
        let mut wiring = Wiring { solids, ..Wiring::default() };
        for (at, Machine { part, .. }) in machines.iter().enumerate() {
            let base = part.base();
            wiring.nodes.push(Node {
                base,
                half: part.size() * 0.5,
                pose: base,
                to: self.find(part.to),
                alt: self.find(part.alt),
                load: None,
                from: self.find(part.from),
                driver: None,
                drive: None,
                route: Route::Live,
                endless: false,
            });
            if part.group != 0 {
                wiring.groups.entry(part.group).or_default().push(at);
            }
            if part.on != 0 {
                wiring.on_top.entry(part.on).or_default().push(at);
            }
        }
        for at in 0..machines.len() {
            let winds = machines[at].part.kind == Kind::Winch;
            let end = if winds { wiring.rope(machines, at).1 } else { wiring.nodes[at].to };
            let itself = machines[at].part.kind == Kind::Hauler;
            wiring.nodes[at].load = if itself { Some(at) } else { end };
        }
        self.wire_seams(&mut wiring);
        wiring.join_rails(machines);
        self.wire_drives(&mut wiring);
        self.wiring = wiring;
        self.wiring.belts_cost = self.belts_cost();
        self.repose_all();
        self.wire_routes();
        self.wire_obstacles();
        self.wire_gearing();
        self.wire_stands();
    }

    fn wire_drives(&self, wiring: &mut Wiring) {
        let machines = &self.save.machines;
        let takes_motor = |at: usize| machines[at].part.kind.takes_motor();
        // The ram or winch on each hinge or cart's rail, and how far it opens a hinge.
        let mut motors: HashMap<usize, (usize, f64)> = HashMap::new();
        // What each driver was linked to, with everything attached to that.
        let mut loads: HashMap<usize, Vec<usize>> = HashMap::new();
        for (at, Machine { part, .. }) in machines.iter().enumerate() {
            let Some(to) = wiring.nodes[at].load.filter(|_| part.kind.drives()) else { continue };
            if part.kind.is_motor() && takes_motor(to) {
                let turn = if part.kind == Kind::Ram { ram_swing(part.set) } else { BY_HAND };
                motors.entry(to).or_insert((at, turn));
                continue;
            }
            let mut load = wiring.assembly(machines, to);
            load.retain(|&member| member != at);
            // When one driver rides on another's load, the inner one holds the part.
            for &member in &load {
                let holder = &mut wiring.nodes[member].driver;
                let inner = holder.is_some_and(|held_by| load.contains(&held_by));
                if !inner {
                    *holder = Some(at);
                }
            }
            loads.insert(at, load);
        }
        // Nothing can move itself, however roundabout. Links are refused if they would do
        // this, but a save could hold anything.
        for at in 0..wiring.nodes.len() {
            if wiring.drivers(at).take(machines.len() + 1).any(|driver| driver == at) {
                wiring.nodes[at].driver = None;
            }
        }
        for &at in loads.keys() {
            let part = &machines[at].part;
            let Some(to) = wiring.nodes[at].load else { continue };
            let pivot = wiring.nodes[at].base;
            let [_, along, axis] = pivot.basis.columns();
            let load_at = wiring.nodes[to].base.origin - pivot.origin;
            let (axis, along) = (axis.normalized(), along.normalized());
            // Swing whichever way lifts the load, and push away from the ram.
            let sense = if axis.cross(load_at).y >= -0.0001 { 1.0 } else { -1.0 };
            let away = if along.dot(load_at) >= 0.0 { 1.0 } else { -1.0 };
            let motor = motors.get(&at);
            let mut drive = Drive {
                pivot,
                slide: match part.kind {
                    Kind::Winch => Some(Vec3::UP * part.set as f32),
                    Kind::Ram => Some(along * (away * part.set as f32)),
                    _ => None,
                },
                track: (part.kind == Kind::Rail).then(|| wiring.track_from(at)),
                stops: Vec::new(),
                wanders: part.kind == Kind::Hauler,
                axis,
                turn: sense * motor.map_or(BY_HAND, |&(_, turn)| turn),
                motor: motor.map(|&(motor, _)| motor),

                carried: Vec::new(),
                moves: Vec::new(),
                near_solids: Vec::new(),
                near_parts: Vec::new(),
            };
            drive.stops = wiring.stops_on(machines, &drive);
            wiring.nodes[at].drive = Some(Box::new(drive));
        }
        for at in 0..wiring.nodes.len() {
            let chain: Vec<usize> = wiring.drivers(at).collect();
            for (i, &driver) in chain.iter().enumerate() {
                if let Some(drive) = &mut wiring.nodes[driver].drive {
                    drive.moves.push(at);
                    if i == 0 {
                        drive.carried.push(at);
                    }
                }
            }
        }
    }

    /// How far a part has been moved from where it was built, by everything that moves it.
    /// `suppose` gives one driver a different progress.
    pub(crate) fn shift(&self, at: usize, suppose: Option<(usize, f64)>) -> Pose {
        let Some(driver) = self.wiring.nodes[at].driver else { return Pose::IDENTITY };
        let Some(drive) = &self.wiring.nodes[driver].drive else { return Pose::IDENTITY };
        let progress = match suppose {
            Some((which, progress)) if which == driver => progress,
            _ => self.state_at(driver).progress,
        };
        if drive.wanders {
            return self.shift(driver, suppose) * self.haul_motion(driver);
        }
        self.shift(driver, suppose) * drive.motion(progress)
    }

    pub(crate) fn repose_all(&mut self) {
        for at in 0..self.wiring.nodes.len() {
            self.repose(at);
        }
    }

    /// Moves a driver's load to match its progress.
    pub(crate) fn repose(&mut self, at: usize) {
        if self.wiring.nodes[at].drive.is_some() {
            self.repose_from(at, self.shift(at, None));
        }
    }

    fn repose_from(&mut self, at: usize, shift: Pose) {
        let Some(drive) = self.wiring.nodes[at].drive.take() else { return };
        let moved =
            if drive.wanders { self.haul_motion(at) } else { drive.motion(self.state_at(at).progress) };
        let shift = shift * moved;
        if drive.wanders {
            let node = &mut self.wiring.nodes[at];
            node.pose = shift * node.base;
        }
        for &member in &drive.carried {
            let node = &mut self.wiring.nodes[member];
            node.pose = shift * node.base;
            self.repose_from(member, shift);
        }
        self.wiring.nodes[at].drive = Some(drive);
    }

    fn wire_routes(&mut self) {
        for at in 0..self.wiring.nodes.len() {
            let node = &self.wiring.nodes[at];
            if let Some(to) = node.to
                && !self.part_at(at).kind.feeds().is_empty()
                && node.driver.is_none()
                && self.wiring.nodes[to].driver.is_none()
            {
                self.wiring.nodes[at].route = Route::Fixed(self.route(at, to));
            }
        }
    }

    /// How material gets from one machine to another.
    pub(crate) fn route(&self, from: usize, to: usize) -> Result<Path, NoRoute> {
        let (a, b) = (self.wiring.nodes[from].pose.origin, self.wiring.nodes[to].pose.origin);
        self.route_between(from, a, to, b)
    }

    pub(crate) fn route_between(&self, from: usize, a: Vec3, to: usize, b: Vec3) -> Result<Path, NoRoute> {
        let from_kind = self.part_at(from).kind;
        let to_kind = self.part_at(to).kind;
        let length = f64::from(a.distance_to(b));
        if from_kind == Kind::Chute {
            let max_len = self.part_at(from).len + 3.5;
            if length > max_len {
                return Err(NoRoute::TooLong);
            }
            if f64::from(b.y) > f64::from(a.y) + 0.25 {
                return Err(NoRoute::TooSteep);
            }
            let (pa, pb) = (a + Vec3::UP * 0.35, b + Vec3::UP * 0.35);
            if self.line_hits_ground(pa, pb) {
                return Err(NoRoute::Blocked("ground".into()));
            }
            return Ok(Path { chute: true, length });
        }
        let drop_limit = if to_kind == Kind::Tipper || from_kind == Kind::Tipper { 3.6 } else { 3.0 };
        // A bin on a cart or hauler stands higher, and a machine beside it can still fill it.
        let on_cart = to_kind == Kind::Bin
            && self.find(self.part_at(to).on).is_some_and(|under| matches!(self.part_at(under).kind, Kind::Cart | Kind::Hauler));
        let rise = if on_cart { 0.8 } else { 0.35 };
        if from_kind != Kind::SlatBelt && length <= drop_limit && f64::from(b.y) <= f64::from(a.y) + rise {
            return Ok(Path { chute: true, length });
        }
        if matches!(from_kind, Kind::Bin | Kind::FlapGate) || to_kind == Kind::Bin {
            return Err(NoRoute::OutOfReach);
        }
        let (a, b) = (a + Vec3::UP * 0.5, b + Vec3::UP * 0.5);
        let length = f64::from(a.distance_to(b));
        let run = f64::from(vec3(b.x - a.x, 0.0, b.z - a.z).length());
        if length > 25.0 {
            return Err(NoRoute::TooLong);
        }
        if (f64::from(b.y) - f64::from(a.y)).abs() > run + 0.01 {
            return Err(NoRoute::TooSteep);
        }
        let hit = self.wiring.solids[self.layout.site_at(a)]
            .iter()
            .find(|solid| segment_hits(solid.inverse * a, solid.inverse * b, solid.half));
        match hit {
            Some(solid) => Err(NoRoute::Blocked(solid.name.clone())),
            None if self.line_hits_ground(a, b) => Err(NoRoute::Blocked("ground".into())),
            None => Ok(Path { chute: false, length }),
        }
    }

    fn wire_obstacles(&mut self) {
        let nodes = &self.wiring.nodes;
        let reach: Vec<Bounds> = (0..nodes.len()).map(|at| self.wiring.reach(at)).collect();
        for at in 0..nodes.len() {
            let Some(mut drive) = self.wiring.nodes[at].drive.take() else { continue };
            let in_the_way = |bounds: &Bounds| drive.moves.iter().any(|&member| reach[member].near(bounds));
            let solids = self.wiring.solids.iter().enumerate();
            drive.near_solids = solids
                .flat_map(|(site, solids)| {
                    solids.iter().enumerate().map(move |(i, solid)| ((site, i), solid))
                })
                .filter(|(_, solid)| in_the_way(&solid.bounds))
                .map(|(key, _)| key)
                .collect();
            // Its own ram or winch makes room for it.
            let is_motor = |other: usize| {
                self.part_at(other).kind.is_motor() && self.wiring.nodes[other].load == Some(at)
            };
            drive.near_parts = (0..reach.len())
                .filter(|&other| {
                    other != at
                        && in_the_way(&reach[other])
                        && !drive.moves.contains(&other)
                        && !is_motor(other)
                        // A trip plate gives way, and wheels run over rails.
                        && !matches!(self.part_at(other).kind, Kind::Trip | Kind::Rail)
                })
                .collect();
            self.wiring.nodes[at].drive = Some(drive);
        }
        let nodes = &self.wiring.nodes;
        let trips = (0..nodes.len()).filter(|&at| self.part_at(at).kind == Kind::Trip);
        let near = |trip: usize| {
            let moves = |&at: &usize| nodes[at].driver != nodes[trip].driver && reach[at].near(&reach[trip]);
            (trip, (0..nodes.len()).filter(moves).collect())
        };
        self.wiring.near_trips = trips.map(near).collect();
    }

    /// A part as it was built, less the last bit next to the hinge that swings it. A hinge
    /// is never exactly on the corner of a ledge, and that corner must not hold it shut.
    fn clear_of_hinge(&self, driver: usize, member: usize) -> (Pose, Vec3) {
        const CLEARANCE: f32 = 0.25;
        let node = &self.wiring.nodes[member];
        let hinge = &self.wiring.nodes[driver];
        if self.part_at(driver).kind != Kind::Hinge || hinge.load != Some(member) {
            return solid_of(self.part_at(member).kind, node.base, node.half);
        }
        let pivot = node.base.inverse() * hinge.base.origin;
        let (mut middle, mut half) = (Vec3::default(), node.half);
        let trim = |pivot: f32, middle: &mut f32, half: &mut f32| {
            if pivot.abs() > *half - 0.01 && *half > CLEARANCE {
                *middle = -pivot.signum() * CLEARANCE / 2.0;
                *half -= CLEARANCE / 2.0;
            }
        };
        trim(pivot.x, &mut middle.x, &mut half.x);
        trim(pivot.z, &mut middle.z, &mut half.z);
        (Pose { basis: node.base.basis, origin: node.base * middle }, half)
    }

    /// What the load would hit if its driver moved to this progress.
    pub(crate) fn jam(&self, at: usize, drive: &Drive, progress: f64) -> Option<Blocker> {
        drive.moves.iter().find_map(|&member| {
            let (base, half) = self.clear_of_hinge(at, member);
            let pose = self.shift(member, Some((at, progress))) * base;
            let bounds = Bounds::around(pose.origin, Vec3::ONE * half.length());
            let site = self.layout.site_at(pose.origin);
            let solid = drive.near_solids.iter().filter(|(at, _)| *at == site).find_map(|&(_, i)| {
                let solid = &self.wiring.solids[site][i];
                let hit = solid.bounds.near(&bounds) && overlap(&pose, half, &solid.pose, solid.half);
                hit.then(|| Blocker::Ground(solid.name.clone()))
            });
            let ground = || self.in_ground(&pose, half).then(|| Blocker::Ground("ground".into()));
            solid.or_else(ground).or_else(|| {
                let gearing = self.part_at(member).kind.is_gearing();
                let part = drive.near_parts.iter().find(|&&at| {
                    // Teeth slide into each other.
                    !(gearing && self.part_at(at).kind.is_gearing())
                        && self.part_at(member).kind != Kind::Trip
                        && self.wiring.touches(at, &pose, half, &bounds)
                });
                part.map(|&at| Blocker::Part(self.part_at(at).kind))
            })
        })
    }
}
