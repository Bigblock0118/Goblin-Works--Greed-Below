//! Rails, and the carts that run on them. A player lays rails one at a time and each joins the
//! last, so a track climbs and bends as it needs to. A cart starts at one end and runs to the
//! other, carrying whatever is built on it.
//!
//! The rail under a cart is what moves it, like a winch or a hinge. So saving, co-op, tipping
//! bins and everything else that works on a lift works on a cart.
use crate::{
    commands::{Change, Outcome, Place, ensure, refuse},
    maths::{Basis, Pose, Vec3, segment_hits, vec3},
    parts::*,
    wiring::Wiring,
    world::{Machine, World},
};

/// How far apart two joined rails can be.
pub const RAIL_REACH: f64 = 10.0;
/// The sine of the steepest climb, 25 degrees.
const STEEPEST: f64 = 0.4227;
/// How far before and after a rail the track starts to bend.
const BEND: f32 = 2.0;
/// Half the distance between a cart's axles. It faces along the line between them.
const AXLE: f32 = 0.5;
/// What a level track takes to roll along, as a share of the weight on it.
const ROLLING: f64 = 0.1;
/// The wheels may pass over ground that is this far above the rails. What is above them may not.
const WHEELS: f32 = 0.35;

/// The way a cart runs, from where it starts.
#[derive(Clone, Debug, Default)]
pub(crate) struct Track {
    pub rails: Vec<usize>,
    points: Vec<Vec3>,
    /// How far along the track each point is.
    along: Vec<f32>,
    /// The sine of the steepest climb on the way out, and on the way back.
    climbs: [f64; 2],
}

impl Track {
    /// A smooth line through the tops of these rails.
    fn through(rails: Vec<usize>, tops: &[Vec3]) -> Track {
        let mut points: Vec<Vec3> = Vec::new();
        for (i, &top) in tops.iter().enumerate() {
            let (Some(&before), Some(&after)) = (i.checked_sub(1).and_then(|i| tops.get(i)), tops.get(i + 1))
            else {
                points.push(top);
                continue;
            };
            let (back, on) = (before - top, after - top);
            let room = BEND.min(back.length() * 0.5).min(on.length() * 0.5);
            let (enter, leave) = (top + back.normalized() * room, top + on.normalized() * room);
            for step in 0..=8 {
                let t = step as f32 / 8.0;
                let (a, b) = (enter + (top - enter) * t, top + (leave - top) * t);
                points.push(a + (b - a) * t);
            }
        }
        let (mut along, mut far, mut climbs) = (vec![0.0], 0.0, [0.0f64; 2]);
        for two in points.windows(2) {
            let way = two[1] - two[0];
            let length = way.length();
            far += length;
            along.push(far);
            let climb = f64::from(way.y / length.max(0.001));
            climbs = [climbs[0].max(climb), climbs[1].max(-climb)];
        }
        Track { rails, points, along, climbs }
    }

    pub fn length(&self) -> f32 {
        self.along.last().copied().unwrap_or(0.0)
    }

    /// The place this far along.
    pub fn place(&self, far: f32) -> Vec3 {
        let after = self.along.partition_point(|&along| along < far).clamp(1, self.along.len().max(2) - 1);
        let (Some(&a), Some(&b)) = (self.points.get(after - 1), self.points.get(after)) else {
            return self.points.first().copied().unwrap_or_default();
        };
        let (from, to) = (self.along[after - 1], self.along[after]);
        a + (b - a) * ((far - from) / (to - from).max(0.0001)).clamp(0.0, 1.0)
    }

    /// How far along the track its nearest place to a point is.
    pub fn nearest(&self, to: Vec3) -> f32 {
        let mut best = (f32::INFINITY, 0.0);
        for (two, along) in self.points.windows(2).zip(self.along.windows(2)) {
            let way = two[1] - two[0];
            let share = ((to - two[0]).dot(way) / way.dot(way).max(0.0001)).clamp(0.0, 1.0);
            let apart = (two[0] + way * share).distance_to(to);
            if apart < best.0 {
                best = (apart, along[0] + (along[1] - along[0]) * share);
            }
        }
        best.1
    }

