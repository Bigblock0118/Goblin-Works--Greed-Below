//! What a thieving creature has carried off. It takes from what machines and stores hold, and gives all
//! of it back sooner or later, so nothing leaves the world: until then it is counted in `Stock::loot`.
use crate::{
    flap,
    parts::{Id, Kind},
    world::World,
};

impl World {
    /// What could be taken from a machine or store: the kind of cargo, and how much. None if nothing.
    /// Mixtures are left alone, and so is anything the shared stock has no place for.
    pub fn tempting(&self, id: Id) -> Option<(i64, i64)> {
        let at = self.find(id)?;
        let (kind, state) = (self.part_at(at).kind, self.state_at(at));
        if flap::mixes(kind) {
            return None;
        }
        let count = if matches!(kind, Kind::Chest | Kind::Bin | Kind::Hopper) { state.input } else { state.output };
        let cargo = self.out_cargo(at);
        (count > 0 && (0..=14).contains(&cargo)).then_some((cargo, count))
    }

    /// A creature takes up to `most` of it. Only one of them can have something at a time.
    pub fn swipe(&mut self, id: Id, most: i64) -> bool {
        let (Some(at), Some((cargo, count))) = (self.find(id), self.tempting(id)) else { return false };
        if self.save.stock.loot > 0 || most <= 0 {
            return false;
        }
        let taken = count.min(most);
        let store = matches!(self.part_at(at).kind, Kind::Chest | Kind::Bin | Kind::Hopper);
        let state = self.state_mut(at);
        *(if store { &mut state.input } else { &mut state.output }) -= taken;
        (self.save.stock.loot, self.save.stock.loot_cargo) = (taken, cargo);
        true
    }

    /// All of it goes to the shared stock. Raw ore goes to the goblin who won it back, or to the host.
    pub fn return_loot(&mut self, actor: i64) -> bool {
        let (count, cargo) = (self.save.stock.loot, self.save.stock.loot_cargo);
        if count <= 0 {
            return false;
        }
        (self.save.stock.loot, self.save.stock.loot_cargo) = (0, 0);
        let (before, was) = (self.save.stock.raw_ore, self.current_actor);
        self.current_actor = actor.max(1);
        self.save.stock.store(cargo, count);
        self.note_carried(before);
        self.current_actor = was;
        true
    }
}
