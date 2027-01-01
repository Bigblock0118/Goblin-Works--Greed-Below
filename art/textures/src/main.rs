//! Paints every base texture in the game and writes the Godot materials that use them.
//! Run `cargo run --release` in this folder. Name materials to paint only those.

mod materials;
mod noise;
mod palette;

use image::{RgbImage, codecs::jpeg::JpegEncoder, imageops};
use materials::{ALL, Dab, Material};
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

/// The shared look: worn raised edges, grime in hollows and soft brush steps.
fn finish(material: &Material) -> [RgbImage; 4] {
    let point = |i: usize| ((i % SIZE) as f32 / SIZE as f32, (i / SIZE) as f32 / SIZE as f32);
    let dabs: Vec<Dab> = (0..SIZE * SIZE).map(|i| (material.paint)(point(i).0, point(i).1)).collect();
    let high: Vec<f32> = dabs.iter().map(|d| d.high).collect();
    let (near, far) = (blur(&high, 3), blur(&high, 14));
    let spread = (high.iter().zip(&far).map(|(h, f)| (h - f).powi(2)).sum::<f32>() / high.len() as f32)
        .sqrt()
        .max(0.8);
    let millimetres = material.metres * 1000.0 / SIZE as f32;
    let image = || RgbImage::new(SIZE as u32, SIZE as u32);
    let mut out = [image(), image(), image(), image()];
    for (i, d) in dabs.iter().enumerate() {
        let (u, v) = point(i);
        let edge = ((high[i] - near[i]) / spread).clamp(-1.0, 1.0);
        let hollow = ((high[i] - far[i]) / spread).clamp(-1.5, 1.5);
        let mut tone = d.tone + edge * 0.1 + hollow * 0.055;
        // Half brush steps, half smooth.
        let steps = tone * 9.0;
        let stepped = (steps.floor() + noise::smooth(0.3, 0.7, steps.fract())) / 9.0;
        tone = tone * 0.5 + stepped * 0.5;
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

fn write_material(material: &Material, glows: bool, folder: &Path) {
    let Material { name, metres, wide, fit, .. } = *material;
    let mut files = vec![("albedo", "1"), ("normal", "2"), ("orm", "3")];
    if glows {
        files.push(("glow", "4"));
    }
    let class = if wide { "ShaderMaterial" } else { "ORMMaterial3D" };
    let mut text = format!("[gd_resource type=\"{class}\" format=3]\n\n");
    for (kind, id) in files {
        writeln!(
            text,
            "[ext_resource type=\"Texture2D\" path=\"res://art/textures/{name}_{kind}.jpg\" id=\"{id}\"]"
        )
        .unwrap();
    }
    if wide {
        text += "[ext_resource type=\"Texture2D\" path=\"res://art/textures/patches.jpg\" id=\"5\"]\n";
        text += "[ext_resource type=\"Shader\" path=\"res://art/ground.gdshader\" id=\"6\"]\n";
    }
    writeln!(text, "\n[resource]\nresource_name = \"{name}\"").unwrap();
    if wide {
        text += "shader = ExtResource(\"6\")\n";
        for (slot, id) in [("albedo_texture", 1), ("normal_texture", 2), ("orm_texture", 3), ("patches", 5)] {
            writeln!(text, "shader_parameter/{slot} = ExtResource(\"{id}\")").unwrap();
        }
        writeln!(text, "shader_parameter/metres = {metres:?}").unwrap();
        fs::write(folder.join(format!("{name}.tres")), text).expect("write material");
        return;
    }
    text += "albedo_texture = ExtResource(\"1\")\norm_texture = ExtResource(\"3\")\nnormal_enabled = true\nnormal_texture = ExtResource(\"2\")\n";
    if glows {
        text += "emission_enabled = true\nemission_energy_multiplier = 2.0\nemission = Color(0, 0, 0, 1)\nemission_texture = ExtResource(\"4\")\n";
    }
    let scale = if fit { 1.0 } else { 1.0 / metres };
    writeln!(text, "uv1_scale = Vector3({scale}, {scale}, 1)\ntexture_filter = 5").unwrap();
    fs::write(folder.join(format!("{name}.tres")), text).expect("write material");
}

/// Large soft light and dark patches that `wide` materials are multiplied by.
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
                let [albedo, normal, orm, glow] = finish(material);
                let path = |kind: &str| textures.join(format!("{}_{kind}.jpg", material.name));
                save(&albedo, &path("albedo"), false);
                save(&normal, &path("normal"), true);
                save(&orm, &path("orm"), false);
                let glows = glow.pixels().any(|p| p.0 != [0, 0, 0]);
                if glows {
                    save(&glow, &path("glow"), false);
                }
                write_material(material, glows, materials);
            });
        }
    });
    // One picture of everything, for checking by eye. It is not part of the game.
    if only.is_empty() {
        let (tile, across) = (256, 6);
        let mut sheet = RgbImage::new(tile * across, tile * (ALL.len() as u32).div_ceil(across));
        for (i, material) in ALL.iter().enumerate() {
            let albedo = image::open(textures.join(format!("{}_albedo.jpg", material.name)))
                .expect("read texture")
                .to_rgb8();
            let small = imageops::resize(&albedo, tile, tile, imageops::FilterType::Triangle);
            let (x, y) = (i as u32 % across * tile, i as u32 / across * tile);
            imageops::replace(&mut sheet, &small, x as i64, y as i64);
        }
        sheet.save(Path::new(env!("CARGO_MANIFEST_DIR")).join("target/sheet.png")).expect("write sheet");
    }
    println!("Painted {} materials in {}", chosen.len(), textures.display());
}
