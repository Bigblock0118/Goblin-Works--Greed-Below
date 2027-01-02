//! Everything a player can do. Undo and co-op both depend on every change coming through here.
use crate::{
    maths::{Basis, Vec3},
    parts::*,
    rails::solid_of,
    world::{Machine, World, iron_in},
};
use factory_land::{Cell, Land, Tool};
use std::collections::BTreeSet;

#[derive(Clone, Debug, PartialEq)]
pub enum Command {
    Place(Place),
    Remove(Vec<Id>),
    Link {
        from: Id,
        to: Id,
    },
    Unlink(Id),
    Group(Vec<Id>),
    Ungroup(Vec<Id>),
    Adjust {
        id: Id,
        direction: i64,
        wide: bool,
    },
    Toggle(Id),
    /// Keeps cranking a winch or pushing a hinge, for as long as it is sent.
    Work(Id),
    /// Pedals and steers a hauler, for as long as it is sent. Both go from -1 to 1.
    Steer { id: Id, pedal: f64, turn: f64 },
    /// Locks a hinge where it is, or sets it free.
    Lock(Id),
    Power,
    Silk(Id),
    Retrofit(Id),
    Undo,
    Redo,
    Blueprint {
        name: String,
        ids: Vec<Id>,
    },
    Stamp {
        name: String,
        at: Vec3,
        yaw: i64,
        mirror: bool,
    },
    /// Any change to the land: digging, filling, levelling or cutting a ramp.
    Dig(Tool),
    Harvest {
        web: i64,
    },
    FellTree {
        tree: i64,
    },
    ChopLog {
        tree: i64,
        seg: i64,
    },
    MineVein,
    MineVeinAt {
        at: Vec3,
    },
    StrikeTree {
        tree: i64,
        at: Vec3,
    },
    StrikeLog {
        tree: i64,
        seg: i64,
        at: Vec3,
    },
    StartCampaign,
    Gather {
        scrap: i64,
        kind: i64,
        at: Vec3,
    },
    Craft {
        recipe: String,
        near_workbench: bool,
        near_anvil: bool,
        at: Option<Vec3>,
    },
    UseTorch,
    /// Uses a weapon up if it can only be used once. Refused if there is none.
    UseWeapon(String),
    Zoop {
        places: Vec<Place>,
    },
    RingBell(Id),
    RescueWorker {
        rescue_id: i64,
        at: Vec3,
    },
    AssignWorker {
        worker_id: i64,
        role: i64,
        src: Id,
        dst: Id,
    },
    UnlockKit {
        kit: i64,
    },
    UnlockAllKits,
    DeliverMotherlode,
    Collect(Id),
    Feed(Id),
    SafeReset(Id),
    Unlock,
    ResetTest,
}

#[derive(Clone, Debug, PartialEq)]
pub struct Place {
    pub kind: Kind,
    pub at: Vec3,
    pub yaw: i64,
    pub up: bool,
    /// The kind's own size if left out.
    pub len: Option<f64>,
    pub wid: Option<f64>,
    /// The part it is built on, or 0.
    pub on: Id,
}

impl Place {
    pub fn part(&self) -> Part {
        let size = self.kind.size();
        let (shortest, longest) = self.kind.lengths().unwrap_or((0.1, 8.0));
        let default_len: f64 = if self.kind == Kind::Ladder { size.y.into() } else { size.x.into() };
        Part {
            kind: self.kind,
            at: [self.at.x.into(), self.at.y.into(), self.at.z.into()],
            yaw: self.yaw.rem_euclid(360),
            up: self.up,
            len: self.len.unwrap_or(default_len).clamp(shortest, longest),
            wid: self.wid.unwrap_or(size.z.into()).clamp(0.5, 6.0),
            group: 0,
            on: 0,
            to: 0,
            from: 0,
            rods: Vec::new(),
            set: self.kind.setting().map_or(0.0, |setting| setting.default),
            silk: false,
            tier: 0,
        }
    }
}

/// One part before and after an edit. Nothing before means it was built; nothing after, removed.
#[derive(Clone, Debug)]
pub(crate) struct Change {
    pub id: Id,
    pub before: Option<Part>,
    pub after: Option<Part>,
}

