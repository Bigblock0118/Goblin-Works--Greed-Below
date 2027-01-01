//! Smooth land that can be dug anywhere.
//!
//! The land is a grid of distances to its surface, one every half metre, negative inside.
//! Untouched land is worked out from the map. Only changed chunks are stored, saved and sent.
//! Everything that changes the land uses whole numbers or plain arithmetic, so every computer
//! gets exactly the same land from the same digs.
mod dig;
mod map;
mod mesh;

pub use dig::{Done, Tool};
pub use map::Map;
pub use mesh::Mesh;

use std::collections::{BTreeMap, HashMap};

/// Distance between samples, in metres.
pub const STEP: f32 = 0.5;
/// Samples along one side of a chunk.
pub const SIDE: i32 = 16;
/// Stored steps per metre. A sample holds up to a metre either way.
const FINE: f32 = 127.0;

pub type Cell = [i32; 3];
pub type Point = [f32; 3];
type Chunk = Box<[i8]>;

pub(crate) fn pack(metres: f32) -> i8 {
    (metres * FINE).round().clamp(-127.0, 127.0) as i8
}

fn chunk_of(at: Cell) -> Cell {
    at.map(|v| v.div_euclid(SIDE))
}

fn slot(at: Cell) -> usize {
    let [x, y, z] = at.map(|v| v.rem_euclid(SIDE) as usize);
    (z * SIDE as usize + y) * SIDE as usize + x
}

pub struct Land {
    pub map: Map,
    changed: BTreeMap<Cell, Chunk>,
    /// Untouched chunks already worked out.
    plain: HashMap<Cell, Chunk>,
}

impl Land {
    pub fn new(map: Map) -> Land {
        Land { map, changed: BTreeMap::new(), plain: HashMap::new() }
    }

    fn fresh(&self, chunk: Cell) -> Chunk {
        let corner = chunk.map(|v| v * SIDE);
        (0..SIDE.pow(3))
            .map(|i| {
                let at = [corner[0] + i % SIDE, corner[1] + i / SIDE % SIDE, corner[2] + i / (SIDE * SIDE)];
                pack(self.map.distance(at.map(|v| v as f32 * STEP)))
            })
            .collect()
    }

    /// Works out a chunk of untouched land ahead of time, so that reading it is quick.
    pub fn load(&mut self, chunk: Cell) {
        if !self.changed.contains_key(&chunk) && !self.plain.contains_key(&chunk) {
            let made = self.fresh(chunk);
            self.plain.insert(chunk, made);
        }
    }

    pub fn unload(&mut self, chunk: Cell) {
        self.plain.remove(&chunk);
    }

    pub(crate) fn raw(&self, at: Cell) -> i8 {
        let chunk = chunk_of(at);
        match self.changed.get(&chunk).or_else(|| self.plain.get(&chunk)) {
            Some(values) => values[slot(at)],
            None => pack(self.map.distance(at.map(|v| v as f32 * STEP))),
        }
    }

    pub(crate) fn set(&mut self, at: Cell, value: i8) {
        let chunk = chunk_of(at);
        if !self.changed.contains_key(&chunk) {
            let values = self.plain.remove(&chunk).unwrap_or_else(|| self.fresh(chunk));
            self.changed.insert(chunk, values);
        }
        self.changed.get_mut(&chunk).unwrap()[slot(at)] = value;
    }

