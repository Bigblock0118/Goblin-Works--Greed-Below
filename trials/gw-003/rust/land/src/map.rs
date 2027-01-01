//! Stand-ins for the hand-made map.
use crate::{Cell, Point, SIDE, STEP};

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Map {
    /// 64 x 32 x 64 m: a floor at 0 m and a 12 m cliff at the back.
    Quarry,
    /// 1 km of hills.
    Hills,
}

fn hash(x: i32, y: i32, z: i32) -> f32 {
    let mut h = (x as u32).wrapping_mul(0x9E37_79B1)
        ^ (y as u32).wrapping_mul(0x85EB_CA77)
        ^ (z as u32).wrapping_mul(0xC2B2_AE3D);
    h = (h ^ (h >> 15)).wrapping_mul(0x2C1B_3C6D);
    h = (h ^ (h >> 12)).wrapping_mul(0x297A_2D39);
    ((h ^ (h >> 15)) >> 8) as f32 / 16_777_216.0
}

/// Smooth noise from -1 to 1.
fn noise(p: Point) -> f32 {
    let base = p.map(f32::floor);
    let [x, y, z] = base.map(|v| v as i32);
    let t: Point = std::array::from_fn(|i| {
        let f = p[i] - base[i];
        f * f * (3.0 - 2.0 * f)
    });
    let mix = |a: f32, b: f32, t: f32| a + (b - a) * t;
    let row = |dy, dz| mix(hash(x, y + dy, z + dz), hash(x + 1, y + dy, z + dz), t[0]);
    mix(mix(row(0, 0), row(1, 0), t[1]), mix(row(0, 1), row(1, 1), t[1]), t[2]) * 2.0 - 1.0
}

impl Map {
    /// The first and last chunk along each axis, the last one not included.
    pub fn chunks(self) -> [Cell; 2] {
        match self {
            Map::Quarry => [[-4, -2, -4], [4, 2, 4]],
            Map::Hills => [[-64, -4, -64], [64, 8, 64]],
        }
    }

    /// The outermost metre and the bottom can't be dug. The top is open.
    pub fn locked(self, at: Cell) -> bool {
        let [from, to] = self.chunks().map(|c| c.map(|v| v * SIDE));
        at[1] >= to[1] || (0..3).any(|i| at[i] < from[i] + 2 || i != 1 && at[i] >= to[i] - 2)
    }

    /// Metres to the surface of the untouched land, roughly. Negative inside.
    pub fn distance(self, at: Point) -> f32 {
        let [x, y, z] = at;
        match self {
            Map::Quarry => {
                let floor = y - noise([x * 0.12, 0.0, z * 0.12]) * 0.15;
                if floor > 14.0 {
                    return floor - 12.5;
                }
                let bays = noise([x * 0.13, y * 0.1, z * 0.13]) * 1.6;
                let beds = noise([x * 0.3, y * 0.9, z * 0.3]) * 0.35;
                let face = z + 10.0 + bays + beds;
                let top = y - 12.0 - noise([x * 0.15, 5.0, z * 0.15]) * 0.25;
                floor.min(face.max(top) * 0.85)
            }
            Map::Hills => {
                let wide = noise([x * 0.008, 0.0, z * 0.008]) * 24.0 + noise([x * 0.03, 3.0, z * 0.03]) * 7.0;
                let small = y - 12.0 - wide;
                if small.abs() > 4.0 {
                    return small;
                }
                (small + noise(at.map(|v| v * 0.16)) * 1.6 + noise(at.map(|v| v * 0.5)) * 0.4) * 0.7
            }
        }
    }

    /// The lowest and highest the surface can be, so that empty sky and solid rock can be skipped.
    pub fn band(self) -> [f32; 2] {
        match self {
            Map::Quarry => [-1.0, 13.0],
            Map::Hills => [-22.0 - STEP, 46.0 + STEP],
        }
    }
}
