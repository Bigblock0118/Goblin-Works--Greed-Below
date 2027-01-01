//! What is linked to what. Worked out once when the build changes, so that running the
//! factory never has to search through every part.
use crate::{
    layout::Solid,
    maths::{Basis, Bounds, Pose, Vec3, overlap, segment_hits, vec3},
    parts::*,
    world::{Machine, World},
};
use std::collections::{HashMap, HashSet};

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

pub(crate) enum Power {
    Fixed(bool),
    /// This part or a wheel moves, so look again each step.
    Live,
}

pub(crate) struct Node {
    pub base: Pose,
    pub half: Vec3,
    /// Where it is right now.
    pub pose: Pose,
    pub to: Option<usize>,
    pub driver: Option<usize>,
    pub drive: Option<Box<Drive>>,
    pub power: Power,
    pub route: Route,
}

/// A linked winch or hinge.
pub(crate) struct Drive {
    pivot: Pose,
    /// How far a winch lifts, or the axis and full turn of a hinge.
    lift: Option<f64>,
    axis: Vec3,
    turn: f64,
    pub has_ram: bool,
    /// Everything on the load, and the part of it that this driver really moves
    /// (the last driver wins when two share a load).
    pub members: Vec<usize>,
    carried: Vec<usize>,
    /// The only things its load could ever bump into: (site, solid) and parts.
    near_solids: Vec<(usize, usize)>,
    near_parts: Vec<usize>,
}

impl Drive {
    pub fn motion(&self, progress: f64) -> Pose {
        if let Some(lift) = self.lift {
            return Pose::at(Vec3::UP * lift as f32 * progress as f32);
        }
        let turn = Basis::turn(self.axis, (self.turn * progress) as f32);
        Pose { basis: turn, origin: self.pivot.origin - turn * self.pivot.origin }
    }

    /// Winch: metres. Hinge: degrees.
    pub fn travel(&self) -> f64 {
        self.lift.unwrap_or(self.turn.abs() * (180.0 / std::f64::consts::PI))
    }

    /// Everywhere a part on this driver can be at any point of the movement.
    fn sweep(&self, node: &Node) -> Bounds {
        let centre = node.base.origin;
        let reach = node.half.length();
        match self.lift {
            Some(lift) => {
                let mut bounds = Bounds::around(centre, Vec3::ONE * reach);
                bounds.high.y += lift as f32;
                bounds
            }
            None => {
                let arm = centre.distance_to(self.pivot.origin);
                Bounds::around(self.pivot.origin, Vec3::ONE * (arm + reach))
            }
        }
    }
}

pub(crate) fn ram_swing(stroke: f64) -> f64 {
    2.0 * (stroke / (2.0 * RAM_ARM)).min(1.0).asin()
}

#[derive(Default)]
pub(crate) struct Wiring {
    pub nodes: Vec<Node>,
    /// Ground, cliffs and undug cells for each site.
    pub solids: Vec<Vec<Solid>>,
    groups: HashMap<Id, Vec<usize>>,
    on_top: HashMap<Id, Vec<usize>>,
    wheels: Vec<usize>,
}

impl Wiring {
    pub fn assembly(&self, machines: &[Machine], at: usize) -> Vec<usize> {
        if let Some(group) = self.groups.get(&machines[at].part.group) {
            return group.clone();
        }
        let mut out = vec![at];
        let mut seen = HashSet::from([at]);
        let mut next = 0;
        while next < out.len() {
            for &above in self.on_top.get(&machines[out[next]].id).into_iter().flatten() {
                if seen.insert(above) {
                    out.push(above);
                }
            }
            next += 1;
        }
        out
    }

    pub fn touches(&self, at: usize, pose: &Pose, half: Vec3, bounds: &Bounds) -> bool {
        let node = &self.nodes[at];
        Bounds::around(node.pose.origin, Vec3::ONE * node.half.length()).near(bounds)
            && overlap(pose, half, &node.pose, node.half)
    }

