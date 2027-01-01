//! Lets Godot use the trial's land.
use godot::classes::mesh::ArrayType;
use godot::obj::EngineEnum;
use godot::prelude::*;
use trial_land::{Done, Land, Map, Mesh, Tool};

struct Extension;

#[gdextension]
unsafe impl ExtensionLibrary for Extension {}

#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct TrialLand {
    land: Land,
}

fn plain(v: Vector3) -> [f32; 3] {
    [v.x, v.y, v.z]
}

fn cell(v: Vector3i) -> [i32; 3] {
    [v.x, v.y, v.z]
}

fn vectors(list: &[[f32; 3]]) -> PackedVector3Array {
    list.iter().map(|p| Vector3::new(p[0], p[1], p[2])).collect()
}

fn millimetres(v: Vector3) -> [i32; 3] {
    plain(v).map(|v| (v * 1000.0).round() as i32)
}

fn arrays(mesh: &Mesh) -> VarArray {
    let mut out = VarArray::new();
    if mesh.triangles.is_empty() {
        return out;
    }
    out.resize(ArrayType::MAX.ord() as usize, &Variant::nil());
    out.set(ArrayType::VERTEX.ord() as usize, &vectors(&mesh.points).to_variant());
    out.set(ArrayType::NORMAL.ord() as usize, &vectors(&mesh.normals).to_variant());
    let indices: PackedInt32Array = mesh.triangles.iter().copied().collect();
    out.set(ArrayType::INDEX.ord() as usize, &indices.to_variant());
    out
}

#[godot_api]
impl TrialLand {
    #[func]
    fn quarry() -> Gd<TrialLand> {
        Gd::from_object(TrialLand { land: Land::new(Map::Quarry) })
    }

    #[func]
    fn hills() -> Gd<TrialLand> {
        Gd::from_object(TrialLand { land: Land::new(Map::Hills) })
    }

    /// Tools as bytes, ready to send to the host.
    #[func]
    fn carve(at: Vector3, radius: f32) -> PackedByteArray {
        Tool::Carve { at: millimetres(at), radius: (radius * 1000.0) as i32 }.write().into()
    }

    #[func]
    fn fill(at: Vector3, radius: f32) -> PackedByteArray {
        Tool::Fill { at: millimetres(at), radius: (radius * 1000.0) as i32 }.write().into()
    }

    #[func]
    fn flatten(at: Vector3, radius: f32) -> PackedByteArray {
        Tool::Flatten { at: millimetres(at), radius: (radius * 1000.0) as i32 }.write().into()
    }

    #[func]
    fn grade(from: Vector3, to: Vector3, width: f32) -> PackedByteArray {
        let (from, to) = (millimetres(from), millimetres(to));
        Tool::Grade { from, to, width: (width * 1000.0) as i32 }.write().into()
    }

    /// Changes the land. Returns `spoil` in litres, `crumbs`, and the `chunks` to make again.
    /// Empty if the bytes are not a tool.
    #[func]
    fn apply(&mut self, tool: PackedByteArray) -> VarDictionary {
        let mut out = VarDictionary::new();
        if let Some(tool) = Tool::read(tool.as_slice()) {
            let Done { spoil, crumbs, chunks } = self.land.apply(tool);
            out.set("spoil", spoil);
            out.set("crumbs", crumbs as i64);
            let chunks: Array<Vector3i> = chunks.iter().map(|c| Vector3i::new(c[0], c[1], c[2])).collect();
            out.set("chunks", &chunks);
        }
        out
    }

    #[func]
    fn load(&mut self, chunk: Vector3i) {
        self.land.load(cell(chunk));
    }

    #[func]
    fn unload(&mut self, chunk: Vector3i) {
        self.land.unload(cell(chunk));
    }

    /// For `ArrayMesh.add_surface_from_arrays`. Empty where there is no surface.
    #[func]
    fn surface(&self, chunk: Vector3i, far: u32) -> VarArray {
        arrays(&self.land.surface(cell(chunk), far))
    }

    /// A chunk at full detail: first as `surface` gives it, then for `ConcavePolygonShape3D`.
    #[func]
    fn chunk(&self, chunk: Vector3i) -> VarArray {
        let made = self.land.surface(cell(chunk), 0);
        let mut out = VarArray::new();
        out.push(&arrays(&made).to_variant());
        out.push(&vectors(&made.faces()).to_variant());
        out
    }

    #[func]
    fn distance(&self, at: Vector3) -> f32 {
        self.land.distance(plain(at))
    }

    #[func]
    fn touches(&self, pose: Transform3D, half: Vector3) -> bool {
        let basis = pose.basis;
        let turn = [plain(basis.col_a()), plain(basis.col_b()), plain(basis.col_c())];
        self.land.touches(plain(pose.origin), turn, plain(half))
    }

    /// How far down the ground is, or -1 if it is farther than `most`.
    #[func]
    fn ground_below(&self, from: Vector3, most: f32) -> f32 {
        self.land.ground_below(plain(from), most).unwrap_or(-1.0)
    }

    /// As text, because Godot has no unsigned 64-bit numbers.
    #[func]
    fn checksum(&self) -> GString {
        GString::from(&format!("{:016x}", self.land.hash()))
    }

    #[func]
    fn save(&self) -> PackedByteArray {
        self.land.save().into()
    }

    #[func]
    fn restore(&mut self, save: PackedByteArray) -> bool {
        self.land.restore(save.as_slice())
    }

    #[func]
    fn changed(&self) -> Array<Vector3i> {
        self.land.changed().map(|c| Vector3i::new(c[0], c[1], c[2])).collect()
    }
}
