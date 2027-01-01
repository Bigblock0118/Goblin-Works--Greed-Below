//! Turns the map's plain blocks into natural-looking land.
//!
//! The rules and collision keep using the blocks. This only makes the surface you see:
//! blocks melt into each other, and weathering is added close to them.

/// Half the farthest the surface strays from the blocks, in metres.
pub const ROUGH: f32 = 0.3;
/// How deep the bays in a rock face go.
const BAY: f32 = 0.8;
/// How far apart blocks still blend together.
const BLEND: f32 = 0.35;

pub type Point = [f32; 3];

/// A solid block. `turn` holds its three axes as rows.
#[derive(Clone, Debug)]
pub struct Block {
    pub at: Point,
    pub half: Point,
    pub turn: [Point; 3],
    /// What it is made of, 0 to 3. Passed through to the surface for painting.
    pub kind: usize,
    /// How strongly it weathers, 0 to 1.
    pub rough: f32,
    /// One of a grid of equal blocks, such as soil that players dig. These merge into one rounded mound.
    pub grid: bool,
}

#[derive(Clone, Debug, Default)]
pub struct Surface {
    pub points: Vec<Point>,
    pub normals: Vec<Point>,
    /// How much of each kind shows at each point.
    pub kinds: Vec<[f32; 4]>,
    pub triangles: Vec<i32>,
}

fn dot(a: Point, b: Point) -> f32 {
    a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}

impl Block {
    /// Distance from the block's surface, negative inside.
    fn distance(&self, p: Point) -> f32 {
        let d = [p[0] - self.at[0], p[1] - self.at[1], p[2] - self.at[2]];
        let q: [f32; 3] = std::array::from_fn(|i| dot(d, self.turn[i]).abs() - self.half[i]);
        let outside = q.map(|x| x.max(0.0));
        dot(outside, outside).sqrt() + q[0].max(q[1]).max(q[2]).min(0.0)
    }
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
    let t: [f32; 3] = std::array::from_fn(|i| {
        let f = p[i] - base[i];
        f * f * (3.0 - 2.0 * f)
    });
    let mix = |a: f32, b: f32, t: f32| a + (b - a) * t;
    let row = |dy, dz| mix(hash(x, y + dy, z + dz), hash(x + 1, y + dy, z + dz), t[0]);
    mix(mix(row(0, 0), row(1, 0), t[1]), mix(row(0, 1), row(1, 1), t[1]), t[2]) * 2.0 - 1.0
}

/// Great bites out of a rock face, 0 to 1.
fn bays(p: Point) -> f32 {
    let n = noise([p[0] * 0.13 + 7.0, p[1] * 0.1, p[2] * 0.13])
        + noise([p[0] * 0.31, p[1] * 0.23 + 3.0, p[2] * 0.31]) * 0.5;
    (n * 0.6 + 0.45).clamp(0.0, 1.0)
}

/// Weathering from -1 to 1: level beds and upright cracks, as in a quarry face, and lumps.
fn weather(p: Point) -> f32 {
    let bend = noise([p[0] * 0.3, p[1] * 0.3, p[2] * 0.3]);
    let bed = noise([p[0] * 0.25, p[1] * 1.3 + bend, p[2] * 0.25]);
    // Flat-faced steps: real rock breaks along planes.
    let step = (bed * 2.5).round() / 2.5;
    let crack = 1.0 - noise([p[0] * 0.9 + bend, p[1] * 0.22, p[2] * 0.9]).abs() * 4.0;
    let lump =
        noise(p.map(|v| v * 0.75)) * 0.5 + noise(p.map(|v| v * 1.9)) * 0.3 + noise(p.map(|v| v * 4.3)) * 0.15;
    (step * 0.45 + bed * 0.15 + lump * 0.55 - crack.max(0.0) * 0.35).clamp(-1.0, 1.0)
}