    /// Which way a cart this far along points.
    pub fn facing(&self, far: f32) -> Vec3 {
        let way = self.place((far + AXLE).min(self.length())) - self.place((far - AXLE).max(0.0));
        if way.length() < 0.001 { Vec3::RIGHT } else { way.normalized() }
    }

    /// How a cart has moved from where it started. Its load turns with the track but stays level.
    pub fn motion(&self, progress: f64) -> Pose {
        let far = (f64::from(self.length()) * progress) as f32;
        let yaw = |way: Vec3| (-way.z).atan2(way.x);
        let turn = Basis::turn(Vec3::UP, yaw(self.facing(far)) - yaw(self.facing(0.0)));
        Pose { basis: turn, origin: self.place(far) - turn * self.place(0.0) }
    }

    /// A ball that holds `radius` around `centre` wherever the cart goes.
    pub fn sweep(&self, (centre, radius): (Vec3, f32)) -> (Vec3, f32) {
        let start = self.place(0.0);
        let middle = self.place(self.length() * 0.5);
        let reach = self.points.iter().map(|point| point.distance_to(middle)).fold(0.0, f32::max);
        (middle, reach + centre.distance_to(start) + radius)
    }

    /// How hard a weight is to move, going out or coming back.
    pub fn drag(&self, weight: i64, out: bool) -> i64 {
        let climb = self.climbs[usize::from(!out)];
        (weight as f64 * (ROLLING + climb)).ceil() as i64
    }

    /// The line from one place along the track to another.
    fn stretch(&self, from: f32, to: f32) -> Vec<Vec3> {
        let (low, high) = (from.min(to), from.max(to));
        let between = self.along.iter().zip(&self.points).filter(|(along, _)| **along > low && **along < high);
        let mut line = vec![self.place(low)];
        line.extend(between.map(|(_, &point)| point));
        line.push(self.place(high));
        if from > to {
            line.reverse();
        }
        line
    }
}

/// Where the track runs over a rail.
fn top_of(base: &Pose, half: Vec3) -> Vec3 {
    base.origin + Vec3::UP * half.y
}

/// What a part can bump into things with. A cart's wheels ride over small bumps, and over the
/// ground ahead on a slope. The footings of rails and clamps bed into
/// sloping ground, so only what is above counts.
pub(crate) fn solid_of(kind: Kind, base: Pose, half: Vec3) -> (Pose, Vec3) {
    let (sunk, half) = match kind {
        Kind::Cart | Kind::Hauler => (WHEELS, half),
        Kind::Rail => (half.y * 2.0 - 0.06, vec3(0.2, half.y, 0.2)),
        Kind::Dock => (0.25, half),
        _ => return (base, half),
    };
    let raised = Pose { origin: base.origin + Vec3::UP * (sunk / 2.0), ..base };
    (raised, vec3(half.x, half.y - sunk / 2.0, half.z))
}

impl Wiring {
    /// The rails from this one on to the end of the track, away from `before`.
    fn rails_on(&self, from: usize, before: Option<usize>) -> Vec<usize> {
        let mut out = vec![from];
        let mut before = before;
        loop {
            let here = out[out.len() - 1];
            let next = self.beside(here).iter().copied().find(|&next| {
                // A track ends where the next rail moves and this one doesn't.
                Some(next) != before
                    && !out.contains(&next)
                    && self.nodes[next].driver == self.nodes[here].driver
            });
            let Some(next) = next else { return out };
            before = Some(here);
            out.push(next);
        }
    }

    pub(crate) fn beside(&self, rail: usize) -> &[usize] {
        self.joined_rails.get(&rail).map_or(&[], |rails| rails)
    }

