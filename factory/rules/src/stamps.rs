//! Copies of things that were built: saving one, putting it down, and joining it to what is there.
use crate::{
    commands::{Change, Outcome, Place, ensure, refuse},
    maths::{Basis, Vec3, vec3},
    parts::{BELT_REACH, Id, Kind, Part, PartCost, ROD_REACH},
    world::World,
};

/// The most parts a copy may have.
const MOST: usize = 400;

/// How far goods go between two parts at most, in metres.
const FLOW_REACH: f64 = 25.0;

/// What putting down a copy would do.
pub struct Look {
    /// Why it can't go there, or nothing.
    pub problem: Option<String>,
    pub parts: Vec<Part>,
    /// Where each new link with what is there already runs, and whether it is a belt that drives.
    pub joins: Vec<(Vec3, Vec3, bool)>,
}

/// A link that something new would have with a part that is there already.
pub struct Join {
    pub from: Vec3,
    pub to: Vec3,
    /// Is it a belt that turns something, rather than an outlet or what a machine moves?
    pub drives: bool,
    /// The part that is there already.
    pub old: Id,
}

/// Could a player have made these links and cut these lengths? A copy may come from a stranger's
/// file, so a link that the game would never make must not get in with it.
fn links_hold(parts: &[Part]) -> bool {
    // Links were measured as things stood then, with lifts up and doors open, so there is some slack.
    const SLACK: f64 = 10.0;
    let at = |position: Id| usize::try_from(position - 1).ok().and_then(|at| parts.get(at));
    let near = |a: &Part, b: &Part, reach: f64| f64::from(a.origin().distance_to(b.origin())) <= reach + SLACK;
    let cut = |part: &Part| {
        part.kind.lengths().is_none_or(|(least, most)| {
            let fits = |length: f64| (least - 0.01..=most + 0.01).contains(&length);
            fits(part.len) && (part.kind != Kind::Deck || fits(part.wid))
        })
    };
    let passes = |a: &Part, b: &Part| {
        let (from, to) = (a.kind, b.kind);
        from.feeds().contains(&to)
            || from.drives()
            || from == Kind::Sheave
            || matches!(
                (from, to),
                (Kind::Pump | Kind::WaterPipe, Kind::WaterPipe)
                    | (Kind::WaterPipe, Kind::SteamEngine)
                    | (Kind::Bellows, Kind::BlastFurnace | Kind::Smelter)
            )
    };
    let turns = |a: &Part, b: &Part| {
        a.kind.gives_power() && b.kind.takes_power() || a.kind == Kind::Joint && b.kind == Kind::Joint
    };
    // Following these from any part must come to an end. Goods may go around in a ring.
    let ends = |next: &dyn Fn(&Part) -> Id| {
        parts.iter().all(|part| {
            let (mut here, mut steps) = (Some(part), 0);
            while let Some(part) = here {
                here = at(next(part));
                steps += 1;
                if steps > parts.len() {
                    return false;
                }
            }
            true
        })
    };
    let moves = |part: &Part| if part.kind.drives() || part.kind == Kind::Sheave { part.to } else { 0 };
    let sound = |part: &Part| {
        cut(part)
            && [part.to, part.alt]
                .iter()
                .all(|&to| at(to).is_none_or(|to| passes(part, to) && near(part, to, FLOW_REACH)))
            && (part.alt == 0 || part.kind == Kind::FlapGate)
            && at(part.from).is_none_or(|from| turns(from, part) && near(from, part, BELT_REACH))
            && part.rods.iter().all(|&rod| at(rod).is_some_and(|rod| near(rod, part, ROD_REACH)))
    };
    parts.iter().all(sound) && ends(&|part| part.from) && ends(&|part| part.on) && ends(&moves)
}

