//! Docking clamps. One stands beside a rail partway along a track and catches the cart there, so
//! that it can take on and tip out material as it does at the ends of the track.
//!
//! While a cart is held, the rail that moves it counts down in its `job`. Every item that passes
//! starts the count again, and it goes on early once there is nothing left to do.
use crate::{
    commands::{Place, ensure},
    maths::{Vec3, vec3},
    parts::{Kind, Part},
    wiring::{Drive, Wiring},
    world::{Machine, World},
};

/// From the middle of the track to the middle of a clamp, clear of the cart.
const BESIDE: f32 = 0.95;

impl Wiring {
    /// How far along a rail's track each clamp stands, as progress, with its index.
    pub(crate) fn stops_on(&self, machines: &[Machine], drive: &Drive) -> Vec<(f64, usize)> {
        let Some(track) = &drive.track else { return Vec::new() };
        let inner = track.rails.get(1..track.rails.len().max(2) - 1).unwrap_or_default();
        let clamps = machines.iter().enumerate().filter(|(_, machine)| machine.part.kind == Kind::Dock);
        let on_track = clamps.filter_map(|(at, machine)| {
            let &rail = inner.iter().find(|&&rail| machines[rail].id == machine.part.on)?;
            let along = track.nearest(self.nodes[rail].base.origin);
            Some((f64::from(along) / f64::from(track.length().max(0.01)), at))
        });
        let mut stops: Vec<(f64, usize)> = on_track.collect();
        stops.sort_by(|a, b| a.0.total_cmp(&b.0));
        stops
    }
}

impl World {
    /// Where a clamp really goes: beside the rail aimed at, on the side aimed at.
    pub(crate) fn dock_spot(&self, place: &Place) -> Result<Place, String> {
        let rail = self.find(place.on).filter(|&at| self.part_at(at).kind == Kind::Rail);
        let Some(rail) = rail else { return Err("A docking clamp goes on a rail partway along a track.".into()) };
        let inner = self.wiring.beside(rail).len() > 1;
        ensure(inner, "Carts stop at the ends by themselves. Aim at a rail in between.")?;
        let taken = self.save.machines.iter().any(|m| m.part.kind == Kind::Dock && m.part.on == place.on);
        ensure(!taken, "That rail already has a docking clamp.")?;
        let whole = self.wiring.whole_track(rail);
        let track = self.wiring.track_from(whole[0]);
        let base = self.wiring.nodes[rail].base.origin;
        let far = track.nearest(base);
        let way = track.facing(far);
        let way = vec3(way.x, 0.0, way.z).normalized();
        let side = vec3(-way.z, 0.0, way.x);
        let side = if (place.at - base).dot(side) < 0.0 { side * -1.0 } else { side };
        // Its jaws point at the track, along its own -Z.
        let yaw = f64::from(side.x.atan2(side.z)).to_degrees().round() as i64;
        let low = base.y - Kind::Rail.size().y / 2.0;
        let mut at = track.place(far) + side * BESIDE;
        at.y = low + Kind::Dock.size().y / 2.0;
        Ok(Place { at, yaw: yaw.rem_euclid(360), up: false, ..place.clone() })
    }

    /// Is a cart held by a clamp on the way?
    pub(crate) fn docked(&self, rail: usize) -> bool {
        self.part_at(rail).kind == Kind::Rail && self.state_at(rail).job > 0.0
    }

    /// May a bin take material on where it is? At the start of the way, at a clamp going out, or on a
    /// hauler that stands still.
    pub(crate) fn can_load(&self, bin: usize) -> bool {
        self.wiring.nodes[bin].driver.is_none_or(|driver| {
            if self.is_hauler(driver) {
                return self.parked(driver);
            }
            let state = self.state_at(driver);
            state.progress == 0.0 || state.goal == 1 && self.docked(driver)
        })
    }

    /// May a bin tip out where it is? At the end of the way, or at any clamp.
    pub(crate) fn can_tip(&self, bin: usize) -> bool {
        let driver = self.wiring.nodes[bin].driver;
        driver.is_none_or(|driver| match self.is_hauler(driver) {
            true => self.parked(driver),
            false => self.state_at(driver).progress >= 1.0 || self.docked(driver),
        })
    }

    /// An item passed to or from a cart at a clamp, so it stays a little longer.
    pub(crate) fn hold_cart(&mut self, bin: usize) {
        if let Some(driver) = self.wiring.nodes[bin].driver.filter(|&driver| self.docked(driver)) {
            self.state_mut(driver).job = self.stay_at(driver);
        }
    }

    /// The clamp a cart would reach on its way from one progress to another, and how far that is.
    pub(crate) fn stop_between(drive: &Drive, from: f64, to: f64) -> Option<(f64, usize)> {
        let passed = |&&(stop, _): &&(f64, usize)| (stop - from) * (to - from) > 0.0 && (stop - to) * (to - from) <= 0.0;
        let nearer = |a: &&(f64, usize), b: &&(f64, usize)| (a.0 - from).abs().total_cmp(&(b.0 - from).abs());
        drive.stops.iter().filter(passed).min_by(nearer).copied()
    }

