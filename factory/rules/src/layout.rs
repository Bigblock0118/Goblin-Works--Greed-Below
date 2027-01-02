//! The fixed map: sites, cliffs, land and where ore is found.
//! The game supplies it, so a new map needs no change to the rules.
use crate::maths::{Bounds, Pose, Vec3, vec3};
pub use factory_land::Block;
use std::sync::Arc;

/// A solid box that was built, not grown: a ledge, a ramp, a bench.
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

#[derive(Clone, Debug)]
pub struct Site {
    pub name: String,
    pub origin: Vec3,
    pub solids: Vec<Solid>,
}

#[derive(Clone, Debug, Default)]
pub struct Layout {
    /// Sites stand in a row along x, this far apart.
    pub spacing: f64,
    pub sites: Vec<Site>,
    /// The ground and cliffs of every site, in world metres.
    pub land: Vec<Block>,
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

    /// True if `at` is inside the quarry ore zone or within reach of the Camp Exposed Iron Vein.
    pub fn can_mine_vein(&self, at: Vec3) -> bool {
        if self.has_ore(at) {
            return true;
        }
        if let Some(yard_idx) = self.site_named("yard") {
            let vein = self.sites[yard_idx].origin + vec3(19.6, 0.5, -9.5);
            return (at - vein).length() <= 3.5;
        }
        false
    }

    /// True if `at` is inside an authored moving water channel (stream or waterfall).
    pub fn has_water(&self, at: Vec3) -> bool {
        let sidx = self.site_at(at);
        let Some(site) = self.sites.get(sidx) else { return false };
        let local = at - site.origin;
        match site.name.as_str() {
            "quarry" => {
                (-25.5..=-15.5).contains(&local.x)
                    && (-36.0..=36.0).contains(&local.z)
                    && (-3.0..=13.5).contains(&local.y)
            }
            "yard" => {
                (14.0..=23.5).contains(&local.x)
                    && (-26.5..=-15.0).contains(&local.z)
                    && (-2.5..=3.0).contains(&local.y)
            }
            _ => false,
        }
    }
}
