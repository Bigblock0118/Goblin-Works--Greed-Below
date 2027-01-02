//! Undo and redo. Every action remembers exactly what it used and made, so it can be taken back
//! and made again, but never in a way that would undo another player's work or use materials
//! that are no longer there.
use crate::{
    commands::{Change, Command, Outcome, ensure, refuse},
    goods::{IRON, in_chest},
    maths::{Bounds, Vec3, vec3},
    parts::*,
    world::{Stock, World},
};
use factory_land::{Land, Patch};
use std::collections::BTreeSet;

/// Writes the list of everything that is counted, and the ways to reach each by its name.
macro_rules! goods {
    ($($name:ident)*) => {
        const GOODS: &[&str] = &[$(stringify!($name)),*];

        impl Stock {
            fn good(&mut self, name: &str) -> Option<&mut i64> {
                match name {
                    $(stringify!($name) => Some(&mut self.$name),)*
                    _ => None,
                }
            }

            fn count(&self, name: &str) -> i64 {
                match name {
                    $(stringify!($name) => self.$name,)*
                    _ => 0,
                }
            }
        }
    };
}

// A new material belongs in this list, or undo will not know about it.
goods! {
    ore drawn raw_ore charcoal iron silk stone wood timber_spent spent sticks flint fiber rope fittings
    mechanisms pitch torches canvas slime coal limestone steel slag clay brick cut_stone copper_ore
    copper rock_oil brass braided_cable raw_crystal crystal silver_ore silver slime_jars kegs
}

