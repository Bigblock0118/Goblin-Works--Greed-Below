//! What each material looks like at one point. `finish` in main.rs then gives them all
//! the same worn edges, grimy hollows and soft brush steps.

use crate::noise::{cells, fbm, flats, noise, rand, smooth};
use crate::palette::*;

/// One point on a surface.
pub struct Dab {
    /// Height in millimetres.
    pub high: f32,
    /// Where on the ramp, 0 shadow to 1 highlight. Most surfaces sit near 0.5.
    pub tone: f32,
    pub base: &'static Ramp,
    /// A second ramp and how much of it shows: moss, rust, verdigris, soot.
    pub over: (&'static Ramp, f32),
    pub rough: f32,
    pub metal: f32,
    pub glow: f32,
}

fn dab(base: &'static Ramp, high: f32, tone: f32, rough: f32) -> Dab {
    Dab { high, tone, base, over: (base, 0.0), rough, metal: 0.0, glow: 0.0 }
}

pub struct Material {
    pub name: &'static str,
    /// Metres that one tile covers.
    pub metres: f32,
    pub paint: fn(f32, f32) -> Dab,
    /// Fades large patches lighter and darker so wide ground does not look tiled.
    pub wide: bool,
    /// Stretched to fit a face instead of repeating by the metre.
    pub fit: bool,
}

const fn by_metre(name: &'static str, metres: f32, paint: fn(f32, f32) -> Dab) -> Material {
    Material { name, metres, paint, wide: false, fit: false }
}

const fn wide(name: &'static str, metres: f32, paint: fn(f32, f32) -> Dab) -> Material {
    Material { name, metres, paint, wide: true, fit: false }
}

pub const ALL: &[Material] = &[
    by_metre("oak_beam", 2.0, oak_beam),
    by_metre("oak_board", 2.0, oak_board),
    by_metre("oak_planks", 2.0, oak_planks),
    Material { name: "oak_end", metres: 0.25, paint: oak_end, wide: false, fit: true },
    by_metre("iron_plate", 1.0, iron_plate),
    by_metre("iron_bar", 1.0, iron_bar),
    by_metre("copper_plate", 1.0, copper_plate),
    by_metre("brass", 1.0, brass),
    by_metre("cut_stone", 2.0, cut_stone),
    by_metre("furnace_brick", 1.0, furnace_brick),
    wide("quarry_rock", 4.0, quarry_rock),
    wide("grass", 4.0, grass),
    wide("gravel", 2.0, gravel),
    wide("earth", 2.0, earth),
    wide("ore_ground", 2.0, ore_ground),
    by_metre("iron_ore", 1.0, iron_ore),
    by_metre("charcoal", 1.0, charcoal),
    by_metre("iron_ingot", 1.0, iron_ingot),
    by_metre("embers", 0.5, embers),
    by_metre("leather", 1.0, leather),
    by_metre("rope", 0.25, rope),
    by_metre("canvas", 1.0, canvas),
    by_metre("spider_silk", 1.0, spider_silk),
    by_metre("goblin_skin", 1.0, goblin_skin),
    by_metre("rune_stone", 1.0, rune_stone),
];

/// A block in rows, such as a plank or a brick.
struct Block {
    id: f32,
    other: f32,
    /// Distance in metres to the nearest side edge and the nearest end edge.
    side: f32,
    end: f32,
}

fn blocks(u: f32, v: f32, rows: i32, along: i32, metres: f32, seed: u32) -> Block {
    let y = v * rows as f32;
    let row = y.floor() as i32;
    let shift = if seed == 0 { (row % 2) as f32 * 0.5 } else { rand(row.rem_euclid(rows), 0, seed) };
    let x = u * along as f32 + shift;
    let col = (x.floor() as i32).rem_euclid(along);
    let (fx, fy) = (x - x.floor(), y - y.floor());
    Block {
        id: rand(col, row.rem_euclid(rows), seed + 7),
        other: rand(col, row.rem_euclid(rows), seed + 8),
        side: fy.min(1.0 - fy) * metres / rows as f32,
        end: fx.min(1.0 - fx) * metres / along as f32,
    }
}

/// Wood grain along u. Returns (light to dark, crack depth).
fn grain(u: f32, v: f32, seed: u32) -> (f32, f32) {
    let bend = fbm(u, v, 3, 6, 2, seed) * 0.02;
    let v = v + bend;
    let broad = fbm(u, v, 2, 24, 3, seed + 10);
    let fine = noise(u, v, 6, 150, seed + 20);
    let split = noise(u, v, 3, 44, seed + 30);
    (broad * 0.55 + fine * 0.22, smooth(0.52, 0.85, split))
}

/// A round-headed rivet or nail: height from 0 to 1 at a distance from its middle.
fn dome(distance: f32, radius: f32) -> f32 {
    let t = (distance / radius).min(1.0);
    (1.0 - t * t).sqrt()
}

fn oak_beam(u: f32, v: f32) -> Dab {
    let (light, crack) = grain(u, v, 1);
    // Shallow scoops left by an adze.
    let cut = flats(u, v, 8, 16, 9.0, 40);
    let mut d =
        dab(&OAK, light * 1.8 - crack * 5.0 + cut * 4.0, 0.47 + light * 0.3 - crack * 0.28 + cut * 0.14, 0.8);
    d.over = (&OAK_OLD, smooth(-0.1, 0.5, fbm(u, v, 2, 3, 3, 50)) * 0.7);
    d
}

fn oak_board(u: f32, v: f32) -> Dab {
    let (light, crack) = grain(u, v, 60);
    let mut d = dab(&OAK, light * 1.3 - crack * 3.0, 0.5 + light * 0.28 - crack * 0.22, 0.8);
    d.over = (&OAK_OLD, smooth(-0.3, 0.5, fbm(u, v, 2, 4, 3, 63)) * 0.85);
    d
}

fn oak_planks(u: f32, v: f32) -> Dab {
    let b = blocks(u, v, 8, 1, 2.0, 3);
    let (light, crack) = grain(u + b.id, v + (b.other * 8.0).floor() / 8.0, 60);
    let wobble = noise(u, v, 9, 16, 61) * 0.003;
    let gap = smooth(0.003, 0.012, b.side.min(b.end) + wobble);
    // Two nails at each end of a plank, each set a little differently.
    let nail = dome((b.end - 0.045).hypot(b.side - 0.055), 0.013);
    let mut d = dab(
        &OAK,
        light * 1.3 - crack * 4.0 + gap * 9.0 + (b.id - 0.5) * 3.0,
        (0.5 + light * 0.3 - crack * 0.25 + (b.id - 0.5) * 0.24) * (0.25 + 0.75 * gap),
        0.78,
    );
    d.over = (&OAK_OLD, (b.other * 0.9 + fbm(u, v, 3, 3, 2, 62) * 0.5).clamp(0.0, 0.85));
    if nail > 0.0 {
        d = dab(&IRON, d.high + nail * 4.0, 0.3 + nail * 0.35, 0.5);
        d.metal = 0.7;
    }
    d
}

fn oak_end(u: f32, v: f32) -> Dab {
    let (x, y) = (u - 0.44, v - 0.55);
    let angle = y.atan2(x);
    let far = x.hypot(y) + fbm(u, v, 3, 3, 3, 70) * 0.035;
    let ring = (far * 62.0 + (angle * 3.0).sin() * 0.4).sin();
    let ray = noise(angle / std::f32::consts::TAU + 0.5, far, 9, 2, 71);
    let split = smooth(0.35, 0.6, ray) * smooth(0.02, 0.3, far);
    let rim = smooth(0.0, 0.05, u.min(v).min(1.0 - u).min(1.0 - v));
    let mut d =
        dab(&OAK, ring * 0.5 - split * 4.0, 0.56 + ring * 0.11 - split * 0.35 - (1.0 - rim) * 0.2, 0.9);
    d.over = (&OAK_OLD, 0.35);
    d
}

/// Hammer marks.
fn hammered(u: f32, v: f32, count: i32, seed: u32) -> f32 {
    flats(u, v, count, count, 7.0, seed)
}

/// Riveted plates, two to a metre, each rivet a little out of line. Returns (height, rivet, seam).
fn riveted(u: f32, v: f32, seed: u32) -> (f32, f32, f32) {
    let b = blocks(u, v, 2, 1, 1.0, seed);
    let seam = smooth(0.002, 0.007, b.side.min(b.end));
    let (x, y) = (u * 8.0, v * 2.0);
    let (ix, row) = (x.floor() as i32, (y * 2.0).floor() as i32);
    let slip = |s: u32| (rand(ix.rem_euclid(8), row, seed + s) - 0.5) * 0.012;
    let across = (x - ix as f32 - 0.5) / 8.0 + slip(3);
    let down = b.side - 0.035 + slip(4);
    let size = 0.013 + rand(ix.rem_euclid(8), row, seed + 5) * 0.006;
    (seam * 3.0 + (b.id - 0.5) * 1.5, dome(across.hypot(down), size), seam)
}

fn iron_plate(u: f32, v: f32) -> Dab {
    let (high, rivet, seam) = riveted(u, v, 80);
    let dent = hammered(u, v, 16, 81);
    let wear = fbm(u, v, 5, 5, 4, 82);
    let mut d = dab(
        &IRON,
        high + dent * 1.6 + rivet * 6.0,
        0.42 + dent * 0.16 + wear * 0.18 + rivet * 0.16,
        0.5 - wear * 0.12,
    );
    let rust = smooth(0.12, 0.55, fbm(u, v, 4, 4, 5, 83) + (1.0 - seam) * 0.5);
    d.over = (&RUST, rust * 0.75);
    d.rough += rust * 0.35;
    d.metal = 0.85 - rust * 0.7;
    d
}

fn iron_bar(u: f32, v: f32) -> Dab {
    let dent = hammered(u, v, 22, 90);
    let wear = fbm(u, v, 4, 8, 4, 91);
    let mut d = dab(&IRON, dent * 1.8, 0.4 + dent * 0.2 + wear * 0.2, 0.48 - wear * 0.1);
    let rust = smooth(0.25, 0.6, fbm(u, v, 5, 5, 4, 92));
    d.over = (&RUST, rust * 0.6);
    d.rough += rust * 0.35;
    d.metal = 0.85 - rust * 0.6;
    d
}

fn copper_plate(u: f32, v: f32) -> Dab {
    let (high, rivet, seam) = riveted(u, v, 100);
    let dent = hammered(u, v, 11, 101);
    let wear = fbm(u, v, 4, 4, 4, 102);
    let mut d = dab(
        &COPPER,
        high + dent * 3.2 + rivet * 6.0,
        0.54 + dent * 0.18 + wear * 0.16 + rivet * 0.14,
        0.4 - wear * 0.1,
    );
    let green = smooth(0.1, 0.5, fbm(u, v, 3, 3, 5, 103) + (1.0 - seam) * 0.45 - rivet * 0.3);
    d.over = (&VERDIGRIS, green * 0.85);
    d.rough += green * 0.4;
    d.metal = 0.65 - green * 0.6;
    d
}

fn brass(u: f32, v: f32) -> Dab {
    let dent = hammered(u, v, 18, 110);
    let wear = fbm(u, v, 4, 4, 4, 111);
    let mut d = dab(&BRASS, dent * 1.4, 0.54 + dent * 0.16 + wear * 0.2, 0.36 - wear * 0.1);
    d.metal = 0.65;
    d
}

/// The surface of broken rock: big facets with finer chips.
fn facets(u: f32, v: f32, fu: i32, fv: i32, seed: u32) -> (f32, f32) {
    let (bu, bv) = (fbm(u, v, 5, 5, 3, seed) * 0.03, fbm(u, v, 5, 5, 3, seed + 5) * 0.03);
    let big = cells(u + bu, v + bv, fu, fv, 1.0, seed + 10);
    let tilt = (big.id - 0.5) * big.dx * 2.0 + (big.id * 7.3).sin() * big.dy;
    let chip = cells(u + bv, v + bu, fu * 3, fv * 3, 1.0, seed + 20);
    (tilt + chip.dy * (chip.id - 0.5) * 0.7 + (big.id - 0.5) * 0.8, smooth(0.0, 0.07, big.edge))
}

fn cut_stone(u: f32, v: f32) -> Dab {
    let wobble = fbm(u, v, 8, 8, 2, 120) * 0.006;
    let b = blocks(u, v, 6, 3, 2.0, 0);
    let joint = smooth(0.004, 0.02, b.side.min(b.end) + wobble);
    let (rough, _) = facets(u, v, 9, 9, 121);
    let grit = fbm(u, v, 40, 40, 3, 122);
    let mut d = dab(
        &STONE,
        joint * 14.0 + rough * 3.0 + grit,
        (0.52 + rough * 0.12 + grit * 0.1 + (b.id - 0.5) * 0.22) * (0.4 + 0.6 * joint),
        0.88,
    );
    let moss = (1.0 - joint) * 0.5 + smooth(0.25, 0.6, fbm(u, v, 3, 3, 4, 123)) * 0.5;
    d.over = (&MOSS, moss.min(0.7));
    d
}

fn furnace_brick(u: f32, v: f32) -> Dab {
    let wobble = fbm(u, v, 9, 9, 2, 130) * 0.004;
    let b = blocks(u, v, 10, 4, 1.0, 0);
    let joint = smooth(0.003, 0.012, b.side.min(b.end) + wobble);
    let grit = fbm(u, v, 24, 24, 3, 131);
    let mut d = dab(
        &BRICK,
        joint * 8.0 + grit * 1.5 + (b.other - 0.5) * 3.0,
        (0.5 + grit * 0.14 + (b.id - 0.5) * 0.34) * (0.4 + 0.6 * joint),
        0.9,
    );
    d.over = (&COAL, (smooth(-0.05, 0.6, fbm(u, v, 2, 2, 4, 132)) * 0.75 + (1.0 - joint) * 0.3).min(0.85));
    d
}

fn quarry_rock(u: f32, v: f32) -> Dab {
    let (shape, crack) = facets(u, v, 5, 8, 140);
    // Level beds, as in a real quarry face.
    let bed = noise(u, v + fbm(u, v, 3, 3, 3, 141) * 0.03, 1, 9, 142);
    let grit = fbm(u, v, 32, 32, 4, 143);
    let mut d = dab(
        &STONE,
        shape * 34.0 + crack * 22.0 + bed * 22.0 + grit * 5.0,
        0.48 + shape * 0.14 + bed * 0.13 + grit * 0.14 - (1.0 - crack) * 0.16,
        0.92,
    );
    d.over = (&EARTH, smooth(0.05, 0.6, bed + fbm(u, v, 4, 4, 3, 144) * 0.6) * 0.45);
    d
}

fn grass(u: f32, v: f32) -> Dab {
    let bare = smooth(0.12, 0.42, fbm(u, v, 3, 3, 5, 153));
    let grit = fbm(u, v, 48, 48, 3, 154);
    // Layers of short blades, each lying its own way. The topmost one shows.
    let (mut high, mut light) = (0.0, 0.0);
    for layer in 0..5 {
        let count = 44 + layer * 5;
        let blade = cells(u, v, count, count, 1.0, 155 + layer as u32 * 3);
        let turn = blade.id * 50.0 + fbm(u, v, 4, 4, 2, 190) * 2.0;
        let (along, across) =
            (blade.dx * turn.cos() + blade.dy * turn.sin(), blade.dx * turn.sin() - blade.dy * turn.cos());
        let width = 0.17 * (1.0 - (along + 0.5).clamp(0.0, 1.0) * 0.8);
        let on = 1.0 - smooth(width * 0.6, width, across.abs());
        let top = on * (0.4 + blade.id * 0.4 + layer as f32 * 0.06 + along * 0.35);
        if top > high {
            (high, light) = (top, (blade.id * 17.0).fract());
        }
    }
    let grass = 1.0 - bare;
    let mut d = dab(
        &MOSS,
        grass * high * 20.0 + grit * 4.0,
        0.46 + grass * ((high - 0.55) * 0.3 + (light - 0.5) * 0.16) + grit * 0.12,
        0.95,
    );
    d.over = (&EARTH, bare * (1.0 - high * 0.5));
    d
}

/// Loose stones pressed into soil. Returns (stone amount, height, id).
fn stones(u: f32, v: f32, count: i32, keep: f32, seed: u32) -> (f32, f32, f32) {
    let c = cells(u, v, count, count, 0.9, seed);
    let size = 0.25 + c.id * 0.25;
    let on = if rand((c.id * 9999.0) as i32, 1, seed) < keep { 1.0 } else { 0.0 };
    let body = on * smooth(0.0, 0.1, c.edge.min(size - c.near));
    (body, body * (1.0 - (c.near / size).powi(2)).max(0.0).sqrt() + c.dx * 0.3 * body, c.id)
}

fn gravel(u: f32, v: f32) -> Dab {
    let w = fbm(u, v, 12, 12, 2, 160) * 0.008;
    let (big, big_high, id) = stones(u + w, v - w, 16, 0.75, 161);
    let (small, small_high, small_id) = stones(u - w, v + w, 38, 0.85, 162);
    let grit = fbm(u, v, 40, 40, 3, 163);
    let rock = big.max(small * 0.9);
    let pick = if big > 0.3 { id } else { small_id };
    let mut d = dab(
        &STONE,
        big_high * 20.0 + small_high * (1.0 - big) * 8.0 + grit * 3.0,
        0.36 + rock * 0.16 + (pick - 0.5) * 0.3 * rock + grit * 0.1,
        0.93,
    );
    d.over = (&EARTH, 1.0 - rock * (0.6 + pick * 0.4));
    d
}

fn earth(u: f32, v: f32) -> Dab {
    let w = fbm(u, v, 7, 7, 3, 170) * 0.03;
    let clod = cells(u + w, v - w, 13, 13, 1.0, 171);
    let grit = fbm(u, v, 30, 30, 4, 172);
    let (rock, rock_high, id) = stones(u, v, 12, 0.22, 173);
    let crack = smooth(0.0, 0.16, clod.edge);
    let mut d = dab(
        &EARTH,
        crack * 9.0 + (clod.id - 0.5) * 9.0 + grit * 6.0 + rock_high * 14.0,
        0.44 + crack * 0.08 + (clod.id - 0.5) * 0.16 + grit * 0.16 + rock * 0.1,
        0.96,
    );
    d.over = (&STONE, rock * (0.6 + id * 0.3));
    d
}

/// Lumps of ore in whatever surrounds them.
fn veined(u: f32, v: f32, count: i32, keep: f32, seed: u32, mut around: Dab) -> Dab {
    let w = fbm(u, v, 9, 9, 3, seed) * 0.02;
    let (lump, high, id) = stones(u + w, v + w, count, keep, seed + 1);
    let (cut, _) = facets(u, v, count * 2, count * 2, seed + 2);
    if lump > 0.25 {
        around = dab(&ORE, around.high + high * 16.0 + cut * 5.0, 0.48 + cut * 0.2 + (id - 0.5) * 0.2, 0.5);
        around.metal = 0.35;
    }
    around
}

fn ore_ground(u: f32, v: f32) -> Dab {
    veined(u, v, 12, 0.5, 180, gravel(u, v))
}

fn iron_ore(u: f32, v: f32) -> Dab {
    let (shape, crack) = facets(u, v, 9, 9, 190);
    let rock = dab(&STONE, shape * 9.0 + crack * 6.0, 0.36 + shape * 0.14 + crack * 0.05, 0.85);
    veined(u, v, 11, 0.8, 191, rock)
}

fn charcoal(u: f32, v: f32) -> Dab {
    let (shape, crack) = facets(u, v, 10, 10, 200);
    let line = noise(u, v, 8, 90, 201);
    dab(&COAL, shape * 9.0 + crack * 9.0 + line, 0.42 + shape * 0.24 + line * 0.1 - (1.0 - crack) * 0.3, 0.7)
}

fn embers(u: f32, v: f32) -> Dab {
    let (shape, crack) = facets(u, v, 7, 7, 205);
    let heat = (1.0 - crack) * 0.9 + smooth(-0.2, 0.5, fbm(u, v, 3, 3, 3, 206)) * 0.6;
    let mut d = dab(&COAL, shape * 9.0 + crack * 9.0, 0.4 + shape * 0.2, 0.9);
    d.over = (&FIRE, heat.min(1.0));
    d.glow = heat.min(1.0);
    d
}

fn iron_ingot(u: f32, v: f32) -> Dab {
    let pit = cells(u, v, 34, 34, 1.0, 210);
    let flow = fbm(u, v, 5, 5, 4, 211);
    let hole = if pit.id > 0.8 { 1.0 - smooth(0.05, 0.3, pit.near) } else { 0.0 };
    let mut d = dab(&IRON, flow * 3.0 - hole * 3.0, 0.68 + flow * 0.22 - hole * 0.25, 0.38 + flow * 0.1);
    d.metal = 0.85;
    d
}

fn leather(u: f32, v: f32) -> Dab {
    let w = fbm(u, v, 6, 6, 3, 220) * 0.02;
    let pebble = cells(u + w, v + w, 60, 60, 1.0, 221);
    let crease = noise(u + w, v - w, 5, 7, 222).abs();
    let worn = fbm(u, v, 3, 3, 4, 223);
    let fold = 1.0 - smooth(0.0, 0.06, crease);
    dab(
        &LEATHER,
        smooth(0.0, 0.3, pebble.edge) * 0.8 - fold * 0.8,
        0.48 + worn * 0.25 - fold * 0.05 + (pebble.id - 0.5) * 0.06,
        0.62 - worn * 0.12,
    )
}

fn rope(u: f32, v: f32) -> Dab {
    // Strands cross at a slant, as when three are twisted together.
    let across = (v * 6.0 + u * 6.0).fract();
    let round = dome((across - 0.5).abs(), 0.5);
    let fibre = noise(u - v, v + u, 8, 64, 230);
    dab(&ROPE, round * 9.0 + fibre * 0.8, 0.26 + round * 0.3 + fibre * 0.16, 0.95)
}

fn canvas(u: f32, v: f32) -> Dab {
    let thread = |t: f32| (t * 90.0 * std::f32::consts::TAU).sin();
    let weave = if ((u * 90.0) as i32 + (v * 90.0) as i32) % 2 == 0 { thread(u) } else { thread(v) };
    let stain = fbm(u, v, 3, 3, 5, 240);
    dab(&CANVAS, weave * 0.6 + stain * 2.0, 0.58 + weave * 0.05 + stain * 0.24, 0.95)
}

fn spider_silk(u: f32, v: f32) -> Dab {
    let w = fbm(u, v, 4, 4, 3, 250) * 0.05;
    let strand = |a: f32, b: f32, seed: u32| 1.0 - smooth(0.0, 0.16, noise(a, b, 5, 16, seed).abs());
    let web = strand(u + w, v - w, 251)
        .max(strand(v - w, u + w, 252) * 0.9)
        .max(strand(u + v, v - u + w, 253) * 0.8);
    dab(&SILK, web * 3.0, 0.42 + web * 0.36 + w * 1.5, 0.42)
}

fn goblin_skin(u: f32, v: f32) -> Dab {
    let blotch = fbm(u, v, 4, 4, 4, 260);
    let pore = cells(u, v, 70, 70, 1.0, 261);
    let wart = cells(u, v, 9, 9, 1.0, 262);
    let bump = if wart.id > 0.72 { dome(wart.near, 0.17) } else { 0.0 };
    let mut d = dab(
        &GOBLIN,
        smooth(0.0, 0.3, pore.edge) * 0.5 + bump * 3.5 + blotch,
        0.5 + blotch * 0.22 + bump * 0.12 + (pore.id - 0.5) * 0.05,
        0.6,
    );
    d.over = (&LEATHER, smooth(0.15, 0.6, fbm(u, v, 5, 5, 3, 263)) * 0.35);
    d
}

fn rune_stone(u: f32, v: f32) -> Dab {
    let (shape, crack) = facets(u, v, 6, 6, 270);
    let grit = fbm(u, v, 36, 36, 3, 271);
    let mut d = dab(&STONE, shape * 4.0 + crack * 2.0 + grit, 0.36 + shape * 0.1 + grit * 0.12, 0.85);
    // Sixteen marks, each an upright stave with slanted arms.
    let (x, y) = (u * 4.0, v * 4.0);
    let (ix, iy) = (x.floor() as i32, y.floor() as i32);
    let (px, py) = (x - ix as f32 - 0.5, y - iy as f32 - 0.5);
    let pick = |s: u32| rand(ix.rem_euclid(4), iy.rem_euclid(4), 272 + s);
    let mut far = line(px, py, [0.0, -0.3, 0.0, 0.3]);
    for arm in 0..3u32 {
        let from = pick(arm * 3) * 0.5 - 0.28;
        let to = from + if pick(arm * 3 + 1) > 0.5 { 0.16 } else { -0.16 };
        let side = if pick(arm * 3 + 2) > 0.5 { 0.2 } else { -0.2 };
        far = far.min(line(px, py, [0.0, from, side, to]));
    }
    let carved = 1.0 - smooth(0.022, 0.04, far);
    d.high -= carved * 7.0;
    d.tone = d.tone * (1.0 - carved) + 0.6 * carved;
    d.over = (&RUNE, carved);
    d.glow = carved;
    d
}

/// Distance from a point to a line between two others.
fn line(x: f32, y: f32, [ax, ay, bx, by]: [f32; 4]) -> f32 {
    let (dx, dy) = (bx - ax, by - ay);
    let t = (((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)).clamp(0.0, 1.0);
    (x - ax - dx * t).hypot(y - ay - dy * t)
}
