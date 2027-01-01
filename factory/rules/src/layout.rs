//! The fixed map: sites, cliffs, diggable patches and where ore is found.
//! The game supplies it, so a new map needs no change to the rules.
use crate::maths::{Bounds, Pose, Vec3, vec3};
use std::sync::Arc;

pub type Cell = [i64; 3];

/// A solid box of ground, cliff or stone.
#[derive(Clone, Debug)]
pub struct Solid {
    pub pose: Pose,
    pub half: Vec3,
    pub name: Arc<str>,
    pub inverse: Pose,
    pub bounds: Bounds,
}

impl Solid {
    pub fn new(pose: Pose, half: Vec3, name: Arc<str>) -> Solid {
        let reach = vec3(
            pose.basis.0[0].abs().dot(half),
            pose.basis.0[1].abs().dot(half),
            pose.basis.0[2].abs().dot(half),
        );
        Solid { pose, half, name, inverse: pose.inverse(), bounds: Bounds::around(pose.origin, reach) }
    }
}

/// A diggable patch: local origin and size in 1 m cells. Fill may add two extra layers.
#[derive(Clone, Copy, Debug)]
pub struct Patch {
    pub origin: Vec3,
    pub size: Cell,
}

#[derive(Clone, Debug)]
pub struct Site {
    pub name: String,
    pub origin: Vec3,
    pub solids: Vec<Solid>,
    pub patch: Option<Patch>,
}

#[derive(Clone, Debug, Default)]
pub struct Layout {
    /// Sites stand in a row along x, this far apart.
    pub spacing: f64,
    pub sites: Vec<Site>,
    /// Where a miner finds ore: the site's index, then its floor area from corner to corner (x, z).
    pub ore_site: usize,
    pub ore_from: [f32; 2],
    pub ore_to: [f32; 2],
    pub webs: i64,
}

impl Layout {
    pub fn site_at(&self, at: Vec3) -> usize {
        let nearest = (f64::from(at.x) / self.spacing).round() as i64;
        nearest.clamp(0, self.sites.len() as i64 - 1) as usize
    }

    pub fn site_named(&self, name: &str) -> Option<usize> {
        self.sites.iter().position(|site| site.name == name)
    }

    pub fn has_ore(&self, at: Vec3) -> bool {
        let local = at - self.sites[self.ore_site].origin;
        local.x >= self.ore_from[0]
            && local.z >= self.ore_from[1]
            && local.x < self.ore_to[0]
            && local.z < self.ore_to[1]
            && f64::from(local.y) <= 1.5
    }
}
