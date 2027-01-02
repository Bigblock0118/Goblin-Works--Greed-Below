//! The land as the rules see it: what digging costs, what it is refused for, and which
//! machines lose the ground they stand on.
use crate::{
    commands::{Outcome, ensure},
    history::{LandEdit, WorldDelta},
    layout::Layout,
    maths::{Pose, Vec3, vec3},
    parts::Id,
    world::World,
};
use factory_land::{Cell, Land, Map, Tool, Valley, ValleyBounds};
use std::{
    collections::BTreeSet,
    sync::{Arc, Mutex},
};

const VALLEY_BOUNDS: ValleyBounds = ValleyBounds {
    min: [-512.0, -96.0, -704.0],
    max: [968.0, 128.0, 704.0],
    dig_min: [-448.0, -88.0, -640.0],
    dig_max: [904.0, 120.0, 640.0],
};

/// How near the ground a part must be to stand on it or be fixed to it, in metres. Natural
/// ground is worn a little below the level that parts are placed at.
pub(crate) const FOOTING: f32 = 0.12;
/// Cutting into the ground by less than this does not count, as with parts.
const SLACK: f32 = 0.02;

/// Working out the untouched land takes a moment, and every new world has the same one.
static LAST_MAP: Mutex<Option<Arc<Map>>> = Mutex::new(None);

pub(crate) fn land_of(layout: &Layout) -> Land {
    let middles: Vec<[f32; 3]> =
        layout.sites.iter().map(|site| [site.origin.x, site.origin.y, site.origin.z]).collect();
    let mut last = LAST_MAP.lock().unwrap();
    let valley = layout.valley.then(|| Valley {
        bounds: VALLEY_BOUNDS,
        carves: layout.carves.clone(),
        trails: layout.trails.clone(),
        footprints: layout.footprints.clone(),
    });
    let map = match &*last {
        Some(map) if map.is_made_of(&layout.land, &middles, valley.as_ref()) => map.clone(),
        _ => Arc::new(match valley {
            Some(valley) => Map::new_valley(layout.land.clone(), &middles, valley),
            None => Map::new(layout.land.clone(), &middles),
        }),
    };
    *last = Some(map.clone());
    Land::new(map)
}

fn plain(v: Vec3) -> [f32; 3] {
    [v.x, v.y, v.z]
}

/// Whether a box of this half size, made bigger by `grow` on every side, reaches into the land.
pub(crate) fn reaches(land: &Land, pose: &Pose, half: Vec3, grow: f32) -> bool {
    land.touches(plain(pose.origin), pose.basis.columns().map(plain), plain(half + Vec3::ONE * grow))
}

impl World {
    pub fn land(&self) -> &Land {
        &self.land
    }

    pub(crate) fn in_ground(&self, pose: &Pose, half: Vec3) -> bool {
        reaches(&self.land, pose, half, -SLACK)
    }

    pub(crate) fn line_hits_ground(&self, from: Vec3, to: Vec3) -> bool {
        self.land.crosses(plain(from), plain(to))
    }

    /// Digs, fills, levels or cuts a ramp.
    pub(crate) fn dig(&mut self, tool: Tool) -> Outcome {
        if !tool.allowed() {
            return Err("That is too much to dig at once.".into());
        }
        let before = self.land.clone();
        let near = self.parts_near(tool.bounds());
        let hanging = if near.is_empty() { 0 } else { self.hanging() };
        let done = self.land.apply(tool);
        let tool_pos = match tool {
            Tool::Carve { at, .. } | Tool::Fill { at, .. } | Tool::Flatten { at, .. } => {
                vec3(at[0] as f32 * 0.001, at[1] as f32 * 0.001, at[2] as f32 * 0.001)
            }
            Tool::Grade { to, .. } => vec3(to[0] as f32 * 0.001, to[1] as f32 * 0.001, to[2] as f32 * 0.001),
        };
        let boundary_msg = if self.layout.valley {
            if tool_pos.y <= -86.5 {
                Some("Bedrock — nothing cuts deeper.")
            } else if tool_pos.x <= -246.0 || tool_pos.x >= 646.0 || tool_pos.z.abs() >= 446.0 {
                Some("Valley wall — world edge.")
            } else {
                None
            }
        } else {
            let site = self.layout.site_at(tool_pos);
            let local = tool_pos - self.layout.sites[site].origin;
            if local.y <= -13.5 {
                Some("Bedrock — nothing cuts deeper.")
            } else if local.x.abs() >= 26.0 || local.z.abs() >= 26.0 {
                Some("Valley wall — world edge.")
            } else {
                None
            }
        };
        let problem = if done.chunks.is_empty() {
            Some(boundary_msg.unwrap_or("Nothing to change there."))
        } else if self.save.stock.stone + done.spoil < 0 {
            Some("Not enough stone. Dig some first.")
        } else if done.spoil < 0 && self.over_gorge(tool_pos) {
            Some("Loose fill slides off into the gorge. It takes a bridge to cross.")
        } else {
            None
        };
        let fits = problem.map_or(Ok(()), |problem| Err(problem.into()));
        if let Err(problem) = fits.and_then(|()| self.ground_problem(&before, &near, hanging)) {
            self.land = before;
            return Err(problem);
        }
        self.save.stock.stone += done.spoil;
        if let Tool::Carve { .. } = tool {
            if done.spoil > 0 {
                // With full arms the digging goes on, and iron ore stays in the seam's count.
                let no_room = self.ore_at(tool_pos) == 0 && self.arms_full();
                if self.layout.has_ore(tool_pos) && self.ore_left(tool_pos) && !no_room {
                    let cargo = self.take_ore(tool_pos);
                    self.save.stock.store(cargo, 1);
                }
                if self.save.stock.gated {
                    self.save.stock.flint += (done.spoil / 600).clamp(1, 2);
                }
            }
        }
        let air = |&at: &usize| {
            let node = &self.wiring.nodes[at];
            !self.save.loose.contains(&self.save.machines[at].id)
                && !reaches(&before, &node.pose, node.half, FOOTING)
        };
        let afloat = near.iter().copied().filter(air).map(|at| self.save.machines[at].id).collect();
        self.settle_footing(&before, near, &BTreeSet::new());
        let patch = self.land.changes_since(&before);
        self.push_delta(WorldDelta { land: Some(LandEdit { patch, afloat }), ..WorldDelta::default() });
        self.remake.extend(done.chunks);
        self.digs.push(tool);
        self.ground_changed();
        Ok(())
    }

