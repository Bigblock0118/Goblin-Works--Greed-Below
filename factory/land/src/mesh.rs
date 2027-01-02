//! Turns samples into a surface.
use crate::{Cell, Land, Point, SIDE, STEP, Samples, slot};

/// Samples along one side, with one before the chunk and one after it.
const N: usize = SIDE as usize + 2;

#[derive(Debug, Default)]
pub struct Mesh {
    pub points: Vec<Point>,
    pub normals: Vec<Point>,
    /// How much turf, rock, gravel and soil shows at each point.
    pub kinds: Vec<[f32; 4]>,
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
    /// The surface of one chunk, in metres. Chunks meet without gaps.
    pub fn surface(&self, chunk: Cell) -> Mesh {
        let first = chunk.map(|v| v * SIDE - 1);
        let mut out = Mesh::default();
        let mut field = [0i8; N * N * N];
        // Look each of the 27 chunks up only once.
        let around: Vec<Option<Samples>> = (0..27)
            .map(|i| self.chunk([chunk[0] + i % 3 - 1, chunk[1] + i / 3 % 3 - 1, chunk[2] + i / 9 - 1]))
            .collect();
        for (i, value) in field.iter_mut().enumerate() {
            let at: Cell = std::array::from_fn(|a| first[a] + [i % N, i / N % N, i / (N * N)][a] as i32);
            let near = crate::chunk_of(at);
            let which: Cell = std::array::from_fn(|a| near[a] - chunk[a] + 1);
            let values = &around[(which[2] * 9 + which[1] * 3 + which[0]) as usize];
            *value = values.as_ref().map_or_else(|| self.raw(at), |values| values[slot(at)]);
        }
        if field.iter().all(|v| *v < 0) || field.iter().all(|v| *v >= 0) {
            return out;
        }
        let colors = self.map.colors(chunk);
        let at = |x: usize, y: usize, z: usize| (z * N + y) * N + x;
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
                    // Whole numbers first, so that neighbours get exactly the same point.
                    let point: Point =
                        std::array::from_fn(|i| (first[i] + base[i] as i32) as f32 * STEP + t[i] * STEP);
                    let before = f32::from(
                        self.map
                            .raw(std::array::from_fn(|i| first[i] + base[i] as i32 + i32::from(t[i] > 0.5))),
                    );
                    out.kinds.push(colors.kinds(point, before / 127.0));
                    out.points.push(point);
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
        out.tidy()
    }
}

impl Mesh {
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
                out.kinds.push(self.kinds[i]);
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