    fn wheel_near(&self, at: Vec3) -> bool {
        self.wheels
            .iter()
            .any(|&wheel| f64::from(self.nodes[wheel].pose.origin.distance_to(at)) <= POWER_RANGE)
    }
}

impl World {
    /// Call after any change to the build or the terrain.
    pub(crate) fn rewire(&mut self) {
        let machines = &self.save.machines;
        self.index = machines.iter().enumerate().map(|(at, m)| (m.id, at)).collect();
        let solids = (0..self.layout.sites.len()).map(|site| self.solids_of(site)).collect();
        let mut wiring = Wiring { solids, ..Wiring::default() };
        for (at, Machine { part, .. }) in machines.iter().enumerate() {
            let base = part.base();
            wiring.nodes.push(Node {
                base,
                half: part.size() * 0.5,
                pose: base,
                to: self.find(part.to),
                driver: None,
                drive: None,
                power: Power::Live,
                route: Route::Live,
            });
            if part.group != 0 {
                wiring.groups.entry(part.group).or_default().push(at);
            }
            if part.on != 0 {
                wiring.on_top.entry(part.on).or_default().push(at);
            }
            if part.kind == Kind::Wheel {
                wiring.wheels.push(at);
            }
        }
        self.wire_drives(&mut wiring);
        self.wiring = wiring;
        self.repose_all();
        self.wire_power();
        self.wire_routes();
        self.wire_obstacles();
    }

    fn solids_of(&self, site: usize) -> Vec<Solid> {
        let mut solids = self.layout.sites[site].solids.clone();
        let name = std::sync::Arc::<str>::from("cell");
        for cell in self.solid_cells(site) {
            if let Some(centre) = self.cell_centre(site, cell) {
                solids.push(Solid::new(Pose::at(centre), Vec3::ONE * 0.5, name.clone()));
            }
        }
        solids
    }

    fn wire_drives(&self, wiring: &mut Wiring) {
        let machines = &self.save.machines;
        let mut rams: HashMap<Id, f64> = HashMap::new();
        for Machine { part, .. } in machines {
            if part.kind == Kind::Ram {
                rams.entry(part.to).or_insert(part.set);
            }
        }
        for (at, Machine { id, part, .. }) in machines.iter().enumerate() {
            let Some(to) = wiring.nodes[at].to.filter(|_| part.kind.drives()) else { continue };
            let members = wiring.assembly(machines, to);
            for &member in members.iter().filter(|&&member| member != at) {
                wiring.nodes[member].driver = Some(at);
            }
            let pivot = wiring.nodes[at].base;
            let axis = pivot.basis.columns()[2].normalized();
            let ram = rams.get(id);
            // Swing whichever way lifts the load.
            let load_at = wiring.nodes[to].base.origin - pivot.origin;
            let sense = if axis.cross(load_at).y >= 0.0 { 1.0 } else { -1.0 };
            wiring.nodes[at].drive = Some(Box::new(Drive {
                pivot,
                lift: (part.kind == Kind::Winch).then_some(part.set),
                axis,
                turn: sense * ram.map_or(0.0, |&stroke| ram_swing(stroke)),
                has_ram: ram.is_some(),
                members,
                carried: Vec::new(),
                near_solids: Vec::new(),
                near_parts: Vec::new(),
            }));
        }
        for at in 0..wiring.nodes.len() {
            if let Some(driver) = wiring.nodes[at].driver
                && let Some(drive) = &mut wiring.nodes[driver].drive
            {
                drive.carried.push(at);
            }
        }
    }

    pub(crate) fn repose_all(&mut self) {
        for at in 0..self.wiring.nodes.len() {
            self.repose(at);
        }
    }

    /// Moves a driver's load to match its progress.
    pub(crate) fn repose(&mut self, at: usize) {
        let Some(drive) = self.wiring.nodes[at].drive.take() else { return };
        let shift = drive.motion(self.state_at(at).progress);
        for &member in &drive.carried {
            let node = &mut self.wiring.nodes[member];
            node.pose = shift * node.base;
        }
        self.wiring.nodes[at].drive = Some(drive);
    }

