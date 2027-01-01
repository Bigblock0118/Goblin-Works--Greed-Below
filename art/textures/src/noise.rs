//! Noise that wraps, so every texture tiles without a seam. `u` and `v` run 0 to 1
//! across the tile, and frequencies are whole numbers of repeats.

fn hash(x: i32, y: i32, seed: u32) -> u32 {
    let mut h = (x as u32).wrapping_mul(0x9E37_79B1)
        ^ (y as u32).wrapping_mul(0x85EB_CA77)
        ^ seed.wrapping_mul(0xC2B2_AE3D);
    h = (h ^ (h >> 15)).wrapping_mul(0x2C1B_3C6D);
    h = (h ^ (h >> 12)).wrapping_mul(0x297A_2D39);
    h ^ (h >> 15)
}

/// A steady random number from 0 to 1 for a cell.
pub fn rand(x: i32, y: i32, seed: u32) -> f32 {
    (hash(x, y, seed) >> 8) as f32 / 16_777_216.0
}

pub fn smooth(from: f32, to: f32, x: f32) -> f32 {
    let t = ((x - from) / (to - from)).clamp(0.0, 1.0);
    t * t * (3.0 - 2.0 * t)
}

/// Gradient noise, about -1 to 1. `fu` and `fv` may differ to stretch it.
pub fn noise(u: f32, v: f32, fu: i32, fv: i32, seed: u32) -> f32 {
    let (x, y) = (u * fu as f32, v * fv as f32);
    let (ix, iy) = (x.floor(), y.floor());
    let (fx, fy) = (x - ix, y - iy);
    let corner = |dx: i32, dy: i32| {
        let angle = rand((ix as i32 + dx).rem_euclid(fu), (iy as i32 + dy).rem_euclid(fv), seed)
            * std::f32::consts::TAU;
        angle.cos() * (fx - dx as f32) + angle.sin() * (fy - dy as f32)
    };
    let fade = |t: f32| t * t * t * (t * (t * 6.0 - 15.0) + 10.0);
    let (sx, sy) = (fade(fx), fade(fy));
    let top = corner(0, 0) + (corner(1, 0) - corner(0, 0)) * sx;
    let low = corner(0, 1) + (corner(1, 1) - corner(0, 1)) * sx;
    (top + (low - top) * sy) * 1.5
}

/// Layers of noise, each twice as fine and half as strong.
pub fn fbm(u: f32, v: f32, fu: i32, fv: i32, octaves: u32, seed: u32) -> f32 {
    let (mut sum, mut gain, mut total) = (0.0, 1.0, 0.0);
    for i in 0..octaves {
        sum += noise(u, v, fu << i, fv << i, seed + i) * gain;
        total += gain;
        gain *= 0.5;
    }
    sum / total
}

pub struct Cell {
    /// Distance to the nearest point, in cells.
    pub near: f32,
    /// How far the nearest edge between cells is. 0 on the edge.
    pub edge: f32,
    /// A steady random number for this cell.
    pub id: f32,
    /// Offset from the cell's point, in cells.
    pub dx: f32,
    pub dy: f32,
}

/// Scattered cells, for stones, clumps, dents and cracks.
pub fn cells(u: f32, v: f32, fu: i32, fv: i32, jitter: f32, seed: u32) -> Cell {
    let (x, y) = (u * fu as f32, v * fv as f32);
    let (ix, iy) = (x.floor() as i32, y.floor() as i32);
    let mut best = Cell { near: 9.0, edge: 9.0, id: 0.0, dx: 0.0, dy: 0.0 };
    let mut second = 9.0;
    for cy in iy - 2..=iy + 2 {
        for cx in ix - 2..=ix + 2 {
            let (wx, wy) = (cx.rem_euclid(fu), cy.rem_euclid(fv));
            let px = cx as f32 + 0.5 + (rand(wx, wy, seed) - 0.5) * jitter;
            let py = cy as f32 + 0.5 + (rand(wx, wy, seed + 1) - 0.5) * jitter;
            let (dx, dy) = (x - px, y - py);
            let d = dx.hypot(dy);
            if d < best.near {
                second = best.near;
                best = Cell { near: d, edge: 0.0, id: rand(wx, wy, seed + 2), dx, dy };
            } else if d < second {
                second = d;
            }
        }
    }
    best.edge = second - best.near;
    best
}

/// Leaning flats that melt into each other, as on hammered metal or hewn wood. About -0.5 to 0.5.
/// A higher `sharp` gives crisper edges between them.
pub fn flats(u: f32, v: f32, fu: i32, fv: i32, sharp: f32, seed: u32) -> f32 {
    let (x, y) = (u * fu as f32, v * fv as f32);
    let (ix, iy) = (x.floor() as i32, y.floor() as i32);
    let (mut sum, mut total) = (0.0, 0.0);
    for cy in iy - 1..=iy + 1 {
        for cx in ix - 1..=ix + 1 {
            let (wx, wy) = (cx.rem_euclid(fu), cy.rem_euclid(fv));
            let dx = x - cx as f32 - rand(wx, wy, seed);
            let dy = y - cy as f32 - rand(wx, wy, seed + 1);
            let turn = rand(wx, wy, seed + 2) * std::f32::consts::TAU;
            let weight = (-(dx * dx + dy * dy) * sharp).exp();
            sum +=
                weight * ((dx * turn.cos() + dy * turn.sin()) * 0.5 + (rand(wx, wy, seed + 3) - 0.5) * 0.6);
            total += weight;
        }
    }
    sum / total.max(1e-6)
}
