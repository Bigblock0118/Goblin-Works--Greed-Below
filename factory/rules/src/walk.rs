//! How goblins get about: what they can stand on, what is in their way, and a route
//! between two places over the ground, what was built and up ladders.
use crate::{
    maths::{Pose, Vec3, vec3},
    parts::{Id, Kind},
    world::World,
};
use std::collections::{BinaryHeap, HashMap};

/// The grid a route is searched on, in metres.
const CELL: f32 = 0.5;
/// The highest edge a goblin walks up without a ladder, and the deepest it hops down.
const STEP_UP: f32 = 0.55;
pub(crate) const DROP: f32 = 1.6;
/// Half the width of a goblin, and how tall one stands.
const RADIUS: f32 = 0.22;
const HEIGHT: f32 = 1.3;
/// How far a search goes before it gives up, in places looked at.
const LIMIT: usize = 6000;
/// Things that are filed by where they are, this many metres to a side.
const BUCKET: f32 = 4.0;

struct Shape {
    pose: Pose,
    inverse: Pose,
    half: Vec3,
    stairs: bool,
}

impl Shape {
    /// The bottom and top of this where the upright line through (x, z) meets it.
    fn column(&self, x: f32, z: f32, grow: f32) -> Option<(f32, f32)> {
        let o = self.pose.origin;
        let half = self.half;
        let local = self.inverse * vec3(x, o.y, z);
        if self.stairs {
            if local.x.abs() > half.x + grow || local.z.abs() > half.z + grow {
                return None;
            }
            // The treads climb from the +z end to the -z end.
            let up = ((half.z - 0.16 - local.z) / (2.0 * half.z - 0.32)).clamp(0.0, 1.0);
            return Some((o.y - half.y, o.y - half.y + 0.25 + up * (2.0 * half.y - 0.25)));
        }
        let along = self.inverse.basis * Vec3::UP;
        let (mut low, mut high) = (f32::MIN, f32::MAX);
        for (at, way, half) in
            [(local.x, along.x, half.x + grow), (local.y, along.y, half.y), (local.z, along.z, half.z + grow)]
        {
            if way.abs() < 1e-5 {
                if at.abs() > half {
                    return None;
                }
                continue;
            }
            let (a, b) = ((-half - at) / way, (half - at) / way);
            low = low.max(a.min(b));
            high = high.min(a.max(b));
        }
        (low < high).then_some((o.y + low, o.y + high))
    }
}

/// One place on a route, and how a goblin gets to it.
#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) enum Gait {
    Walk,
    /// The bottom or top of a ladder, walked to before climbing it.
    Ladder,
    /// On the ladder, with nothing underfoot.
    Climb,
}

/// The way a worker is following, and when to think again.
pub(crate) struct Trip {
    pub target: Id,
    pub revision: i64,
    pub points: Vec<(Vec3, Gait)>,
    pub next: usize,
    /// Seconds until it looks again, after finding no way.
    pub retry: f64,
}

#[derive(Clone, Copy)]
struct Ladder {
    x: f32,
    z: f32,
    bottom: f32,
    top: f32,
}

/// Everything a goblin can bump into or climb, as it stands now.
pub(crate) struct Ground<'a> {
    world: &'a World,
    shapes: Vec<Shape>,
    filed: HashMap<(i32, i32), Vec<usize>>,
    ladders: Vec<Ladder>,
}

fn bucket(x: f32, z: f32) -> (i32, i32) {
    ((x / BUCKET).floor() as i32, (z / BUCKET).floor() as i32)
}

