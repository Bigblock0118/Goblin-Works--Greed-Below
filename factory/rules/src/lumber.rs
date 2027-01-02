//! Lumberjack camps. The camp's own goblins plant a stand of quick-growing trees behind it, and fell
//! them one after another. The trees of the valley are left to the players: nothing here touches them.
//!
//! A camp needs no turning, only room. Each place in its stand that is kept clear adds an eighth of its
//! speed, and the trees grow back as fast as they are felled.
use crate::maths::{Basis, Pose, Vec3, overlap, vec3};
use crate::parts::{Id, Kind, Status};
use crate::world::World;
use std::collections::HashMap;
use std::f64::consts::PI;

/// How many trees a camp has with nothing in the way.
pub const STAND: usize = 8;
/// Timber in one tree. The great trees of the valley hold twice as much.
pub const TREE: i64 = 3;
/// Seconds from one felled tree to the next with the whole stand growing.
pub const FELLING: f64 = 15.0;
pub const NO_ROOM: &str = "no clear ground for its trees";

/// Each tree's place: degrees from straight behind the camp, and metres from its middle. The front is
/// left open for whatever takes the timber away.
const PLACES: [(f64, f32); STAND] =
    [(-118.0, 6.1), (-84.0, 7.3), (-51.0, 5.7), (-17.0, 7.0), (14.0, 5.4), (47.0, 7.2), (81.0, 5.8), (115.0, 6.9)];
/// How far the ground of a tree may lie over or under the foot of the camp.
const LEVEL: f32 = 2.5;
/// Half of the room that a trunk needs. Boughs may hang over what is built.
const TRUNK: Vec3 = Vec3 { x: 0.5, y: 1.9, z: 0.5 };
/// How near a belt may pass, and the trees of another camp.
const BY_BELT: f32 = 0.9;
const APART: f32 = 2.4;

/// Each camp's trees.
pub(crate) type Stands = HashMap<Id, Vec<Option<Vec3>>>;

impl World {
    /// Works out every camp's stand again. Call it after any change to the build or the land.
    pub(crate) fn wire_stands(&mut self) {
        let mut stands = Stands::new();
        for at in 0..self.save.machines.len() {
            if self.part_at(at).kind != Kind::LumberCamp {
                continue;
            }
            let stand = self.stand_around(&self.wiring.nodes[at].pose, &stands);
            stands.insert(self.save.machines[at].id, stand);
        }
        self.wiring.stands = stands;
    }

    /// Where a camp's trees stand, on the ground. A place that something is in the way of is `None`.
    pub fn camp_trees(&self, id: Id) -> &[Option<Vec3>] {
        self.wiring.stands.get(&id).map_or(&[], Vec::as_slice)
    }

    /// The same for a camp that would be built here.
    pub fn stand_at(&self, camp: &Pose) -> Vec<Option<Vec3>> {
        self.stand_around(camp, &self.wiring.stands)
    }

    /// How much of a camp's stand can grow, from 0 to 1.
    pub(crate) fn stand_share(&self, at: usize) -> f64 {
        let stand = self.camp_trees(self.save.machines[at].id);
        stand.iter().flatten().count() as f64 / STAND as f64
    }

    fn stand_around(&self, camp: &Pose, taken: &Stands) -> Vec<Option<Vec3>> {
        let foot = camp.origin.y - Kind::LumberCamp.size().y * 0.5;
        let place = |&(turn, far): &(f64, f32)| {
            let out = camp.basis * (Basis::turn(Vec3::UP, (turn * PI / 180.0) as f32) * vec3(0.0, 0.0, -far));
            let (x, z) = (camp.origin.x + out.x, camp.origin.z + out.z);
            let down = self.land.ground_below([x, foot + LEVEL, z], LEVEL * 2.0)?;
            let tree = vec3(x, foot + LEVEL - down, z);
            self.can_grow(tree, taken).then_some(tree)
        };
        PLACES.iter().map(place).collect()
    }

    /// Open sky, level dry ground, and nothing built there.
    fn can_grow(&self, tree: Vec3, taken: &Stands) -> bool {
        let Vec3 { x, y, z } = tree;
        // A pit dug from above is open. A cave is not, even if it is near the top.
        if self.land.ground_below([x, y + 30.0, z], 29.5).is_some() || self.layout.has_water(tree) {
            return false;
        }
        let sloped = [(0.8, 0.0), (-0.8, 0.0), (0.0, 0.8), (0.0, -0.8)]
            .iter()
            .any(|&(dx, dz)| self.land.ground_below([x + dx, y + 1.0, z + dz], 2.0).is_none());
        if sloped || taken.values().flatten().flatten().any(|other| other.distance_to(tree) < APART) {
            return false;
        }
        let trunk = Pose { basis: Basis::IDENTITY, origin: tree + Vec3::UP * (TRUNK.y + 0.15) };
        let solids = &self.wiring.solids[self.layout.site_at(tree)];
        if solids.iter().any(|solid| overlap(&trunk, TRUNK, &solid.pose, solid.half)) {
            return false;
        }
        !self.wiring.nodes.iter().any(|node| {
            let middle = trunk.origin;
            let crosses = |to: Option<usize>| {
                to.is_some_and(|to| {
                    let (a, b) = (node.pose.origin, self.wiring.nodes[to].pose.origin);
                    let (along, off) = (vec3(b.x - a.x, 0.0, b.z - a.z), vec3(middle.x - a.x, 0.0, middle.z - a.z));
                    let share = (off.dot(along) / along.dot(along).max(0.001)).clamp(0.0, 1.0);
                    let high = a.y + (b.y - a.y) * share;
                    (off - along * share).length() < BY_BELT && (high - middle.y).abs() < TRUNK.y + 0.5
                })
            };
            overlap(&trunk, TRUNK, &node.pose, node.half) || crosses(node.to) || crosses(node.alt) || crosses(node.from)
        })
    }

    /// One step of a camp's work.
    pub(crate) fn fell(&mut self, at: usize, delta: f64) -> Status {
        let share = self.stand_share(at);
        if share == 0.0 {
            Status::Says(NO_ROOM)
        } else if !self.has_shelf(at) {
            Status::Says("output full")
        } else {
            if self.job_done(at, delta * share, FELLING - 0.001) {
                self.shelve(at);
            }
            Status::Says("felling timber")
        }
    }
}
