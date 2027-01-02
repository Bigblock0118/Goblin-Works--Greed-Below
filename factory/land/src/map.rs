//! The untouched land: blocks placed by the map, weathered into natural ground and rock.
//!
//! Every computer must get exactly the same land, so use only plain arithmetic and `sqrt` here.
//! `exp`, `sin` and the like differ a little between Windows and Linux.
use crate::{
    Cell, Mesh, Point, SIDE, STEP, Samples, pack, slot,
    valley::{Nearby, Spot, Valley, ValleyBounds},
};
use std::{
    collections::HashMap,
    sync::{Arc, OnceLock, RwLock},
};

/// How far weathering wears the surface away.
const ROUGH: f32 = 0.3;
/// How deep the bays in a rock face go.
const BAY: f32 = 0.8;
/// How far each site's land reaches from its middle, in chunks.
const REACH: [i32; 2] = [4, 2];
/// How far from the middle players can dig, and how deep, in metres.
const DIG_SIDE: f32 = 27.0;
const DIG_DEEP: f32 = 15.0;

/// How many chunks away a cave's walls are kept. Its tunnels are long and straight.
const CAVE_SIGHT: i32 = 30;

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
    /// How far its upright sides wander in and out, in metres, so that they are not ruled lines.
    pub wander: f32,
    /// How far its rim is worn down in places, in metres. The dips run in from the edge for three
    /// times as far, and the top beyond them is level.
    pub brow: f32,
    /// How far its sides spread outwards with each metre down.
    pub lean: f32,
}

impl Block {
    /// Distance from the block's surface, negative inside.
    pub(crate) fn distance(&self, p: Point) -> f32 {
        self.distance_at(&Here::new(p))
    }

    fn distance_at(&self, here: &Here) -> f32 {
        let mut p = here.at;
        if self.wander > 0.0 && (0..3).all(|i| (p[i] - self.at[i]).abs() <= self.half[i] + self.wander + 9.0) {
            // Measured from elsewhere. Its height stays, so a level top is still level.
            let [x, z] = here.sway();
            p = [p[0] + x * self.wander, p[1], p[2] + z * self.wander];
        }
        if self.brow > 0.0 {
            let inside = (0..3).step_by(2).map(|i| self.half[i] - (p[i] - self.at[i]).abs());
            let inside = inside.fold(f32::MAX, f32::min).max(0.0) / (self.brow * 3.0);
            if inside < 1.0 {
                p[1] += self.brow * here.dip() * (1.0 - inside * inside);
            }
        }
        let mut q: Point = std::array::from_fn(|i| (p[i] - self.at[i]).abs() - self.half[i] + self.round);
        if self.lean > 0.0 {
            let spread = self.lean * self.below_top(p).clamp(0.0, self.half[1] * 2.0);
            // A leaning side is nearer than it is far along the level.
            let near = 1.0 / (1.0 + self.lean * self.lean).sqrt();
            for i in [0, 2] {
                q[i] = (q[i] - self.round - spread) * near + self.round;
            }
        }
        let outside = q.map(|x| x.max(0.0));
        let corner = outside.iter().map(|v| v * v).sum::<f32>().sqrt();
        corner + q[0].max(q[1]).max(q[2]).min(0.0) - self.round
    }

    /// Quick bounds, without any noise: how far along one axis it is at least, and at most.
    fn about(&self, p: Point) -> (f32, f32) {
        let q: Point = std::array::from_fn(|i| (p[i] - self.at[i]).abs() - self.half[i]);
        let side = q[0].max(q[2]);
        let spread = self.lean * self.below_top(p).clamp(0.0, self.half[1] * 2.0);
        let least = (side - self.wander - spread).max(q[1]);
        (least, (side + self.wander).max(q[1] + self.brow) + self.round)
    }

    /// The height of its top at a place, or `least` if that is higher.
    fn crown(&self, x: f32, z: f32, least: f32) -> f32 {
        let mut y = self.at[1] + self.half[1];
        let least = least.max(self.at[1] - self.half[1]);
        while y > least {
            let away = self.distance([x, y, z]);
            if away < 0.03 {
                return y;
            }
            y -= away.max(0.03);
        }
        least
    }

