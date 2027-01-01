//! Everything a player can do. Undo and co-op both depend on every change coming through here.
use crate::{
    layout::Cell,
    maths::{Basis, Pose, Vec3, overlap, vec3},
    parts::*,
    world::{Machine, World, iron_in},
};

#[derive(Clone, Debug, PartialEq)]
pub enum Command {
    Place(Place),
    Remove(Vec<Id>),
    Link { from: Id, to: Id },
    Unlink(Id),
    Group(Vec<Id>),
    Ungroup(Vec<Id>),
    Adjust { id: Id, direction: i64, wide: bool },
    Toggle(Id),
    Power,
    Silk(Id),
    Undo,
    Redo,
    Blueprint { name: String, ids: Vec<Id> },
    Stamp { name: String, at: Vec3, yaw: i64 },
    Dig { site: String, cell: Cell },
    Fill { site: String, cell: Cell },
    Harvest { web: i64 },
    Collect(Id),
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
    fn part(&self) -> Part {
        let size = self.kind.size();
        Part {
            kind: self.kind,
            at: [self.at.x.into(), self.at.y.into(), self.at.z.into()],
            yaw: self.yaw.rem_euclid(360),
            up: self.up,
            len: self.len.unwrap_or(size.x.into()).clamp(0.5, 8.0),
            wid: self.wid.unwrap_or(size.z.into()).clamp(0.5, 6.0),
            group: 0,
            on: 0,
            to: 0,
            set: self.kind.setting().map_or(0.0, |setting| setting.default),
            silk: false,
        }
    }
}

/// One part before and after an edit. Nothing before means it was built; nothing after, removed.
#[derive(Clone, Debug)]
pub(crate) struct Change {
    id: Id,
    before: Option<Part>,
    after: Option<Part>,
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

fn refuse(reason: impl Into<String>) -> Outcome {
    Err(reason.into())
}

fn ensure(ok: bool, reason: &str) -> Outcome {
    if ok { Ok(()) } else { refuse(reason) }
}

const AIM: &str = "Aim at a part first.";
const NO_TIMBER: &str = "Not enough timber.";

impl World {
    /// Applies one player command.
    pub fn execute(&mut self, command: Command) -> Outcome {
        match command {
            Command::Place(place) => self.place(&place),
            Command::Remove(ids) => self.remove(&ids),
            Command::Link { from, to } => self.link(from, to),
            Command::Unlink(id) => self.edit(id, |part| part.to = 0),
            Command::Group(ids) => self.group(&ids),
            Command::Ungroup(ids) => self.ungroup(&ids),
            Command::Adjust { id, direction, wide } => self.adjust(id, direction.signum() as f64, wide),
            Command::Toggle(id) => self.toggle(id),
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
            Command::Undo => self.step_history(Way::Back),
            Command::Redo => self.step_history(Way::Forward),
            Command::Blueprint { name, ids } => self.save_blueprint(name, &ids),
            Command::Stamp { name, at, yaw } => self.stamp(&name, at, yaw),
            Command::Dig { site, cell } => self.dig(&site, cell),
            Command::Fill { site, cell } => self.fill(&site, cell),
            Command::Harvest { web } => {
                let new = (0..self.layout.webs).contains(&web) && self.save.webs.insert(web);
                ensure(new, "Already harvested.")?;
                self.save.stock.silk += 1;
                Ok(())
            }
            Command::Collect(id) => {
                let chest = self.find(id).filter(|&at| self.part_at(at).kind == Kind::Chest);
                let Some(chest) = chest else { return refuse("That is not a chest.") };
                self.save.stock.iron += std::mem::take(&mut self.state_mut(chest).input);
                Ok(())
            }
            Command::Unlock => self.unlock(),
            Command::ResetTest => {
                self.reset_test();
                Ok(())
            }
        }
    }

    /// Why a new part cannot go here, if it can't.
    pub fn place_problem(&self, place: &Place) -> Outcome {
        let part = place.part();
        ensure(part.cost() <= self.timber_left(), NO_TIMBER)?;
        self.need_space(&part, &[], "Blocked")
    }