    /// The seconds a clamp waits for the next item.
    pub(crate) fn stay(part: &Part) -> f64 {
        part.set.max(0.1)
    }

    fn stay_at(&self, rail: usize) -> f64 {
        let progress = self.state_at(rail).progress;
        let stops = self.wiring.nodes[rail].drive.as_ref().map_or(&[][..], |drive| &drive.stops);
        let here = stops.iter().find(|(stop, _)| (stop - progress).abs() < 1e-6);
        here.map_or(0.0, |&(_, clamp)| Self::stay(self.part_at(clamp)))
    }

    /// Whether anything fills this bin, and whether any of that can reach it here.
    fn filled(&self, bin: usize) -> (bool, bool) {
        let feeders = (0..self.save.machines.len())
            .filter(|&at| [self.wiring.nodes[at].to, self.wiring.nodes[at].alt].contains(&Some(bin)) && !self.part_at(at).kind.feeds().is_empty());
        feeders.fold((false, false), |(_, here), at| (true, here || self.route(at, bin).is_ok()))
    }

    fn reaches_outlet(&self, bin: usize) -> bool {
        self.wiring.nodes[bin].to.is_some_and(|to| self.route(bin, to).is_ok())
    }

    /// Is this bin on a parked hauler, too far from the machine it tips into?
    pub(crate) fn parked_out_of_reach(&self, bin: usize) -> bool {
        let node = &self.wiring.nodes[bin];
        node.to.is_some() && node.driver.is_some_and(|driver| self.is_hauler(driver)) && !self.reaches_outlet(bin)
    }

    /// Is there anything for a cart to load or tip at this clamp?
    fn busy_here(&self, rail: usize, bins: &[usize]) -> bool {
        bins.iter().any(|&bin| {
            let held = self.state_at(bin).input;
            let filling = self.state_at(rail).goal == 1 && held < self.part_at(bin).set as i64 && self.filled(bin).1;
            filling || held > 0 && self.reaches_outlet(bin)
        })
    }

    /// Counts down a held cart's stay. True while it must stand still.
    pub(crate) fn stay_docked(&mut self, rail: usize, bins: &[usize], delta: f64) -> bool {
        if !self.docked(rail) {
            return false;
        }
        let done = !bins.is_empty() && !self.busy_here(rail, bins);
        let state = self.state_mut(rail);
        state.job = if done { 0.0 } else { (state.job - delta).max(0.0) };
        state.job > 0.0
    }

    /// Which way a cart with bins sets off by itself from an end of its track, if it is time to.
    /// It waits for everything that can be filled or emptied here. What is filled or emptied at a
    /// clamp doesn't keep it.
    pub(crate) fn cart_goal(&self, rail: usize, bins: &[usize]) -> Option<i64> {
        let progress = self.state_at(rail).progress;
        let held = |bin: usize| self.state_at(bin).input;
        if bins.is_empty() {
            return None;
        }
        if progress == 0.0 {
            let full = |bin: usize| held(bin) >= self.part_at(bin).set as i64;
            let mut go = false;
            for &bin in bins {
                let (any, here) = self.filled(bin);
                if here && !full(bin) && !self.runs_dry(bin) {
                    return None;
                }
                go |= full(bin) || self.runs_dry(bin) && held(bin) > 0 || any && !here;
            }
            return go.then_some(1);
        }
        let waits = |bin: usize| held(bin) > 0 && (self.wiring.nodes[bin].to.is_none() || self.reaches_outlet(bin));
        (progress == 1.0 && !bins.iter().any(|&bin| waits(bin))).then_some(0)
    }

    pub(crate) fn dock_status(&self, clamp: usize) -> &'static str {
        let holds = |rail: usize| {
            let drive = self.wiring.nodes[rail].drive.as_ref();
            drive.and_then(|drive| drive.stops.iter().find(|stop| stop.1 == clamp)).map(|stop| stop.0)
        };
        match (0..self.save.machines.len()).find_map(|rail| holds(rail).map(|stop| (rail, stop))) {
            None => "no cart on its track",
            Some((rail, stop)) if self.docked(rail) && (self.state_at(rail).progress - stop).abs() < 1e-6 => "holding",
            _ => "waiting for the cart",
        }
    }

    /// Where the cart or bin could meet something it passes material to or takes it from.
    pub(crate) fn meeting_points(&self, bin: usize, tips: bool) -> Vec<Vec3> {
        let node = &self.wiring.nodes[bin];
        let Some(driver) = node.driver else { return vec![node.pose.origin] };
        if self.is_hauler(driver) {
            return vec![node.pose.origin];
        }
        let end = if tips { 1.0 } else { 0.0 };
        let stops = node_stops(self.wiring.nodes[driver].drive.as_deref());
        let ways = std::iter::once(end).chain(stops);
        ways.map(|progress| (self.shift(bin, Some((driver, progress))) * node.base).origin).collect()
    }
}

fn node_stops(drive: Option<&Drive>) -> Vec<f64> {
    drive.map_or(Vec::new(), |drive| drive.stops.iter().map(|stop| stop.0).collect())
}
