//! Haulers: wagons that go wherever they are steered, with everything built on them.
//!
//! A hauler moves itself and its load as one rigid piece, like every other driver, so nothing on
//! it can fall off or get lost. It is pedalled by whoever sits on it. Where it stands is its
//! `belt`: x, y, z, and then how far it is turned, tipped and tilted. That is empty, and its
//! progress 0, until it first leaves the place where it was built.
use crate::{
    maths::{Basis, Bounds, Pose, Vec3, segment_enters, vec3},
    parts::*,
    rails::solid_of,
    world::World,
};

/// Half the distance between the axles, and half that between the wheels on one.
const AXLES: f32 = 1.0;
const TRACK: f32 = 0.6;
/// The wheels climb over anything lower than this, and go down it, and no more.
const STEP: f32 = 0.35;
/// How far down to look for ground under a wheel.
const LOOK: f32 = 1.6;
/// The sine of the steepest ground it stands on, 28 degrees.
const STEEPEST: f32 = 0.47;
/// Metres a second: pedalled, and coasting downhill.
const TOP_SPEED: f64 = 5.5;
const REVERSE: f64 = 2.0;
/// How much it can move: weight times slope, times speed.
const PEDAL_POWER: f64 = 26.0;
const ROLLING: f64 = 0.06;
const OWN_WEIGHT: i64 = 6;
/// Metres a second, each second.
const PICK_UP: f64 = 3.0;
const BRAKE: f64 = 8.0;
/// How far the front wheels turn, in radians.
const LOCK: f64 = 0.55;

/// Where a hauler stands, as it is kept in `belt`.
#[derive(Clone, Copy)]
struct Stand {
    at: Vec3,
    yaw: f32,
    pitch: f32,
    roll: f32,
}

impl Stand {
    fn read(belt: &[f64]) -> Option<Stand> {
        let &[x, y, z, yaw, pitch, roll] = belt else { return None };
        let [yaw, pitch, roll] = [yaw, pitch, roll].map(|angle| angle as f32);
        Some(Stand { at: vec3(x as f32, y as f32, z as f32), yaw, pitch, roll })
    }

    fn write(self) -> Vec<f64> {
        [self.at.x, self.at.y, self.at.z, self.yaw, self.pitch, self.roll].map(f64::from).to_vec()
    }

    fn pose(self) -> Pose {
        let level = Basis::turn(Vec3::UP, self.yaw);
        let tip = Basis::turn(Vec3::BACK, self.pitch) * Basis::turn(Vec3::RIGHT, self.roll);
        Pose { basis: level * tip, origin: self.at }
    }

    fn ahead(self) -> Vec3 {
        Basis::turn(Vec3::UP, self.yaw) * Vec3::RIGHT
    }

    /// Where each wheel meets the ground: front left and right, then back.
    fn wheels(self) -> [Vec3; 4] {
        let low = -Kind::Hauler.size().y / 2.0;
        let pose = self.pose();
        [(AXLES, -TRACK), (AXLES, TRACK), (-AXLES, -TRACK), (-AXLES, TRACK)].map(|(x, z)| pose * vec3(x, low, z))
    }
}

impl World {
    pub(crate) fn is_hauler(&self, at: usize) -> bool {
        self.part_at(at).kind == Kind::Hauler
    }

    fn stand_of(&self, at: usize) -> Stand {
        let part = self.part_at(at);
        Stand::read(&self.state_at(at).belt).unwrap_or(Stand {
            at: part.origin(),
            yaw: (part.yaw as f64).to_radians() as f32,
            pitch: 0.0,
            roll: 0.0,
        })
    }

    /// How a hauler and its load have moved from where they were built.
    pub(crate) fn haul_motion(&self, at: usize) -> Pose {
        match Stand::read(&self.state_at(at).belt) {
            Some(stand) => stand.pose() * self.wiring.nodes[at].base.inverse(),
            None => Pose::IDENTITY,
        }
    }

    /// Is it standing still, so that its load can be filled and emptied?
    pub(crate) fn parked(&self, hauler: usize) -> bool {
        let state = self.state_at(hauler);
        state.speed == 0.0 && state.hand == 0.0
    }

    /// Somebody on a hauler pedals and steers, for as long as this is sent.
    pub(crate) fn steer(&mut self, id: Id, pedal: f64, turn: f64) -> Result<(), String> {
        let at = self.find(id).filter(|&at| self.is_hauler(at)).ok_or("That is not a hauler.")?;
        let (pedal, turn) = if (pedal + turn).is_finite() { (pedal, turn) } else { (0.0, 0.0) };
        let state = self.state_mut(at);
        state.hand = HAND_TIME;
        state.job = pedal.clamp(-1.0, 1.0);
        state.wait = turn.clamp(-1.0, 1.0);
        Ok(())
    }