    fn need_space(&self, part: &Part, ignore: &[Id], what: &str) -> Outcome {
        match self.blocker(&part.base(), part.size() * 0.5, ignore) {
            Some(blocker) => refuse(format!("{what} by {blocker}.")),
            None => Ok(()),
        }
    }

    fn place(&mut self, place: &Place) -> Outcome {
        self.place_problem(place)?;
        let mut part = place.part();
        if let Some(support) = self.part(place.on) {
            let driver = self.find(self.driver_of(place.on));
            let moved = driver.is_some_and(|at| self.state_at(at).progress > 0.0);
            ensure(!moved, "Return the machine to its start before building on it.")?;
            part.on = place.on;
            part.group = support.group;
        }
        self.last_id = self.save.stock.next;
        self.save.stock.next += 1;
        self.commit(vec![Change { id: self.last_id, before: None, after: Some(part) }])
    }

    fn remove(&mut self, targets: &[Id]) -> Outcome {
        let mut gone: Vec<Id> = Vec::new();
        for &id in targets {
            if self.find(id).is_some() && !gone.contains(&id) {
                gone.push(id);
            }
        }
        ensure(!gone.is_empty(), "Nothing to remove.")?;
        let mut changes: Vec<Change> =
            gone.iter().map(|&id| Change { id, before: self.part(id).cloned(), after: None }).collect();
        for Machine { id, part, .. } in &self.save.machines {
            if !gone.contains(id) && (gone.contains(&part.to) || gone.contains(&part.on)) {
                let mut after = part.clone();
                after.to = if gone.contains(&part.to) { 0 } else { part.to };
                after.on = if gone.contains(&part.on) { 0 } else { part.on };
                changes.push(Change { id: *id, before: Some(part.clone()), after: Some(after) });
            }
        }
        self.commit(changes)
    }

    fn link(&mut self, from: Id, to: Id) -> Outcome {
        const TWO_PARTS: &str = "Link two different parts.";
        let (Some(a_at), Some(b_at)) = (self.find(from), self.find(to)) else { return refuse(TWO_PARTS) };
        ensure(from != to, TWO_PARTS)?;
        let (a, b) = (self.part_at(a_at), self.part_at(b_at));
        let (here, there) = (self.wiring.nodes[a_at].pose.origin, self.wiring.nodes[b_at].pose.origin);
        match a.kind {
            Kind::Ram => {
                let near = b.kind == Kind::Hinge && here.distance_to(there) <= 4.0;
                ensure(near, "A ram links to a hinge within 4 m.")?;
                ensure([0, from].contains(&self.ram_of(to)), "That hinge already has a ram.")?;
            }
            Kind::Winch | Kind::Hinge => {
                let movable = !matches!(b.kind, Kind::Winch | Kind::Hinge | Kind::Wheel | Kind::Ram);
                ensure(movable, "Link it to the deck or beam it should move.")?;
                if a.kind == Kind::Winch {
                    let sideways = vec3(here.x - there.x, 0.0, here.z - there.z).length();
                    ensure(sideways <= 4.0, "The winch is more than 4 m from the load.")?;
                } else {
                    let local = b.base().inverse() * here;
                    let half = b.size() * 0.5;
                    let gap = f64::from(local.distance_to(local.clamp(-half, half)));
                    ensure(gap <= 0.6, "Put the hinge against the edge of what it swings.")?;
                }
                for member in self.assembly(to) {
                    let free = [0, from].contains(&self.driver_of(member));
                    ensure(free, "Something already moves that assembly.")?;
                    ensure(member != from, "A driver cannot move itself.")?;
                }
            }
            _ if a.kind.feeds().is_empty() => return refuse(format!("A {} has no output.", a.kind.name())),
            _ if !a.kind.feeds().contains(&b.kind) => {
                let wanted: Vec<&str> = a.kind.feeds().iter().map(|kind| kind.name()).collect();
                return refuse(format!("A {} feeds: {}.", a.kind.name(), wanted.join(", ")));
            }
            _ if a.kind != Kind::Bin && b.kind != Kind::Bin => {
                self.route(a_at, b_at).map_err(|why| capitalized(&why.to_string()) + ".")?;
            }
            _ => {}
        }
        self.edit(from, |part| part.to = to)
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
            let hinge = self.find(before.to).filter(|_| before.kind == Kind::Ram);
            let open = hinge.is_some_and(|at| self.state_at(at).progress > 0.0);
            ensure(!open, "Close the hinge before changing the stroke.")?;
        } else if before.kind == Kind::Deck && wide {
            after.wid = (before.wid + direction * 0.5).clamp(0.5, 6.0);
        } else if matches!(before.kind, Kind::Beam | Kind::Deck) {
            after.len = (before.len + direction * 0.5).clamp(0.5, 8.0);
        } else {
            return refuse("Nothing to adjust on that.");
        }
        ensure(after.cost() - before.cost() <= self.timber_left(), NO_TIMBER)?;
        if after.size() != before.size() {
            self.need_space(&after, &[id], "Blocked")?;
        }
        self.commit(vec![Change { id, before: Some(before), after: Some(after) }])
    }