    /// Every rail of a track, from one end to the other.
    pub(crate) fn whole_track(&self, rail: usize) -> Vec<usize> {
        let one_way = self.rails_on(rail, None);
        self.rails_on(one_way[one_way.len() - 1], None)
    }

    pub(crate) fn join_rails(&mut self, machines: &[Machine]) {
        for (at, Machine { id, part, .. }) in machines.iter().enumerate() {
            if part.kind == Kind::Rail {
                if let Some(to) = self.nodes[at].to.filter(|&to| machines[to].part.kind == Kind::Rail) {
                    self.joined_rails.entry(at).or_default().push(to);
                    self.joined_rails.entry(to).or_default().push(at);
                }
                self.nodes[at].load = (0..machines.len())
                    .find(|&cart| machines[cart].part.kind == Kind::Cart && machines[cart].part.on == *id);
            }
        }
    }

    pub(crate) fn track_from(&self, rail: usize) -> Track {
        let rails = self.rails_on(rail, None);
        let tops: Vec<Vec3> = rails.iter().map(|&at| top_of(&self.nodes[at].base, self.nodes[at].half)).collect();
        Track::through(rails, &tops)
    }
}

impl World {
    fn is_rail(&self, at: usize) -> bool {
        self.part_at(at).kind == Kind::Rail
    }

    /// The rail that moves the cart on this track, if there is one.
    fn start_of(&self, rail: usize) -> Option<usize> {
        self.wiring.whole_track(rail).into_iter().find(|&at| self.wiring.nodes[at].load.is_some())
    }

    /// The rail that moves a cart, for the cart, anything riding on it, or any rail of its track.
    pub(crate) fn start_for(&self, id: Id) -> Option<usize> {
        let at = self.find(id)?;
        if self.is_rail(at) {
            return self.start_of(at);
        }
        self.wiring.drivers(at).find(|&driver| self.is_rail(driver))
    }

    /// Is this a rail of a track whose cart is away from its start, and not being taken off?
    pub(crate) fn track_in_use(&self, id: Id, gone: &impl Fn(Id) -> bool) -> bool {
        let rail = self.find(id).filter(|&at| self.is_rail(at));
        rail.and_then(|at| self.start_of(at)).is_some_and(|start| {
            self.state_at(start).progress != 0.0 && !gone(self.load_of(self.save.machines[start].id))
        })
    }

    /// The next cart on a track starts from its start, wherever the last one was taken off.
    pub(crate) fn reset_empty_rails(&mut self) {
        for at in 0..self.save.machines.len() {
            if self.is_rail(at) && self.wiring.nodes[at].load.is_none() {
                let state = self.state_mut(at);
                (state.progress, state.goal, state.hand, state.job) = (0.0, 0, 0.0, 0.0);
                (state.speed, state.free) = (0.0, false);
            }
        }
    }

    fn track_of(&self, start: usize) -> Option<&Track> {
        self.wiring.nodes[start].drive.as_ref()?.track.as_ref()
    }

    /// Has any ground under the track been dug away?
    pub(crate) fn track_undermined(&self, start: usize) -> bool {
        !self.save.loose.is_empty()
            && self.track_of(start).is_some_and(|track| track.rails.iter().any(|&at| self.ungrounded(at)))
    }

    /// Where a new rail or cart really goes: a rail onto the ground near it, and a cart onto the end of a track, facing along it.
    pub(crate) fn settle(&self, place: &Place) -> Result<Place, String> {
        match place.kind {
            Kind::Rail => {
                let mut at = place.at;
                let on_ground = self.land().map().top(at.x, at.z) + Kind::Rail.size().y / 2.0;
                if place.on == 0 && (on_ground - at.y).abs() < 0.4 {
                    at.y = on_ground; // The build grid can leave it over or under a slope.
                }
                Ok(Place { at, yaw: 0, up: false, ..place.clone() })
            }
            Kind::Cart => self.cart_spot(place),
            Kind::Dock => self.dock_spot(place),
            _ => Ok(place.clone()),
        }
    }

