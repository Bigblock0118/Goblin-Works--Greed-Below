//! The untouched land: blocks placed by the map, weathered into natural ground and rock.
//!
//! Every computer must get exactly the same land, so use only plain arithmetic and `sqrt` here.
//! `exp`, `sin` and the like differ a little between Windows and Linux.
use crate::{Cell, Point, SIDE, STEP, Samples, pack, slot};
use std::collections::HashMap;

/// How far weathering wears the surface away.
const ROUGH: f32 = 0.3;
/// How deep the bays in a rock face go.
const BAY: f32 = 0.8;
/// How far each site's land reaches from its middle, in chunks.
const REACH: [i32; 2] = [4, 2];
/// How far from the middle players can dig, and how deep, in metres.
const DIG_SIDE: f32 = 27.0;
const DIG_DEEP: f32 = 15.0;

pub const GRASS: usize = 0;
pub const ROCK: usize = 1;
pub const GRAVEL: usize = 2;
pub const EARTH: usize = 3;

/// A solid piece of the map, upright and in world metres. Let pieces overlap well: where two
/// only touch, weathering opens a crack between them.
#[derive(Clone, Debug, PartialEq)]
pub struct Block {
    pub at: Point,
    pub half: Point,
    /// `GRASS`, `ROCK`, `GRAVEL` or `EARTH`.
    pub kind: usize,
    /// How strongly it weathers, 0 to 1.
    pub rough: f32,
    /// How round its edges are, in metres.
    pub round: f32,
}

impl Block {
    /// Distance from the block's surface, negative inside.
    fn distance(&self, p: Point) -> f32 {
        let q: Point = std::array::from_fn(|i| (p[i] - self.at[i]).abs() - self.half[i] + self.round);
        let outside = q.map(|x| x.max(0.0));
        let corner = outside.iter().map(|v| v * v).sum::<f32>().sqrt();
        corner + q[0].max(q[1]).max(q[2]).min(0.0) - self.round
    }

