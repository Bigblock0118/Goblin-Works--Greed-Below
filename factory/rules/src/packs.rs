//! What each goblin carries. Building materials are the crew's, but mined ore is in somebody's arms,
//! and in a campaign those hold only so much.
//!
//! The stock still counts all carried ore together, so saves, undo and the iron count need nothing new.
//! Only what the guests hold is noted here. The rest is the host's, which is where ore goes when a
//! guest leaves or a save is loaded.
use crate::{
    commands::{Outcome, ensure, refuse},
    world::World,
};

/// How much raw iron ore a goblin can carry in a campaign. Other ores are still the crew's.
pub const ARMFUL: i64 = 8;
/// The player whose computer runs the world.
const HOST: i64 = 1;

impl World {
    /// The ore that this player carries.
    pub fn carried_by(&self, actor: i64) -> i64 {
        if actor <= HOST {
            self.save.stock.raw_ore - self.packs.values().sum::<i64>()
        } else {
            self.packs.get(&actor).copied().unwrap_or(0)
        }
    }

    /// What every guest carries, for telling them.
    pub fn packs(&self) -> impl Iterator<Item = (i64, i64)> {
        self.packs.iter().map(|(&actor, &ore)| (actor, ore))
    }

    /// For a guest's computer, which is told by the host.
    pub fn set_packs(&mut self, packs: impl Iterator<Item = (i64, i64)>) {
        self.packs = packs.collect();
    }

    /// A guest left. The host gets what they carried, so that none of it is lost.
    pub fn drop_pack(&mut self, actor: i64) {
        self.packs.remove(&actor);
    }

    /// Notes whose ore it is that a command added to the stock or took from it.
    pub(crate) fn note_carried(&mut self, before: i64) {
        let by = self.save.stock.raw_ore - before;
        if self.current_actor > HOST && by != 0 {
            let pack = self.packs.entry(self.current_actor).or_default();
            *pack += by;
            if *pack <= 0 {
                self.packs.remove(&self.current_actor);
            }
        }
    }

    /// Would this player have less than nothing, now that the stock has changed by `moved`?
    pub(crate) fn short_of_ore(&self, moved: i64) -> bool {
        let noted = if self.current_actor > HOST { moved } else { 0 };
        self.carried_by(self.current_actor) + noted < 0
    }

    pub(crate) fn arms_full(&self) -> bool {
        self.save.stock.gated && self.carried_by(self.current_actor) >= ARMFUL
    }

    pub(crate) fn need_free_arms(&self) -> Outcome {
        if self.arms_full() {
            return refuse(format!(
                "Your arms are full ({ARMFUL} ore). Feed a machine or a bin, or let a lift or cart do the carrying."
            ));
        }
        Ok(())
    }

    pub(crate) fn need_carried_ore(&self) -> Outcome {
        ensure(
            self.carried_by(self.current_actor) > 0,
            "No raw ore carried. Mine the quarry floor with your Pickaxe.",
        )
    }
}