    /// How far its shape can reach past its box on the level.
    pub(crate) fn overhang(&self) -> f32 {
        self.wander + self.lean * self.half[1] * 2.0
    }

    /// Whether its top is not simply the top of its box.
    fn uneven(&self) -> bool {
        self.wander > 0.0 || self.brow > 0.0 || self.lean > 0.0
    }

    fn below_top(&self, p: Point) -> f32 {
        self.at[1] + self.half[1] - p[1]
    }
}

/// A place, and the noise there that many blocks share, worked out once and only if one asks.
struct Here {
    at: Point,
    sway: std::cell::Cell<Option<[f32; 2]>>,
    dip: std::cell::Cell<Option<f32>>,
}

impl Here {
    fn new(at: Point) -> Here {
        Here { at, sway: Default::default(), dip: Default::default() }
    }

    /// How far upright sides wander here, along x and z, from -1 to 1.
    fn sway(&self) -> [f32; 2] {
        let p = self.at;
        let sway = |by: f32| {
            noise([p[0] * 0.055 + by, p[1] * 0.03, p[2] * 0.055]) * 0.7
                + noise([p[0] * 0.17, p[1] * 0.09 + by, p[2] * 0.17]) * 0.3
        };
        let made = self.sway.get().unwrap_or_else(|| [sway(13.0), sway(57.0)]);
        self.sway.set(Some(made));
        made
    }

    /// How far down a worn rim lies here, 0 to 1: long dips, with notches in them.
    fn dip(&self) -> f32 {
        let [x, _, z] = self.at;
        let made = self.dip.get().unwrap_or_else(|| {
            let long = noise([x * 0.06, 91.0, z * 0.06]) * 0.75 + noise([x * 0.19, 93.0, z * 0.19]) * 0.35;
            (long * 0.9 + 0.42).clamp(0.0, 1.0)
        });
        self.dip.set(Some(made));
        made
    }
}

pub(crate) fn hash(x: i32, y: i32, z: i32) -> f32 {
    let mut h = (x as u32).wrapping_mul(0x9E37_79B1)
        ^ (y as u32).wrapping_mul(0x85EB_CA77)
        ^ (z as u32).wrapping_mul(0xC2B2_AE3D);
    h = (h ^ (h >> 15)).wrapping_mul(0x2C1B_3C6D);
    h = (h ^ (h >> 12)).wrapping_mul(0x297A_2D39);
    ((h ^ (h >> 15)) >> 8) as f32 / 16_777_216.0
}

/// Smooth noise from -1 to 1.
pub(crate) fn noise(p: Point) -> f32 {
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

/// Samples along one side of `Columns`, with one before the chunk and one after it.
const WIDE: usize = SIDE as usize + 2;

/// The valley's ground over one upright pile of chunks, worked out once for each column of samples.
#[derive(Debug)]
struct Columns {
    /// The ground, and how steep it is.
    spots: Vec<(Spot, f32)>,
    low: f32,
    high: f32,
}

impl Columns {
    fn new(valley: &Valley, x: i32, z: i32) -> Columns {
        // One more all round, to tell how steep the outermost are.
        let around = WIDE + 2;
        let first = [x * SIDE - 2, z * SIDE - 2];
        let spots: Vec<Spot> = (0..around * around)
            .map(|i| {
                let at = [first[0] + (i % around) as i32, first[1] + (i / around) as i32];
                valley.spot(at[0] as f32 * STEP, at[1] as f32 * STEP)
            })
            .collect();
        let high = |x: usize, z: usize| spots[z * around + x].height;
        let inner = (0..WIDE * WIDE).map(|i| {
            let (x, z) = (i % WIDE + 1, i / WIDE + 1);
            // Over two samples, which is a metre.
            let lean = [high(x + 1, z) - high(x - 1, z), high(x, z + 1) - high(x, z - 1)];
            (spots[z * around + x], (lean[0] * lean[0] + lean[1] * lean[1]).sqrt())
        });
        let heights = spots.iter().map(|s| s.height);
        Columns {
            spots: inner.collect(),
            low: heights.clone().fold(f32::MAX, f32::min),
            high: heights.fold(f32::MIN, f32::max),
        }
    }

    /// From one sample before the chunk to one after it.
    fn at(&self, x: usize, z: usize) -> (Spot, f32) {
        self.spots[z * WIDE + x]
    }
}

/// What colors the surface of one chunk, found once for all its points.
pub(crate) struct Colors<'a> {
    blocks: Vec<&'a Block>,
    ground: Option<(Arc<Columns>, Point)>,
    valley: Option<&'a Valley>,
}