/// What one action did besides building. Whatever it used or made is in its entry's `goods`.
#[derive(Clone, Debug, Default)]
pub(crate) struct WorldDelta {
    pub land: Option<LandEdit>,
    /// Ingots that came out of chests, and which.
    pub chests: Vec<(Id, i64)>,
    pub web_added: Option<i64>,
    pub scrap_added: Option<i64>,
    pub logs_added: Vec<i64>,
    pub hit_before: Option<(i64, Option<i64>)>,
    pub hit_after: Option<(i64, Option<i64>)>,
    pub kit_added: Option<i64>,
    pub tier_before: Option<(&'static str, i64)>,
    pub tier_after: Option<(&'static str, i64)>,
}

#[derive(Clone, Debug)]
pub(crate) struct LandEdit {
    pub patch: Patch,
    /// Parts close by that were not standing on the ground before, and did not need to.
    pub afloat: BTreeSet<Id>,
}

#[derive(Clone, Debug)]
pub(crate) enum EntryKind {
    Build(Vec<Change>),
    Action(WorldDelta),
}

#[derive(Clone, Debug)]
pub(crate) struct HistoryEntry {
    pub actor: i64,
    pub kind: EntryKind,
    /// How much of each material the player gained or, below zero, used.
    pub goods: Vec<(&'static str, i64)>,
}

#[derive(Clone, Copy, PartialEq)]
pub(crate) enum Way {
    Back,
    Forward,
}

const USED: &str = "Already used resources from that action.";
const GONE: &str = "The materials for that have been used.";
const TAKEN: &str = "Another player changed that since.";

impl World {
    /// Does what a command says, and has its history entry remember what it used and made.
    pub(crate) fn obey_and_note(&mut self, command: Command) -> Outcome {
        if matches!(command, Command::Undo | Command::Redo) {
            return self.obey(command);
        }
        let (stock, entries) = (self.save.stock.clone(), self.undo.len());
        self.given_back.clear();
        self.obey(command)?;
        if self.undo.len() > entries
            && let Some(entry) = self.undo.last_mut()
        {
            let now = &self.save.stock;
            // What was inside a machine that went stays with the players, as its iron does.
            let given = |name| self.given_back.iter().filter(|(good, _)| *good == name).map(|(_, by)| by).sum::<i64>();
            let moved = GOODS.iter().map(|&name| (name, now.count(name) - stock.count(name) - given(name)));
            entry.goods = moved.filter(|(_, by)| *by != 0).collect();
        }
        Ok(())
    }

    /// Puts what was inside a machine into the stock, and keeps it out of the history.
    pub(crate) fn give_back(&mut self, goods: Vec<(i64, i64)>) {
        for (cargo, count) in goods {
            let before = self.save.stock.clone();
            self.save.stock.store(cargo, count);
            let now = &self.save.stock;
            let good = GOODS.iter().find(|name| now.count(name) != before.count(name));
            self.given_back.extend(good.map(|&name| (name, count)));
        }
    }

    pub(crate) fn stock_mat(&self, key: &str) -> i64 {
        self.save.stock.count(key)
    }

    pub(crate) fn add_stock_mat(&mut self, key: &str, delta: i64) {
        if let Some(good) = self.save.stock.good(key) {
            *good += delta;
        }
    }

    pub(crate) fn push_delta(&mut self, delta: WorldDelta) {
        self.push_entry(EntryKind::Action(delta));
    }

    pub(crate) fn push_entry(&mut self, kind: EntryKind) {
        let actor = self.current_actor;
        self.undo.push(HistoryEntry { actor, kind, goods: Vec::new() });
        self.redo.retain(|entry| entry.actor != actor);
    }

    pub(crate) fn step_history(&mut self, way: Way) -> Outcome {
        let actor = self.current_actor;
        let (stack, word) = match way {
            Way::Back => (&self.undo, "undo"),
            Way::Forward => (&self.redo, "redo"),
        };
        let Some(idx) = stack.iter().rposition(|entry| entry.actor == actor) else {
            return refuse(format!("Nothing to {word}."));
        };
        let mut entry = stack[idx].clone();
        let stock = self.save.stock.clone();
        let done = self.move_goods(&entry.goods, way).and_then(|()| match &mut entry.kind {
            EntryKind::Build(changes) => self.step_build(changes, way),
            EntryKind::Action(delta) => self.step_action(delta, &mut entry.goods, way),
        });
        if done.is_err() {
            self.save.stock = stock;
            return done;
        }
        let (from, to) = match way {
            Way::Back => (&mut self.undo, &mut self.redo),
            Way::Forward => (&mut self.redo, &mut self.undo),
        };
        from.remove(idx);
        to.push(entry);
        Ok(())
    }

    /// Gives or takes what an action used or made. Refuses if that would leave less than nothing.
    fn move_goods(&mut self, goods: &[(&'static str, i64)], way: Way) -> Outcome {
        let by = |by: i64| if way == Way::Back { -by } else { by };
        for &(name, moved) in goods {
            self.add_stock_mat(name, by(moved));
        }
        let short = goods.iter().any(|&(name, moved)| {
            let moved = by(moved);
            match name {
                "timber_spent" => moved > 0 && self.timber_left() < 0,
                "spent" => false,
                _ if moved > 0 => false,
                // Some of these are in what has been built.
                "wood" => self.timber_left() < 0,
                // Not what the others carry. Whose it is gets noted when the command is done.
                "raw_ore" => self.short_of_ore(moved),
                "flint" => self.flint_left() < 0,
                "rope" => self.rope_left() < 0,
                "fittings" => self.fittings_left() < 0,
                "mechanisms" => self.mechanisms_left() < 0,
                _ => self.stock_mat(name) < 0,
            }
        });
        ensure(!short, if way == Way::Back { USED } else { GONE })
    }

    fn step_build(&mut self, changes: &[Change], way: Way) -> Outcome {
        // Ensure another player hasn't mutated or removed the same part since this edit.
        if changes.iter().any(|c| self.part(c.id) != c.target(way.other())) {
            return refuse("Another builder changed that part.");
        }
        let fresh = changes.iter().filter(|c| self.part(c.id).is_none()).filter_map(|c| c.target(way));
        for part in fresh {
            ensure(self.kind_unlocked(part.kind), "Reverse-engineer that at the Camp Workbench first.")?;
        }
        if self.save.stock.gated {
            let cost = |part: Option<&Part>| part.map_or(PartCost::default(), Part::campaign_cost);
            let extra = changes
                .iter()
                .fold(PartCost::default(), |acc, c| acc.add(cost(c.target(way)).sub(cost(self.part(c.id)))));
            self.need_part_cost(extra)?;
        } else {
            let cost = |part: Option<&Part>| part.map_or(0, Part::cost);
            let extra: i64 = changes.iter().map(|c| cost(c.target(way)) - cost(self.part(c.id))).sum();
            ensure(extra <= self.timber_left(), "Not enough timber.")?;
        }
        ensure(!self.busy(changes, way), "Put the machine back where it was built first.")?;
        let back =
            |c: &Change| Change { id: c.id, before: self.part(c.id).cloned(), after: c.target(way).cloned() };
        self.holds_up(&changes.iter().map(back).collect::<Vec<_>>())?;
        self.apply(changes, way);
        Ok(())
    }

    /// Everything that can refuse comes before the first change.
    fn step_action(
        &mut self,
        delta: &mut WorldDelta,
        goods: &mut Vec<(&'static str, i64)>,
        way: Way,
    ) -> Outcome {
        let back = way == Way::Back;
        let save = &self.save;
        let as_left = delta.web_added.is_none_or(|web| save.webs.contains(&web) == back)
            && delta.scrap_added.is_none_or(|scrap| save.scraps.contains(&scrap) == back)
            && delta.kit_added.is_none_or(|kit| save.kits.contains(&kit) == back)
            && delta.logs_added.iter().all(|key| save.tree_logs.contains(key) == back);
        ensure(as_left, TAKEN)?;
        for &key in &delta.logs_added {
            let (tree, seg) = (key / 8, key % 8);
            if seg == 0 {
                let chopped = (1..=3).any(|seg| save.tree_logs.contains(&(tree * 8 + seg)));
                ensure(!chopped, "Its logs have been chopped.")?;
            } else {
                ensure(back || self.tree_felled(tree), TAKEN)?;
            }
        }
        let tiers =
            if back { (delta.tier_after, delta.tier_before) } else { (delta.tier_before, delta.tier_after) };
        ensure(tiers.0.is_none_or(|(tool, tier)| self.tool_tier(tool) == tier), TAKEN)?;
        if let Some(kit) = delta.kit_added.filter(|_| back && save.stock.gated) {
            let used = save.machines.iter().any(|m| m.part.kind.kit() == kit);
            ensure(!used, "Remove parts from that kit before undoing the unlock.")?;
        }
        if !back {
            let holds =
                |&(id, ingots): &(Id, i64)| self.find(id).is_some_and(|at| self.chest_iron(at) >= ingots);
            ensure(delta.chests.iter().all(holds), GONE)?;
        }
        if let Some(edit) = &delta.land {
            self.step_land(edit, way)?;
        }

        if back {
            delta.chests.retain(|&(id, ingots)| {
                let chest = self.find(id).filter(|&at| self.takes_iron(at, ingots));
                if let Some(at) = chest {
                    let state = self.state_mut(at);
                    (state.input, state.cargo) = (state.input + ingots, 2);
                    return true;
                }
                // With no room for them there, the ingots go to hand, where redo then looks.
                self.save.stock.iron += ingots;
                match goods.iter_mut().find(|(name, _)| *name == "iron") {
                    Some((_, moved)) => *moved -= ingots,
                    None => goods.push(("iron", -ingots)),
                }
                false
            });
        } else {
            for &(id, ingots) in &delta.chests {
                if let Some(at) = self.find(id) {
                    self.state_mut(at).input -= ingots;
                }
            }
        }
        let set = |set: &mut BTreeSet<i64>, key: i64| {
            if back {
                set.remove(&key)
            } else {
                set.insert(key)
            };
        };
        delta.web_added.into_iter().for_each(|web| set(&mut self.save.webs, web));
        delta.scrap_added.into_iter().for_each(|scrap| set(&mut self.save.scraps, scrap));
        delta.kit_added.into_iter().for_each(|kit| set(&mut self.save.kits, kit));
        for &key in &delta.logs_added {
            set(&mut self.save.tree_logs, key);
            // A tree is cleared only while all of its logs are.
            let tree = key / 8;
            if (1..=3).all(|seg| self.save.tree_logs.contains(&(tree * 8 + seg))) {
                self.save.trees.insert(tree);
            } else {
                self.save.trees.remove(&tree);
            }
        }
        if let Some((tool, tier)) = tiers.1 {
            self.set_tool_tier(tool, tier);
        }
        let hits =
            if back { (&delta.hit_after, &delta.hit_before) } else { (&delta.hit_before, &delta.hit_after) };
        if let (Some((key, expected)), Some((_, hits))) = hits
            && self.save.tree_hits.get(key) == expected.as_ref()
        {
            match hits {
                Some(hits) => self.save.tree_hits.insert(*key, *hits),
                None => self.save.tree_hits.remove(key),
            };
        }
        self.revision += 1;
        Ok(())
    }

    /// Changes back only the ground that this dig changed, by the same rules as digging.
    fn step_land(&mut self, edit: &LandEdit, way: Way) -> Outcome {
        let before: Land = self.land.clone();
        let near = self.parts_near(edit.patch.bounds());
        let hanging = if near.is_empty() { 0 } else { self.hanging() };
        let Some(chunks) = self.land.apply_patch(&edit.patch, way == Way::Back) else {
            return refuse("Another player dug there since.");
        };
        if let Err(problem) = self.ground_problem(&before, &near, hanging) {
            self.land = before;
            return Err(problem);
        }
        let none = BTreeSet::new();
        self.settle_footing(&before, near, if way == Way::Back { &edit.afloat } else { &none });
        self.remake.extend(chunks);
        self.land_rewound = true;
        self.ground_changed();
        Ok(())
    }

    /// Iron ingots in a chest. One that holds steel has none.
    pub(crate) fn chest_iron(&self, at: usize) -> i64 {
        let state = self.state_at(at);
        if self.part_at(at).kind == Kind::Chest && in_chest(state) == IRON { state.input } else { 0 }
    }

    fn takes_iron(&self, at: usize, ingots: i64) -> bool {
        let (part, state) = (self.part_at(at), self.state_at(at));
        part.kind == Kind::Chest
            && (state.input == 0 || in_chest(state) == IRON)
            && state.input + ingots <= part.set as i64
    }

    /// The parts near enough to a box for digging there to matter to them.
    pub(crate) fn parts_near(&self, corners: [[f32; 3]; 2]) -> Vec<usize> {
        let [low, high] = corners.map(|[x, y, z]| vec3(x, y, z));
        let space = Bounds { low, high };
        let nodes = self.wiring.nodes.iter().enumerate();
        nodes
            .filter(|(_, node)| Bounds::around(node.pose.origin, Vec3::ONE * node.half.length()).near(&space))
            .map(|(at, _)| at)
            .collect()
    }
}

impl Way {
    fn other(self) -> Way {
        if self == Way::Back { Way::Forward } else { Way::Back }
    }
}