/// Undoable terrain/stock/progression delta.
#[derive(Clone, Debug, Default)]
pub(crate) struct WorldDelta {
    pub land_before: Option<Land>,
    pub land_after: Option<Land>,
    pub chunks: Vec<Cell>,
    pub loose_before: Option<BTreeSet<Id>>,
    pub loose_after: Option<BTreeSet<Id>>,
    pub d_ore: i64,
    pub d_raw_ore: i64,
    pub d_stone: i64,
    pub d_wood: i64,
    pub d_silk: i64,
    pub d_iron: i64,
    pub d_timber_spent: i64,
    pub d_spent: i64,
    pub d_sticks: i64,
    pub d_flint: i64,
    pub d_fiber: i64,
    pub d_rope: i64,
    pub d_fittings: i64,
    pub d_mechanisms: i64,
    pub d_pitch: i64,
    pub d_torches: i64,
    pub d_canvas: i64,
    pub d_slime: i64,
    pub web_added: Option<i64>,
    pub scrap_added: Option<i64>,
    pub tree_added: Option<i64>,
    pub logs_added: Vec<i64>,
    pub hit_before: Option<(i64, Option<i64>)>,
    pub hit_after: Option<(i64, Option<i64>)>,
    pub kit_added: Option<i64>,
    pub tier_before: Option<(&'static str, i64)>,
    pub tier_after: Option<(&'static str, i64)>,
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
}

#[derive(Clone, Copy, PartialEq)]
enum Way {
    Back,
    Forward,
}

impl Change {
    fn target(&self, way: Way) -> Option<&Part> {
        match way {
            Way::Back => self.before.as_ref(),
            Way::Forward => self.after.as_ref(),
        }
    }
}

/// Nothing if it worked, otherwise the reason it was refused, worded for the player.
pub type Outcome = Result<(), String>;

pub(crate) fn refuse(reason: impl Into<String>) -> Outcome {
    Err(reason.into())
}

pub(crate) fn ensure(ok: bool, reason: &str) -> Outcome {
    if ok { Ok(()) } else { refuse(reason) }
}

const MOVED: &str =
    "That has moved. Put it back where it was built first. Backspace sends an empty hauler home.";
const AIM: &str = "Aim at a part first.";
/// How near a hinge must be to where it was built to lock there exactly, in radians.
const LOCK_SNAP: f64 = 0.15;
const NO_TIMBER: &str = "Not enough timber.";

impl World {
    /// Applies one player command as the local/host actor (`1`).
    pub fn execute(&mut self, command: Command) -> Outcome {
        self.execute_as(command, 1)
    }

    /// Applies one player command attributed to `actor` (for per-player Undo/Redo).
    pub fn execute_as(&mut self, command: Command, actor: i64) -> Outcome {
        self.current_actor = if actor <= 0 { 1 } else { actor };
        let outcome = self.obey(command);
        self.respin();
        outcome
    }

    fn obey(&mut self, command: Command) -> Outcome {
        match command {
            Command::Place(place) => self.place(&place),
            Command::Remove(ids) => self.remove(&ids),
            Command::Link { from, to } => {
                let changes = self.plan_link(from, to)?;
                let lifts = |world: &World| [from, to].map(|id| world.load_of(id).max(world.winch_over(id)));
                let before = lifts(self);
                self.commit(changes)?;
                if lifts(self) != before {
                    self.measure_rope(from);
                    self.measure_rope(to);
                }
                Ok(())
            }
            Command::Unlink(id) if self.part(id).is_some_and(|part| part.kind == Kind::Rail) => {
                self.unjoin_rail(id)
            }
            // Either end of a driveshaft takes it off.
            Command::Unlink(id) => self.edit(self.far_joint(id), |part| {
                // First what it moves or feeds, then its rods, then its belt.
                if part.to != 0 {
                    part.to = 0;
                } else if !part.rods.is_empty() {
                    part.rods.clear();
                } else {
                    part.from = 0;
                }
            }),
            Command::Group(ids) => self.group(&ids),
            Command::Ungroup(ids) => self.ungroup(&ids),
            Command::Adjust { id, direction, wide } => self.adjust(id, direction.signum() as f64, wide),
            Command::Toggle(id) => self.toggle(id),
            Command::Work(id) => {
                if self.part(id).is_some_and(|p| p.kind == Kind::Crusher) && !self.turning(id) {
                    if let Some(at) = self.find(id) {
                        self.state_mut(at).hand = HAND_TIME;
                    }
                } else if let Some(at) = self.mover_of(id).and_then(|id| self.find(id)) {
                    self.state_mut(at).hand = HAND_TIME;
                }
                Ok(())
            }
            Command::Steer { id, pedal, turn } => self.steer(id, pedal, turn),
            Command::Lock(id) => self.lock(id),
            Command::Power => {
                self.save.stock.power = !self.save.stock.power;
                Ok(())
            }
            Command::Silk(id) => {
                let is_winch = self.part(id).is_some_and(|part| part.kind == Kind::Winch);
                ensure(is_winch, "Aim at a winch.")?;
                ensure(self.save.stock.unlocked, "Unlock the silk cable at the grove workbench first.")?;
                self.edit(id, |part| part.silk = true)
            }
            Command::Retrofit(id) => self.retrofit(id),
            Command::Undo => self.step_history(Way::Back),
            Command::Redo => self.step_history(Way::Forward),
            Command::Blueprint { name, ids } => self.save_blueprint(name, &ids),
            Command::Stamp { name, at, yaw, mirror } => self.stamp(&name, at, yaw, mirror),
            Command::Dig(tool) => self.dig(tool),
            Command::Harvest { web } => {
                let new = (0..self.layout.webs).contains(&web) && self.save.webs.insert(web);
                ensure(new, "Already harvested.")?;
                self.save.stock.silk += 1;
                self.push_delta(WorldDelta { d_silk: 1, web_added: Some(web), ..WorldDelta::default() });
                Ok(())
            }
            Command::FellTree { tree } => {
                ensure((0..16).contains(&tree), "No tree there.")?;
                ensure(!self.tree_felled(tree), "Tree is already felled.")?;
                let key = tree * 8;
                let prev_hit = self.save.tree_hits.remove(&key);
                self.save.tree_logs.insert(key);
                self.push_delta(WorldDelta {
                    logs_added: vec![key],
                    hit_before: Some((key, prev_hit)),
                    hit_after: Some((key, None)),
                    ..WorldDelta::default()
                });
                Ok(())
            }
            Command::ChopLog { tree, seg } => {
                ensure((0..16).contains(&tree) && (1..=3).contains(&seg), "No log there.")?;
                ensure(self.tree_felled(tree), "Fell the tree before chopping its logs.")?;
                ensure(!self.log_chopped(tree, seg), "Already chopped.")?;
                let key = tree * 8 + seg;
                let prev_hit = self.save.tree_hits.remove(&key);
                self.save.tree_logs.insert(key);
                self.save.stock.wood += 4;
                let mut tree_added = None;
                if (1..=3).all(|s| self.save.tree_logs.contains(&(tree * 8 + s))) && self.save.trees.insert(tree) {
                    tree_added = Some(tree);
                }
                self.push_delta(WorldDelta {
                    d_wood: 4,
                    tree_added,
                    logs_added: vec![key],
                    hit_before: Some((key, prev_hit)),
                    hit_after: Some((key, None)),
                    ..WorldDelta::default()
                });
                Ok(())
            }
            Command::StrikeTree { tree, at } => {
                ensure((0..16).contains(&tree), "No tree there.")?;
                ensure(!self.tree_felled(tree), "Tree is already felled.")?;
                ensure(self.layout.site_at(at) < self.layout.sites.len(), "Out of reach.")?;
                let key = tree * 8;
                let prev_hit = self.save.tree_hits.get(&key).copied();
                let next_hit = prev_hit.unwrap_or(0) + 1;
                let needed = if self.save.stock.gated && self.save.stock.axe_tier == 1 { 6 } else { 4 };
                if next_hit >= needed {
                    self.save.tree_hits.remove(&key);
                    self.save.tree_logs.insert(key);
                    self.push_delta(WorldDelta {
                        logs_added: vec![key],
                        hit_before: Some((key, prev_hit)),
                        hit_after: Some((key, None)),
                        ..WorldDelta::default()
                    });
                } else {
                    self.save.tree_hits.insert(key, next_hit);
                    self.push_delta(WorldDelta {
                        hit_before: Some((key, prev_hit)),
                        hit_after: Some((key, Some(next_hit))),
                        ..WorldDelta::default()
                    });
                }
                Ok(())
            }
            Command::StrikeLog { tree, seg, at } => {
                ensure((0..16).contains(&tree) && (1..=3).contains(&seg), "No log there.")?;
                ensure(self.tree_felled(tree), "Fell the tree before chopping its logs.")?;
                ensure(!self.log_chopped(tree, seg), "Already chopped.")?;
                ensure(self.layout.site_at(at) < self.layout.sites.len(), "Out of reach.")?;
                let key = tree * 8 + seg;
                let prev_hit = self.save.tree_hits.get(&key).copied();
                let next_hit = prev_hit.unwrap_or(0) + 1;
                let needed = if self.save.stock.gated && self.save.stock.axe_tier == 1 { 3 } else { 2 };
                if next_hit >= needed {
                    self.save.tree_hits.remove(&key);
                    self.save.tree_logs.insert(key);
                    self.save.stock.wood += 4;
                    let mut tree_added = None;
                    if (1..=3).all(|s| self.save.tree_logs.contains(&(tree * 8 + s)))
                        && self.save.trees.insert(tree)
                    {
                        tree_added = Some(tree);
                    }
                    self.push_delta(WorldDelta {
                        d_wood: 4,
                        tree_added,
                        logs_added: vec![key],
                        hit_before: Some((key, prev_hit)),
                        hit_after: Some((key, None)),
                        ..WorldDelta::default()
                    });
                } else {
                    self.save.tree_hits.insert(key, next_hit);
                    self.push_delta(WorldDelta {
                        hit_before: Some((key, prev_hit)),
                        hit_after: Some((key, Some(next_hit))),
                        ..WorldDelta::default()
                    });
                }
                Ok(())
            }
            Command::MineVein => {
                ensure(self.save.stock.ore > 0, "Seam empty.")?;
                self.save.stock.ore -= 1;
                self.save.stock.raw_ore += 1;
                self.push_delta(WorldDelta { d_ore: -1, d_raw_ore: 1, ..WorldDelta::default() });
                Ok(())
            }
            Command::MineVeinAt { at } => {
                ensure(self.layout.can_mine_vein(at), "Aim at an exposed iron vein within reach.")?;
                ensure(self.save.stock.ore > 0, "Seam empty.")?;
                self.save.stock.ore -= 1;
                self.save.stock.raw_ore += 1;
                self.push_delta(WorldDelta { d_ore: -1, d_raw_ore: 1, ..WorldDelta::default() });
                Ok(())
            }
            Command::StartCampaign => {
                self.save.stock.gated = true;
                self.save.stock.charcoal = 0;
                self.save.tree_logs.insert(8 * 8);
                Ok(())
            }
            Command::Gather { scrap, kind, at } => self.gather(scrap, kind, at),
            Command::Craft { recipe, near_workbench, near_anvil, at } => {
                self.craft(&recipe, near_workbench, near_anvil, at)
            }
            Command::UseTorch => {
                if self.save.stock.gated {
                    ensure(self.save.stock.torches > 0, "No scouting torches left. Craft some (press C).")?;
                    self.save.stock.torches -= 1;
                }
                Ok(())
            }
            Command::UseWeapon(weapon) => {
                let stock = &mut self.save.stock;
                let (have, used_up) = match weapon.as_str() {
                    "skillet" => (&mut stock.skillet_tier, 0),
                    "boot" => (&mut stock.boot_tier, 0),
                    "kettle" => (&mut stock.kettle_tier, 0),
                    "jar" => (&mut stock.slime_jars, 1),
                    "keg" => (&mut stock.kegs, 1),
                    _ => return refuse("Unknown weapon."),
                };
                if stock.gated {
                    ensure(*have > 0, "You have none of those. Make one at a workbench (C).")?;
                    *have -= used_up;
                }
                Ok(())
            }
            Command::Zoop { places } => self.zoop(&places),
            Command::RingBell(bell_id) => self.ring_bell(bell_id),
            Command::RescueWorker { rescue_id, at } => self.rescue_worker(rescue_id, at),
            Command::AssignWorker { worker_id, role, src, dst } => {
                self.assign_worker(worker_id, role, src, dst)
            }
            Command::UnlockKit { kit } => {
                let Some((timber_cost, iron_cost)) = kit_cost(kit) else {
                    return refuse("Unknown machine kit.");
                };
                ensure(!self.save.kits.contains(&kit), "Already unlocked.")?;
                if self.timber_left() < timber_cost || self.save.stock.iron < iron_cost {
                    return refuse(format!("Need {timber_cost} timber and {iron_cost} iron ingots."));
                }
                self.save.stock.timber_spent += timber_cost;
                self.save.stock.iron -= iron_cost;
                self.save.stock.spent += iron_cost;
                self.save.kits.insert(kit);
                self.push_delta(WorldDelta {
                    d_timber_spent: timber_cost,
                    d_iron: -iron_cost,
                    d_spent: iron_cost,
                    kit_added: Some(kit),
                    ..WorldDelta::default()
                });
                Ok(())
            }
            Command::UnlockAllKits => {
                ensure(!self.save.stock.gated, "Unlocking all kits is only available in Free-Build mode.")?;
                self.save.stock.gated = false;
                for kit in 1..=5 {
                    self.save.kits.insert(kit);
                }
                Ok(())
            }
            Command::DeliverMotherlode => {
                ensure(
                    self.save.stock.motherlode_tier == 0,
                    "The Grand Motherlode Hoist is already operational!",
                )?;
                if self.save.stock.gated {
                    ensure(
                        self.save.stock.steel >= 2
                            && self.save.stock.crystal >= 1
                            && self.save.stock.silver >= 1,
                        "Need 2 Steel Ingots, 1 Cut Runic Crystal, and 1 Silver Ingot.",
                    )?;
                    self.save.stock.steel -= 2;
                    self.save.stock.spent += 2;
                    self.save.stock.crystal -= 1;
                    self.save.stock.silver -= 1;
                }
                self.save.stock.motherlode_tier = 1;
                self.revision += 1;
                Ok(())
            }
            Command::Collect(id) => {
                let Some(at) = self.find(id) else { return refuse("That is not a chest.") };
                let kind = self.part_at(at).kind;
                if matches!(kind, Kind::Smelter | Kind::BlastFurnace) {
                    let is_steel = kind == Kind::BlastFurnace && self.state_at(at).goal == 1;
                    let taken = std::mem::take(&mut self.state_mut(at).output);
                    ensure(taken > 0, "No finished ingots in the furnace yet.")?;
                    if is_steel {
                        self.save.stock.steel += taken;
                    } else {
                        self.save.stock.iron += taken;
                    }
                    return Ok(());
                }
                ensure(kind == Kind::Chest, "That is not a chest.")?;
                let pose = self.wiring.nodes[at].pose;
                let sidx = self.layout.site_at(pose.origin);
                let is_quarry_rim = self
                    .layout
                    .sites
                    .get(sidx)
                    .is_some_and(|s| s.name == "quarry" && (pose.origin.y - s.origin.y) >= 6.0);
                let is_steel = self.state_at(at).cargo == 5;
                let taken = std::mem::take(&mut self.state_mut(at).input);
                if is_steel {
                    self.save.stock.steel += taken;
                } else {
                    self.save.stock.iron += taken;
                    if is_quarry_rim {
                        self.save.stock.quarry_iron += taken;
                    }
                }
                Ok(())
            }
            Command::Feed(id) => {
                let Some(at) = self.find(id) else { return refuse("Nothing there.") };
                let kind = self.part_at(at).kind;
                if kind == Kind::Kiln {
                    ensure(self.state_at(at).input < 4, "That charcoal kiln is full.")?;
                    ensure(self.timber_left() >= 1, "Need 1 timber to load the charcoal kiln.")?;
                    self.save.stock.timber_spent += 1;
                    self.state_mut(at).input += 1;
                    return Ok(());
                }
                if kind == Kind::Sawmill {
                    ensure(self.state_at(at).input < 6, "That sawmill is full.")?;
                    ensure(self.timber_left() >= 1, "Need 1 timber to load the sawmill.")?;
                    self.save.stock.timber_spent += 1;
                    self.state_mut(at).input += 1;
                    return Ok(());
                }
                if kind == Kind::TripHammer {
                    ensure(self.state_at(at).input < 4, "That trip-hammer forge is full.")?;
                    ensure(self.save.stock.iron >= 1, "Need 1 iron ingot to load the trip-hammer forge.")?;
                    self.save.stock.iron -= 1;
                    self.state_mut(at).input += 1;
                    return Ok(());
                }
                if kind == Kind::SoupCauldron {
                    if self.save.stock.fiber >= 1 {
                        self.save.stock.fiber -= 1;
                    } else if self.timber_left() >= 1 {
                        self.save.stock.timber_spent += 1;
                    } else {
                        return refuse("Need 1 fiber or 1 timber to boil soup.");
                    }
                    let job = self.state_at(at).job;
                    self.state_mut(at).job = (job + 180.0).min(360.0);
                    return Ok(());
                }
                if kind == Kind::WaterPipe {
                    ensure(self.part_at(at).tier == 0, "That pipe joint is already sealed.")?;
                    if self.save.stock.gated {
                        ensure(
                            self.save.stock.slime >= 1,
                            "Need 1 marsh slime to caulk this leaky pipe joint.",
                        )?;
                        self.save.stock.slime -= 1;
                    }
                    return self.edit(id, |part| part.tier = 1);
                }
                if kind == Kind::SteamEngine {
                    ensure(self.state_at(at).input < 6, "That boiler firebox is full.")?;
                    if self.save.stock.coal >= 1 {
                        self.save.stock.coal -= 1;
                        self.state_mut(at).input += 2;
                    } else if self.save.stock.charcoal >= 1 {
                        self.save.stock.charcoal -= 1;
                        self.state_mut(at).input += 1;
                    } else {
                        return refuse("Need 1 charcoal or coal to stoke the steam boiler.");
                    }
                    return Ok(());
                }
                if kind == Kind::BlastFurnace && self.state_at(at).goal == 1 {
                    ensure(self.state_at(at).input < 8, "That blast furnace is full.")?;
                    ensure(self.save.stock.iron >= 1, "Need 1 iron ingot to load for steel smelting.")?;
                    self.save.stock.iron -= 1;
                    let st = self.state_mut(at);
                    st.cargo = 2;
                    st.input += 1;
                    return Ok(());
                }
                ensure(
                    matches!(
                        kind,
                        Kind::Bin | Kind::Hopper | Kind::Crusher | Kind::CamHammer | Kind::CrushingRollers
                    ),
                    "Only a bin, hopper or crusher takes raw ore.",
                )?;
                let state = self.state_at(at);
                let mixed = matches!(kind, Kind::Bin | Kind::Hopper)
                    && (state.input > 0 || state.output > 0 || !state.belt.is_empty())
                    && state.cargo != 0;
                ensure(!mixed, "That already holds another cargo.")?;
                if kind == Kind::Bin
                    && self.wiring.nodes[at]
                        .driver
                        .is_some_and(|d| !self.is_hauler(d) && self.state_at(d).progress != 0.0)
                {
                    return refuse("Wait for the bin to return to the bottom.");
                }
                ensure(self.accepts_cargo(at, 0), &format!("That {} is full.", kind.title()))?;
                ensure(self.save.stock.raw_ore > 0, "No raw ore carried. Mine the quarry floor with your Pickaxe.")?;
                self.save.stock.raw_ore -= 1;
                let dest = self.state_mut(at);
                if dest.input == 0 && dest.output == 0 && dest.belt.is_empty() {
                    dest.cargo = 0;
                }
                dest.input += 1;
                Ok(())
            }
            Command::SafeReset(id) => self.safe_reset(id),
            Command::Unlock => self.unlock(),
            Command::ResetTest => self.reset_test(),
        }
    }

    /// Why a new part cannot go here, if it can't.
    pub fn place_problem(&self, place: &Place) -> Outcome {
        let place = &self.settle(place)?;
        let part = self.as_strong(place);
        ensure(self.kind_unlocked(place.kind), "Reverse-engineer that at the Camp Workbench first.")?;
        if self.save.stock.gated && matches!(place.kind, Kind::Wheel | Kind::Pump) {
            ensure(
                self.layout.has_water(part.origin()),
                "Place waterwheels and water pumps in a flowing stream or waterfall channel.",
            )?;
        }
        if self.save.stock.gated {
            self.need_part_cost(part.campaign_cost())?;
        } else {
            ensure(part.cost() <= self.timber_left(), NO_TIMBER)?;
        }
        self.need_space(&part, &[], "Blocked")?;
        self.can_strengthen(part.tier)?;
        self.holds_up(&[Change { id: self.save.stock.next, before: None, after: Some(part) }])
    }

    fn need_space(&self, part: &Part, ignore: &[Id], what: &str) -> Outcome {
        let mut ignore = ignore.to_vec();
        ignore.extend(self.slots_into(part));
        let (pose, half) = solid_of(part.kind, part.base(), part.size() * 0.5);
        match self.blocker(&pose, half, &ignore) {
            Some(blocker) => refuse(format!("{what} by {blocker}.")),
            None => Ok(()),
        }
    }

    fn place(&mut self, place: &Place) -> Outcome {
        let place = &self.settle(place)?;
        self.place_problem(place)?;
        let mut part = self.as_strong(place);
        let tier = part.tier;
        if let Some(support) = self.part(place.on) {
            ensure(!self.moved(place.on), MOVED)?;
            part.on = place.on;
            // What a driver moves stays separate from the group that the driver stands on.
            if !support.kind.drives() && !part.kind.drives() {
                part.group = support.group;
            }
        }
        self.last_id = self.save.stock.next;
        self.save.stock.next += 1;
        self.commit(vec![Change { id: self.last_id, before: None, after: Some(part) }])?;
        self.pay_to_strengthen(tier);
        self.connect_new(self.last_id);
        Ok(())
    }

    fn remove(&mut self, targets: &[Id]) -> Outcome {
        let mut gone: Vec<Id> = Vec::new();
        for &id in targets {
            if self.find(id).is_some() && !gone.contains(&id) {
                gone.push(id);
            }
        }
        ensure(!gone.is_empty(), "Nothing to remove.")?;
        let under_cart = gone.iter().any(|&id| {
            let on_rail = self.part(id).filter(|part| part.kind == Kind::Rail).map_or(0, |_| self.load_of(id));
            on_rail != 0 && !gone.contains(&on_rail)
        });
        ensure(!under_cart, "A cart starts on that rail. Take the cart off first.")?;
        let mut changes: Vec<Change> =
            gone.iter().map(|&id| Change { id, before: self.part(id).cloned(), after: None }).collect();
        for Machine { id, part, .. } in &self.save.machines {
            let held = [part.to, part.on, part.from];
            if !gone.contains(id) && held.iter().chain(&part.rods).any(|id| gone.contains(id)) {
                let mut after = part.clone();
                after.to = if gone.contains(&part.to) { 0 } else { part.to };
                after.from = if gone.contains(&part.from) { 0 } else { part.from };
                after.on = if gone.contains(&part.on) { 0 } else { part.on };
                after.rods.retain(|id| !gone.contains(id));
                changes.push(Change { id: *id, before: Some(part.clone()), after: Some(after) });
            }
        }
        self.commit(changes)
    }

    fn far_joint(&self, id: Id) -> Id {
        let is_bare = self.part(id).is_some_and(|part| part.kind == Kind::Joint && part.from == 0);
        let far = self.save.machines.iter().find(|machine| is_bare && machine.part.from == id);
        far.map_or(id, |machine| machine.id)
    }

    fn edit(&mut self, id: Id, change: impl FnOnce(&mut Part)) -> Outcome {
        let Some(before) = self.part(id) else { return refuse(AIM) };
        let mut after = before.clone();
        change(&mut after);
        self.commit(vec![Change { id, before: Some(before.clone()), after: Some(after) }])
    }

    fn regroup(&self, targets: &[Id], group: Id, wanted: impl Fn(&Part) -> bool) -> Vec<Change> {
        let known = targets.iter().filter_map(|&id| Some((id, self.part(id).filter(|part| wanted(part))?)));
        let change = |(id, part): (Id, &Part)| Change {
            id,
            before: Some(part.clone()),
            after: Some(Part { group, ..part.clone() }),
        };
        known.map(change).collect()
    }

    fn group(&mut self, targets: &[Id]) -> Outcome {
        let changes = self.regroup(targets, self.save.stock.next, |_| true);
        ensure(changes.len() >= 2, "Select at least two parts (F).")?;
        self.save.stock.next += 1;
        self.commit(changes)
    }

    fn ungroup(&mut self, targets: &[Id]) -> Outcome {
        let changes = self.regroup(targets, 0, |part| part.group != 0);
        ensure(!changes.is_empty(), "Nothing is grouped there.")?;
        self.commit(changes)
    }

    fn adjust(&mut self, id: Id, direction: f64, wide: bool) -> Outcome {
        let Some(before) = self.part(id).cloned() else { return refuse(AIM) };
        let mut after = before.clone();
        if let Some(Setting { min, max, step, .. }) = before.kind.setting() {
            let set = (before.set + direction * step).clamp(min, max);
            after.set = (set / 0.01 + 0.5).floor() * 0.01;
            let load = self.load_of(id);
            let open = before.kind.drives() && self.moved(load);
            ensure(!open, "Return it to its start before changing how far it moves.")?;
        } else if before.kind == Kind::Deck && wide {
            after.wid = (before.wid + direction * 0.5).clamp(0.5, 6.0);
        } else if let Some((shortest, longest)) = before.kind.lengths() {
            after.len = (before.len + direction * 0.5).clamp(shortest, longest);
        } else {
            return refuse("Nothing to adjust on that.");
        }
        if self.save.stock.gated {
            let extra = after.campaign_cost().sub(before.campaign_cost());
            self.need_part_cost(extra)?;
        } else {
            ensure(after.cost() - before.cost() <= self.timber_left(), NO_TIMBER)?;
        }
        if after.size() != before.size() {
            self.need_space(&after, &[id], "Blocked")?;
        }
        self.commit(vec![Change { id, before: Some(before), after: Some(after) }])
    }

    /// Would any of this make something that has moved jump back to where it was built?
    fn busy(&self, changes: &[Change], way: Way) -> bool {
        let gone = |id: Id| changes.iter().any(|c| c.id == id && c.target(way).is_none());
        // Letting go is fine if everything that was held goes too.
        let holding = |id: Id| {
            let id =
                if self.part(id).is_some_and(|p| p.kind == Kind::Sheave) { self.winch_over(id) } else { id };
            let away = self.find(id).is_some_and(|at| self.state_at(at).progress != 0.0);
            away && self.moves(id).into_iter().any(|member| !gone(member))
        };
        // Nothing moves when only a belt, a rod or what it holds is changed.
        let only_links = |now: &Part, then: &Part| {
            let rods = then.rods.clone();
            (Part { to: then.to, from: then.from, rods, ..now.clone() }) == *then
        };
        // A longer or shorter track would put a cart that is under way somewhere else.
        let rails = |change: &Change| {
            let then = change.target(way).filter(|part| part.kind == Kind::Rail);
            self.track_in_use(change.id, &gone) || then.is_some_and(|part| self.track_in_use(part.to, &gone))
        };
        if changes.iter().any(rails) {
            return true;
        }
        changes.iter().any(|change| match (self.part(change.id), change.target(way)) {
            (Some(now), Some(then)) if only_links(now, then) => now.to != then.to && holding(change.id),
            (Some(_), None) => holding(change.id),
            (_, Some(then)) => self.moved(change.id) || self.moved(then.to),
            (None, None) => false,
        })
    }

    /// Is this, or anything that moves it, away from its start?
    pub(crate) fn moved(&self, id: Id) -> bool {
        let away = |at: usize| self.part_at(at).kind.drives() && self.state_at(at).progress != 0.0;
        self.find(id).is_some_and(|at| away(at) || self.wiring.drivers(at).any(away))
    }

    pub(crate) fn push_delta(&mut self, delta: WorldDelta) {
        let actor = self.current_actor;
        self.undo.push(HistoryEntry { actor, kind: EntryKind::Action(delta) });
        self.redo.retain(|entry| entry.actor != actor);
    }

    pub(crate) fn commit(&mut self, changes: Vec<Change>) -> Outcome {
        let busy = self.busy(&changes, Way::Forward);
        ensure(!busy, MOVED)?;
        self.holds_up(&changes)?;
        self.apply(&changes, Way::Forward);
        let actor = self.current_actor;
        self.undo.push(HistoryEntry { actor, kind: EntryKind::Build(changes) });
        self.redo.retain(|entry| entry.actor != actor);
        Ok(())
    }

    /// Makes more edits as a piece of the last command, so that one undo takes back both.
    pub(crate) fn extend_last(&mut self, changes: Vec<Change>) {
        self.apply(&changes, Way::Forward);
        let actor = self.current_actor;
        let Some(entry) = self.undo.iter_mut().rev().find(|e| e.actor == actor) else { return };
        let EntryKind::Build(last) = &mut entry.kind else { return };
        for change in changes {
            match last.iter_mut().find(|earlier| earlier.id == change.id) {
                Some(earlier) => earlier.after = change.after,
                None => last.push(change),
            }
        }
    }

    fn apply(&mut self, changes: &[Change], way: Way) {
        for change in changes {
            let id = change.id;
            let at = self.save.machines.iter().position(|machine| machine.id == id);
            // Whatever a removed or rerouted machine was holding becomes salvage, never duplicated.
            match (at, change.target(way)) {
                (Some(at), Some(part)) => {
                    let machine = &mut self.save.machines[at];
                    if part.to != machine.part.to {
                        let each = if matches!(machine.part.kind, Kind::Smelter | Kind::BlastFurnace)
                            || matches!(machine.state.cargo, 2 | 5)
                        {
                            2
                        } else {
                            1
                        };
                        self.save.stock.salvage += machine.state.belt.len() as i64 * each;
                        machine.state.belt.clear();
                        let State { progress, goal, speed, .. } = &mut machine.state;
                        (*progress, *goal, *speed) = (0.0, 0, 0.0);
                    }
                    machine.part = part.clone();
                }
                (Some(at), None) => {
                    let gone = self.save.machines.remove(at);
                    self.save.loose.remove(&id);
                    self.save.jammed.remove(&id);
                    self.save.stock.salvage += iron_in(gone.part.kind, &gone.state);
                }
                (None, Some(part)) => {
                    self.save.machines.push(Machine { id, part: part.clone(), state: State::default() });
                }
                (None, None) => {}
            }
        }
        self.build_changed();
    }

    fn build_changed(&mut self) {
        self.revision += 1;
        self.rewire();
        self.reset_empty_rails();
    }

    fn step_history(&mut self, way: Way) -> Outcome {
        let actor = self.current_actor;
        let (stack, word) = match way {
            Way::Back => (&self.undo, "undo"),
            Way::Forward => (&self.redo, "redo"),
        };
        let Some(idx) = stack.iter().rposition(|entry| entry.actor == actor) else {
            return refuse(format!("Nothing to {word}."));
        };
        let entry = stack[idx].clone();
        match &entry.kind {
            EntryKind::Build(changes) => {
                // Ensure another player hasn't mutated or removed the same part since this edit.
                if changes.iter().any(|c| {
                    let expected = match way {
                        Way::Back => c.after.as_ref(),
                        Way::Forward => c.before.as_ref(),
                    };
                    self.part(c.id) != expected
                }) {
                    return refuse("Another builder changed that part.");
                }
                if self.save.stock.gated {
                    let cost = |part: Option<&Part>| part.map_or(PartCost::default(), Part::campaign_cost);
                    let extra = changes.iter().fold(PartCost::default(), |acc, c| {
                        acc.add(cost(c.target(way)).sub(cost(self.part(c.id))))
                    });
                    self.need_part_cost(extra)?;
                } else {
                    let cost = |part: Option<&Part>| part.map_or(0, Part::cost);
                    let extra: i64 = changes.iter().map(|c| cost(c.target(way)) - cost(self.part(c.id))).sum();
                    ensure(extra <= self.timber_left(), NO_TIMBER)?;
                }
                ensure(!self.busy(changes, way), "Put the machine back where it was built first.")?;
                let back = |c: &Change| Change { id: c.id, before: self.part(c.id).cloned(), after: c.target(way).cloned() };
                self.holds_up(&changes.iter().map(back).collect::<Vec<_>>())?;
                self.apply(changes, way);
            }
            EntryKind::Action(delta) => {
                let sign = if way == Way::Back { -1 } else { 1 };
                let stock = &self.save.stock;
                if way == Way::Back {
                    ensure(stock.stone - delta.d_stone >= 0, "Already used resources from that action.")?;
                    ensure(stock.raw_ore - delta.d_raw_ore >= 0, "Already used resources from that action.")?;
                    ensure(stock.silk - delta.d_silk >= 0, "Already used resources from that action.")?;
                    ensure(stock.iron - delta.d_iron >= 0, "Already used resources from that action.")?;
                    ensure(stock.sticks - delta.d_sticks >= 0, "Already used resources from that action.")?;
                    ensure(self.flint_left() - delta.d_flint >= 0, "Already used resources from that action.")?;
                    ensure(stock.fiber - delta.d_fiber >= 0, "Already used resources from that action.")?;
                    ensure(self.rope_left() - delta.d_rope >= 0, "Already used resources from that action.")?;
                    ensure(
                        self.fittings_left() - delta.d_fittings >= 0,
                        "Already used resources from that action.",
                    )?;
                    ensure(
                        self.mechanisms_left() - delta.d_mechanisms >= 0,
                        "Already used resources from that action.",
                    )?;
                    ensure(stock.pitch - delta.d_pitch >= 0, "Already used resources from that action.")?;
                    ensure(stock.torches - delta.d_torches >= 0, "Already used resources from that action.")?;
                    ensure(stock.canvas - delta.d_canvas >= 0, "Already used resources from that action.")?;
                    ensure(stock.slime - delta.d_slime >= 0, "Already used resources from that action.")?;
                    ensure(
                        self.timber_left() - delta.d_wood + delta.d_timber_spent >= 0,
                        "Already used resources from that action.",
                    )?;
                    if let Some(kit) = delta.kit_added
                        && self.save.stock.gated
                    {
                        ensure(
                            !self.save.machines.iter().any(|m| m.part.kind.kit() == kit),
                            "Remove parts from that kit before undoing the unlock.",
                        )?;
                    }
                }
                self.save.stock.ore += sign * delta.d_ore;
                self.save.stock.raw_ore += sign * delta.d_raw_ore;
                self.save.stock.stone += sign * delta.d_stone;
                self.save.stock.wood += sign * delta.d_wood;
                self.save.stock.silk += sign * delta.d_silk;
                self.save.stock.iron += sign * delta.d_iron;
                self.save.stock.timber_spent += sign * delta.d_timber_spent;
                self.save.stock.spent += sign * delta.d_spent;
                self.save.stock.sticks += sign * delta.d_sticks;
                self.save.stock.flint += sign * delta.d_flint;
                self.save.stock.fiber += sign * delta.d_fiber;
                self.save.stock.rope += sign * delta.d_rope;
                self.save.stock.fittings += sign * delta.d_fittings;
                self.save.stock.mechanisms += sign * delta.d_mechanisms;
                self.save.stock.pitch += sign * delta.d_pitch;
                self.save.stock.torches += sign * delta.d_torches;
                self.save.stock.canvas += sign * delta.d_canvas;
                self.save.stock.slime += sign * delta.d_slime;
                if let Some(web) = delta.web_added {
                    if way == Way::Back {
                        self.save.webs.remove(&web);
                    } else {
                        self.save.webs.insert(web);
                    }
                }
                if let Some(scrap) = delta.scrap_added {
                    if way == Way::Back {
                        self.save.scraps.remove(&scrap);
                    } else {
                        self.save.scraps.insert(scrap);
                    }
                }
                let tier_state = if way == Way::Back { delta.tier_before } else { delta.tier_after };
                if let Some((key, val)) = tier_state {
                    self.set_tool_tier(key, val);
                }
                if let Some(tree) = delta.tree_added {
                    if way == Way::Back {
                        self.save.trees.remove(&tree);
                    } else {
                        self.save.trees.insert(tree);
                    }
                }
                for &key in &delta.logs_added {
                    if way == Way::Back {
                        self.save.tree_logs.remove(&key);
                    } else {
                        self.save.tree_logs.insert(key);
                    }
                }
                let hit_state = if way == Way::Back { &delta.hit_before } else { &delta.hit_after };
                if let Some((key, val)) = hit_state {
                    match val {
                        Some(v) => {
                            self.save.tree_hits.insert(*key, *v);
                        }
                        None => {
                            self.save.tree_hits.remove(key);
                        }
                    }
                }
                if let Some(kit) = delta.kit_added {
                    if way == Way::Back {
                        self.save.kits.remove(&kit);
                    } else {
                        self.save.kits.insert(kit);
                    }
                }
                let target_land = if way == Way::Back { &delta.land_before } else { &delta.land_after };
                if let Some(land) = target_land {
                    self.land = land.clone();
                    for &chunk in &delta.chunks {
                        for i in 0..27 {
                            self.remake.insert([
                                chunk[0] + i % 3 - 1,
                                chunk[1] + i / 3 % 3 - 1,
                                chunk[2] + i / 9 - 1,
                            ]);
                        }
                    }
                    self.land_rewound = true;
                    self.ground_changed();
                }
                let target_loose = if way == Way::Back { &delta.loose_before } else { &delta.loose_after };
                if let Some(loose) = target_loose {
                    self.save.loose = loose.clone();
                }
                self.revision += 1;
            }
        }
        let (from, to) = match way {
            Way::Back => (&mut self.undo, &mut self.redo),
            Way::Forward => (&mut self.redo, &mut self.undo),
        };
        from.remove(idx);
        to.push(entry);
        Ok(())
    }

    /// The hinge, winch or ram that a player works by pointing at this part.
    pub fn mover_of(&self, id: Id) -> Option<Id> {
        let part = self.part(id)?;
        let mover = match part.kind {
            Kind::Sheave => self.winch_over(id),
            Kind::Rail => self.start_for(id).map_or(id, |at| self.save.machines[at].id),
            _ => id,
        };
        let load = self.load_of(mover);
        let drives = self.part(mover).is_some_and(|part| part.kind.drives());
        let mover = match self.part(load) {
            Some(worked) if drives && worked.kind.takes_motor() => load,
            Some(_) if drives => mover,
            _ => self.driver_of(id),
        };
        Some(mover).filter(|&mover| self.load_of(mover) != 0)
    }

    fn toggle(&mut self, id: Id) -> Outcome {
        let Some(part) = self.part(id) else { return refuse("Aim at a machine first.") };
        if part.kind == Kind::Lever || part.kind == Kind::TripHammer {
            let at = self.find(id).unwrap_or(0);
            let state = self.state_mut(at);
            state.goal = 1 - state.goal;
            return Ok(());
        }
        if part.kind == Kind::BlastFurnace {
            let at = self.find(id).unwrap_or(0);
            let st = self.state_at(at);
            ensure(
                st.input == 0 && st.output == 0 && st.belt.is_empty(),
                "Empty the blast furnace before switching between iron and steel.",
            )?;
            let state = self.state_mut(at);
            state.goal = 1 - state.goal;
            state.cargo = if state.goal == 1 { 2 } else { 1 };
            return Ok(());
        }
        if part.kind == Kind::Crusher && !self.turning(id) {
            let at = self.find(id).unwrap_or(0);
            self.state_mut(at).hand = HAND_TIME;
            return Ok(());
        }
        let clutch = part.kind == Kind::Clutch;
        ensure(!clutch || part.rods.is_empty(), "Its rod works that. Pull the lever at the other end.")?;
        let mover = if clutch { Some(id) } else { self.mover_of(id) };
        let Some(at) = mover.and_then(|id| self.find(id)) else {
            return refuse("Nothing moves that yet. Connect it to a hinge, winch or ram.");
        };
        let rods = self.motor_at(at).is_some_and(|motor| !self.part_at(motor).rods.is_empty());
        ensure(!rods, "Its rod works that. Pull the lever at the other end.")?;
        let hinge = self.part_at(at).kind == Kind::Hinge;
        let loose = hinge && self.motor_of(mover.unwrap_or(0)) == 0 && !self.wired(at);
        ensure(!self.is_hauler(at), "Press E on a hauler to get on and drive it.")?;
        let docked = self.docked(at);
        let state = self.state_mut(at);
        if docked {
            state.job = 0.0; // Send it on. Another press turns it around.
            return Ok(());
        }
        ensure(!hinge || state.free, "The hinge is locked. Press E on it to unlock it.")?;
        state.goal = match state.progress {
            // Up from where it hangs to where it was built, and only then further.
            low if loose && low < -0.05 => 0,
            low if loose => i64::from(low < 0.5),
            _ => 1 - state.goal,
        };
        if !clutch {
            state.hand = HAND_TIME;
        }
        Ok(())
    }

    /// The hinge that this is, or that it moves, or that moves it.
    pub fn hinge_of(&self, id: Id) -> Option<Id> {
        let is_hinge = |&id: &Id| self.part(id).is_some_and(|part| part.kind == Kind::Hinge);
        [id, self.load_of(id), self.driver_of(id)].into_iter().find(is_hinge)
    }

    fn lock(&mut self, id: Id) -> Outcome {
        let Some(at) = self.hinge_of(id).and_then(|id| self.find(id)) else {
            return refuse("Aim at a hinge, or something on one.");
        };
        ensure(self.part_at(at).rods.is_empty(), "Its rod locks that. Pull the lever at the other end.")?;
        self.set_free(at, !self.state_at(at).free);
        Ok(())
    }

    /// Locks a hinge or frees it, by hand or by a rod.
    pub(crate) fn set_free(&mut self, at: usize, free: bool) {
        if self.state_at(at).free == free {
            return;
        }
        let turn = self.wiring.nodes[at].drive.as_ref().map_or(0.0, |drive| drive.turn);
        let state = self.state_mut(at);
        (state.free, state.speed, state.hand) = (free, 0.0, 0.0);
        // Nearly back where it was built is close enough to build on again.
        if !state.free && (state.progress * turn).abs() < LOCK_SNAP {
            (state.progress, state.goal) = (0.0, 0);
            self.repose(at);
        }
    }

    /// Clears a stalled or blocked actuator latch and parks it safely without losing cargo.
    fn safe_reset(&mut self, id: Id) -> Outcome {
        let target = self.mover_of(id).unwrap_or(id);
        let Some(at) = self.find(target) else { return refuse(AIM) };
        if self.is_hauler(at) {
            return self.call_home(at);
        }
        let clear_home = self.wiring.nodes[at].drive.as_ref().is_some_and(|drive| {
            let cur = self.state_at(at).progress;
            [0.75, 0.5, 0.25, 0.0]
                .into_iter()
                .all(|t| self.jam(at, drive, cur * t).is_none())
        });
        let drives = self.part_at(at).kind.drives();
        let state = self.state_mut(at);
        state.hand = 0.0;
        state.speed = 0.0;
        state.goal = 0;
        state.wait = 0.0;
        if matches!(state.status.canonical(), "Blocked" | "Stalled") {
            state.status = Status::Says("ready");
        }
        if drives && clear_home && state.progress != 0.0 {
            state.progress = 0.0;
            self.repose(at);
        }
        Ok(())
    }

    fn unlock(&mut self) -> Outcome {
        let stock = &mut self.save.stock;
        ensure(!stock.unlocked, "Silk cable is already unlocked.")?;
        if stock.silk < SILK_COST || stock.iron < IRON_COST {
            return refuse(format!("Need {SILK_COST} silk and {IRON_COST} iron ingots."));
        }
        stock.silk -= SILK_COST;
        stock.iron -= IRON_COST;
        stock.spent += IRON_COST;
        stock.unlocked = true;
        Ok(())
    }

    fn save_blueprint(&mut self, name: String, targets: &[Id]) -> Outcome {
        let members: Vec<(Id, &Part)> = targets.iter().filter_map(|&id| Some((id, self.part(id)?))).collect();
        let Some((_, first)) = members.first() else {
            return refuse("Select or aim at something to copy.");
        };
        let anchor = first.origin();
        // Links inside the blueprint become positions in its list; outside links are dropped.
        let position =
            |id: Id| members.iter().position(|(member, _)| *member == id).map_or(0, |at| at as Id + 1);
        let copy = |(_, part): &(Id, &Part)| Part {
            at: [
                part.at[0] - f64::from(anchor.x),
                part.at[1] - f64::from(anchor.y),
                part.at[2] - f64::from(anchor.z),
            ],
            to: position(part.to),
            from: position(part.from),
            rods: part.rods.iter().map(|&id| position(id)).filter(|&at| at != 0).collect(),
            on: position(part.on),
            group: i64::from(part.group != 0),
            silk: false,
            tier: 0,
            ..(*part).clone()
        };
        let parts: Vec<Part> = members.iter().map(copy).collect();
        match self.save.blueprints.iter_mut().find(|(title, _)| *title == name) {
            Some((_, old)) => *old = parts,
            None => self.save.blueprints.push((name, parts)),
        }
        Ok(())
    }

    fn stamp(&mut self, name: &str, at: Vec3, yaw: i64, mirror: bool) -> Outcome {
        let Some((_, parts)) = self.save.blueprints.iter().find(|(title, _)| title == name) else {
            return refuse("No blueprint saved yet (K).");
        };
        let turn = Basis::turn(Vec3::UP, (yaw as f64 * (std::f64::consts::PI / 180.0)) as f32);
        let first = self.save.stock.next;
        let count = parts.len() as Id;
        let mut changes = Vec::new();
        for (i, part) in parts.iter().enumerate() {
            let local = part.origin();
            let flipped = if mirror { crate::maths::vec3(-local.x, local.y, local.z) } else { local };
            let origin = at + turn * flipped;
            let id_of = |position: Id| if position == 0 { 0 } else { first + position - 1 };
            let new_yaw = if mirror { (yaw - part.yaw).rem_euclid(360) } else { (part.yaw + yaw).rem_euclid(360) };
            let copy = Part {
                at: [origin.x.into(), origin.y.into(), origin.z.into()],
                yaw: new_yaw,
                to: id_of(part.to),
                from: id_of(part.from),
                rods: part.rods.iter().map(|&at| id_of(at)).collect(),
                on: id_of(part.on),
                group: if part.group == 0 { 0 } else { first + count },
                ..part.clone()
            };
            self.need_space(&copy, &[], "Blueprint blocked")?;
            changes.push(Change { id: first + i as Id, before: None, after: Some(copy) });
        }
        if self.save.stock.gated {
            let total = parts.iter().fold(PartCost::default(), |acc, p| acc.add(p.campaign_cost()));
            self.need_part_cost(total)?;
        } else {
            let cost: i64 = parts.iter().map(Part::cost).sum();
            ensure(cost <= self.timber_left(), NO_TIMBER)?;
        }
        self.save.stock.next += count + 1;
        self.last_id = first;
        self.commit(changes)
    }

    fn gather(&mut self, scrap: i64, kind: i64, at: Vec3) -> Outcome {
        ensure((0..256).contains(&scrap), "Nothing to gather there.")?;
        ensure(self.layout.site_at(at) < self.layout.sites.len(), "Out of reach.")?;
        ensure(!self.save.scraps.contains(&scrap), "Already gathered.")?;
        let mut delta = WorldDelta { scrap_added: Some(scrap), ..WorldDelta::default() };
        match kind {
            0 => {
                self.save.stock.sticks += 1;
                delta.d_sticks = 1;
            }
            1 => {
                self.save.stock.flint += 1;
                delta.d_flint = 1;
            }
            2 => {
                self.save.stock.fiber += 1;
                delta.d_fiber = 1;
            }
            3 => {
                self.save.stock.pitch += 1;
                delta.d_pitch = 1;
            }
            4 => {
                self.save.stock.slime += 1;
                delta.d_slime = 1;
            }
            5 => self.save.stock.clay += 1,
            6 => self.save.stock.copper_ore += 1,
            7 => self.save.stock.rock_oil += 1,
            8 => self.save.stock.coal += 1,
            9 => self.save.stock.limestone += 1,
            10 => self.save.stock.raw_crystal += 1,
            11 => self.save.stock.silver_ore += 1,
            _ => return refuse("Unknown scrap type."),
        }
        self.save.scraps.insert(scrap);
        self.push_delta(delta);
        Ok(())
    }

    fn craft(&mut self, recipe_id: &str, near_workbench: bool, near_anvil: bool, at: Option<Vec3>) -> Outcome {
        let Some(rec) = crate::recipes::craft_recipe(recipe_id) else {
            return refuse("Unknown crafting recipe.");
        };
        if rec.station == "workbench" && !near_workbench && !near_anvil {
            return refuse("Stand near a Field Workbench or Blacksmith Anvil.");
        }
        if rec.station == "anvil" && !near_anvil {
            return refuse("Stand near a Blacksmith Anvil.");
        }
        let tier_before = if !rec.tool_key.is_empty() {
            let cur = self.tool_tier(rec.tool_key);
            ensure(cur < rec.tool_tier, "You already have that tool or better.")?;
            Some((rec.tool_key, cur))
        } else {
            None
        };
        let avail_iron = self.save.stock.iron + self.nearby_chest_iron(at);
        let mut missing: Vec<String> = Vec::new();
        if self.save.stock.sticks < rec.sticks {
            missing.push(format!("{} sticks", rec.sticks - self.save.stock.sticks));
        }
        if self.flint_left() < rec.flint {
            missing.push(format!("{} flint/cobble", rec.flint - self.flint_left()));
        }
        if self.save.stock.fiber < rec.fiber {
            missing.push(format!("{} fiber", rec.fiber - self.save.stock.fiber));
        }
        if self.save.stock.pitch < rec.pitch {
            missing.push(format!("{} pitch", rec.pitch - self.save.stock.pitch));
        }
        if self.timber_left() < rec.timber {
            missing.push(format!("{} timber", rec.timber - self.timber_left()));
        }
        if self.rope_left() < rec.rope {
            missing.push(format!("{} rope", rec.rope - self.rope_left()));
        }
        if avail_iron < rec.iron {
            missing.push(format!("{} iron ingot", rec.iron - avail_iron));
        }
        if self.save.stock.canvas < rec.canvas {
            missing.push(format!("{} canvas", rec.canvas - self.save.stock.canvas));
        }
        for &(key, amt) in rec.extra_in {
            if self.stock_mat(key) < amt {
                missing.push(format!("{} {}", amt - self.stock_mat(key), key));
            }
        }
        if !missing.is_empty() {
            return refuse(format!("Need {}.", missing.join(", ")));
        }
        self.save.stock.sticks -= rec.sticks;
        self.save.stock.flint -= rec.flint;
        self.save.stock.fiber -= rec.fiber;
        self.save.stock.pitch -= rec.pitch;
        self.save.stock.timber_spent += rec.timber;
        self.save.stock.rope -= rec.rope;
        let (iron_from_self, iron_pulled) = self.spend_iron_with_pull(rec.iron, at);
        self.save.stock.canvas -= rec.canvas;
        self.save.stock.rope += rec.out_rope;
        self.save.stock.fittings += rec.out_fittings;
        self.save.stock.mechanisms += rec.out_mechanisms;
        self.save.stock.torches += rec.out_torches;
        self.save.stock.canvas += rec.out_canvas;
        for &(key, amt) in rec.extra_in {
            if key == "steel" {
                self.save.stock.spent += amt;
            }
            self.add_stock_mat(key, -amt);
        }
        for &(key, amt) in rec.extra_out {
            self.add_stock_mat(key, amt);
        }
        let tier_after = if !rec.tool_key.is_empty() {
            self.set_tool_tier(rec.tool_key, rec.tool_tier);
            Some((rec.tool_key, rec.tool_tier))
        } else {
            None
        };
        if iron_pulled == 0 && rec.extra_in.is_empty() && rec.extra_out.is_empty() {
            self.push_delta(WorldDelta {
                d_sticks: -rec.sticks,
                d_flint: -rec.flint,
                d_fiber: -rec.fiber,
                d_pitch: -rec.pitch,
                d_timber_spent: rec.timber,
                d_rope: rec.out_rope - rec.rope,
                d_iron: -iron_from_self,
                d_spent: rec.iron,
                d_fittings: rec.out_fittings,
                d_mechanisms: rec.out_mechanisms,
                d_torches: rec.out_torches,
                d_canvas: rec.out_canvas - rec.canvas,
                tier_before,
                tier_after,
                ..WorldDelta::default()
            });
        }
        Ok(())
    }

    pub(crate) fn stock_mat(&self, key: &str) -> i64 {
        let s = &self.save.stock;
        match key {
            "clay" => s.clay,
            "slime" => s.slime,
            "slime_jars" => s.slime_jars,
            "kegs" => s.kegs,
            "brick" => s.brick,
            "cut_stone" => s.cut_stone,
            "copper_ore" => s.copper_ore,
            "copper" => s.copper,
            "rock_oil" => s.rock_oil,
            "brass" => s.brass,
            "coal" => s.coal,
            "limestone" => s.limestone,
            "steel" => s.steel,
            "slag" => s.slag,
            "silk" => s.silk,
            "braided_cable" => s.braided_cable,
            "raw_crystal" => s.raw_crystal,
            "crystal" => s.crystal,
            "silver_ore" => s.silver_ore,
            "silver" => s.silver,
            "charcoal" => s.charcoal,
            _ => 0,
        }
    }

    pub(crate) fn add_stock_mat(&mut self, key: &str, delta: i64) {
        let s = &mut self.save.stock;
        match key {
            "clay" => s.clay += delta,
            "slime" => s.slime += delta,
            "slime_jars" => s.slime_jars += delta,
            "kegs" => s.kegs += delta,
            "brick" => s.brick += delta,
            "cut_stone" => s.cut_stone += delta,
            "copper_ore" => s.copper_ore += delta,
            "copper" => s.copper += delta,
            "rock_oil" => s.rock_oil += delta,
            "brass" => s.brass += delta,
            "coal" => s.coal += delta,
            "limestone" => s.limestone += delta,
            "steel" => s.steel += delta,
            "slag" => s.slag += delta,
            "silk" => s.silk += delta,
            "braided_cable" => s.braided_cable += delta,
            "raw_crystal" => s.raw_crystal += delta,
            "crystal" => s.crystal += delta,
            "silver_ore" => s.silver_ore += delta,
            "silver" => s.silver += delta,
            "charcoal" => s.charcoal += delta,
            _ => {}
        }
    }

    /// Four in-place retrofit ladders + rotating machine oil lubrication.
    fn retrofit(&mut self, id: Id) -> Outcome {
        let Some(part) = self.part(id).cloned() else { return refuse(AIM) };
        let gated = self.save.stock.gated;
        let next_tier = part.tier + 1;
        let (max_tier, mat_key): (i64, &'static str) = match part.kind {
            Kind::Beam | Kind::Deck | Kind::Stairs | Kind::Guardrail => {
                (2, if part.tier == 0 { "fittings" } else { "steel" })
            }
            Kind::WaterPipe => {
                (2, if part.tier == 0 { "slime" } else { "steel" })
            }
            Kind::Torch | Kind::PostLantern | Kind::WorkLamp => {
                (2, if part.tier == 0 { "rock_oil" } else { "crystal" })
            }
            Kind::Winch | Kind::Pulley | Kind::SlatBelt => (1, "braided_cable"),
            Kind::Crusher
            | Kind::CamHammer
            | Kind::CrushingRollers
            | Kind::Sawmill
            | Kind::TripHammer
            | Kind::Miner => (1, "rock_oil"),
            _ => return refuse("Nothing to retrofit on that part."),
        };
        ensure(part.tier < max_tier, "Already at maximum retrofit tier.")?;
        if gated {
            match mat_key {
                "fittings" => {
                    ensure(self.fittings_left() >= 1, "Need 1 iron fitting to retrofit.")?;
                    self.save.stock.fittings -= 1;
                }
                "slime" => {
                    ensure(self.save.stock.slime >= 1, "Need 1 marsh slime to caulk.")?;
                    self.save.stock.slime -= 1;
                }
                k => {
                    ensure(self.stock_mat(k) >= 1, &format!("Need 1 {k} to retrofit."))?;
                    if k == "steel" {
                        self.save.stock.spent += 1;
                    }
                    self.add_stock_mat(k, -1);
                }
            }
        }
        let make_silk = part.kind == Kind::Winch;
        self.edit(id, |p| {
            p.tier = next_tier;
            if make_silk {
                p.silk = true;
            }
        })
    }

    fn ring_bell(&mut self, bell_id: Id) -> Outcome {
        let Some(at) = self.find(bell_id).filter(|&i| self.part_at(i).kind == Kind::CampBell) else {
            return refuse("Aim at a Foreman's Camp Bell.");
        };
        for w in &mut self.save.workers {
            w.nap = 0.0;
            if w.status.starts_with("sneaking") {
                w.status = "awake!".into();
            }
        }
        let max_recruits = (2 + (self.save.stock.quarry_iron / 5) + self.save.rescued.len() as i64).clamp(2, 12);
        if (self.save.workers.len() as i64) < max_recruits {
            let names = [
                "Lugnut", "Sprocket", "Turnip", "Knuckle", "Gristle", "Bucket",
                "Skillet", "Pebble", "Sooty", "Rivet", "Pickles", "Wobble",
            ];
            let next_id = self.save.workers.iter().map(|w| w.id).max().unwrap_or(0) + 1;
            let pos = self.wiring.nodes[at].pose.origin;
            let offset = (next_id as f64 % 3.0 - 1.0) * 1.1;
            self.save.workers.push(crate::world::Worker {
                id: next_id,
                name: names[(next_id as usize - 1) % names.len()].to_string(),
                look_seed: next_id * 37 + 11,
                pos: [f64::from(pos.x) + offset, f64::from(pos.y) - 0.85, f64::from(pos.z) + 1.2],
                role: 0,
                src: 0,
                dst: 0,
                cargo: 0,
                carried: 0,
                nap: 0.0,
                status: "reporting for duty!".into(),
            });
            self.revision += 1;
        }
        Ok(())
    }

    fn rescue_worker(&mut self, rescue_id: i64, at: Vec3) -> Outcome {
        ensure((0..8).contains(&rescue_id), "No stranded goblin there.")?;
        ensure(!self.save.rescued.contains(&rescue_id), "Already rescued.")?;
        let names = ["Wedge", "Bramble", "Kettle", "Clover", "Biscuit", "Thistle", "Tinker", "Nugget"];
        let next_id = self.save.workers.iter().map(|w| w.id).max().unwrap_or(0) + 1;
        self.save.rescued.insert(rescue_id);
        self.save.workers.push(crate::world::Worker {
            id: next_id,
            name: names[rescue_id as usize].to_string(),
            look_seed: rescue_id * 97 + 203,
            pos: [f64::from(at.x), f64::from(at.y), f64::from(at.z)],
            role: 0,
            src: 0,
            dst: 0,
            cargo: 0,
            carried: 0,
            nap: 0.0,
            status: "rescued! ready for orders".into(),
        });
        self.revision += 1;
        Ok(())
    }

    fn assign_worker(&mut self, worker_id: i64, role: i64, src: Id, dst: Id) -> Outcome {
        let Some(idx) = self.save.workers.iter().position(|w| w.id == worker_id) else {
            return refuse("Worker not found.");
        };
        ensure((0..=4).contains(&role), "Unknown worker role.")?;
        if role == 1 || role == 3 || role == 4 {
            ensure(self.find(dst).is_some(), "Target machine not found.")?;
        } else if role == 2 {
            ensure(self.find(src).is_some() && self.find(dst).is_some(), "Source or destination not found.")?;
        }
        // Conserve carried cargo cleanly on reassignment.
        let carried = self.save.workers[idx].carried;
        let cargo = self.save.workers[idx].cargo;
        if carried > 0 {
            match cargo {
                0 => self.save.stock.raw_ore += carried,
                1 => self.save.stock.salvage += carried,
                2 => self.save.stock.iron += carried,
                _ => {}
            }
            self.save.workers[idx].carried = 0;
        }
        let w = &mut self.save.workers[idx];
        w.role = role;
        w.src = src;
        w.dst = dst;
        w.nap = 0.0;
        w.status = match role {
            1 => "heading to crank".into(),
            2 => "heading to haul".into(),
            3 => "heading to stoke".into(),
            4 => "heading to watch".into(),
            _ => "idle".into(),
        };
        self.revision += 1;
        Ok(())
    }

    fn zoop(&mut self, places: &[Place]) -> Outcome {
        ensure((1..=8).contains(&places.len()), "Zoop places 1 to 8 parts at a time.")?;
        let mut total_cost = PartCost::default();
        let mut total_timber = 0;
        let mut built: Vec<(Id, Part)> = Vec::new();
        let first = self.save.stock.next;
        for (i, pl) in places.iter().enumerate() {
            ensure(self.kind_unlocked(pl.kind), "Reverse-engineer that at the Camp Workbench first.")?;
            let part = pl.part();
            self.need_space(&part, &[], "Zoop blocked")?;
            // Reject overlap against earlier parts in the same zoop run.
            let pose = part.base();
            let half = part.size() * 0.5;
            if built.iter().any(|(_, other)| crate::maths::overlap(&pose, half, &other.base(), other.size() * 0.5)) {
                return refuse("Zoop segments overlap.");
            }
            total_cost = total_cost.add(part.campaign_cost());
            total_timber += part.cost();
            built.push((first + i as Id, part));
        }
        if self.save.stock.gated {
            self.need_part_cost(total_cost)?;
        } else {
            ensure(total_timber <= self.timber_left(), NO_TIMBER)?;
        }
        self.save.stock.next += built.len() as Id;
        let ids: Vec<Id> = built.iter().map(|(id, _)| *id).collect();
        let changes: Vec<Change> = built.into_iter().map(|(id, part)| Change { id, before: None, after: Some(part) }).collect();
        self.last_id = *ids.last().unwrap_or(&0);
        self.commit(changes)?;
        for id in ids {
            self.connect_new(id);
        }
        Ok(())
    }

    /// Restores the quarry test's starting stock without touching the build.
    fn reset_test(&mut self) -> Outcome {
        ensure(!self.save.stock.gated, "Quarry test reset is only available in free-build mode.")?;
        for Machine { part, state, .. } in &mut self.save.machines {
            let keeps = part.kind == Kind::Clutch || part.kind.pulls();
            let goal = if keeps { state.goal } else { 0 };
            *state = State { progress: 0.0, goal, free: state.free, ..State::default() };
        }
        let stock = &mut self.save.stock;
        (stock.ore, stock.raw_ore, stock.charcoal) = (ORE, 0, CHARCOAL);
        (stock.salvage, stock.iron, stock.quarry_iron, stock.spent) = (0, 0, 0, 0);
        self.repose_all();
        self.undo.clear();
        self.redo.clear();
        self.revision += 1;
        Ok(())
    }
}
