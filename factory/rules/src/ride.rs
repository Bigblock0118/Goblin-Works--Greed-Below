//! Goblins riding a mine cart. Once one of them shoves off, its brake is let go: it speeds up
//! downhill, slows down uphill, and the riders pump it along together or drag their feet.
//!
//! Only carts that no winch pulls are ridden this way. A cart nobody rides holds its own brake, so
//! it never rolls off by itself, and it is still pushed by hand as before. While a cart is ridden,
//! the rail that moves it keeps its speed in `speed`, in metres a second away from the track's
//! start, and `free` for as long as its brake is let go.
use crate::{
    commands::{Outcome, ensure},
    parts::*,
    simulate::move_toward,
    world::{Machine, World},
};

/// How many goblins fit on a cart.
pub const SEATS: i64 = 4;
/// As fast as its wheels stay on, in metres a second.
const TOP_SPEED: f64 = 14.0;
/// What a slope does to it. Less than the real 9.8, so that riders have time to act.
const PULL: f64 = 7.5;
/// What one rider adds by pumping, and the speed past which that does nothing more.
/// One gets an empty cart up a slope of about 13 degrees, and two up the steepest there is.
const PUMP: f64 = 2.2;
const PUMP_SPEED: f64 = 6.0;
/// One rider's feet on the ground, and every further pair. On a steep slope one is not enough.
const FEET: f64 = 2.4;
const MORE_FEET: f64 = 1.2;
/// The brake that comes on when nobody rides any more.
const BRAKE: f64 = 6.0;
/// Rolling slows it down a little, and the wind more the faster it goes.
const ROLLING: f64 = 0.12;
const WIND: f64 = 0.012;
/// How much of its speed it keeps when it bounces off the end of the track.
const BOUNCE: f64 = 0.2;
/// The weight that makes it twice as hard to get going.
const SLUGGISH: f64 = 40.0;
/// Seconds a rider counts after the last thing heard from them.
const HOLD: f64 = 0.35;

/// Somebody on a cart.
#[derive(Clone, Debug)]
pub(crate) struct Rider {
    who: i64,
    /// Which way they pump, from -1 to 1 along the track, or whether they drag their feet instead.
    push: f64,
    brake: bool,
    left: f64,
}

impl World {
    /// The player rides this cart, for as long as this is sent, and pumps it along.
    pub(crate) fn ride(&mut self, id: Id, push: f64, brake: bool) -> Outcome {
        let is_cart = self.part(id).is_some_and(|part| part.kind == Kind::Cart);
        let rail = self.start_for(id).filter(|_| is_cart);
        ensure(rail.is_some(), "That is not a mine cart on a track.")?;
        let who = self.current_actor;
        let push = if push.is_finite() && !brake { push.clamp(-1.0, 1.0) } else { 0.0 };
        let riders = self.riders.entry(id).or_default();
        riders.retain(|rider| rider.who != who);
        ensure((riders.len() as i64) < SEATS, "That cart is full.")?;
        riders.push(Rider { who, push, brake, left: HOLD });
        Ok(())
    }

    /// Forgets riders who have got off, or have not been heard from.
    pub(crate) fn step_riders(&mut self, delta: f64) {
        self.riders.retain(|_, riders| {
            riders.iter_mut().for_each(|rider| rider.left -= delta);
            riders.retain(|rider| rider.left > 0.0);
            !riders.is_empty()
        });
    }

    /// Rolls the cart that this rail moves, if it is ridden or has not stopped yet since.
    /// False if it is neither, and goes the way any other cart does.
    pub(crate) fn roll_cart(&mut self, at: usize, delta: f64) -> bool {
        let Some(drive) = &self.wiring.nodes[at].drive else { return false };
        let Some(track) = drive.track.as_ref().filter(|_| drive.motor.is_none()) else { return false };
        let cart = self.load_of(self.save.machines[at].id);
        let riders = self.riders.get(&cart).map_or(&[][..], |riders| riders);
        let State { progress, goal, hand, speed: was, mut free, .. } = *self.state_at(at);
        if riders.is_empty() && !free {
            return false;
        }
        let length = f64::from(track.length().max(0.01));
        let climb = f64::from(track.facing((length * progress) as f32).y);
        let heavy = 1.0 + self.weigh(&drive.moves) as f64 / SLUGGISH;
        // A friend beside it shoves the way it was last sent.
        let shove = if hand > 0.0 { (goal * 2 - 1) as f64 } else { 0.0 };
        let braking = riders.iter().filter(|rider| rider.brake).count();
        let pumping = riders.iter().map(|rider| rider.push).sum::<f64>() + shove;
        free |= pumping != 0.0;

        let mut speed = was;
        let mut next = progress;
        let mut blocker = None;
        if free {
            speed -= PULL * climb * delta;
            if pumping * speed < 0.0 || speed.abs() < PUMP_SPEED {
                speed += PUMP * pumping / heavy * delta;
            }
            let feet = if braking > 0 { FEET + MORE_FEET * (braking - 1) as f64 } else { 0.0 };
            let brake = if riders.is_empty() { BRAKE } else { feet };
            speed = move_toward(speed, 0.0, (ROLLING + WIND * was * was + brake) * delta);
            speed = speed.clamp(-TOP_SPEED, TOP_SPEED);
            let wanted = progress + speed * delta / length;
            next = wanted.clamp(0.0, 1.0);
            // Halfway too, so that it can't pass through anything thin.
            blocker = [(progress + next) / 2.0, next].into_iter().find_map(|on| self.jam(at, drive, on));
            if blocker.is_some() {
                (next, speed) = (progress, 0.0);
            } else if next != wanted {
                speed = if speed.abs() > 2.0 { -speed * BOUNCE } else { 0.0 };
            }
            // Braked to a stop, or left by its riders, it holds where it is.
            free = pumping != 0.0 || speed != 0.0 && !(speed.abs() < 0.1 && (braking > 0 || riders.is_empty()));
        }
        if !free {
            speed = 0.0;
        }
        let status = match blocker {
            Some(blocker) => Status::Jammed(blocker),
            None if free => Status::Says("rolling"),
            None => Status::Says("ready"),
        };
        let state = self.state_mut(at);
        (state.speed, state.free, state.status) = (speed, free, status);
        (state.hand, state.job) = ((hand - delta).max(0.0), 0.0);
        if speed != 0.0 {
            state.goal = i64::from(speed > 0.0); // T pushes it on the same way.
        }
        if next != progress {
            state.progress = next;
            self.repose(at);
        }
        true
    }

    /// How fast a cart rolls with goblins on it, in metres a second away from the track's start.
    pub fn cart_speed(&self, cart: Id) -> f64 {
        let rail = self.find(self.driver_of(cart)).filter(|&at| self.part_at(at).kind == Kind::Rail);
        rail.map_or(0.0, |at| self.state_at(at).speed)
    }

    /// On a guest's computer, keeps ridden carts rolling between one word from the host and the next.
    pub fn glide(&mut self, delta: f64) {
        for at in 0..self.save.machines.len() {
            let Machine { part, state, .. } = &self.save.machines[at];
            if part.kind != Kind::Rail || !state.free || state.speed == 0.0 {
                continue;
            }
            let Some(track) = self.wiring.nodes[at].drive.as_ref().and_then(|drive| drive.track.as_ref()) else {
                continue;
            };
            let on = state.speed * delta / f64::from(track.length().max(0.01));
            self.state_mut(at).progress = (self.state_at(at).progress + on).clamp(0.0, 1.0);
            self.repose(at);
        }
    }
}