    pub(crate) fn cart_spot(&self, place: &Place) -> Result<Place, String> {
        let Some(rail) = self.find(place.on).filter(|&at| self.is_rail(at)) else {
            return Err("A cart goes on the rail at the end of a track.".into());
        };
        ensure(self.start_of(rail).is_none(), "That track already has a cart.")?;
        match self.wiring.beside(rail).len() {
            0 => return Err("Join a second rail to this one first.".into()),
            1 => {}
            _ => return Err("A cart starts at the end of a track. Aim at the first or last rail.".into()),
        }
        let node = &self.wiring.nodes[rail];
        let way = self.wiring.track_from(rail).facing(0.0);
        let yaw = f64::from((-way.z).atan2(way.x)).to_degrees().round() as i64;
        let at = top_of(&node.base, node.half) + Vec3::UP * (Kind::Cart.size().y / 2.0);
        Ok(Place { at, yaw: yaw.rem_euclid(360), up: false, ..place.clone() })
    }

    /// Rails only join rails, and a cart's track is pulled by a winch.
    /// Nothing if neither part has to do with rails.
    pub(crate) fn plan_rails(&self, from: Id, to: Id) -> Option<Result<Vec<Change>, String>> {
        let (a, b) = (self.part(from)?.kind, self.part(to)?.kind);
        let on_rails = |id: Id, kind: Kind| kind == Kind::Rail || self.start_for(id).is_some();
        if a == Kind::Rail && b == Kind::Rail {
            return Some(self.plan_track(from, to));
        }
        if a == Kind::Winch && on_rails(to, b) {
            return Some(self.plan_haul(from, to));
        }
        if b == Kind::Winch && on_rails(from, a) {
            return Some(self.plan_haul(to, from));
        }
        let rails = [a, b].contains(&Kind::Rail) || [a, b].contains(&Kind::Cart);
        let other = if matches!(a, Kind::Rail | Kind::Cart) { b } else { a };
        // A lift or a hinge may still hold a cart that stands on no rail.
        (rails && !other.drives()).then(|| Err("Rails join other rails, and a winch pulls the cart.".into()))
    }

    /// Joins two rails, or says why not.
    fn plan_track(&self, from: Id, to: Id) -> Result<Vec<Change>, String> {
        let (Some(a), Some(b)) = (self.find(from), self.find(to)) else { return Ok(Vec::new()) };
        ensure(!self.wiring.beside(a).contains(&b), "Those rails are already joined.")?;
        let full = [a, b].iter().any(|&at| self.wiring.beside(at).len() > 1);
        ensure(!full, "That rail already joins two others.")?;
        ensure(!self.wiring.whole_track(a).contains(&b), "A track can't run in a circle.")?;
        let same = self.wiring.nodes[a].driver == self.wiring.nodes[b].driver;
        ensure(same, "A track can't run onto something that moves.")?;
        let starts = [a, b].map(|at| self.start_of(at));
        ensure(starts[0].is_none() || starts[1].is_none(), "Both tracks have a cart. Take one off first.")?;
        for (at, start) in [a, b].into_iter().zip(starts) {
            ensure(start != Some(at), "A cart starts there. Lay on from the other end, or take it off first.")?;
            let away = start.is_some_and(|start| self.state_at(start).progress != 0.0);
            ensure(!away, "Bring the cart back to its start before changing its track.")?;
        }
        let top = |at: usize| top_of(&self.wiring.nodes[at].pose, self.wiring.nodes[at].half);
        let (here, there) = (top(a), top(b));
        let way = there - here;
        let apart = f64::from(way.length());
        ensure(apart <= RAIL_REACH, "Rails can be up to 10 m apart. Put another in between.")?;
        ensure(apart >= 0.9, "Those rails are too close together.")?;
        let climb = f64::from(way.y.abs()) / apart;
        ensure(climb <= STEEPEST, "Too steep for rails. They climb at most 25 degrees.")?;
        for (at, way) in [(a, way), (b, here - there)] {
            let sharp = self.wiring.beside(at).iter().any(|&other| (top(other) - top(at)).dot(way) > 0.0);
            ensure(!sharp, "Too sharp a bend. Turn a corner with more than one rail.")?;
        }
        if let Some(what) = self.in_the_way_of_rails(here, there) {
            return Err(format!("The track would hit {what}."));
        }
        // Each rail names one other. Turn a whole track around if both are already spoken for.
        if self.part_at(a).to == 0 {
            return Ok(vec![self.change(from, |part| part.to = to)]);
        }
        let (mut changes, mut here, mut next) = (Vec::new(), to, from);
        while let Some(part) = self.part(here) {
            let old = part.to;
            changes.push(self.change(here, |part| part.to = next));
            if old == 0 {
                break;
            }
            (next, here) = (here, old);
        }
        Ok(changes)
    }