    /// Is any of this part-way through its movement?
    fn busy(&self, changes: &[Change], way: Way) -> bool {
        let moved = |id: Id| {
            self.find(id).is_some_and(|at| self.part_at(at).kind.drives() && self.state_at(at).progress > 0.0)
        };
        changes.iter().any(|change| {
            moved(self.driver_of(change.id))
                || moved(change.id)
                || change.target(way).is_some_and(|part| moved(part.to))
        })
    }

    fn commit(&mut self, changes: Vec<Change>) -> Outcome {
        let busy = self.busy(&changes, Way::Forward);
        ensure(!busy, "Return the machine to its start position before editing it.")?;
        self.apply(&changes, Way::Forward);
        self.undo.push(changes);
        self.redo.clear();
        Ok(())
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
                        let each = if machine.part.kind == Kind::Smelter { 2 } else { 1 };
                        self.save.stock.salvage += machine.state.belt.len() as i64 * each;
                        machine.state.belt.clear();
                    }
                    machine.part = part.clone();
                }
                (Some(at), None) => {
                    let gone = self.save.machines.remove(at);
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
    }

    fn step_history(&mut self, way: Way) -> Outcome {
        let (stack, word) = match way {
            Way::Back => (&self.undo, "undo"),
            Way::Forward => (&self.redo, "redo"),
        };
        let Some(changes) = stack.last() else { return refuse(format!("Nothing to {word}.")) };
        let cost = |part: Option<&Part>| part.map_or(0, Part::cost);
        let extra: i64 = changes.iter().map(|c| cost(c.target(way)) - cost(self.part(c.id))).sum();
        ensure(extra <= self.timber_left(), NO_TIMBER)?;
        ensure(!self.busy(changes, way), "Return the machine to its start position first.")?;
        let changes = changes.clone();
        self.apply(&changes, way);
        let (from, to) = match way {
            Way::Back => (&mut self.undo, &mut self.redo),
            Way::Forward => (&mut self.redo, &mut self.undo),
        };
        from.pop();
        to.push(changes);
        Ok(())
    }

    fn toggle(&mut self, id: Id) -> Outcome {
        let Some(part) = self.part(id) else { return refuse("Aim at a machine first.") };
        let driver = match part.kind {
            Kind::Ram => part.to,
            Kind::Winch | Kind::Hinge => id,
            _ => self.driver_of(id),
        };
        let linked = self.find(driver).filter(|&at| self.part_at(at).to != 0);
        let Some(at) = linked else { return refuse("That is not linked to a hinge or winch.") };
        let state = self.state_mut(at);
        state.goal = 1 - state.goal;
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
            on: position(part.on),
            group: i64::from(part.group != 0),
            silk: false,
            ..(*part).clone()
        };
        let parts: Vec<Part> = members.iter().map(copy).collect();
        match self.save.blueprints.iter_mut().find(|(title, _)| *title == name) {
            Some((_, old)) => *old = parts,
            None => self.save.blueprints.push((name, parts)),
        }
        Ok(())
    }

    fn stamp(&mut self, name: &str, at: Vec3, yaw: i64) -> Outcome {
        let Some((_, parts)) = self.save.blueprints.iter().find(|(title, _)| title == name) else {
            return refuse("No blueprint saved yet (K).");
        };
        let turn = Basis::turn(Vec3::UP, (yaw as f64 * (std::f64::consts::PI / 180.0)) as f32);
        let first = self.save.stock.next;
        let count = parts.len() as Id;
        let mut changes = Vec::new();
        for (i, part) in parts.iter().enumerate() {
            let origin = at + turn * part.origin();
            let id_of = |position: Id| if position == 0 { 0 } else { first + position - 1 };
            let copy = Part {
                at: [origin.x.into(), origin.y.into(), origin.z.into()],
                yaw: (part.yaw + yaw).rem_euclid(360),
                to: id_of(part.to),
                on: id_of(part.on),
                group: if part.group == 0 { 0 } else { first + count },
                ..part.clone()
            };
            self.need_space(&copy, &[], "Blueprint blocked")?;
            changes.push(Change { id: first + i as Id, before: None, after: Some(copy) });
        }
        let cost: i64 = parts.iter().map(Part::cost).sum();
        ensure(cost <= self.timber_left(), NO_TIMBER)?;
        self.save.stock.next += count + 1;
        self.last_id = first;
        self.commit(changes)
    }

    fn dig(&mut self, site: &str, cell: Cell) -> Outcome {
        let site = self.layout.site_named(site).filter(|&site| self.cell_solid(site, cell));
        let Some(site) = site else { return refuse("Nothing to dig there.") };
        if !self.save.filled.remove(&(site, cell)) {
            self.save.dug.insert((site, cell));
        }
        self.save.stock.stone += 1;
        self.build_changed();
        Ok(())
    }

    fn fill(&mut self, site: &str, cell: Cell) -> Outcome {
        let place = self
            .layout
            .site_named(site)
            .and_then(|site| Some((site, self.layout.sites[site].patch?, self.cell_centre(site, cell)?)));
        let Some((site, patch, centre)) = place else {
            return refuse("You can only fill inside a dig patch.");
        };
        let inside = (0..patch.size[0]).contains(&cell[0])
            && (0..patch.size[1] + 2).contains(&cell[1])
            && (0..patch.size[2]).contains(&cell[2]);
        ensure(inside && !self.cell_solid(site, cell), "You can only fill empty space inside a dig patch.")?;
        ensure(self.save.stock.stone >= 1, "Dig some stone first.")?;
        let clear = !self
            .wiring
            .nodes
            .iter()
            .any(|node| overlap(&Pose::at(centre), Vec3::ONE * 0.5, &node.pose, node.half));
        ensure(clear, "A part is in the way.")?;
        if !self.save.dug.remove(&(site, cell)) {
            self.save.filled.insert((site, cell));
        }
        self.save.stock.stone -= 1;
        self.build_changed();
        Ok(())
    }

    /// Restores the quarry test's starting stock without touching the build.
    fn reset_test(&mut self) {
        for Machine { part, state, .. } in &mut self.save.machines {
            let progress = if part.kind.drives() { state.progress } else { 0.0 };
            *state = State { progress, ..State::default() };
        }
        let stock = &mut self.save.stock;
        (stock.ore, stock.charcoal) = (ORE, CHARCOAL);
        (stock.salvage, stock.iron, stock.spent) = (0, 0, 0);
    }
}

fn capitalized(text: &str) -> String {
    let word = |word: &str| {
        let mut letters = word.chars();
        letters.next().map_or(String::new(), |first| first.to_uppercase().to_string() + letters.as_str())
    };
    text.split(' ').map(word).collect::<Vec<_>>().join(" ")
}
