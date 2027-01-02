//! What each material looks like at one point. `finish` in main.rs then gives them all
//! the same worn edges and grimy hollows.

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

pub enum Source {
    /// Made by this program.
    Painted(fn(f32, f32) -> Dab),
    /// A photo scan in `game/art/textures`, by file name. See SOURCES.txt there.
    Scan(&'static str),
}
use Source::*;

pub struct Material {
    pub name: &'static str,
    pub source: Source,
    /// Metres that one tile covers. 0 stretches one tile over each face.
    pub metres: f32,
    /// Multiplied into the color, so one scan can serve several materials.
    pub tint: [f32; 3],
}

const PLAIN: [f32; 3] = [1.0; 3];

const fn of(name: &'static str, source: Source, metres: f32, tint: [f32; 3]) -> Material {
    Material { name, source, metres, tint }
}

pub const ALL: &[Material] = &[
    of("oak_beam", Scan("oak_beam"), 0.9, [0.66, 0.57, 0.47]),
    of("oak_board", Scan("oak_beam"), 0.7, [0.70, 0.61, 0.51]),
    of("oak_planks", Scan("oak_planks"), 1.8, [0.60, 0.58, 0.54]),
    of("oak_end", Painted(oak_end), 0.0, PLAIN),
    of("oak_bark", Scan("oak_bark"), 1.0, [0.47, 0.47, 0.46]),
    of("pine_bark", Scan("pine_bark"), 1.3, [0.52, 0.56, 0.58]),
    of("iron_plate", Scan("iron_plate"), 1.0, PLAIN),
    of("iron_bar", Scan("iron_plate"), 0.7, [0.6, 0.58, 0.56]),
    of("iron_ingot", Scan("iron_plate"), 0.5, [1.3, 1.3, 1.35]),
    of("copper_plate", Scan("copper_plate"), 0.9, PLAIN),
    of("brass", Painted(brass), 1.0, [0.8, 0.76, 0.72]),
    of("cut_stone", Scan("cut_stone"), 2.0, [0.38, 0.435, 0.50]),
    of("furnace_brick", Scan("furnace_brick"), 1.6, [0.72, 0.64, 0.6]),
    of("quarry_rock", Scan("quarry_rock"), 2.7, [0.72, 0.83, 0.95]),
    // Loose stones, as grey as the land shader makes the cliffs.
    of("loose_rock", Scan("quarry_rock"), 2.7, [0.44, 0.54, 0.66]),
    of("grass", Scan("grass"), 2.0, [0.52, 0.57, 0.42]),
    of("gravel", Scan("gravel"), 2.0, [0.35, 0.36, 0.365]),
    of("earth", Scan("earth"), 1.3, [0.47, 0.50, 0.53]),
    of("ore_ground", Scan("ore_ground"), 1.5, [0.62, 0.68, 0.71]),
    of("iron_ore", Scan("quarry_rock"), 0.9, [0.68, 0.45, 0.37]),
    of("charcoal", Scan("quarry_rock"), 0.9, [0.29, 0.275, 0.26]),
    of("embers", Painted(embers), 0.5, PLAIN),
    of("leather", Scan("leather"), 0.4, [0.56, 0.56, 0.58]),
    of("rope", Painted(rope), 0.25, PLAIN),
    of("canvas", Scan("canvas"), 0.27, [0.60, 0.57, 0.52]),
    // Faded awnings and patches.
    of("red_cloth", Scan("canvas"), 0.27, [0.34, 0.14, 0.115]),
    of("spider_silk", Painted(spider_silk), 1.0, PLAIN),
    of("goblin_skin", Painted(goblin_skin), 1.0, [0.72, 0.68, 0.62]),
    of("rune_stone", Painted(rune_stone), 1.0, PLAIN),
    // Worn ochre-red stain on old boards.
    of("goblin_red_wood", Scan("oak_planks"), 1.8, [0.86, 0.55, 0.43]),
    of("clay_ground", Scan("earth"), 1.3, [0.78, 0.56, 0.44]),
    of("marsh_slime", Scan("earth"), 1.18, [0.46, 0.48, 0.32]),
    of("limestone", Scan("quarry_rock"), 2.2, [0.9, 0.87, 0.8]),
    of("coal_seam", Scan("quarry_rock"), 2.0, [0.3, 0.3, 0.31]),
    of("copper_ore", Scan("quarry_rock"), 1.8, [0.6, 0.68, 0.58]),
    // Dull until it is cut into runes.
    of("crystal_raw", Scan("cut_stone"), 0.8, [0.62, 0.72, 0.74]),
    of("steel_plate", Scan("iron_plate"), 1.0, [0.76, 0.82, 0.88]),
    of("gallery_floor", Scan("gravel"), 2.0, [0.78, 0.76, 0.72]),
    // Goods that are carried, stored and belted. See art/items.gd.
    of("flint", Painted(flint), 0.5, PLAIN),
    of("pitch", Painted(pitch), 0.4, PLAIN),
    of("coal_lump", Painted(coal_lump), 0.5, PLAIN),
    of("clay_wet", Painted(clay_wet), 0.5, PLAIN),
    of("silver", Scan("iron_plate"), 0.5, [1.75, 1.8, 1.85]),
];

/// A round-headed rivet or nail: height from 0 to 1 at a distance from its middle.
fn dome(distance: f32, radius: f32) -> f32 {
    let t = (distance / radius).min(1.0);
    (1.0 - t * t).sqrt()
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

/// Glassy stone that breaks in smooth shells.
fn flint(u: f32, v: f32) -> Dab {
    let (shape, _) = facets(u, v, 4, 4, 301);
    let cloud = fbm(u, v, 5, 5, 4, 302);
    dab(&FLINT, shape * 3.0, 0.42 + cloud * 0.5 + shape * 0.08, 0.28)
}

fn pitch(u: f32, v: f32) -> Dab {
    let flow = fbm(u, v, 4, 4, 4, 303);
    dab(&PITCH, flow * 6.0, 0.45 + flow * 0.7, 0.16)
}

/// Bright broken faces, unlike charcoal, which is dull.
fn coal_lump(u: f32, v: f32) -> Dab {
    let (shape, crack) = facets(u, v, 6, 6, 304);
    dab(&COAL, shape * 6.0 + crack * 4.0, 0.34 + shape * 0.22, 0.24 + (1.0 - crack) * 0.5)
}

/// Smooth, with the drag marks of the spade that cut it.
fn clay_wet(u: f32, v: f32) -> Dab {
    let lump = fbm(u, v, 4, 4, 4, 305);
    let drag = noise(u, v + lump * 0.06, 3, 40, 306);
    dab(&CLAY, lump * 5.0 + drag * 1.2, 0.52 + lump * 0.4 + drag * 0.08, 0.55)
}

fn embers(u: f32, v: f32) -> Dab {
    let (shape, crack) = facets(u, v, 7, 7, 205);
    let heat = (1.0 - crack) * 0.9 + smooth(-0.2, 0.5, fbm(u, v, 3, 3, 3, 206)) * 0.6;
    let mut d = dab(&COAL, shape * 9.0 + crack * 9.0, 0.4 + shape * 0.2, 0.9);
    d.over = (&FIRE, heat.min(1.0));
    d.glow = heat.min(1.0);
    d
}

fn rope(u: f32, v: f32) -> Dab {
    // Strands cross at a slant, as when three are twisted together.
    let across = (v * 6.0 + u * 6.0).fract();
    let round = dome((across - 0.5).abs(), 0.5);
    let fibre = noise(u - v, v + u, 8, 64, 230);
    dab(&ROPE, round * 9.0 + fibre * 0.8, 0.26 + round * 0.3 + fibre * 0.16, 0.95)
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