impl World {
    /// Parts copied relative to the first, with their links to one another.
    pub(crate) fn save_blueprint(&mut self, name: String, targets: &[Id]) -> Outcome {
        let members: Vec<(Id, &Part)> = targets.iter().filter_map(|&id| Some((id, self.part(id)?))).collect();
        let Some((_, first)) = members.first() else {
            return refuse("Select or aim at something to copy.");
        };
        ensure(members.len() <= MOST, "That is too much for one copy.")?;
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
            alt: position(part.alt),
            from: position(part.from),
            rods: part.rods.iter().map(|&id| position(id)).filter(|&at| at != 0).collect(),
            on: position(part.on),
            group: i64::from(part.group != 0),
            silk: false,
            tier: 0,
            ..(*part).clone()
        };
        let parts: Vec<Part> = members.iter().map(copy).collect();
        self.keep_blueprint(name, parts);
        Ok(())
    }

    fn keep_blueprint(&mut self, name: String, parts: Vec<Part>) {
        match self.save.blueprints.iter_mut().find(|(title, _)| *title == name) {
            Some((_, old)) => *old = parts,
            None => self.save.blueprints.push((name, parts)),
        }
    }

    /// Takes in a copy that was saved in another game.
    pub(crate) fn bring_blueprint(&mut self, name: String, parts: Vec<Part>) -> Outcome {
        let count = parts.len() as Id;
        let inside = |id: &Id| (0..=count).contains(id);
        let sound = |part: &Part| {
            let links = [part.to, part.alt, part.from, part.on];
            let sizes = part.at.iter().chain([&part.len, &part.wid, &part.set]);
            links.iter().chain(&part.rods).all(inside)
                && sizes.clone().all(|size| size.is_finite() && size.abs() < 1000.0)
                && part.len >= 0.0
                && part.wid >= 0.0
        };
        let whole = (1..=MOST).contains(&parts.len()) && parts.iter().all(sound) && links_hold(&parts);
        ensure(whole, "That copy is damaged.")?;
        // What a better material costs is paid for each part, so a copy never has any.
        let plain = |part: Part| Part { tier: 0, silk: false, ..part };
        self.keep_blueprint(name, parts.into_iter().map(plain).collect());
        Ok(())
    }

    /// The parts of a copy as they would stand here, numbered from the next free id.
    fn copies(&self, name: &str, at: Vec3, yaw: i64, mirror: bool) -> Option<Vec<Part>> {
        let (_, parts) = self.save.blueprints.iter().find(|(title, _)| title == name)?;
        let turn = Basis::turn(Vec3::UP, (yaw as f64 * (std::f64::consts::PI / 180.0)) as f32);
        let first = self.save.stock.next;
        let count = parts.len() as Id;
        let id_of = |position: Id| if position == 0 { 0 } else { first + position - 1 };
        let copy = |part: &Part| {
            let local = part.origin();
            let flipped = if mirror { vec3(-local.x, local.y, local.z) } else { local };
            let origin = at + turn * flipped;
            let new_yaw = if mirror { yaw - part.yaw } else { part.yaw + yaw };
            Part {
                at: [origin.x.into(), origin.y.into(), origin.z.into()],
                yaw: new_yaw.rem_euclid(360),
                to: id_of(part.to),
                alt: id_of(part.alt),
                from: id_of(part.from),
                rods: part.rods.iter().map(|&at| id_of(at)).collect(),
                on: id_of(part.on),
                group: if part.group == 0 { 0 } else { first + count },
                ..part.clone()
            }
        };
        Some(parts.iter().map(copy).collect())
    }

    /// Puts down a copy and joins it to the lines and bins that it touches.
    pub(crate) fn stamp(&mut self, name: &str, at: Vec3, yaw: i64, mirror: bool) -> Outcome {
        let Some(parts) = self.copies(name, at, yaw, mirror) else {
            return refuse("No blueprint saved yet (K).");
        };
        for part in &parts {
            self.may_build(part.kind, part.origin())?;
            self.need_space(part, &[], "Blueprint blocked")?;
        }
        self.need_part_cost(parts.iter().fold(PartCost::default(), |acc, p| acc.add(p.campaign_cost())))?;
        let first = self.save.stock.next;
        let count = parts.len() as Id;
        let changes =
            (first..).zip(parts).map(|(id, part)| Change { id, before: None, after: Some(part) }).collect();
        self.commit(changes)?;
        self.save.stock.next += count + 1;
        self.last_id = first;
        let ours: Vec<Id> = (first..first + count).collect();
        for &id in &ours {
            self.connect_flow(id, &ours, true);
        }
        Ok(())
    }

    /// Tries something out on the side, without changing anything.
    fn trial<T>(&mut self, run: impl FnOnce(&mut World) -> T) -> T {
        // The land and the map are big, so the trial only borrows them.
        let mut trial = World {
            save: self.save.clone(),
            layout: std::mem::take(&mut self.layout),
            land: std::mem::take(&mut self.land),
            current_actor: self.current_actor,
            ..World::default()
        };
        trial.rewire();
        let out = run(&mut trial);
        (self.layout, self.land) = (trial.layout, trial.land);
        out
    }

    /// The links between parts numbered from `first` on and older ones.
    fn joins_from(&self, first: Id) -> Vec<Join> {
        let new = |id: Id| id >= first;
        let place = |id: Id| self.part(id).map(Part::origin);
        let mut joins = Vec::new();
        for machine in &self.save.machines {
            let (id, part) = (machine.id, &machine.part);
            for (other, drives) in [(part.to, false), (part.alt, false), (part.from, true)] {
                if other != 0
                    && new(id) != new(other)
                    && let (Some(mine), Some(its)) = (place(id), place(other))
                {
                    let (from, to) = if drives { (its, mine) } else { (mine, its) };
                    joins.push(Join { from, to, drives, old: if new(id) { other } else { id } });
                }
            }
        }
        joins
    }

    /// What putting down a copy would do.
    pub fn look_at_stamp(&mut self, name: &str, at: Vec3, yaw: i64, mirror: bool) -> Look {
        let parts = self.copies(name, at, yaw, mirror).unwrap_or_default();
        let (problem, joins) = self.trial(|trial| {
            let first = trial.save.stock.next;
            let problem = trial.stamp(name, at, yaw, mirror).err();
            let joins = if problem.is_none() { trial.joins_from(first) } else { Vec::new() };
            (problem, joins.iter().map(|join| (join.from, join.to, join.drives)).collect())
        });
        Look { problem, parts, joins }
    }

    /// What a single new part would be joined to. Empty if it can't go there.
    pub fn look_at_place(&mut self, place: &Place) -> Vec<Join> {
        self.trial(|trial| {
            let first = trial.save.stock.next;
            if trial.place(place).is_ok() { trial.joins_from(first) } else { Vec::new() }
        })
    }
}