impl<'a> Ground<'a> {
    pub(crate) fn new(world: &'a World) -> Ground<'a> {
        let mut ground = Ground { world, shapes: Vec::new(), filed: HashMap::new(), ladders: Vec::new() };
        for site in &world.layout.sites {
            for solid in &site.solids {
                ground.add(solid.pose, solid.half, false);
            }
        }
        for (at, machine) in world.save.machines.iter().enumerate() {
            let kind = machine.part.kind;
            let pose = world.wiring.nodes[at].pose;
            let half = machine.part.size() * 0.5;
            match kind {
                Kind::Ladder => ground.ladders.push(Ladder {
                    x: pose.origin.x,
                    z: pose.origin.z,
                    bottom: pose.origin.y - half.y,
                    top: pose.origin.y + half.y,
                }),
                // Small enough to step around without looking.
                Kind::Torch | Kind::Lever => {}
                _ => ground.add(pose, half, kind == Kind::Stairs),
            }
        }
        ground
    }

    fn add(&mut self, pose: Pose, half: Vec3, stairs: bool) {
        let columns = pose.basis.columns();
        let reach = |axis: fn(Vec3) -> f32| {
            axis(columns[0]).abs() * half.x
                + axis(columns[1]).abs() * half.y
                + axis(columns[2]).abs() * half.z
        };
        let (rx, rz) = (reach(|v| v.x) + RADIUS, reach(|v| v.z) + RADIUS);
        let low = bucket(pose.origin.x - rx, pose.origin.z - rz);
        let high = bucket(pose.origin.x + rx, pose.origin.z + rz);
        let index = self.shapes.len();
        for x in low.0..=high.0 {
            for z in low.1..=high.1 {
                self.filed.entry((x, z)).or_default().push(index);
            }
        }
        self.shapes.push(Shape { pose, inverse: pose.inverse(), half, stairs });
    }

    fn near(&self, x: f32, z: f32) -> impl Iterator<Item = &Shape> {
        self.filed.get(&bucket(x, z)).into_iter().flatten().map(|&at| &self.shapes[at])
    }

    fn solid_land(&self, x: f32, y: f32, z: f32) -> f32 {
        self.world.land.distance([x, y, z])
    }

    /// The height of what a goblin at `y` would stand on at (x, z): the highest surface no
    /// more than a step up and at most `deep` below. None if it is a wall or a long way down.
    pub(crate) fn floor(&self, x: f32, y: f32, z: f32, deep: f32) -> Option<f32> {
        let top = y + STEP_UP;
        let bottom = y - deep;
        let mut best = None::<f32>;
        for shape in self.near(x, z) {
            if let Some((_, surface)) = shape.column(x, z, 0.05) {
                if surface <= top && surface >= bottom && best.is_none_or(|b| surface > b) {
                    best = Some(surface);
                }
            }
        }
        // Down through the air to the land, if that is higher than anything built.
        if self.solid_land(x, top, z) >= 0.0 {
            let stop = best.unwrap_or(bottom);
            let mut at = top;
            while at > stop {
                let next = (at - (self.solid_land(x, at, z) * 0.6).max(0.08)).max(stop);
                if self.solid_land(x, next, z) < 0.0 {
                    let (mut air, mut rock) = (at, next);
                    for _ in 0..6 {
                        let middle = (air + rock) * 0.5;
                        if self.solid_land(x, middle, z) < 0.0 { rock = middle } else { air = middle }
                    }
                    return Some(air);
                }
                at = next;
            }
        } else {
            return None;
        }
        best
    }

    /// Whether there is room for a goblin standing at this height.
    fn clear(&self, x: f32, y: f32, z: f32) -> bool {
        if [0.75, 1.15].iter().any(|up| self.solid_land(x, y + up, z) < 0.18) {
            return false;
        }
        !self.near(x, z).any(|shape| {
            shape.column(x, z, RADIUS).is_some_and(|(low, high)| low < y + HEIGHT && high > y + STEP_UP)
        })
    }

    /// Where a goblin ends up walking straight from one place to another, if it can.
    fn walk(&self, from: Vec3, to: Vec3) -> Option<f32> {
        let flat = vec3(to.x - from.x, 0.0, to.z - from.z);
        let steps = (flat.length() / (CELL * 0.5)).ceil().max(1.0) as i32;
        let mut y = from.y;
        for i in 1..=steps {
            let t = i as f32 / steps as f32;
            let (x, z) = (from.x + flat.x * t, from.z + flat.z * t);
            let next = self.floor(x, y, z, STEP_UP)?;
            if !self.clear(x, next, z) {
                return None;
            }
            y = next;
        }
        Some(y)
    }

    /// The places to walk through from `from` until `there` says the goblin has arrived.
    /// `toward` steers the search. Two places one above the other are a climb.
    pub(crate) fn route(
        &self,
        from: Vec3,
        toward: Vec3,
        there: impl Fn(Vec3) -> bool,
    ) -> Option<Vec<(Vec3, Gait)>> {
        struct Node {
            at: Vec3,
            cost: f32,
            came: usize,
            /// The ladder's foot and head, if it was climbed to get here.
            climbed: Option<[Vec3; 2]>,
        }
        let key = |at: Vec3| {
            ((at.x / CELL).round() as i32, (at.z / CELL).round() as i32, (at.y / CELL).round() as i32)
        };
        let guess = |at: Vec3| vec3(toward.x - at.x, 0.0, toward.z - at.z).length();
        let mut nodes = vec![Node { at: from, cost: 0.0, came: 0, climbed: None }];
        let mut best = HashMap::from([(key(from), 0usize)]);
        // Costs in millimetres, so that they sort.
        let rank = |cost: f32| std::cmp::Reverse((cost * 1000.0) as i64);
        let mut open = BinaryHeap::from([(rank(guess(from)), 0usize)]);
        let mut looked = 0;
        while let Some((_, at)) = open.pop() {
            let here = nodes[at].at;
            let cost = nodes[at].cost;
            if best.get(&key(here)) != Some(&at) {
                continue;
            }
            if there(here) {
                let mut points = Vec::new();
                let mut back = at;
                while back != 0 {
                    let node = &nodes[back];
                    let how = if node.climbed.is_some() { Gait::Climb } else { Gait::Walk };
                    points.push((node.at, how));
                    if let Some([foot, head]) = node.climbed {
                        points.push((head, Gait::Climb));
                        points.push((foot, Gait::Ladder));
                    }
                    back = node.came;
                }
                points.reverse();
                return Some(self.straighten(from, &points));
            }
            looked += 1;
            if looked > LIMIT {
                break;
            }
            let mut next: Vec<(Vec3, f32, Option<[Vec3; 2]>)> = Vec::with_capacity(10);
            let (cx, cz, _) = key(here);
            for (dx, dz) in [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)] {
                let (x, z) = ((cx + dx) as f32 * CELL, (cz + dz) as f32 * CELL);
                let Some(y) = self.floor(x, here.y, z, DROP) else { continue };
                if !self.clear(x, y, z) {
                    continue;
                }
                let middle = ((here.x + x) * 0.5, (here.z + z) * 0.5);
                if !self.clear(middle.0, here.y.max(y), middle.1) {
                    continue;
                }
                let to = vec3(x, y, z);
                let flat = vec3(x - here.x, 0.0, z - here.z).length();
                next.push((to, flat + (y - here.y).abs(), None));
            }
            for ladder in &self.ladders {
                if vec3(here.x - ladder.x, 0.0, here.z - ladder.z).length() > 0.9 {
                    continue;
                }
                let up = (here.y - ladder.bottom).abs() <= 0.7;
                let end = if up { ladder.top } else { ladder.bottom };
                if !up && (here.y - ladder.top).abs() > 0.7 {
                    continue;
                }
                let foot = vec3(ladder.x, here.y, ladder.z);
                let (lx, lz) = ((ladder.x / CELL).round() as i32, (ladder.z / CELL).round() as i32);
                for dx in -2..=2 {
                    for dz in -2..=2 {
                        let (x, z) = ((lx + dx) as f32 * CELL, (lz + dz) as f32 * CELL);
                        let Some(y) = self.floor(x, end, z, 0.7) else { continue };
                        if !self.clear(x, y, z) {
                            continue;
                        }
                        let head = vec3(ladder.x, y, ladder.z);
                        let off = vec3(x - ladder.x, 0.0, z - ladder.z).length();
                        let climb = (y - here.y).abs() * 1.5 + off + 0.5;
                        next.push((vec3(x, y, z), climb, Some([foot, head])));
                    }
                }
            }
            for (to, step, climbed) in next {
                let total = cost + step;
                if best.get(&key(to)).is_some_and(|&old| nodes[old].cost <= total) {
                    continue;
                }
                best.insert(key(to), nodes.len());
                open.push((rank(total + guess(to)), nodes.len()));
                nodes.push(Node { at: to, cost: total, came: at, climbed });
            }
        }
        None
    }

