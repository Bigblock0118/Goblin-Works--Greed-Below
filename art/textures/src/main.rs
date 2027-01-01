//! Writes the Godot material for everything in the game, and paints the textures that
//! are not photo scans.
//! Run `cargo run --release` in this folder. Name materials to paint only those.

mod materials;
mod noise;
mod palette;

use image::{RgbImage, codecs::jpeg::JpegEncoder};
use materials::{ALL, Dab, Material, Source};
use std::{fmt::Write as _, fs, io::BufWriter, path::Path};

const SIZE: usize = 1024;

/// Averages each point with its neighbours, wrapping at the edges.
fn blur(field: &[f32], radius: usize) -> Vec<f32> {
    let mut now = field.to_vec();
    for step in [1, SIZE, 1, SIZE] {
        let mut next = vec![0.0; now.len()];
        for line in 0..SIZE {
            let at = |i: usize| if step == 1 { line * SIZE + i % SIZE } else { (i % SIZE) * SIZE + line };
            let mut sum: f32 = (0..=radius * 2).map(|i| now[at(i + SIZE - radius)]).sum();
            for i in 0..SIZE {
                next[at(i)] = sum / (radius * 2 + 1) as f32;
                sum += now[at(i + radius + 1)] - now[at(i + SIZE - radius)];
            }
        }
        now = next;
    }
    now
}

/// What every surface shares: worn raised edges, and grime and shade in hollows.
fn finish(metres: f32, paint: fn(f32, f32) -> Dab) -> [RgbImage; 4] {
    let point = |i: usize| ((i % SIZE) as f32 / SIZE as f32, (i / SIZE) as f32 / SIZE as f32);
    let dabs: Vec<Dab> = (0..SIZE * SIZE).map(|i| paint(point(i).0, point(i).1)).collect();
    let high: Vec<f32> = dabs.iter().map(|d| d.high).collect();
    let (near, far) = (blur(&high, 3), blur(&high, 14));
    let spread = (high.iter().zip(&far).map(|(h, f)| (h - f).powi(2)).sum::<f32>() / high.len() as f32)
        .sqrt()
        .max(0.8);
    let millimetres = metres * 1000.0 / SIZE as f32;
    let image = || RgbImage::new(SIZE as u32, SIZE as u32);
    let mut out = [image(), image(), image(), image()];
    for (i, d) in dabs.iter().enumerate() {
        let (u, v) = point(i);
        let edge = ((high[i] - near[i]) / spread).clamp(-1.0, 1.0);
        let hollow = ((high[i] - far[i]) / spread).clamp(-1.5, 1.5);
        let mut tone = d.tone + edge * 0.05 + hollow * 0.06;
        tone += noise::fbm(u, v, 90, 90, 3, 998) * 0.05;
        let (base, over) = (palette::at(d.base, tone), palette::at(d.over.0, tone));
        let warm = noise::fbm(u, v, 3, 3, 2, 999) * 0.03;
        let color = [0, 1, 2].map(|c| {
            let mixed = base[c] + (over[c] - base[c]) * d.over.1.clamp(0.0, 1.0);
            mixed * (1.0 + [warm, 0.0, -warm][c])
        });
        let (x, y) = (i % SIZE, i / SIZE);
        let slope = |a: usize, b: usize| (high[a] - high[b]) / (2.0 * millimetres);
        let right = slope(y * SIZE + (x + 1) % SIZE, y * SIZE + (x + SIZE - 1) % SIZE);
        let down = slope((y + 1) % SIZE * SIZE + x, (y + SIZE - 1) % SIZE * SIZE + x);
        let length = (right * right + down * down + 1.0).sqrt();
        let shade = 1.0 - (-hollow).max(0.0) * 0.4;
        let pixels = [
            color,
            [0.5 - right / length * 0.5, 0.5 + down / length * 0.5, 0.5 + 0.5 / length],
            [shade, d.rough - edge * 0.08, d.metal],
            palette::at(d.over.0, 0.55).map(|c| c * d.glow),
        ];
        for (image, pixel) in out.iter_mut().zip(pixels) {
            image.put_pixel(
                x as u32,
                y as u32,
                image::Rgb(pixel.map(|c| (c.clamp(0.0, 1.0) * 255.0).round() as u8)),
            );
        }
    }
    out
}