    pub(crate) fn powered_at(&self, at: usize) -> bool {
        self.save.stock.power
            && match self.wiring.nodes[at].power {
                Power::Fixed(powered) => powered,
                Power::Live => self.wiring.wheel_near(self.wiring.nodes[at].pose.origin),
            }
    }

    fn wire_power(&mut self) {
        let nodes = &self.wiring.nodes;
        if self.wiring.wheels.iter().any(|&wheel| nodes[wheel].driver.is_some()) {
            return;
        }
        let fixed: Vec<Option<bool>> = nodes
            .iter()
            .map(|node| node.driver.is_none().then(|| self.wiring.wheel_near(node.base.origin)))
            .collect();
        for (node, powered) in self.wiring.nodes.iter_mut().zip(fixed) {
            node.power = powered.map_or(Power::Live, Power::Fixed);
        }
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
        let length = f64::from(a.distance_to(b));
        if length <= 3.0 && f64::from(b.y) <= f64::from(a.y) + 0.2 {
            return Ok(Path { chute: true, length });
        }
        if self.part_at(from).kind == Kind::Bin || self.part_at(to).kind == Kind::Bin {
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
        let hit = self.wiring.solids[self.layout.site_at(a)].iter().find(|solid| {
            &*solid.name != "ground" && segment_hits(solid.inverse * a, solid.inverse * b, solid.half)
        });
        match hit {
            Some(solid) => Err(NoRoute::Blocked(solid.name.clone())),
            None => Ok(Path { chute: false, length }),
        }
    }

    fn wire_obstacles(&mut self) {
        let nodes = &self.wiring.nodes;
        let reach: Vec<Bounds> = nodes
            .iter()
            .map(|node| match node.driver.and_then(|driver| nodes[driver].drive.as_ref()) {
                Some(drive) => drive.sweep(node),
                None => Bounds::around(node.base.origin, Vec3::ONE * node.half.length()),
            })
            .collect();
        for at in 0..nodes.len() {
            let Some(mut drive) = self.wiring.nodes[at].drive.take() else { continue };
            let sweeps: Vec<Bounds> =
                drive.members.iter().map(|&m| drive.sweep(&self.wiring.nodes[m])).collect();
            let in_the_way = |bounds: &Bounds| sweeps.iter().any(|sweep| sweep.near(bounds));
            let solids = self.wiring.solids.iter().enumerate();
            drive.near_solids = solids
                .flat_map(|(site, solids)| {
                    solids.iter().enumerate().map(move |(i, solid)| ((site, i), solid))
                })
                .filter(|(_, solid)| in_the_way(&solid.bounds))
                .map(|(key, _)| key)
                .collect();
            drive.near_parts = (0..reach.len())
                .filter(|&other| other != at && in_the_way(&reach[other]) && !drive.members.contains(&other))
                .collect();
            self.wiring.nodes[at].drive = Some(drive);
        }
    }

    /// What the load would hit if its driver moved to this progress.
    pub(crate) fn jam(&self, drive: &Drive, progress: f64) -> Option<Blocker> {
        let shift = drive.motion(progress);
        drive.members.iter().find_map(|&member| {
            let node = &self.wiring.nodes[member];
            let pose = shift * node.base;
            let bounds = Bounds::around(pose.origin, Vec3::ONE * node.half.length());
            let site = self.layout.site_at(pose.origin);
            let solid = drive.near_solids.iter().filter(|(at, _)| *at == site).find_map(|&(_, i)| {
                let solid = &self.wiring.solids[site][i];
                let hit = solid.bounds.near(&bounds) && overlap(&pose, node.half, &solid.pose, solid.half);
                hit.then(|| Blocker::Ground(solid.name.clone()))
            });
            solid.or_else(|| {
                let part =
                    drive.near_parts.iter().find(|&&at| self.wiring.touches(at, &pose, node.half, &bounds));
                part.map(|&at| Blocker::Part(self.part_at(at).kind))
            })
        })
    }
}
