//! Turns samples into a surface.
use crate::{Cell, Land, Point, SIDE, STEP};

/// Samples along one side, with one before the chunk and one after it.
const N: usize = SIDE as usize + 2;

#[derive(Debug, Default)]
pub struct Mesh {
    pub points: Vec<Point>,
    pub normals: Vec<Point>,
    pub triangles: Vec<i32>,
}

fn cross(a: Point, b: Point) -> Point {
    [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
}

/// The value at a place between eight samples, and how it changes along each axis.
fn blend(corner: &[f32; 8], t: Point) -> (f32, Point) {
    let mut value = 0.0;
    let mut lean = [0.0; 3];
    for (i, v) in corner.iter().enumerate() {
        let share: Point = std::array::from_fn(|a| if i >> a & 1 == 1 { t[a] } else { 1.0 - t[a] });
        value += v * share[0] * share[1] * share[2];
        for a in 0..3 {
            let side = if i >> a & 1 == 1 { 1.0 } else { -1.0 };
            lean[a] += v * side * share[(a + 1) % 3] * share[(a + 2) % 3];
        }
    }
    (value, lean)
}

impl Land {
    /// The surface of one chunk, in metres. `far` doubles the size of the chunk and of its
    /// triangles that many times. Chunks of one size meet without gaps.
    pub fn surface(&self, chunk: Cell, far: u32) -> Mesh {
        let scale = 1 << far;
        let first = chunk.map(|v| (v * SIDE - 1) * scale);
        let mut out = Mesh::default();
        let reach = SIDE * scale + scale;
        let [low, high] = self.map.band().map(|v| v / STEP);
        let whole = (first[1] as f32) > high || ((first[1] + reach) as f32) < low;
        if whole && self.changed.is_empty() {
            return out;
        }
        let mut field = [0i8; N * N * N];
        for (i, value) in field.iter_mut().enumerate() {
            let at = [i % N, i / N % N, i / (N * N)];
            *value = self.raw(std::array::from_fn(|a| first[a] + at[a] as i32 * scale));
        }
        let at = |x: usize, y: usize, z: usize| (z * N + y) * N + x;
        let size = STEP * scale as f32;
        let mut ids = [-1i32; N * N * N];
        for z in 0..N - 1 {
            for y in 0..N - 1 {
                for x in 0..N - 1 {
                    let corner: [f32; 8] = std::array::from_fn(|i| {
                        f32::from(field[at(x + (i & 1), y + (i >> 1 & 1), z + (i >> 2))])
                    });
                    let inside = corner.iter().filter(|v| **v < 0.0).count();
                    if inside == 0 || inside == 8 {
                        continue;
                    }
                    let mut sum = [0.0; 3];
                    let mut slope = [0.0; 3];
                    let mut count = 0.0;
                    for a in 0..8usize {
                        for axis in 0..3 {
                            let b = a | 1 << axis;
                            if b == a {
                                continue;
                            }
                            slope[axis] += corner[b] - corner[a];
                            if (corner[a] < 0.0) == (corner[b] < 0.0) {
                                continue;
                            }
                            let t = corner[a] / (corner[a] - corner[b]);
                            for (i, part) in sum.iter_mut().enumerate() {
                                *part += (a >> i & 1) as f32 + if i == axis { t } else { 0.0 };
                            }
                            count += 1.0;
                        }
                    }
                    // The middle of the crossings, then moved onto the surface that `distance` describes,
                    // so that what you walk on is what machines are checked against.
                    let mut t: Point = sum.map(|v| v / count);
                    for _ in 0..3 {
                        let (value, lean) = blend(&corner, t);
                        let steep = lean.iter().map(|v| v * v).sum::<f32>();
                        if steep > 1.0 {
                            t = std::array::from_fn(|i| (t[i] - value * lean[i] / steep).clamp(0.0, 1.0));
                        }
                    }
                    let base = [x, y, z];
                    ids[at(x, y, z)] = out.points.len() as i32;
                    out.points.push(std::array::from_fn(|i| {
                        // Whole numbers first, so that neighbours get exactly the same point.
                        (first[i] + base[i] as i32 * scale) as f32 * STEP + t[i] * size
                    }));
                    let long = slope.iter().map(|v| v * v).sum::<f32>().sqrt().max(1e-6);
                    out.normals.push(slope.map(|v| v / long));
                }
            }
        }
        let around = [[1, 0, 0], [0, 1, 0], [0, 0, 1]];
        for z in 1..N - 1 {
            for y in 1..N - 1 {
                for x in 1..N - 1 {
                    let solid = field[at(x, y, z)] < 0;
                    for (axis, d) in around.iter().enumerate() {
                        if solid == (field[at(x + d[0], y + d[1], z + d[2])] < 0) {
                            continue;
                        }
                        let (b, c) = (around[(axis + 1) % 3], around[(axis + 2) % 3]);
                        let id = |u: usize, v: usize| {
                            ids[at(x - b[0] * u - c[0] * v, y - b[1] * u - c[1] * v, z - b[2] * u - c[2] * v)]
                        };
                        let quad = [id(1, 1), id(0, 1), id(0, 0), id(1, 0)];
                        // Godot draws the side where the corners run clockwise.
                        let order = if solid { [0, 2, 1, 0, 3, 2] } else { [0, 1, 2, 0, 2, 3] };
                        out.triangles.extend(order.map(|i| quad[i]));
                    }
                }
            }
        }
        if far > 0 {
            out.skirt(size);
        }
        out.tidy()
    }
}

impl Mesh {
    /// Hangs a strip below the open edges, which hides the gap beside finer land.
    fn skirt(&mut self, depth: f32) {
        let mut edges = std::collections::HashMap::new();
        for t in self.triangles.chunks(3) {
            for (a, b) in [(t[0], t[1]), (t[1], t[2]), (t[2], t[0])] {
                if edges.remove(&(b, a)).is_none() {
                    edges.insert((a, b), ());
                }
            }
        }
        let mut edges: Vec<_> = edges.into_keys().collect();
        edges.sort_unstable();
        for (a, b) in edges {
            let low = self.points.len() as i32;
            for i in [a, b] {
                let (p, n) = (self.points[i as usize], self.normals[i as usize]);
                self.points.push(std::array::from_fn(|k| p[k] - n[k] * depth));
                self.normals.push(n);
            }
            self.triangles.extend([b, a, low, b, low, low + 1]);
        }
    }

    /// Drops points that no triangle uses.
    fn tidy(self) -> Mesh {
        let mut to = vec![-1; self.points.len()];
        let mut out = Mesh::default();
        for &i in &self.triangles {
            let i = i as usize;
            if to[i] < 0 {
                to[i] = out.points.len() as i32;
                out.points.push(self.points[i]);
                out.normals.push(self.normals[i]);
            }
            out.triangles.push(to[i]);
        }
        out
    }

    /// Three corners for each triangle, for collision. Slivers are left out.
    pub fn faces(&self) -> Vec<Point> {
        let mut out = Vec::with_capacity(self.triangles.len());
        for t in self.triangles.chunks(3) {
            let [a, b, c]: [Point; 3] = std::array::from_fn(|i| self.points[t[i] as usize]);
            let side = |p: Point| -> Point { std::array::from_fn(|i| p[i] - a[i]) };
            if cross(side(b), side(c)).iter().map(|v| v * v).sum::<f32>() > 1e-10 {
                out.extend([a, b, c]);
            }
        }
        out
    }
}