    /// Metres to the surface, up to one. Negative inside.
    pub fn distance(&self, at: Point) -> f32 {
        let grid = at.map(|v| v / STEP);
        let base = grid.map(|v| v.floor() as i32);
        let t: Point = std::array::from_fn(|i| grid[i] - base[i] as f32);
        let corner = |i: i32| [base[0] + (i & 1), base[1] + (i >> 1 & 1), base[2] + (i >> 2)];
        // Nearly always all eight samples are in one chunk, which is then looked up only once.
        let chunk = chunk_of(base);
        let one = base.iter().all(|v| v.rem_euclid(SIDE) < SIDE - 1);
        let values = self.changed.get(&chunk).or_else(|| self.plain.get(&chunk)).filter(|_| one);
        let v: [f32; 8] = std::array::from_fn(|i| {
            let at = corner(i as i32);
            f32::from(values.map_or_else(|| self.raw(at), |values| values[slot(at)]))
        });
        let mix = |a: f32, b: f32, t: f32| a + (b - a) * t;
        let level = |i: usize| mix(mix(v[i], v[i + 1], t[0]), mix(v[i + 2], v[i + 3], t[0]), t[1]);
        mix(level(0), level(4), t[2]) / FINE
    }

    /// Whether a turned box cuts into the land. `turn` holds the box's three axes.
    pub fn touches(&self, at: Point, turn: [Point; 3], half: Point) -> bool {
        let reach = half.iter().map(|v| v * v).sum::<f32>().sqrt();
        let away = self.distance(at);
        if away < 0.0 {
            return true;
        }
        let long = (0..3).max_by(|&a, &b| half[a].total_cmp(&half[b])).unwrap();
        if away > reach {
            return false;
        }
        if half[long] <= STEP {
            // Small enough to look at every quarter metre of it, corners included.
            let count = half.map(|v| (v * 2.0 / 0.25).ceil().max(1.0) as i32);
            return (0..=count[0]).any(|x| {
                (0..=count[1]).any(|y| {
                    (0..=count[2]).any(|z| {
                        let side: Point = std::array::from_fn(|a| {
                            half[a] * (2.0 * [x, y, z][a] as f32 / count[a] as f32 - 1.0)
                        });
                        let spot = |k: usize| at[k] + (0..3).map(|a| turn[a][k] * side[a]).sum::<f32>();
                        self.distance(std::array::from_fn(spot)) < 0.0
                    })
                })
            });
        }
        let mut part = half;
        part[long] *= 0.5;
        [-1.0, 1.0].iter().any(|side| {
            let middle = std::array::from_fn(|i| at[i] + turn[long][i] * part[long] * side);
            self.touches(middle, turn, part)
        })
    }

    /// How far down the ground is, or nothing if it is farther than `most`.
    pub fn ground_below(&self, from: Point, most: f32) -> Option<f32> {
        let mut down = 0.0;
        while down <= most {
            let away = self.distance([from[0], from[1] - down, from[2]]);
            if away <= 0.01 {
                return Some(down);
            }
            down += away.max(0.01);
        }
        None
    }

    pub fn changed(&self) -> impl Iterator<Item = &Cell> {
        self.changed.keys()
    }

    /// The same number on two computers means the same land.
    pub fn hash(&self) -> u64 {
        let mut sum = 0xcbf2_9ce4_8422_2325u64;
        for byte in self.save() {
            sum = (sum ^ u64::from(byte)).wrapping_mul(0x100_0000_01b3);
        }
        sum
    }

    /// Every changed chunk: where it is, then its samples. Compress it before storing or sending.
    pub fn save(&self) -> Vec<u8> {
        let mut out = Vec::with_capacity(self.changed.len() * (12 + 4096));
        for (chunk, values) in &self.changed {
            chunk.iter().for_each(|v| out.extend(v.to_le_bytes()));
            out.extend(values.iter().map(|&v| v as u8));
        }
        out
    }

    /// A damaged save changes nothing.
    pub fn restore(&mut self, save: &[u8]) -> bool {
        let size = 12 + SIDE.pow(3) as usize;
        if !save.len().is_multiple_of(size) {
            return false;
        }
        self.changed.clear();
        for entry in save.chunks_exact(size) {
            let chunk: Cell =
                std::array::from_fn(|i| i32::from_le_bytes(entry[i * 4..i * 4 + 4].try_into().unwrap()));
            self.plain.remove(&chunk);
            self.changed.insert(chunk, entry[12..].iter().map(|&v| v as i8).collect());
        }
        true
    }
}

#[cfg(test)]
mod tests;