impl Colors<'_> {
    pub fn kinds(&self, p: Point, untouched: f32) -> [f32; 4] {
        let ground = || match &self.ground {
            Some((columns, first)) => {
                let slot = |v: f32| (v / STEP).round().clamp(0.0, WIDE as f32 - 1.0) as usize;
                columns.at(slot(p[0] - first[0]), slot(p[2] - first[2]))
            }
            None => (Spot::default(), 0.0),
        };
        mixed(&self.blocks, self.valley.map(|valley| (valley, ground)), p, untouched)
    }
}

/// How much of each kind there is at a point of the surface, dug or not.
fn mixed(
    blocks: &[&Block],
    valley: Option<(&Valley, impl Fn() -> (Spot, f32))>,
    p: Point,
    untouched: f32,
) -> [f32; 4] {
    let mut kinds = [0.0; 4];
    if untouched > 0.3 {
        return [0.0, 0.0, 0.5, 0.5]; // Heaped up by players.
    }
    let here = Here::new(p);
    for block in blocks {
        if block.about(p).0 > 1.5 {
            continue;
        }
        let share = nearness(block.distance_at(&here));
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
    if let Some((_, ground)) = valley.filter(|(valley, _)| valley.owns(p[0], p[2])) {
        let (spot, steep) = ground();
        let below = (spot.height - p[1]).max(0.0);
        let turf = ((0.6 - below) / 0.3).clamp(0.0, 1.0);
        let rock =
            ((below - 1.6) / 1.0).clamp(0.0, 1.0).max(((steep - 0.7) / 0.4).clamp(0.0, 1.0)).max(spot.stone);
        let share = nearness(p[1] - spot.height).max(0.001);
        kinds[ROCK] += share * rock;
        kinds[GRAVEL] += share * (1.0 - rock) * turf * spot.worn;
        kinds[GRASS] += share * (1.0 - rock) * turf * (1.0 - spot.worn);
        kinds[EARTH] += share * (1.0 - rock) * (1.0 - turf);
    }
    let sum = kinds.iter().sum::<f32>();
    if sum < 1e-6 { [0.0, 1.0, 0.0, 0.0] } else { kinds.map(|k| k / sum) }
}

/// The untouched land of every site.
#[derive(Debug, Default)]
pub struct Map {
    blocks: Vec<Block>,
    /// The middle of each site, in samples.
    middles: Vec<Cell>,
    valley: Option<Valley>,
    chunks: RwLock<HashMap<Cell, Samples>>,
    columns: RwLock<HashMap<[i32; 2], Arc<Columns>>>,
    sum: OnceLock<u64>,
    caves: OnceLock<Vec<Cell>>,
    /// The lowest and highest chunk that hold the surface, for each column of chunks asked about.
    heights: RwLock<HashMap<[i32; 2], [i32; 2]>>,
}

impl Map {
    /// Site middles must be a whole number of chunks from the origin.
    pub fn new(blocks: Vec<Block>, middles: &[Point]) -> Map {
        Map::prepared(blocks, middles, None, middles.len())
    }

    /// One continuous valley with caves. Only the first sites are worked out now, the rest when
    /// somebody gets near.
    pub fn new_valley(blocks: Vec<Block>, middles: &[Point], valley: Valley) -> Map {
        Map::prepared(blocks, middles, Some(valley), middles.len().min(3))
    }

    fn prepared(blocks: Vec<Block>, middles: &[Point], valley: Option<Valley>, eager: usize) -> Map {
        let middles: Vec<Cell> = middles.iter().map(|m| m.map(|v| (v / STEP).round() as i32)).collect();
        let map = Map { blocks, middles, valley, ..Map::default() };
        let wanted: Vec<Cell> = (0..eager).flat_map(|site| map.site_chunks(site)).collect();
        let threads = std::thread::available_parallelism().map_or(4, |n| n.get());
        let made: Vec<(Cell, Samples)> = std::thread::scope(|scope| {
            let share = wanted.len().div_ceil(threads).max(1);
            let work = |part: &[Cell]| part.iter().map(|&c| (c, map.make(c))).collect::<Vec<_>>();
            let parts: Vec<_> = wanted.chunks(share).map(|part| scope.spawn(move || work(part))).collect();
            parts.into_iter().flat_map(|part| part.join().unwrap()).collect()
        });
        map.chunks.write().unwrap().extend(made);
        map
    }

    /// The same number for the same untouched land. The game asks on every frame, so it is kept.
    pub(crate) fn checksum(&self) -> u64 {
        *self.sum.get_or_init(|| {
            let eager = self.middles.len().min(3);
            let chunks = (0..eager).flat_map(|site| self.site_chunks(site)).filter_map(|c| self.chunk(c));
            chunks.fold(0xcbf2_9ce4_8422_2325, |sum, values| {
                values.iter().fold(sum, |sum, &v| (sum ^ u64::from(v as u8)).wrapping_mul(0x100_0000_01b3))
            })
        })
    }

    pub fn valley_bounds(&self) -> Option<ValleyBounds> {
        self.valley.as_ref().map(|valley| valley.bounds)
    }

    pub fn is_made_of(&self, blocks: &[Block], middles: &[Point], valley: Option<&Valley>) -> bool {
        let same = |a: &Cell, b: &Point| *a == b.map(|v| (v / STEP).round() as i32);
        self.valley.as_ref() == valley
            && self.blocks == blocks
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

    fn in_valley(&self, chunk: Cell) -> bool {
        let Some(v) = self.valley_bounds() else { return false };
        let cmin = chunk.map(|c| c as f32 * SIDE as f32 * STEP);
        let cmax = cmin.map(|x| x + SIDE as f32 * STEP);
        (0..3).all(|i| cmax[i] >= v.min[i] && cmin[i] <= v.max[i])
    }

    fn make(&self, chunk: Cell) -> Samples {
        let corner = chunk.map(|v| v * SIDE);
        let cmin = corner.map(|v| v as f32 * STEP - 2.0);
        let cmax = corner.map(|v| (v + SIDE) as f32 * STEP + 2.0);
        let hits = |b: &Block, pad: f32| {
            let pad = [pad + b.overhang(), pad, pad + b.overhang()];
            (0..3).all(|i| b.at[i] + b.half[i] + pad[i] >= cmin[i] && b.at[i] - b.half[i] - pad[i] <= cmax[i])
        };
        let local_blocks: Vec<&Block> = self.blocks.iter().filter(|b| hits(b, 2.5)).collect();
        let side = SIDE as usize;
        let uniform = |value: i8| -> Samples { std::iter::repeat_n(value, side.pow(3)).collect() };
        let place = |i: usize| -> Point {
            let at = [i % side, i / side % side, i / (side * side)];
            std::array::from_fn(|a| (corner[a] + at[a] as i32) as f32 * STEP)
        };
        let Some(valley) = &self.valley else {
            if local_blocks.is_empty() {
                return uniform(127);
            }
            return (0..side.pow(3)).map(|i| pack(self.shape_with(place(i), &local_blocks))).collect();
        };
        let nearby = valley.nearby(cmin, cmax);
        let carves: Vec<&Block> = valley.carves.iter().filter(|c| hits(c, 2.5)).collect();
        let ground = self.columns(valley, chunk[0], chunk[2]);
        if local_blocks.is_empty() && nearby.is_empty() && carves.is_empty() {
            if cmin[1] > ground.high {
                return uniform(127);
            }
            if cmax[1] < ground.low {
                return uniform(-127);
            }
        }
        (0..side.pow(3))
            .map(|i| {
                let p = place(i);
                let (spot, steep) = ground.at(i % side + 1, i / (side * side) + 1);
                let lean = 1.0 / (1.0 + steep * steep).sqrt();
                pack(self.valley_shape(p, &local_blocks, &carves, &nearby, spot, lean))
            })
            .collect()
    }

    pub(crate) fn chunk(&self, chunk: Cell) -> Option<Samples> {
        if let Some(s) = self.chunks.read().unwrap().get(&chunk) {
            return Some(s.clone());
        }
        if self.in_valley(chunk) {
            let made = self.make(chunk);
            let mut guard = self.chunks.write().unwrap();
            return Some(guard.entry(chunk).or_insert_with(|| made.clone()).clone());
        }
        None
    }

    /// Whether a chunk has been worked out, or never will be.
    pub(crate) fn has(&self, chunk: Cell) -> bool {
        self.chunks.read().unwrap().contains_key(&chunk) || !self.in_valley(chunk)
    }

    pub(crate) fn raw(&self, at: Cell) -> i8 {
        match self.chunk(crate::chunk_of(at)) {
            Some(values) => values[slot(at)],
            None if at[1] >= 0 => 127,
            None => -127,
        }
    }

    /// The edges and the bottom of each site (or the valley boundary) can't be dug.
    pub(crate) fn locked(&self, at: Cell) -> bool {
        if let Some(v) = self.valley_bounds() {
            let p: Point = at.map(|c| c as f32 * STEP);
            return (0..3).any(|i| p[i] < v.dig_min[i] || p[i] > v.dig_max[i]);
        }
        !self.middles.iter().any(|middle| {
            let off: Point = std::array::from_fn(|i| (at[i] - middle[i]) as f32 * STEP);
            off[0].abs() <= DIG_SIDE && off[2].abs() <= DIG_SIDE && off[1].abs() <= DIG_DEEP
        })
    }

    /// Roughly how far the untouched surface is. Weathering only wears rock away, so nothing
    /// sticks out of the blocks.
    fn shape_with(&self, p: Point, blocks: &[&Block]) -> f32 {
        let mut near = 9.0f32;
        let (mut rough, mut deep, mut total) = (0.0, 0.0, 1e-6);
        let here = Here::new(p);
        for block in blocks {
            // Samples only tell distances up to a metre or so, and most blocks are farther than that.
            let (least, most) = block.about(p);
            if least > 3.5 {
                continue;
            }
            if most < -4.0 {
                return most;
            }
            let away = block.distance_at(&here);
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

    fn valley_shape(
        &self,
        p: Point,
        blocks: &[&Block],
        carves: &[&Block],
        nearby: &Nearby,
        spot: Spot,
        lean: f32,
    ) -> f32 {
        let mut near = if blocks.is_empty() { 9.0 } else { self.shape_with(p, blocks) };
        let mut ground = nearby.ground(p, spot.height, lean);
        if ground.abs() < 1.5 {
            ground += (1.0 - weather(p)) * 0.12 * spot.wild;
        }
        near = near.min(ground);
        for carve in carves.iter().filter(|carve| carve.about(p).0 < 3.5) {
            let c = carve.distance(p);
            near = near.max(-c - (1.0 - weather(p)) * ROUGH * 0.35 * carve.rough);
        }
        let open = nearby.tunnels(p);
        if open < 2.0 {
            // Rough walls and roof, but a floor that is good to walk on.
            near = near.max(-open - (1.0 - weather(p)) * 0.05);
        }
        near
    }

    /// The height of the highest untouched ground under open sky, to within the weathering.
    pub fn top(&self, x: f32, z: f32) -> f32 {
        let over = |b: &Block| (x - b.at[0]).abs() < b.half[0] && (z - b.at[2]).abs() < b.half[2];
        let mut top = self
            .blocks
            .iter()
            .filter(|b| !b.uneven() && over(b))
            .map(|b| b.at[1] + b.half[1])
            .fold(f32::MIN, f32::max);
        for b in self.blocks.iter().filter(|b| b.uneven()) {
            let reach = b.overhang();
            if (x - b.at[0]).abs() < b.half[0] + reach && (z - b.at[2]).abs() < b.half[2] + reach {
                top = top.max(b.crown(x, z, top));
            }
        }
        let Some(valley) = &self.valley else { return top };
        top = top.max(valley.solid_top(x, z));
        // Caves that lie open to the sky, one below another.
        for _ in 0..8 {
            let cave = valley
                .carves
                .iter()
                .find(|c| over(c) && c.at[1] + c.half[1] >= top - 0.05 && c.at[1] - c.half[1] < top - 0.05);
            match cave.map(|c| c.at[1] - c.half[1]).or_else(|| valley.tunnel_floor(x, top, z)) {
                Some(floor) => top = floor,
                None => break,
            }
        }
        top
    }

    /// Chunks to have around a player, nearest first: those around them, and those that hold the
    /// surface of the ground within `reach` chunks, and the walls of caves
    /// within sight.
    pub fn chunks_around(&self, at: Point, reach: i32) -> Vec<Cell> {
        let size = SIDE as f32 * STEP;
        let here = at.map(|v| (v / size).floor() as i32);
        let Some(bounds) = self.valley_bounds() else { return Vec::new() };
        let within = |axis: usize, v: i32| {
            v as f32 * size >= bounds.min[axis] && (v + 1) as f32 * size <= bounds.max[axis]
        };
        let mut out = Vec::new();
        for x in here[0] - reach..=here[0] + reach {
            for z in here[2] - reach..=here[2] + reach {
                if !within(0, x) || !within(2, z) {
                    continue;
                }
                let [low, high] = self.surface_chunks(x, z);
                let mut tall: Vec<i32> = (low..=high).chain(here[1] - 2..=here[1] + 2).collect();
                tall.sort_unstable();
                tall.dedup();
                out.extend(tall.into_iter().filter(|&y| within(1, y)).map(|y| [x, y, z]));
            }
        }
        // From above ground, only what can be seen through a cave's mouth.
        let under = at[1] < self.top(at[0], at[2]) - 3.0;
        let sight = if under { [CAVE_SIGHT; 3] } else { [12, 3, 12] };
        let caves = self.caves.get_or_init(|| self.valley.as_ref().map_or(Vec::new(), Valley::cave_chunks));
        out.extend(caves.iter().filter(|c| (0..3).all(|i| (c[i] - here[i]).abs() <= sight[i])));
        out.sort_by_key(|c| {
            let off: Cell = std::array::from_fn(|i| c[i] - here[i]);
            (off.iter().map(|v| v * v).sum::<i32>(), *c)
        });
        out.dedup();
        out
    }

    /// The lowest and highest chunk of a column that hold the surface of the ground. Kept, because
    /// finding it is slow and somebody who walks asks for nearly the same columns again and again.
    fn surface_chunks(&self, x: i32, z: i32) -> [i32; 2] {
        if let Some(known) = self.heights.read().unwrap().get(&[x, z]) {
            return *known;
        }
        let size = SIDE as f32 * STEP;
        let (mut low, mut high) = (f32::MAX, f32::MIN);
        for i in 0..9 {
            let spot = [(i % 3) as f32 * 0.5, (i / 3) as f32 * 0.5];
            let top = self.top((x as f32 + spot[0]) * size, (z as f32 + spot[1]) * size);
            (low, high) = (low.min(top), high.max(top));
        }
        let found = [((low - 1.5) / size).floor() as i32, ((high + 1.0) / size).floor() as i32];
        self.heights.write().unwrap().insert([x, z], found);
        found
    }

    /// The whole valley seen from far away: a point every `step` metres, and what grows there.
    pub fn far(&self, step: f32) -> Mesh {
        let mut out = Mesh::default();
        let Some(bounds) = self.valley_bounds() else { return out };
        let across = ((bounds.max[0] - bounds.min[0]) / step) as usize + 1;
        let deep = ((bounds.max[2] - bounds.min[2]) / step) as usize + 1;
        let place = |x: usize, z: usize| (bounds.min[0] + x as f32 * step, bounds.min[2] + z as f32 * step);
        let tops: Vec<f32> = (0..across * deep)
            .map(|i| {
                let (x, z) = place(i % across, i / across);
                self.top(x, z)
            })
            .collect();
        let top = |x: usize, z: usize| tops[z.min(deep - 1) * across + x.min(across - 1)];
        for z in 0..deep {
            for x in 0..across {
                let (at_x, at_z) = place(x, z);
                let height = top(x, z);
                let slope = [
                    (top(x.saturating_sub(1), z) - top(x + 1, z)) / (2.0 * step),
                    (top(x, z.saturating_sub(1)) - top(x, z + 1)) / (2.0 * step),
                ];
                let long = (slope[0] * slope[0] + slope[1] * slope[1] + 1.0).sqrt();
                out.points.push([at_x, height, at_z]);
                out.normals.push([slope[0] / long, 1.0 / long, slope[1] / long]);
                // What is steep from far off is a cliff, whatever grows along its top.
                let sheer =
                    (((slope[0] * slope[0] + slope[1] * slope[1]).sqrt() - 0.8) / 0.5).clamp(0.0, 1.0);
                let mut kinds = self.kinds([at_x, height - 0.05, at_z], 0.0).map(|k| k * (1.0 - sheer));
                kinds[ROCK] += sheer;
                out.kinds.push(kinds);
            }
        }
        for z in 0..deep - 1 {
            for x in 0..across - 1 {
                let i = (z * across + x) as i32;
                let next = i + across as i32;
                out.triangles.extend([i, i + 1, next, i + 1, next + 1, next]);
            }
        }
        out
    }

    /// Like `Colors::kinds`, for a single place.
    pub(crate) fn kinds(&self, p: Point, untouched: f32) -> [f32; 4] {
        let blocks: Vec<&Block> = self.blocks.iter().collect();
        let ground = |valley: &Valley| {
            let spot = valley.spot(p[0], p[2]);
            let lean = [valley.spot(p[0] + 1.0, p[2]), valley.spot(p[0], p[2] + 1.0)]
                .map(|next| next.height - spot.height);
            (spot, (lean[0] * lean[0] + lean[1] * lean[1]).sqrt())
        };
        mixed(&blocks, self.valley.as_ref().map(|valley| (valley, move || ground(valley))), p, untouched)
    }

    pub(crate) fn colors(&self, chunk: Cell) -> Colors<'_> {
        let first = chunk.map(|v| (v * SIDE - 1) as f32 * STEP);
        let reach = SIDE as f32 * STEP + 2.0;
        let hits = |b: &&Block| {
            let pad = [1.0 + b.overhang(), 1.0, 1.0 + b.overhang()];
            (0..3).all(|i| {
                b.at[i] + b.half[i] + pad[i] >= first[i] && b.at[i] - b.half[i] - pad[i] <= first[i] + reach
            })
        };
        Colors {
            blocks: self.blocks.iter().filter(hits).collect(),
            ground: self.valley.as_ref().map(|valley| (self.columns(valley, chunk[0], chunk[2]), first)),
            valley: self.valley.as_ref(),
        }
    }

    fn columns(&self, valley: &Valley, x: i32, z: i32) -> Arc<Columns> {
        if let Some(made) = self.columns.read().unwrap().get(&[x, z]) {
            return made.clone();
        }
        let made = Arc::new(Columns::new(valley, x, z));
        let mut all = self.columns.write().unwrap();
        // They are quick to work out again, so there is no need to keep the whole valley's.
        if all.len() > 1024 {
            all.clear();
        }
        all.insert([x, z], made.clone());
        made
    }
}
