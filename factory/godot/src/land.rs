//! The land's side of `GoblinFactory`: its surface, and what was dug.
use crate::GoblinFactory;
use factory_land::{Cell, Mesh, Tool};
use godot::classes::mesh::ArrayType;
use godot::obj::EngineEnum;
use godot::prelude::*;

fn place(chunk: Cell) -> Vector3i {
    Vector3i::new(chunk[0], chunk[1], chunk[2])
}

fn vectors(list: &[[f32; 3]]) -> PackedVector3Array {
    list.iter().map(|p| Vector3::new(p[0], p[1], p[2])).collect()
}

/// For `ArrayMesh.add_surface_from_arrays`, with the kinds of ground as vertex colors.
fn arrays(mesh: &Mesh) -> VarArray {
    let mut out = VarArray::new();
    out.resize(ArrayType::MAX.ord() as usize, &Variant::nil());
    let colors: PackedColorArray =
        mesh.kinds.iter().map(|k| Color::from_rgba(k[0], k[1], k[2], k[3])).collect();
    let indices: PackedInt32Array = mesh.triangles.iter().copied().collect();
    out.set(ArrayType::VERTEX.ord() as usize, &vectors(&mesh.points).to_variant());
    out.set(ArrayType::NORMAL.ord() as usize, &vectors(&mesh.normals).to_variant());
    out.set(ArrayType::COLOR.ord() as usize, &colors.to_variant());
    out.set(ArrayType::INDEX.ord() as usize, &indices.to_variant());
    out
}

#[godot_api(secondary)]
impl GoblinFactory {
    /// Every chunk of a site's land.
    #[func]
    fn land_chunks(&self, site: GString) -> Array<Vector3i> {
        let site = self.world.layout().site_named(&site.to_string());
        let chunks = site.map_or(Vec::new(), |site| self.world.land().map().site_chunks(site));
        chunks.into_iter().map(place).collect()
    }

    /// Unique 8 m chunks within `(horiz_chunks, vert_chunks)` around any player center.
    #[func]
    fn valley_chunks_near(
        &self,
        centers: PackedVector3Array,
        horiz_chunks: i64,
        vert_chunks: i64,
    ) -> Array<Vector3i> {
        let mut seen = std::collections::BTreeSet::new();
        let h = horiz_chunks.clamp(1, 8) as i32;
        let v = vert_chunks.clamp(1, 4) as i32;
        for c in centers.as_slice() {
            let cx = (c.x / 8.0).floor() as i32;
            let cy = (c.y / 8.0).floor() as i32;
            let cz = (c.z / 8.0).floor() as i32;
            for dx in -h..=h {
                let x = cx + dx;
                if !(-39..=89).contains(&x) {
                    continue;
                }
                for dy in -v..=v {
                    let y = cy + dy;
                    if !(-12..=16).contains(&y) {
                        continue;
                    }
                    for dz in -h..=h {
                        let z = cz + dz;
                        if (-64..=64).contains(&z) {
                            seen.insert([x, y, z]);
                        }
                    }
                }
            }
        }
        seen.into_iter().map(place).collect()
    }

    /// The chunks a player at `at` should have, nearest first.
    #[func]
    fn valley_chunks_around(&self, at: Vector3, reach: i64) -> Array<Vector3i> {
        let chunks = self.world.land().map().chunks_around([at.x, at.y, at.z], reach.clamp(1, 12) as i32);
        chunks.into_iter().map(place).collect()
    }

    /// The whole untouched valley as a coarse surface for `ArrayMesh`, to see from far away.
    #[func]
    fn valley_far(&self, step: f32) -> VarArray {
        arrays(&self.world.land().map().far(step.clamp(2.0, 64.0)))
    }

    /// Height of the highest untouched ground under open sky. Depth is this less your own height.
    #[func]
    fn land_top(&self, x: f32, z: f32) -> f32 {
        self.world.land().map().top(x, z)
    }

    /// A chunk's surface in world metres: first for `ArrayMesh`, then for
    /// `ConcavePolygonShape3D`. Empty where there is no surface.
    #[func]
    fn land_surface(&self, chunk: Vector3i) -> VarArray {
        let made = self.world.land().surface([chunk.x, chunk.y, chunk.z]);
        let mut out = VarArray::new();
        if !made.triangles.is_empty() {
            out.push(&arrays(&made).to_variant());
            out.push(&vectors(&made.faces()).to_variant());
        }
        out
    }

    /// Starts working out these chunks in the background, first to last, in place of any asked
    /// for earlier. Until then `land_surface` takes several milliseconds for each.
    #[func]
    fn make_land_ahead(&self, chunks: Array<Vector3i>) {
        let chunks: Vec<Cell> = chunks.iter_shared().map(|c| [c.x, c.y, c.z]).collect();
        self.world.land().make_ahead(&chunks);
    }

    /// Whether `land_surface` will be quick for this chunk.
    #[func]
    fn land_is_ready(&self, chunk: Vector3i) -> bool {
        self.world.land().is_ready([chunk.x, chunk.y, chunk.z])
    }

    /// Chunks that changed since this was last asked.
    #[func]
    fn take_remade(&mut self) -> Array<Vector3i> {
        self.world.take_remade().into_iter().map(place).collect()
    }

    /// Digs accepted since this was last asked, as bytes for the other players.
    #[func]
    fn take_digs(&mut self) -> Array<PackedByteArray> {
        self.world.take_digs().into_iter().map(|tool| PackedByteArray::from(tool.write())).collect()
    }

    /// Repeats a dig that the host accepted. Returns false if the packet is unreadable.
    #[func]
    fn follow_dig(&mut self, tool: PackedByteArray) -> bool {
        let Some(tool) = Tool::read(tool.as_slice()) else {
            return false;
        };
        self.world.follow(tool);
        true
    }

    /// True if Undo/Redo rewound terrain chunks since last check.
    #[func]
    fn take_land_rewound(&mut self) -> bool {
        std::mem::take(&mut self.world.land_rewound)
    }

    /// Everything that was dug or filled. Compress it before saving or sending.
    #[func]
    fn land_save(&self) -> PackedByteArray {
        self.world.land().save().into()
    }

    /// False, with nothing changed, if it is damaged.
    #[func]
    fn land_restore(&mut self, save: PackedByteArray) -> bool {
        self.world.restore_land(save.as_slice())
    }

    /// The same text on two computers means the same land.
    #[func]
    fn land_checksum(&self) -> GString {
        GString::from(&format!("{:016x}", self.world.land().checksum()))
    }

    /// Metres from a place to the surface of the land, up to 1. Negative inside.
    #[func]
    fn land_distance(&self, at: Vector3) -> f32 {
        self.world.land().distance([at.x, at.y, at.z])
    }

    #[func]
    fn land_soil(&self, at: Vector3) -> i64 {
        self.world.land().soil_at([at.x, at.y, at.z]) as i64
    }

    /// 1 for each place that is at the surface of the land, otherwise 0.
    #[func]
    fn on_ground(&self, places: PackedVector3Array) -> PackedByteArray {
        let land = self.world.land();
        places.as_slice().iter().map(|p| u8::from(land.distance([p.x, p.y, p.z]).abs() < 0.15)).collect()
    }
}