/// The land's distance and what it is made of at a point.
fn sample(blocks: &[Block], p: Point) -> (f32, [f32; 4]) {
    let mut near = f32::MAX;
    let mut rough = 0.0;
    let mut deep = 0.0;
    let mut total = 1e-6;
    let mut kinds = [0.0; 4];
    // Grid blocks count by how much of each lies around the point: half means the surface.
    let mut filled = 0.0;
    for block in blocks.iter().filter(|block| block.grid) {
        let away: [f32; 3] = std::array::from_fn(|i| (p[i] - block.at[i]).abs() / (block.half[i] * 2.0));
        let share: f32 = away.iter().map(|a| (1.0 - a).max(0.0)).product();
        filled += share;
        kinds[block.kind] += share;
        rough += block.rough * share;
        total += share;
        near = (0.5 - filled) * block.half[0] * 2.0;
    }
    for block in blocks.iter().filter(|block| !block.grid) {
        let d = block.distance(p);
        let h = (BLEND - (near - d).abs()).max(0.0) / BLEND;
        near = near.min(d) - h * h * BLEND * 0.25;
        let weight = (-(d.max(0.0)) * 6.0).exp() * if d < 0.9 { 1.0 } else { 0.0 };
        // Tops stay nearly level, so that what is built on them sits flat.
        let below = ((block.at[1] + block.half[1] - p[1]) / 0.6).clamp(0.0, 1.0);
        rough += block.rough * weight * (0.12 + 0.88 * below * below);
        if block.kind == 1 {
            let under = ((block.at[1] + block.half[1] - p[1]) / 2.5).clamp(0.0, 1.0);
            deep += BAY * block.rough * weight * under;
        }
        kinds[block.kind] += weight * weight;
        total += weight;
    }
    if near.abs() < ROUGH * 2.0 + BAY {
        // Mostly worn away, so that rock seldom bulges into what stands beside it.
        near -= (weather(p) - 0.5) * ROUGH * (rough / total);
        near += bays(p) * deep / total;
    }
    let sum: f32 = kinds.iter().sum::<f32>().max(1e-6);
    (near, kinds.map(|k| k / sum))
}

/// The surface of the land between two corners, measured every `step` metres.
pub fn surface(blocks: &[Block], from: Point, to: Point, step: f32) -> Surface {
    let size: [usize; 3] = std::array::from_fn(|i| ((to[i] - from[i]) / step).ceil() as usize + 1);
    let [nx, ny, nz] = size;
    let at = |x: usize, y: usize, z: usize| (z * ny + y) * nx + x;
    let place = |x: usize, y: usize, z: usize| {
        [from[0] + x as f32 * step, from[1] + y as f32 * step, from[2] + z as f32 * step]
    };
    let mut field = vec![0.0f32; nx * ny * nz];
    let threads = std::thread::available_parallelism().map_or(4, |n| n.get()).min(nz);
    let share = nz.div_ceil(threads) * nx * ny;
    std::thread::scope(|scope| {
        for (part, slice) in field.chunks_mut(share).enumerate() {
            let place = &place;
            scope.spawn(move || {
                for (i, value) in slice.iter_mut().enumerate() {
                    let i = part * share + i;
                    *value = sample(blocks, place(i % nx, i / nx % ny, i / (nx * ny))).0;
                }
            });
        }
    });

    // One point in every cell that the surface passes through, pulled to the middle of its crossings.
    let mut out = Surface::default();
    let mut ids = vec![-1i32; field.len()];
    for z in 0..nz - 1 {
        for y in 0..ny - 1 {
            for x in 0..nx - 1 {
                let corner = |i: usize| field[at(x + (i & 1), y + (i >> 1 & 1), z + (i >> 2))];
                let inside = (0..8).filter(|&i| corner(i) < 0.0).count();
                if inside == 0 || inside == 8 {
                    continue;
                }
                let mut sum = [0.0; 3];
                let mut count = 0.0;
                for a in 0..8usize {
                    for axis in 0..3 {
                        let b = a | 1 << axis;
                        if b == a || (corner(a) < 0.0) == (corner(b) < 0.0) {
                            continue;
                        }
                        let t = corner(a) / (corner(a) - corner(b));
                        for (i, part) in sum.iter_mut().enumerate() {
                            *part += (a >> i & 1) as f32 + if i == axis { t } else { 0.0 };
                        }
                        count += 1.0;
                    }
                }
                let base = place(x, y, z);
                let point: Point = std::array::from_fn(|i| base[i] + sum[i] / count * step);
                ids[at(x, y, z)] = out.points.len() as i32;
                out.points.push(point);
                out.kinds.push(sample(blocks, point).1);
            }
        }
    }
    for z in 0..nz - 1 {
        for y in 0..ny - 1 {
            for x in 0..nx - 1 {
                let solid = field[at(x, y, z)] < 0.0;
                let around = [(1, 0, 0), (0, 1, 0), (0, 0, 1)];
                for (axis, &(dx, dy, dz)) in around.iter().enumerate() {
                    if solid == (field[at(x + dx, y + dy, z + dz)] < 0.0) {
                        continue;
                    }
                    let (b, c) = (around[(axis + 1) % 3], around[(axis + 2) % 3]);
                    if [(x, b.0 + c.0), (y, b.1 + c.1), (z, b.2 + c.2)].iter().any(|&(v, d)| v < d) {
                        continue;
                    }
                    let id = |ub: usize, uc: usize| {
                        ids[at(x - b.0 * ub - c.0 * uc, y - b.1 * ub - c.1 * uc, z - b.2 * ub - c.2 * uc)]
                    };
                    let quad = [id(1, 1), id(0, 1), id(0, 0), id(1, 0)];
                    if quad.contains(&-1) {
                        continue;
                    }
                    // Godot draws the side where the corners run clockwise.
                    let order = if solid { [0, 2, 1, 0, 3, 2] } else { [0, 1, 2, 0, 2, 3] };
                    out.triangles.extend(order.map(|i| quad[i]));
                }
            }
        }
    }
    out.normals = normals(&out);
    out
}

