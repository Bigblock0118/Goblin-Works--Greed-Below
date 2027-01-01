//! What happens as time passes.
use crate::{
    parts::*,
    wiring::{Path, Route},
    world::World,
};

/// Shown on a machine whose ground was dug away. It keeps everything it holds.
const NO_GROUND: &str = "ground dug away";

impl World {
    /// Runs the factory for `delta` seconds: everything that moves, then everything that works.
    pub fn step(&mut self, delta: f64) {
        for at in 0..self.save.machines.len() {
            if self.part_at(at).kind.drives() {
                self.drive(at, delta);
            }
        }
        for at in 0..self.save.machines.len() {
            self.work(at, delta);
        }
    }

    fn drive(&mut self, at: usize, delta: f64) {
        if self.ungrounded(at) {
            self.state_mut(at).status = Status::Says(NO_GROUND);
            return;
        }
        let Part { kind, silk, .. } = *self.part_at(at);
        let Some(drive) = &self.wiring.nodes[at].drive else {
            let on_hinge = self.wiring.nodes[at].to.is_some();
            self.state_mut(at).status = Status::Says(if on_hinge { "moves a hinge" } else { "not linked" });
            return;
        };
        let State { progress, mut goal, .. } = *self.state_at(at);
        let by_hand = kind == Kind::Hinge && !drive.has_motor;
        if !by_hand {
            for &member in &drive.carried {
                let bin = self.part_at(member);
                if bin.kind == Kind::Bin {
                    let held = self.state_at(member).input;
                    let ready = held >= bin.set as i64 || held > 0 && self.save.stock.ore == 0;
                    if progress == 0.0 && ready {
                        goal = 1;
                    } else if progress == 1.0 && held == 0 {
                        goal = 0;
                    }
                }
            }
        }
        let (rate, capacity) = match kind {
            Kind::Winch if silk => (2.5, Some(18)),
            Kind::Winch => (1.5, Some(12)),
            Kind::Ram => (0.5, None),
            _ if by_hand => (45.0, Some(12)),
            _ => (20.0, None),
        };
        let mut moved = None;
        let status = if progress == goal as f64 {
            Status::Says("ready")
        } else if !by_hand && !self.powered_at(at) {
            Status::Says("no power")
        } else {
            let load = self.weigh(&drive.moves);
            match capacity {
                Some(capacity) if load > capacity => Status::Overloaded { load, capacity },
                _ => {
                    let next = move_toward(progress, goal as f64, delta * rate / drive.travel().max(0.01));
                    match self.jam(at, drive, next) {
                        Some(blocker) => Status::Jammed(blocker),
                        None => {
                            moved = Some(next);
                            Status::Says("moving")
                        }
                    }
                }
            }
        };
        let state = self.state_mut(at);
        state.goal = goal;
        state.status = status;
        if let Some(next) = moved {
            state.progress = next;
            state.cycles += i64::from(next == 0.0);
            self.repose(at);
        }
    }

    fn accepts(&self, at: usize) -> bool {
        let (part, held) = (self.part_at(at), self.state_at(at).input);
        match part.kind {
            Kind::Crusher => held < 8,
            Kind::Smelter => held < 4,
            Kind::Chest => held < part.set as i64,
            Kind::Bin => {
                let driver = self.wiring.nodes[at].driver;
                held < part.set as i64 && driver.is_none_or(|driver| self.state_at(driver).progress == 0.0)
            }
            _ => false,
        }
    }

