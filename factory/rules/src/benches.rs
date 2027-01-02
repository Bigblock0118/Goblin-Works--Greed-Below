use crate::{
    maths::Vec3,
    parts::{Id, Kind, Part},
    world::Save,
};

/// Benches and anvils used to stand chest high to a goblin. Parts are saved by their middles, so in a
/// save from then they come down by half of what was taken off, and whatever stood on them by all of it.
pub(crate) fn lower_old_benches(save: &mut Save) {
    if save.stock.unlock_rules >= 2 {
        return;
    }
    let old: Vec<(Id, Vec3, f64, f64)> = save
        .machines
        .iter()
        .filter_map(|machine| {
            let was = match machine.part.kind {
                Kind::Workbench => 0.95,
                Kind::Anvil => 0.9,
                _ => return None,
            };
            Some((machine.id, machine.part.origin(), was, was - f64::from(machine.part.size().y)))
        })
        .collect();
    for (id, middle, was, less) in old {
        for machine in &mut save.machines {
            let (at, size) = (machine.part.origin(), machine.part.size());
            let on_it = (at.x - middle.x).abs() < 0.8
                && (at.z - middle.z).abs() < 0.8
                && (at.y - size.y / 2.0 - middle.y - was as f32 / 2.0).abs() < 0.03;
            if machine.id == id {
                machine.part.at[1] -= less / 2.0;
            } else if on_it {
                machine.part.at[1] -= less;
            }
        }
    }
    let lower = |part: &mut Part| match part.kind {
        Kind::Workbench => part.at[1] -= 0.175,
        Kind::Anvil => part.at[1] -= 0.14,
        _ => {}
    };
    save.blueprints.iter_mut().flat_map(|(_, parts)| parts).for_each(lower);
}