    pub(crate) fn roll_hauler(&mut self, at: usize, delta: f64) {
        let State { hand, job: pedal, wait: turn, speed, progress, .. } = *self.state_at(at);
        let ridden = hand > 0.0;
        if !ridden && speed == 0.0 && progress == 0.0 {
            self.state_mut(at).status = Status::Says("parked");
            return;
        }
        let old = self.stand_of(at);
        let moves = self.wiring.nodes[at].drive.as_ref().map_or(Vec::new(), |drive| drive.moves.clone());
        let weight = OWN_WEIGHT + self.weigh(&moves);
        let pedal = if ridden { pedal } else { 0.0 };
        let climb = f64::from(old.pitch.sin()) * if pedal < 0.0 { -1.0 } else { 1.0 };
        let drag = weight as f64 * (ROLLING + climb).max(0.001);
        let able = PEDAL_POWER / drag;
        let too_heavy = pedal != 0.0 && able < 0.4;
        let most = if pedal < 0.0 { REVERSE } else { TOP_SPEED };
        let wanted = if too_heavy { 0.0 } else { pedal * most.min(able) };
        let braking = wanted == 0.0 || wanted * speed < 0.0;
        let change = if braking { BRAKE } else { PICK_UP } * delta;
        let mut speed = speed + (wanted - speed).clamp(-change, change);

        // The back wheels follow the front ones, so it swings around its back axle.
        let back = old.at - old.ahead() * AXLES + old.ahead() * (speed * delta) as f32;
        let mut next = old;
        next.yaw -= (speed * delta * (turn * LOCK).tan() / f64::from(AXLES * 2.0)) as f32;
        next.at = back + next.ahead() * AXLES;
        let mut status = if too_heavy {
            Status::Says("too heavy to climb")
        } else if ridden || speed != 0.0 {
            Status::Says("rolling")
        } else {
            Status::Says("parked")
        };
        match self.settle_on_ground(at, &moves, next, speed != 0.0, delta) {
            Ok(stand) => next = stand,
            Err(why) => {
                // It stays where it is, but still sinks if its ground is gone.
                next = self.settle_on_ground(at, &moves, old, false, delta).unwrap_or(old);
                (speed, status) = (0.0, why);
            }
        }
        let bearing = f64::from(next.yaw).rem_euclid(std::f64::consts::TAU);
        next.yaw = bearing as f32;
        let same = next.write() == old.write();
        let state = self.state_mut(at);
        (state.speed, state.status) = (speed, status);
        state.hand = (hand - delta).max(0.0);
        if state.hand == 0.0 {
            (state.job, state.wait) = (0.0, 0.0);
        }
        if !same {
            (state.belt, state.progress) = (next.write(), 1.0);
            self.repose(at);
        }
    }

    /// Lowers, lifts and tips a hauler to fit the ground below it, or says what stops it.
    fn settle_on_ground(
        &self,
        at: usize,
        moves: &[usize],
        mut stand: Stand,
        rolling: bool,
        delta: f64,
    ) -> Result<Stand, Status> {
        let mut grounds = [0.0f32; 4];
        for (ground, wheel) in grounds.iter_mut().zip(stand.wheels()) {
            let found = self.ground_under(at, moves, wheel + Vec3::UP * (STEP + 0.15));
            if rolling {
                let Some(found) = found.filter(|found| wheel.y - found < STEP + 0.1) else {
                    return Err(Status::Says("at an edge. Fill it in or go around"));
                };
                if found - wheel.y > STEP {
                    return Err(Status::Says("at a step too high for its wheels"));
                }
                *ground = found;
            } else {
                *ground = found.unwrap_or(wheel.y - 0.3);
            }
        }
        let [front_left, front_right, back_left, back_right] = grounds;
        let pitch = ((front_left + front_right - back_left - back_right) / (AXLES * 4.0)).atan();
        let roll = ((front_left + back_left - front_right - back_right) / (TRACK * 4.0)).atan();
        // Going on up would be too steep. Coming back down, or sitting there, is fine.
        let steeper = |new: f32, old: f32| new.abs() > old.abs() + 1e-4 && new.sin().abs() > STEEPEST;
        if rolling && (steeper(pitch, stand.pitch) || steeper(roll, stand.roll)) {
            return Err(Status::Says("on ground too steep for it"));
        }
        let middle = grounds.iter().sum::<f32>() / 4.0 + Kind::Hauler.size().y / 2.0;
        // Springs take the edge off small bumps.
        let ease = (1.0 - (-14.0 * delta).exp()) as f32;
        let toward = |from: f32, to: f32| if (to - from).abs() < 0.0005 { to } else { from + (to - from) * ease };
        let before = stand;
        stand.at.y = toward(stand.at.y, middle);
        stand.pitch = toward(stand.pitch, pitch);
        stand.roll = toward(stand.roll, roll);
        if rolling {
            if let Some(blocker) = self.in_the_way_of(at, moves, stand) {
                let stuck = self.in_the_way_of(at, moves, Stand { at: self.stand_of(at).at, ..self.stand_of(at) });
                // Something built or filled in around it can't hold it for ever.
                if stuck.is_none() {
                    return Err(Status::Jammed(blocker));
                }
            }
        }
        let still = [(stand.at.y, before.at.y), (stand.pitch, before.pitch), (stand.roll, before.roll)];
        Ok(if still.iter().all(|(new, old)| (new - old).abs() < 1e-6) { before } else { stand })
    }

