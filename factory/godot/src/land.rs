//! Lets Godot ask for the natural surface of the map's blocks.
use factory_land::{Block, surface};
use godot::classes::mesh::ArrayType;
use godot::obj::EngineEnum;
use godot::prelude::*;

#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct GoblinLand {}

fn plain(v: Vector3) -> [f32; 3] {
    [v.x, v.y, v.z]
}

#[godot_api]
impl GoblinLand {
    /// `blocks` are dictionaries of `xf`, `half`, `kind`, `rough` and `grid`. Returns arrays for
    /// `ArrayMesh.add_surface_from_arrays`, with the kinds as vertex colors, or an empty array.
    #[func]
    fn surface(blocks: Array<VarDictionary>, from: Vector3, to: Vector3, step: f32) -> VarArray {
        let read = |dict: VarDictionary| {
            let xf: Transform3D = dict.get("xf")?.try_to().ok()?;
            Some(Block {
                at: plain(xf.origin),
                half: plain(dict.get("half")?.try_to().ok()?),
                turn: [plain(xf.basis.col_a()), plain(xf.basis.col_b()), plain(xf.basis.col_c())],
                kind: dict.get("kind")?.try_to::<i64>().ok()?.clamp(0, 3) as usize,
                grid: dict.get("grid")?.try_to().ok()?,
                rough: dict.get("rough")?.try_to().ok()?,
            })
        };
        let Some(blocks) = blocks.iter_shared().map(read).collect::<Option<Vec<_>>>() else {
            godot_error!("The land could not read its blocks.");
            return VarArray::new();
        };
        let made = surface(&blocks, plain(from), plain(to), step.max(0.05));
        if made.triangles.is_empty() {
            return VarArray::new();
        }
        let vectors = |list: &[[f32; 3]]| -> PackedVector3Array {
            list.iter().map(|p| Vector3::new(p[0], p[1], p[2])).collect()
        };
        let colors: PackedColorArray =
            made.kinds.iter().map(|k| Color::from_rgba(k[0], k[1], k[2], k[3])).collect();
        let mut arrays = VarArray::new();
        arrays.resize(ArrayType::MAX.ord() as usize, &Variant::nil());
        let indices: PackedInt32Array = made.triangles.iter().copied().collect();
        arrays.set(ArrayType::VERTEX.ord() as usize, &vectors(&made.points).to_variant());
        arrays.set(ArrayType::NORMAL.ord() as usize, &vectors(&made.normals).to_variant());
        arrays.set(ArrayType::COLOR.ord() as usize, &colors.to_variant());
        arrays.set(ArrayType::INDEX.ord() as usize, &indices.to_variant());
        arrays
    }
}