    fn in_the_way_of_rails(&self, from: Vec3, to: Vec3) -> Option<String> {
        let (a, b) = (from + Vec3::UP * 0.05, to + Vec3::UP * 0.05);
        let solids = &self.wiring.solids[self.layout.site_at(a)];
        let solid =
            solids.iter().find(|solid| segment_hits(solid.inverse * a, solid.inverse * b, solid.half));
        let ground = || self.line_hits_ground(a, b).then(|| "the ground. Level it, or add a rail".into());
        solid.map(|solid| format!("the {}", solid.name)).or_else(ground)
    }

    /// A winch near either end of a track pulls its cart both ways, on a rope between the rails.
    fn plan_haul(&self, winch: Id, to: Id) -> Result<Vec<Change>, String> {
        let Some(at) = self.find(winch) else { return Ok(Vec::new()) };
        let Some(start) = self.start_for(to) else {
            return Err("Put a cart on the end of that track first.".into());
        };
        let start_id = self.save.machines[start].id;
        ensure([0, winch].contains(&self.motor_of(start_id)), "That cart already has a winch.")?;
        ensure(!self.wiring.drivers(at).any(|driver| driver == start), "It cannot sit on what it moves.")?;
        let here = self.wiring.nodes[at].pose.origin;
        let Some((end, _)) = self.near_end(start, here) else { return Ok(Vec::new()) };
        let near = f64::from(here.distance_to(end)) <= ROPE_REACH;
        ensure(near, "Put the winch within 15 m of either end of the track.")?;
        if self.line_hits_ground(here, end + Vec3::UP * 0.3) {
            return Err("The rope would hit the ground. Put the winch where it can see the end of the track.".into());
        }
        Ok(vec![self.change(winch, |part| part.to = start_id)])
    }

    /// The end of a cart's track that is nearer to a place, and how far along the track that is.
    fn near_end(&self, start: usize, from: Vec3) -> Option<(Vec3, f32)> {
        let track = self.track_of(start)?;
        let length = track.length();
        let (first, last) = (track.place(0.0), track.place(length));
        let near_first = from.distance_to(first) <= from.distance_to(last);
        Some(if near_first { (first, 0.0) } else { (last, length) })
    }

    /// The rope from a winch to the cart it pulls, along the track.
    pub(crate) fn haul_line(&self, winch: usize, start: usize) -> Vec<Vec3> {
        let here = self.wiring.nodes[winch].pose.origin;
        let (Some(track), Some((_, end))) = (self.track_of(start), self.near_end(start, here)) else {
            return Vec::new();
        };
        let far = (f64::from(track.length()) * self.state_at(start).progress) as f32;
        let carried = self.shift(start, None);
        let mut line = vec![here];
        line.extend(track.stretch(end, far).into_iter().map(|point| carried * point + Vec3::UP * 0.08));
        line
    }

    /// Joins a rail just placed to the nearest end of a track.
    pub(crate) fn connect_rail(&mut self, id: Id) {
        let end = self.nearest(id, |world, at| {
            world.is_rail(at) && world.link_problem(id, world.save.machines[at].id).is_ok()
        });
        if let Some(end) = end {
            self.join(id, end);
        }
    }