    fn work(&mut self, at: usize, delta: f64) {
        let kind = self.part_at(at).kind;
        if self.ungrounded(at) {
            if !kind.drives() {
                self.state_mut(at).status = Status::Says(NO_GROUND);
            }
            return;
        }
        let room = self.part_at(at).set as i64;
        let State { input, output, .. } = *self.state_at(at);
        let status = match kind {
            Kind::Miner => {
                if !self.layout.has_ore(self.wiring.nodes[at].pose.origin) {
                    Status::Says("no ore here")
                } else if !self.powered_at(at) {
                    Status::Says("no power")
                } else if self.save.stock.ore == 0 {
                    Status::Says("seam empty")
                } else if output >= 4 {
                    Status::Says("output full")
                } else {
                    if self.job_done(at, delta, 5.0) {
                        self.save.stock.ore -= 1;
                        self.state_mut(at).output += 1;
                    }
                    Status::Says("mining")
                }
            }
            Kind::Crusher => {
                if !self.powered_at(at) {
                    Status::Says("no power")
                } else if input == 0 {
                    Status::Says("waiting for ore")
                } else if output >= 2 {
                    Status::Says("output full")
                } else {
                    if self.job_done(at, delta, 5.0 - 0.001) {
                        let state = self.state_mut(at);
                        state.input -= 1;
                        state.output += 1;
                    }
                    Status::Says("crushing")
                }
            }
            Kind::Smelter => {
                if self.save.stock.charcoal == 0 {
                    Status::Says("out of charcoal")
                } else if input < 2 {
                    Status::Says("waiting for ore")
                } else if output >= 2 {
                    Status::Says("output full")
                } else {
                    if self.job_done(at, delta, 10.0 - 0.001) {
                        let state = self.state_mut(at);
                        state.input -= 2;
                        state.output += 1;
                        self.save.stock.charcoal -= 1;
                    }
                    Status::Says("smelting")
                }
            }
            Kind::Chest if input >= room => Status::Says("full"),
            Kind::Chest => Status::Ingots(input),
            Kind::Bin => Status::Holding { ore: input, room },
            _ => return,
        };
        self.state_mut(at).status = status;
        if let Some(to) = self.wiring.nodes[at].to
            && !kind.feeds().is_empty()
        {
            self.feed(at, to, delta);
        }
    }

    /// Spends time on a machine's current job. True when it finishes.
    fn job_done(&mut self, at: usize, delta: f64, length: f64) -> bool {
        let job = &mut self.state_mut(at).job;
        *job += delta;
        let done = *job >= length;
        if done {
            *job = 0.0;
        }
        done
    }

    fn feed(&mut self, at: usize, to: usize, delta: f64) {
        let is_bin = self.part_at(at).kind == Kind::Bin;
        let route = match &self.wiring.nodes[at].route {
            Route::Fixed(route) => route.clone(),
            Route::Live => self.route(at, to),
        };
        let Path { chute, length } = match route {
            Ok(path) => path,
            Err(why) => {
                // A bin is only expected to reach its outlet at the top of the lift.
                if !is_bin {
                    self.state_mut(at).status = Status::NoRoute(why);
                }
                return;
            }
        };
        let driver = self.wiring.nodes[at].driver;
        if is_bin && driver.is_some_and(|driver| self.state_at(driver).progress < 1.0) {
            return;
        }
        let accepts = self.accepts(to);
        if chute && self.state_at(at).belt.is_empty() {
            let state = self.state_mut(at);
            let stock = if is_bin { &mut state.input } else { &mut state.output };
            state.wait += delta;
            if state.wait >= 0.25 && *stock > 0 && accepts {
                state.wait = 0.0;
                *stock -= 1;
                self.state_mut(to).input += 1;
            }
            return;
        }
        if !self.powered_at(at) {
            self.state_mut(at).status = Status::Says("belt has no power");
            return;
        }
        let state = self.state_mut(at);
        let mut ahead = length + 1.0;
        for item in &mut state.belt {
            *item = (*item + delta).min(length.min(ahead - 1.0));
            ahead = *item;
        }
        let arrived = accepts && state.belt.first().is_some_and(|&front| front >= length);
        if arrived {
            state.belt.remove(0);
        }
        let stock = if is_bin { &mut state.input } else { &mut state.output };
        if *stock > 0 && state.belt.last().is_none_or(|&back| back >= 1.0) {
            *stock -= 1;
            state.belt.push(0.0);
        }
        if arrived {
            self.state_mut(to).input += 1;
        }
    }
}

fn move_toward(from: f64, to: f64, by: f64) -> f64 {
    if (to - from).abs() <= by { to } else { from + (to - from).signum() * by }
}