    fn below_top(&self, p: Point) -> f32 {
        self.at[1] + self.half[1] - p[1]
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

/// How much a block counts at a distance from it.
fn nearness(away: f32) -> f32 {
    if away >= 0.9 {
        return 0.0;
    }
    let near = 1.0 / (1.0 + 4.0 * away.max(0.0));
    near * near * near
}

/// The untouched land of every site.
#[derive(Debug, Default)]
pub struct Map {
    blocks: Vec<Block>,
    /// The middle of each site, in samples.
    middles: Vec<Cell>,
    chunks: HashMap<Cell, Samples>,
}

impl Map {
    /// Site middles must be a whole number of chunks from the origin.
    pub fn new(blocks: Vec<Block>, middles: &[Point]) -> Map {
        let middles: Vec<Cell> = middles.iter().map(|m| m.map(|v| (v / STEP).round() as i32)).collect();
        let mut map = Map { blocks, middles, chunks: HashMap::new() };
        let wanted: Vec<Cell> = (0..map.middles.len()).flat_map(|site| map.site_chunks(site)).collect();
        let threads = std::thread::available_parallelism().map_or(4, |n| n.get());
        let made: Vec<(Cell, Samples)> = std::thread::scope(|scope| {
            let share = wanted.len().div_ceil(threads).max(1);
            let work = |part: &[Cell]| part.iter().map(|&c| (c, map.make(c))).collect::<Vec<_>>();
            let parts: Vec<_> = wanted.chunks(share).map(|part| scope.spawn(move || work(part))).collect();
            parts.into_iter().flat_map(|part| part.join().unwrap()).collect()
        });
        map.chunks.extend(made);
        map
    }

    pub fn is_made_of(&self, blocks: &[Block], middles: &[Point]) -> bool {
        let same = |a: &Cell, b: &Point| *a == b.map(|v| (v / STEP).round() as i32);
        self.blocks == blocks
            && self.middles.len() == middles.len()
            && self.middles.iter().zip(middles).all(|(a, b)| same(a, b))
    }

    pub fn sites(&self) -> usize {
        self.middles.len()
    }

    pub fn site_chunks(&self, site: usize) -> Vec<Cell> {
        let [x, y, z] = self.middles[site].map(|v| v.div_euclid(SIDE));
        let [side, tall] = REACH;
        let mut out = Vec::new();
        for dx in -side..side {
            for dy in -tall..tall {
                out.extend((-side..side).map(|dz| [x + dx, y + dy, z + dz]));
            }
        }
        out
    }

    fn make(&self, chunk: Cell) -> Samples {
        let corner = chunk.map(|v| v * SIDE);
        (0..SIDE.pow(3))
            .map(|i| {
                let at = [corner[0] + i % SIDE, corner[1] + i / SIDE % SIDE, corner[2] + i / (SIDE * SIDE)];
                pack(self.shape(at.map(|v| v as f32 * STEP)))
            })
            .collect()
    }

    pub(crate) fn chunk(&self, chunk: Cell) -> Option<&Samples> {
        self.chunks.get(&chunk)
    }

    pub(crate) fn raw(&self, at: Cell) -> i8 {
        match self.chunks.get(&crate::chunk_of(at)) {
            Some(values) => values[slot(at)],
            None if at[1] >= 0 => 127,
            None => -127,
        }
    }

    /// The edges and the bottom of each site can't be dug.
    pub(crate) fn locked(&self, at: Cell) -> bool {
        !self.middles.iter().any(|middle| {
            let off: Point = std::array::from_fn(|i| (at[i] - middle[i]) as f32 * STEP);
            off[0].abs() <= DIG_SIDE && off[2].abs() <= DIG_SIDE && off[1].abs() <= DIG_DEEP
        })
    }

    /// Roughly how far the untouched surface is. Weathering only wears rock away, so nothing
    /// sticks out of the blocks.
    fn shape(&self, p: Point) -> f32 {
        let mut near = 9.0f32;
        let (mut rough, mut deep, mut total) = (0.0, 0.0, 1e-6);
        for block in &self.blocks {
            let away = block.distance(p);
            near = near.min(away);
            let share = nearness(away);
            let below = block.below_top(p);
            // Tops stay nearly level, so that what is built on them sits flat.
            let side = (below / 0.6).clamp(0.0, 1.0);
            rough += block.rough * share * (0.12 + 0.88 * side * side);
            if block.kind == ROCK {
                deep += BAY * block.rough * share * (below / 2.5).clamp(0.0, 1.0);
            }
            total += share;
        }
        if near.abs() < (ROUGH + BAY) * 2.0 {
            near += (1.0 - weather(p)) * ROUGH * 0.5 * (rough / total) + bays(p) * deep / total;
        }
        near
    }

    /// How much of each kind there is at a point of the surface, dug or not.
    pub(crate) fn kinds(&self, p: Point, untouched: f32) -> [f32; 4] {
        let mut kinds = [0.0; 4];
        if untouched > 0.3 {
            return [0.0, 0.0, 0.5, 0.5]; // Heaped up by players.
        }
        for block in &self.blocks {
            let share = nearness(block.distance(p));
            let share = share * share;
            if block.kind != GRASS {
                kinds[block.kind] += share;
                continue;
            }
            // Turf, then soil, then rock.
            let below = block.below_top(p);
            let turf = ((0.35 - below) / 0.2).clamp(0.0, 1.0);
            let rock = ((below - 1.6) / 1.0).clamp(0.0, 1.0);
            kinds[GRASS] += share * turf;
            kinds[ROCK] += share * rock;
            kinds[EARTH] += share * (1.0 - turf - rock);
        }
        let sum = kinds.iter().sum::<f32>();
        if sum < 1e-6 { [0.0, 1.0, 0.0, 0.0] } else { kinds.map(|k| k / sum) }
    }
}
