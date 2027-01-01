//! One load travels from the ore face to the furnace at the rim.
pub const RISE: f32 = 12.0;
pub const CAPACITY: u32 = 4;

#[derive(Default)]
pub struct Quarry {
    pub built: bool,
    pub ore: u32,
    pub cargo: u32,
    pub crushed: u32,
    pub charcoal: u32,
    pub ingots: u32,
    pub height: f32,
    pub automatic: bool,
    pub elapsed: f32,
    pub hopper: u32,
    pub raw: u32,
    mining_time: f32,
    crushing_time: f32,
    smelting_time: f32,
    target: f32,
    speed: f32,
}

impl Quarry {
    pub fn new() -> Self {
        Self {
            ore: 60,
            charcoal: 30,
            ..Self::default()
        }
    }

    pub fn idle(&self) -> bool {
        self.height == self.target
    }

    pub fn operate(&mut self) {
        if !self.built || !self.idle() {
            return;
        }
        self.target = if self.height == 0.0 { RISE } else { 0.0 };
    }

    pub fn mine(&mut self) {
        if self.built && self.idle() && self.height == 0.0 && self.ore > 0 && self.cargo < CAPACITY
        {
            self.ore -= 1;
            self.cargo += 1;
        }
    }

    pub fn start_contract(&mut self) {
        if self.built && !self.automatic {
            *self = Self {
                built: true,
                automatic: true,
                ..Self::new()
            };
        }
    }

    pub fn tick(&mut self, dt: f32) {
        if self.automatic {
            if self.elapsed >= 300.0 {
                return;
            }
            self.elapsed += dt;
            if self.ore > 0 {
                self.mining_time += dt;
                if self.mining_time >= 5.0 {
                    self.mining_time -= 5.0;
                    self.ore -= 1;
                    self.hopper += 1;
                }
            }
            if self.idle() {
                if self.height == RISE {
                    self.operate();
                } else {
                    let load = self.hopper.min(CAPACITY - self.cargo);
                    self.hopper -= load;
                    self.cargo += load;
                    if self.cargo == CAPACITY || (self.ore == 0 && self.cargo > 0) {
                        self.operate();
                    }
                }
            }
        }
        if self.raw > 0 {
            self.crushing_time += dt;
            if self.crushing_time >= 5.0 {
                self.crushing_time -= 5.0;
                self.raw -= 1;
                self.crushed += 1;
            }
        }
        if self.crushed >= 2 && self.charcoal > 0 {
            self.smelting_time += dt;
            if self.smelting_time >= 10.0 {
                self.smelting_time -= 10.0;
                self.crushed -= 2;
                self.charcoal -= 1;
                self.ingots += 1;
            }
        }

        if self.idle() {
            return;
        }
        let distance = self.target - self.height;
        let desired = distance.signum() * 2.0_f32.min((4.0 * distance.abs()).sqrt());
        self.speed += (desired - self.speed).clamp(-2.0 * dt, 2.0 * dt);
        let step = self.speed * dt;
        if distance.abs() > step.abs().max(0.002) {
            self.height += step;
            return;
        }
        self.height = self.target;
        self.speed = 0.0;
        if self.height == RISE {
            self.raw += self.cargo;
            self.cargo = 0;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn twenty_rides_conserve_ore_and_fuel() {
        let mut yard = Quarry::new();
        yard.mine();
        assert_eq!(yard.ore, 60);
        yard.built = true;
        for cycle in 0..20 {
            for _ in 0..if cycle == 0 { 3 } else { 5 } {
                yard.mine();
            }
            assert!(yard.cargo <= CAPACITY);
            for stop in [RISE, 0.0] {
                yard.operate();
                for _ in 0..600 {
                    yard.mine();
                    yard.tick(1.0 / 60.0);
                    assert!((0.0..=RISE).contains(&yard.height));
                    assert_eq!(
                        yard.ore + yard.cargo + yard.raw + yard.crushed + 2 * yard.ingots,
                        60
                    );
                    assert_eq!(yard.charcoal + yard.ingots, 30);
                    if yard.idle() {
                        break;
                    }
                }
                assert_eq!(yard.height, stop);
            }
        }
        for _ in 0..3600 {
            yard.tick(1.0 / 60.0);
        }
        assert_eq!(yard.ingots, 30);
    }

    #[test]
    fn powered_contract_meets_quarry_target_without_input() {
        let mut yard = Quarry::new();
        yard.built = true;
        yard.mine();
        yard.start_contract();
        assert_eq!(yard.ore, 60);
        for _ in 0..300 * 64 {
            yard.tick(1.0 / 64.0);
            assert_eq!(
                yard.ore + yard.hopper + yard.cargo + yard.raw + yard.crushed + 2 * yard.ingots,
                60
            );
            assert_eq!(yard.charcoal + yard.ingots, 30);
        }
        assert!(yard.ingots >= 20);
    }
}