    /// Cuts the corners off a route wherever a goblin can walk straight there. Points on a
    /// ladder are all kept.
    fn straighten(&self, from: Vec3, points: &[(Vec3, Gait)]) -> Vec<(Vec3, Gait)> {
        let mut out = Vec::new();
        let mut anchor = from;
        let mut i = 0;
        while i < points.len() {
            let mut far = i;
            while points[far].1 == Gait::Walk && far + 1 < points.len() && points[far + 1].1 == Gait::Walk {
                let to = points[far + 1].0;
                let level = self.walk(anchor, to).is_some_and(|y| (y - to.y).abs() < 0.2);
                if !level {
                    break;
                }
                far += 1;
            }
            anchor = points[far].0;
            out.push(points[far]);
            i = far + 1;
        }
        out
    }
}

impl World {
    /// What a goblin at `at` stands on, or None if there is nothing for a long way down.
    pub fn floor_under(&self, at: Vec3) -> Option<f32> {
        Ground::new(self).floor(at.x, at.y, at.z, 60.0)
    }

    /// The places to walk through from one spot to within `near` metres of another. Empty
    /// if there is no way there.
    pub fn walk_route(&self, from: Vec3, to: Vec3, near: f32) -> Vec<Vec3> {
        let arrived =
            |at: Vec3| vec3(to.x - at.x, 0.0, to.z - at.z).length() <= near && (to.y - at.y).abs() <= 1.0;
        let route = Ground::new(self).route(from, to, arrived).unwrap_or_default();
        route.into_iter().map(|(at, _)| at).collect()
    }
}