fn normals(surface: &Surface) -> Vec<Point> {
    let mut sums = vec![[0.0f32; 3]; surface.points.len()];
    for t in surface.triangles.chunks(3) {
        let [a, b, c]: [Point; 3] = std::array::from_fn(|i| surface.points[t[i] as usize]);
        let (u, v) = ([b[0] - a[0], b[1] - a[1], b[2] - a[2]], [c[0] - a[0], c[1] - a[1], c[2] - a[2]]);
        let n = [v[1] * u[2] - v[2] * u[1], v[2] * u[0] - v[0] * u[2], v[0] * u[1] - v[1] * u[0]];
        for &i in t {
            for axis in 0..3 {
                sums[i as usize][axis] += n[axis];
            }
        }
    }
    sums.into_iter().map(|n| n.map(|v| v / dot(n, n).sqrt().max(1e-9))).collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn block(half: Point, rough: f32) -> Block {
        Block {
            at: [0.0; 3],
            half,
            turn: [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]],
            kind: 1,
            rough,
            grid: false,
        }
    }

    #[test]
    fn stays_close_to_the_block_and_faces_outward() {
        let made = surface(&[block([2.0, 1.0, 2.0], 1.0)], [-3.0, -2.0, -3.0], [3.0, 2.0, 3.0], 0.25);
        assert!(made.points.len() > 500);
        let plain = block([2.0, 1.0, 2.0], 0.0);
        for (point, normal) in made.points.iter().zip(&made.normals) {
            assert!(plain.distance(*point).abs() < ROUGH * 1.5 + BAY + 0.25, "{point:?}");
            assert!(normal.iter().all(|v| v.is_finite()));
        }
        let outward = made.points.iter().zip(&made.normals).filter(|(p, n)| dot(**p, **n) > 0.0).count();
        assert!(outward * 10 > made.points.len() * 9, "{outward} of {}", made.points.len());
    }

    #[test]
    fn a_grid_has_no_gaps_inside() {
        let cell = |x| Block { at: [x as f32, 0.0, 0.0], kind: 3, grid: true, ..block([0.5; 3], 1.0) };
        let blocks: Vec<Block> = (0..3).map(cell).collect();
        for i in 0..20 {
            assert!(sample(&blocks, [i as f32 * 0.1, 0.0, 0.0]).0 < 0.0);
        }
    }

    #[test]
    fn closes_without_holes() {
        let made = surface(&[block([1.0; 3], 1.0)], [-2.0; 3], [2.0; 3], 0.25);
        let mut edges = std::collections::HashMap::new();
        for t in made.triangles.chunks(3) {
            for (a, b) in [(t[0], t[1]), (t[1], t[2]), (t[2], t[0])] {
                *edges.entry((a, b)).or_insert(0) += 1;
                *edges.entry((b, a)).or_insert(0) -= 1;
            }
        }
        assert!(edges.values().all(|&count| count == 0));
    }
}