    /// Why the parts near a change of ground don't allow it, if they don't.
    pub(crate) fn ground_problem(&self, before: &Land, near: &[usize], hanging: usize) -> Outcome {
        let buried = near.iter().any(|&at| {
            let node = &self.wiring.nodes[at];
            self.in_ground(&node.pose, node.half) && !reaches(before, &node.pose, node.half, -SLACK)
        });
        ensure(!buried, "A part is in the way.")?;
        ensure(near.is_empty() || self.hanging() <= hanging, "A bridge rests on that.")
    }

    /// Works out which of these parts lost the ground they stood on, or got it back. The ones in
    /// `afloat` never needed any.
    pub(crate) fn settle_footing(&mut self, before: &Land, near: Vec<usize>, afloat: &BTreeSet<Id>) {
        // A load that hangs from a winch or a hinge needs no ground, and a hauler finds its own.
        let stands = |&at: &usize| self.wiring.nodes[at].driver.is_none() && !self.is_hauler(at);
        let near: Vec<usize> = near.into_iter().filter(stands).collect();
        for at in near {
            let (id, node) = (self.save.machines[at].id, &self.wiring.nodes[at]);
            if reaches(&self.land, &node.pose, node.half, FOOTING) {
                self.save.loose.remove(&id);
            } else if reaches(before, &node.pose, node.half, FOOTING) && !afloat.contains(&id) {
                self.save.loose.insert(id);
            }
        }
    }

    pub(crate) fn on_ground(&self, id: Id) -> bool {
        self.find(id).is_some_and(|at| {
            let node = &self.wiring.nodes[at];
            reaches(&self.land, &node.pose, node.half, FOOTING)
        })
    }

    /// Whether a part stands on the ground, or did until it was dug away.
    pub(crate) fn needs_ground(&self, id: Id) -> bool {
        let stands = |at: usize| self.wiring.nodes[at].driver.is_none() && !self.is_hauler(at);
        self.save.loose.contains(&id) || self.find(id).is_some_and(stands) && self.on_ground(id)
    }

    /// How many grounded parts stand right over a prospective dig sphere.
    pub fn unanchored_near_dig(&self, at: Vec3, radius: f32) -> i64 {
        let reach = radius + 0.35;
        (0..self.save.machines.len())
            .filter(|&idx| {
                let id = self.save.machines[idx].id;
                if self.wiring.nodes[idx].driver.is_some() || self.is_hauler(idx) || self.save.loose.contains(&id) {
                    return false;
                }
                let node = &self.wiring.nodes[idx];
                let foot_y = node.pose.origin.y - node.half.y;
                let dx = (node.pose.origin.x - at.x).abs() - node.half.x;
                let dz = (node.pose.origin.z - at.z).abs() - node.half.z;
                let dy = (foot_y - at.y).abs();
                dx <= reach
                    && dz <= reach
                    && dy <= reach
                    && reaches(&self.land, &node.pose, node.half, FOOTING)
            })
            .count() as i64
    }

    /// Repeats a dig that the host accepted. What it earned and loosened comes with the state.
    pub fn follow(&mut self, tool: Tool) {
        let done = self.land.apply(tool);
        self.remake.extend(done.chunks);
        self.ground_changed();
    }

    /// Replaces all digging. False, with nothing changed, if it is damaged.
    pub fn restore_land(&mut self, save: &[u8]) -> bool {
        let Some(chunks) = self.land.restore(save) else { return false };
        self.remake.extend(chunks);
        self.ground_changed();
        true
    }

    /// Chunks whose surface changed since this was last asked.
    pub fn take_remade(&mut self) -> Vec<Cell> {
        std::mem::take(&mut self.remake).into_iter().collect()
    }

    /// Digs accepted since this was last asked, for the other players.
    pub fn take_digs(&mut self) -> Vec<Tool> {
        std::mem::take(&mut self.digs)
    }

    /// Whether a machine has to stop because the ground it or its support stood on is gone.
    pub(crate) fn ungrounded(&self, at: usize) -> bool {
        if self.save.loose.is_empty() {
            return false;
        }
        let mut id: Id = self.save.machines[at].id;
        for _ in 0..100 {
            if self.save.loose.contains(&id) {
                return true;
            }
            match self.part(id) {
                Some(part) if part.on != 0 => id = part.on,
                _ => break,
            }
        }
        false
    }
}
