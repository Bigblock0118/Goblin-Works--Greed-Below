//! Smooth land that can be dug anywhere. Why it works this way: docs/decisions/004-dig-anywhere.md.
//!
//! The land is a grid of distances to its surface, one every half metre, negative inside.
//! Untouched land comes from the map. Only changed chunks are saved and sent.
//! Everything that changes the land uses whole numbers or plain arithmetic, so every computer
//! gets exactly the same land from the same digs.
mod ahead;
mod dig;
mod map;
mod mesh;
mod patch;
mod valley;

pub use ahead::stop as stop_making_ahead;
pub use dig::{Done, Tool};
pub use map::{Block, EARTH, GRASS, GRAVEL, Map, ROCK};
pub use mesh::Mesh;
pub use patch::Patch;
pub use valley::{Footprint, SHEER, Trail, Valley, ValleyBounds, Way};

use std::{
    cell::RefCell,
    collections::{BTreeMap, BTreeSet, HashMap},
    sync::Arc,
};

/// Distance between samples, in metres.
pub const STEP: f32 = 0.5;
/// Samples along one side of a chunk.
pub const SIDE: i32 = 16;
/// Stored steps per metre. A sample holds up to a metre either way.
const FINE: f32 = 127.0;

pub type Cell = [i32; 3];
pub type Point = [f32; 3];
pub(crate) type Samples = Arc<[i8]>;

pub(crate) fn pack(metres: f32) -> i8 {
    (metres * FINE).round().clamp(-127.0, 127.0) as i8
}

pub(crate) fn chunk_of(at: Cell) -> Cell {
    at.map(|v| v.div_euclid(SIDE))
}

pub(crate) fn slot(at: Cell) -> usize {
    let [x, y, z] = at.map(|v| v.rem_euclid(SIDE) as usize);
    (z * SIDE as usize + y) * SIDE as usize + x
}

/// Copying it is cheap: chunks are shared until one copy changes them.
#[derive(Clone, Debug, Default)]
pub struct Land {
    map: Arc<Map>,
    changed: BTreeMap<Cell, Samples>,
}

/// Land that remembers the chunks it has looked up, so it is much quicker to ask again.
pub struct Gauge<'a> {
    land: &'a Land,
    /// The last one asked for, and all of them.
    chunks: RefCell<(Option<(Cell, Option<Samples>)>, HashMap<Cell, Option<Samples>>)>,
}

impl Gauge<'_> {
    /// Exactly what `Land::distance` says.
    pub fn distance(&self, at: Point) -> f32 {
        self.land.measured(at, |chunk| {
            let (last, all) = &mut *self.chunks.borrow_mut();
            if let Some((cell, values)) = last
                && *cell == chunk
            {
                return values.clone();
            }
            let values = all.entry(chunk).or_insert_with(|| self.land.chunk(chunk)).clone();
            *last = Some((chunk, values.clone()));
            values
        })
    }
}

impl Land {
    pub fn new(map: Arc<Map>) -> Land {
        Land { map, changed: BTreeMap::new() }
    }

    pub fn map(&self) -> &Map {
        &self.map
    }

    /// Dominant soil kind at `at`: `GRASS` (0), `ROCK` (1), `GRAVEL` (2), or `EARTH` (3).
    pub fn soil_at(&self, at: Point) -> usize {
        let before = f32::from(self.map.raw(at.map(|v| (v / STEP).floor() as i32))) / FINE;
        let kinds = self.map.kinds(at, before);
        let mut best = 0;
        for i in 1..4 {
            if kinds[i] > kinds[best] {
                best = i;
            }
        }
        best
    }

    fn chunk(&self, chunk: Cell) -> Option<Samples> {
        self.changed.get(&chunk).cloned().or_else(|| self.map.chunk(chunk))
    }

    pub(crate) fn raw(&self, at: Cell) -> i8 {
        self.chunk(chunk_of(at)).map_or_else(|| self.map.raw(at), |values| values[slot(at)])
    }

    pub(crate) fn set(&mut self, at: Cell, value: i8) {
        let chunk = chunk_of(at);
        if !self.changed.contains_key(&chunk) {
            let Some(values) = self.map.chunk(chunk) else { return };
            self.changed.insert(chunk, values);
        }
        Arc::make_mut(self.changed.get_mut(&chunk).unwrap())[slot(at)] = value;
    }

