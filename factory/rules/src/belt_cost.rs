//! What belts use up. A belt is not a part: it is a link, and its price follows from how far apart
//! the two ends were built. Like a part's, it is given back when the belt goes.
use crate::{
    commands::{Change, Outcome},
    history::Way,
    parts::{Id, Kind, Part, PartCost},
    world::World,
};

/// Metres of conveyor for each timber, and for each iron fitting.
const PLANK: f64 = 2.0;
const ROLLER: f64 = 6.0;
/// Metres of drive belt for each iron fitting. Anywhere in the tutorial's camp is within one of
/// these from the flume, and a player has one fitting left there.
const BUCKLE: f64 = 13.0;

/// What a part's own belts use up: the one that takes things on from it, and the one that turns it.
pub fn belts_of<'a>(part: &Part, other: impl Fn(Id) -> Option<&'a Part>) -> PartCost {
    let find = |id: Id| if id == 0 { None } else { other(id) };
    let onward = find(part.to).map_or(PartCost::default(), |to| conveyor(part, to));
    let turned = find(part.from).map_or(PartCost::default(), |from| drive_belt(from, part));
    onward.add(turned)
}

/// A machine that stands close and no higher is fed by letting things drop, which needs no belt.
fn conveyor(from: &Part, to: &Part) -> PartCost {
    let drops = matches!(from.kind, Kind::Chute | Kind::Bin | Kind::FlapGate) || to.kind == Kind::Bin;
    if drops || !from.kind.feeds().contains(&to.kind) {
        return PartCost::default();
    }
    let (a, b) = (from.origin(), to.origin());
    let near = if [from.kind, to.kind].contains(&Kind::Tipper) { 3.6 } else { 3.0 };
    let apart = f64::from(a.distance_to(b));
    let slats = |part: &Part| if part.kind == Kind::SlatBelt { part.len * 0.5 } else { 0.0 };
    // A powered belt is paid for as a part, so only the gap after it or before it counts.
    let gap = apart - slats(from) - slats(to);
    if gap <= near && (from.kind == Kind::SlatBelt || f64::from(b.y) <= f64::from(a.y) + 0.35) {
        return PartCost::default();
    }
    PartCost { timber: (gap / PLANK).ceil() as i64, fittings: (gap / ROLLER).floor() as i64, ..PartCost::default() }
}

/// A driveshaft between two joints is theirs, and has no belt.
fn drive_belt(from: &Part, to: &Part) -> PartCost {
    if from.kind == Kind::Joint && to.kind == Kind::Joint {
        return PartCost::default();
    }
    let apart = f64::from(from.origin().distance_to(to.origin()));
    PartCost { fittings: (apart / BUCKLE).ceil() as i64, ..PartCost::default() }
}

impl World {
    /// What all standing belts use up.
    pub(crate) fn belts_cost(&self) -> PartCost {
        let machines = self.save.machines.iter();
        machines.fold(PartCost::default(), |sum, m| sum.add(belts_of(&m.part, |id| self.part(id))))
    }

    /// What these edits would use up beyond what is used now, belts included.
    pub(crate) fn extra_cost(&self, changes: &[Change], way: Way) -> PartCost {
        let of = |id: Id| changes.iter().find(|change| change.id == id);
        let after = |id: Id| match of(id) {
            Some(change) => change.target(way),
            None => self.part(id),
        };
        let own = |part: &Part| part.campaign_cost();
        let mut extra = PartCost::default();
        for change in changes {
            if let Some(part) = change.target(way) {
                extra = extra.add(own(part)).add(belts_of(part, after));
            }
            if let Some(part) = self.part(change.id) {
                extra = extra.sub(own(part)).sub(belts_of(part, |id| self.part(id)));
            }
        }
        // A part that comes, goes or moves also changes the belts that others have to it.
        let place = |part: Option<&Part>| part.map(|part| (part.at, part.len));
        if changes.iter().any(|change| place(change.target(way)) != place(self.part(change.id))) {
            for machine in self.save.machines.iter().filter(|m| of(m.id).is_none()) {
                let part = &machine.part;
                if of(part.to).is_some() || of(part.from).is_some() {
                    extra = extra.add(belts_of(part, after)).sub(belts_of(part, |id| self.part(id)));
                }
            }
        }
        extra
    }

    /// Why these edits can't be paid for, if they can't.
    pub(crate) fn can_pay(&self, changes: &[Change], way: Way) -> Outcome {
        if self.save.stock.gated { self.need_part_cost(self.extra_cost(changes, way)) } else { Ok(()) }
    }

    /// What joining two parts would use up. Nothing if they can't be joined.
    pub fn link_cost(&self, from: Id, to: Id) -> PartCost {
        self.plan_link(from, to).map_or(PartCost::default(), |changes| self.extra_cost(&changes, Way::Forward))
    }

    /// What comes back when these parts are taken away, with the belts that go with them.
    pub fn back_from(&self, ids: &[Id]) -> PartCost {
        let gone = |&id: &Id| Some(Change { id, before: Some(self.part(id)?.clone()), after: None });
        self.back(&ids.iter().filter_map(gone).collect::<Vec<_>>())
    }

    /// What comes back when what runs between two parts is taken off.
    pub fn back_from_cut(&self, from: Id, to: Id) -> PartCost {
        self.back(&self.cuts(from, to))
    }

    fn back(&self, changes: &[Change]) -> PartCost {
        let none = PartCost::default();
        if self.save.stock.gated { none.sub(self.extra_cost(changes, Way::Forward)) } else { none }
    }

    /// The edits that take off whatever runs between two parts.
    pub(crate) fn cuts(&self, from: Id, to: Id) -> Vec<Change> {
        let without = |id: Id, other: Id| {
            let before = self.part(id).filter(|part| part.kind != Kind::Rail && other != 0)?;
            let mut after = before.clone();
            for link in [&mut after.to, &mut after.alt, &mut after.from] {
                if *link == other {
                    *link = 0;
                }
            }
            after.rods.retain(|&rod| rod != other);
            (after != *before).then(|| Change { id, before: Some(before.clone()), after: Some(after) })
        };
        [without(from, to), without(to, from)].into_iter().flatten().collect()
    }

    /// Saves from before belts had a price: what stands counts as paid for.
    pub(crate) fn settle_old_belts(&mut self) {
        if !std::mem::replace(&mut self.save.stock.belts_paid, true) && self.save.stock.gated {
            let cost = self.belts_cost();
            self.save.stock.wood += cost.timber;
            self.save.stock.fittings += cost.fittings;
        }
    }
}