    fn in_the_way_of(&self, at: usize, moves: &[usize], stand: Stand) -> Option<Blocker> {
        let motion = stand.pose() * self.wiring.nodes[at].base.inverse();
        let own: Vec<Id> = moves.iter().chain([&at]).map(|&member| self.save.machines[member].id).collect();
        moves.iter().chain([&at]).find_map(|&member| {
            let node = &self.wiring.nodes[member];
            let (pose, half) = solid_of(self.part_at(member).kind, motion * self.ridden_base(member, at), node.half);
            self.blocker(&pose, half, &own)
        })
    }

    /// Where a part on a hauler is with the hauler at home, with any hinge or winch on it as it is.
    fn ridden_base(&self, member: usize, hauler: usize) -> Pose {
        self.haul_motion(hauler).inverse() * self.wiring.nodes[member].pose
    }

    /// The height of the land, a floor or a bridge below a place.
    fn ground_under(&self, at: usize, moves: &[usize], from: Vec3) -> Option<f32> {
        let to = from - Vec3::UP * LOOK;
        let land = self.land().ground_below([from.x, from.y, from.z], LOOK).map(|down| from.y - down);
        let bounds = Bounds::around((from + to) * 0.5, vec3(0.05, LOOK * 0.5, 0.05));
        let hits = |pose: &Pose, half: Vec3| {
            let back = pose.inverse();
            segment_enters(back * from, back * to, half).map(|share| from.y - share * LOOK)
        };
        let solids = self.wiring.solids[self.layout.site_at(from)].iter();
        let built = solids.filter(|solid| solid.bounds.near(&bounds)).filter_map(|solid| hits(&solid.pose, solid.half));
        let nodes = self.wiring.nodes.iter().enumerate();
        let parts = nodes
            .filter(|(other, node)| {
                *other != at
                    && Bounds::around(node.pose.origin, Vec3::ONE * node.half.length()).near(&bounds)
                    && !moves.contains(other)
            })
            .filter_map(|(_, node)| hits(&node.pose, node.half));
        land.into_iter().chain(built).chain(parts).reduce(f32::max)
    }

    /// Sends an empty hauler back to where it was built, where more can be built on it.
    pub(crate) fn call_home(&mut self, at: usize) -> Result<(), String> {
        let moves = self.wiring.nodes[at].drive.as_ref().map_or(Vec::new(), |drive| drive.moves.clone());
        let held = |&member: &usize| {
            let state = self.state_at(member);
            state.input + state.output + state.belt.len() as i64
        };
        if moves.iter().filter(|&member| !self.is_hauler(*member)).map(held).sum::<i64>() > 0 {
            return Err("Empty it first. Only an empty hauler goes home by itself.".into());
        }
        if !self.parked(at) {
            return Err("Somebody is driving it.".into());
        }
        let part = self.part_at(at);
        let home =
            Stand { at: part.origin(), yaw: (part.yaw as f64).to_radians() as f32, pitch: 0.0, roll: 0.0 };
        if let Some(blocker) = self.in_the_way_of(at, &moves, home) {
            return Err(format!("The place it was built is blocked by {blocker}."));
        }
        let state = self.state_mut(at);
        (state.belt, state.progress) = (Vec::new(), 0.0);
        self.repose(at);
        Ok(())
    }

    /// How a hauler goes, for drawing: metres a second, and how far its front wheels are turned.
    pub fn hauler_ride(&self, id: Id) -> (f64, f64) {
        self.find(id).map_or((0.0, 0.0), |at| (self.state_at(at).speed, self.state_at(at).wait * LOCK))
    }
}