    /// A cart just placed is pulled by the nearest winch with nothing to do, if one is in reach.
    pub(crate) fn connect_cart(&mut self, id: Id) {
        let winch = self.nearest(id, |world, at| {
            let Machine { id: winch, part, .. } = &world.save.machines[at];
            part.kind == Kind::Winch && part.to == 0 && world.link_problem(*winch, id).is_ok()
        });
        if let Some(winch) = winch {
            self.join(winch, id);
        }
    }

    /// And a winch just placed with nothing below it takes the nearest cart.
    pub(crate) fn connect_hauler(&mut self, winch: Id) {
        let cart = self.nearest(winch, |world, at| {
            let Machine { id: cart, part, .. } = &world.save.machines[at];
            part.kind == Kind::Cart && world.link_problem(winch, *cart).is_ok()
        });
        if let Some(cart) = cart {
            self.join(winch, cart);
        }
    }

    /// Takes a rail out of its track, leaving it where it is.
    pub(crate) fn unjoin_rail(&mut self, id: Id) -> Outcome {
        let joins = |part: &Part, other: Id| part.kind == Kind::Rail && (part.to == id || other == id);
        let changes: Vec<Change> = self
            .save
            .machines
            .iter()
            .filter(|machine| machine.part.to != 0 && joins(&machine.part, machine.id))
            .map(|machine| self.change(machine.id, |part| part.to = 0))
            .collect();
        if changes.is_empty() {
            return refuse("That rail joins nothing.");
        }
        self.commit(changes)
    }

    // ------------------------------------------------------------ For drawing

    /// Every track, as the line its rails follow.
    pub fn tracks(&self) -> Vec<Vec<Vec3>> {
        let mut seen = vec![false; self.save.machines.len()];
        let mut out = Vec::new();
        for at in 0..seen.len() {
            if seen[at] || !self.is_rail(at) {
                continue;
            }
            let rails = self.wiring.whole_track(at);
            rails.iter().for_each(|&rail| seen[rail] = true);
            if rails.len() > 1 {
                out.push(self.wiring.track_from(rails[0]).points);
            }
        }
        out
    }

    /// How far a cart has rolled, in metres, and how steeply the track climbs under it, in radians.
    pub fn cart_ride(&self, cart: Id) -> (f64, f64) {
        let start = self.find(self.driver_of(cart));
        let Some((start, track)) = start.and_then(|start| Some((start, self.track_of(start)?))) else {
            return (0.0, 0.0);
        };
        let far = f64::from(track.length()) * self.state_at(start).progress;
        (far, f64::from(track.facing(far as f32).y).asin())
    }

    /// The weight on a winch. A cart's counts for less, as it rolls.
    pub fn strain_of(&self, winch: Id) -> i64 {
        let worked = self.load_of(winch);
        let on_track = self.find(worked).filter(|&at| self.is_rail(at));
        let weight = |id: Id| self.moves(id).iter().filter_map(|&id| self.find(id)).collect::<Vec<_>>();
        match on_track.and_then(|at| Some((at, self.track_of(at)?))) {
            Some((at, track)) => {
                let out = self.state_at(at).goal as f64 > self.state_at(at).progress;
                track.drag(self.weigh(&weight(worked)), out)
            }
            None => self.weigh(&weight(winch)),
        }
    }

    /// Why a rail that joins nothing could not join the nearest track, or nothing.
    pub fn rail_problem(&self, id: Id) -> String {
        let alone = self.find(id).is_some_and(|at| self.is_rail(at) && self.wiring.beside(at).is_empty());
        let near = self
            .nearest(id, |world, at| world.is_rail(at) && world.wiring.beside(at).len() < 2)
            .filter(|_| alone);
        near.and_then(|near| self.link_problem(id, near).err()).unwrap_or_default()
    }
}