fn save(image: &RgbImage, path: &Path, normal: bool) {
    let file = BufWriter::new(fs::File::create(path).expect("create texture"));
    JpegEncoder::new_with_quality(file, 92).encode_image(image).expect("write texture");
    // Tell Godot how to import it, once. Godot fills in the rest and keeps the file's id.
    let settings = path.with_extension("jpg.import");
    if !settings.exists() {
        let text = format!(
            "[remap]\n\nimporter=\"texture\"\ntype=\"CompressedTexture2D\"\n\n[params]\n\ncompress/mode=2\ncompress/normal_map={}\nmipmaps/generate=true\ndetect_3d/compress_to=0\n",
            i32::from(normal)
        );
        fs::write(settings, text).expect("write import settings");
    }
}

fn write_material(material: &Material, file: &str, glows: bool, folder: &Path) {
    let Material { name, metres, tint: [r, g, b], .. } = *material;
    let mut text = String::from("[gd_resource type=\"ORMMaterial3D\" format=3]\n\n");
    for (i, kind) in ["albedo", "normal", "orm", "glow"].iter().enumerate().take(if glows { 4 } else { 3 }) {
        let path = format!("res://art/textures/{file}_{kind}.jpg");
        writeln!(text, "[ext_resource type=\"Texture2D\" path=\"{path}\" id=\"{}\"]", i + 1).unwrap();
    }
    writeln!(text, "\n[resource]\nresource_name = \"{name}\"\nalbedo_color = Color({r}, {g}, {b}, 1)")
        .unwrap();
    text += "albedo_texture = ExtResource(\"1\")\norm_texture = ExtResource(\"3\")\nnormal_enabled = true\nnormal_texture = ExtResource(\"2\")\n";
    if glows {
        text += "emission_enabled = true\nemission_energy_multiplier = 2.0\nemission = Color(0, 0, 0, 1)\nemission_texture = ExtResource(\"4\")\n";
    }
    let scale = if metres == 0.0 { 1.0 } else { 1.0 / metres };
    writeln!(text, "uv1_scale = Vector3({scale}, {scale}, 1)\ntexture_filter = 5").unwrap();
    fs::write(folder.join(format!("{name}.tres")), text).expect("write material");
}

/// Large soft patches that break up wide ground.
fn patches() -> RgbImage {
    RgbImage::from_fn(256, 256, |x, y| {
        let light = 0.86 + noise::fbm(x as f32 / 256.0, y as f32 / 256.0, 3, 3, 4, 7) * 0.32;
        image::Rgb([1.0, 0.985, 0.96].map(|c| ((light * c).clamp(0.0, 1.0) * 255.0) as u8))
    })
}

fn main() {
    let only: Vec<String> = std::env::args().skip(1).collect();
    let art = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../game/art");
    let (textures, materials) = (art.join("textures"), art.join("materials"));
    fs::create_dir_all(&textures).expect("make texture folder");
    fs::create_dir_all(&materials).expect("make material folder");
    save(&patches(), &textures.join("patches.jpg"), false);
    let chosen: Vec<&Material> =
        ALL.iter().filter(|m| only.is_empty() || only.iter().any(|n| n == m.name)).collect();
    std::thread::scope(|scope| {
        for material in &chosen {
            let (textures, materials) = (&textures, &materials);
            scope.spawn(move || {
                let paint = match material.source {
                    Source::Scan(file) => return write_material(material, file, false, materials),
                    Source::Painted(paint) => paint,
                };
                // A tile that fits its face is about as big as a beam's end.
                let metres = if material.metres == 0.0 { 0.25 } else { material.metres };
                let [albedo, normal, orm, glow] = finish(metres, paint);
                let path = |kind: &str| textures.join(format!("{}_{kind}.jpg", material.name));
                save(&albedo, &path("albedo"), false);
                save(&normal, &path("normal"), true);
                save(&orm, &path("orm"), false);
                let glows = glow.pixels().any(|p| p.0 != [0, 0, 0]);
                if glows {
                    save(&glow, &path("glow"), false);
                }
                write_material(material, material.name, glows, materials);
            });
        }
    });
    println!("Made {} materials in {}", chosen.len(), materials.display());
}