    /// Metres to the surface, up to one. Negative inside.
    pub fn distance(&self, at: Point) -> f32 {
        self.measured(at, |chunk| self.chunk(chunk))
    }

    /// The same, given a way to look chunks up.
    fn measured(&self, at: Point, look_up: impl Fn(Cell) -> Option<Samples>) -> f32 {
        let grid = at.map(|v| v / STEP);
        let base = grid.map(|v| v.floor() as i32);
        let t: Point = std::array::from_fn(|i| grid[i] - base[i] as f32);
        let corner = |i: i32| [base[0] + (i & 1), base[1] + (i >> 1 & 1), base[2] + (i >> 2)];
        // Nearly always all eight samples are in one chunk, which is then looked up only once.
        let chunk = chunk_of(base);
        let one = base.iter().all(|v| v.rem_euclid(SIDE) < SIDE - 1);
        let values = if one { look_up(chunk) } else { None };
        let raw = |at: Cell| look_up(chunk_of(at)).map_or_else(|| self.map.raw(at), |values| values[slot(at)]);
        let v: [f32; 8] = std::array::from_fn(|i| {
            let at = corner(i as i32);
            f32::from(values.as_ref().map_or_else(|| raw(at), |values| values[slot(at)]))
        });
        let mix = |a: f32, b: f32, t: f32| a + (b - a) * t;
        let level = |i: usize| mix(mix(v[i], v[i + 1], t[0]), mix(v[i + 2], v[i + 3], t[0]), t[1]);
        mix(level(0), level(4), t[2]) / FINE
    }

    /// For measuring the same piece of land many times over, as a search does.
    pub fn gauge(&self) -> Gauge<'_> {
        Gauge { land: self, chunks: RefCell::default() }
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

    /// Whether a straight line goes through the land.
    pub fn crosses(&self, from: Point, to: Point) -> bool {
        let along: Point = std::array::from_fn(|i| to[i] - from[i]);
        let length = along.iter().map(|v| v * v).sum::<f32>().sqrt();
        let mut at = 0.0;
        while at < length {
            let away = self.distance(std::array::from_fn(|i| from[i] + along[i] * (at / length)));
            if away < 0.0 {
                return true;
            }
            at += away.max(0.05);
        }
        self.distance(to) < 0.0
    }

    pub fn changed(&self) -> impl Iterator<Item = &Cell> {
        self.changed.keys()
    }

    /// The same number on two computers means the same land, the untouched part included.
    pub fn checksum(&self) -> u64 {
        let mut sum = self.map.checksum();
        for (chunk, values) in &self.changed {
            for &coord in chunk {
                for b in coord.to_le_bytes() {
                    sum = (sum ^ u64::from(b)).wrapping_mul(0x100_0000_01b3);
                }
            }
            for &value in values.iter() {
                sum = (sum ^ u64::from(value as u8)).wrapping_mul(0x100_0000_01b3);
            }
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

    /// Returns the chunks whose surface needs making again. A damaged save changes nothing.
    pub fn restore(&mut self, save: &[u8]) -> Option<Vec<Cell>> {
        let size = 12 + SIDE.pow(3) as usize;
        if !save.len().is_multiple_of(size) {
            return None;
        }
        let mut read = BTreeMap::new();
        for entry in save.chunks_exact(size) {
            let chunk: Cell =
                std::array::from_fn(|i| i32::from_le_bytes(entry[i * 4..i * 4 + 4].try_into().unwrap()));
            self.map.chunk(chunk)?;
            read.insert(chunk, entry[12..].iter().map(|&v| v as i8).collect());
        }
        let old = std::mem::replace(&mut self.changed, read);
        let mut again = BTreeSet::new();
        for chunk in old.keys().chain(self.changed.keys()) {
            if old.get(chunk) != self.changed.get(chunk) {
                // Neighbours read this chunk's edge.
                for i in 0..27 {
                    again.insert([chunk[0] + i % 3 - 1, chunk[1] + i / 3 % 3 - 1, chunk[2] + i / 9 - 1]);
                }
            }
        }
        Some(again.into_iter().collect())
    }
}

#[cfg(test)]
mod tests;
