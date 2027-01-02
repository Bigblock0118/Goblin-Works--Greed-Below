//! Selling to the buyers, and what coin buys. Who they are, and in what words, is in game/orders.gd.
//! Coin never unlocks a machine: see unlocks.rs for what does.
//! To add a good or change a price, change `OFFERS` or `SUPPLIES`. Nothing else knows them.
use crate::{
    commands::{Outcome, ensure, refuse},
    goods::{FITTINGS, IRON, MECHANISMS, PLANKS, STEEL, in_chest},
    orders::STEADY,
    parts::Kind,
    recipes::cargo_iron_equiv,
    tips::TIPS,
    world::World,
};

pub const MARTA: i64 = 1;
pub const BARON: i64 = 2;
pub const DORRIN: i64 = 3;

/// Something a buyer pays coin for. Its place in `OFFERS` is its number in saves, so only add at the end.
#[derive(Clone, Copy, Debug)]
pub struct Offer {
    pub buyer: i64,
    /// As the stock names it. Planks are plain timber once they are in the stock, so those are only
    /// sold from a chest.
    pub good: &'static str,
    /// What belts call it, or -1 if they don't carry it.
    pub cargo: i64,
    pub coin: i64,
}

const fn offer(buyer: i64, good: &'static str, cargo: i64, coin: i64) -> Offer {
    Offer { buyer, good, cargo, coin }
}

pub const OFFERS: [Offer; 10] = [
    offer(MARTA, "iron", IRON, 4),
    offer(MARTA, "steel", STEEL, 12),
    offer(BARON, "planks", PLANKS, 2),
    offer(BARON, "iron", IRON, 3),
    offer(DORRIN, "fittings", FITTINGS, 2),
    offer(DORRIN, "mechanisms", MECHANISMS, 6),
    offer(DORRIN, "copper", 4, 5),
    offer(DORRIN, "silver", 7, 10),
    offer(BARON, "brick", -1, 3),
    offer(DORRIN, "brass", -1, 4),
];

/// What coin buys: the good, how many, and the price. All of it can be found or made without coin.
pub const SUPPLIES: [(&str, i64, i64); 6] =
    [("fiber", 5, 5), ("flint", 5, 6), ("pitch", 2, 6), ("slime", 2, 6), ("clay", 3, 15), ("rock_oil", 2, 10)];

/// More goblins that the bell can call, and what the first and each further one costs.
pub const HIRES: i64 = 4;
const HIRE: (i64, i64) = (30, 20);

/// Each one sold takes this share off the next one's price, down to `LOWEST` of it.
const FALL: f64 = 0.03;
const LOWEST: f64 = 0.4;
/// The price climbs back one step in this many seconds, so ten a minute sell at full price.
const CLIMB: f64 = 6.0;
/// A buyer's cart takes one thing out of a chest this often.
const LOAD: f64 = 0.5;

/// How many offers a save has room for.
pub const ROOM: usize = 24;

impl World {
    /// What a buyer pays for the next one.
    pub fn price(&self, number: usize) -> i64 {
        let sold = self.save.stock.glut[number] as f64;
        ((OFFERS[number].coin as f64 * (1.0 - FALL * sold).max(LOWEST)).round() as i64).max(1)
    }

    pub fn sells_always(&self, number: usize) -> bool {
        self.save.stock.selling & (1 << number) != 0
    }

    pub fn hire_price(&self) -> i64 {
        HIRE.0 + HIRE.1 * self.save.stock.hired
    }

    fn offer_at(&self, number: i64) -> Result<usize, String> {
        ensure(self.orders_open(), "Buyers come once the quarry has sent 20 ingots up to the rim.")?;
        usize::try_from(number).ok().filter(|&at| at < OFFERS.len()).ok_or_else(|| "Nobody buys that.".into())
    }

    /// What the crew could sell of a good right now.
    pub fn good_left(&self, good: &str) -> i64 {
        match good {
            "planks" => 0,
            "fittings" => self.fittings_left(),
            "mechanisms" => self.mechanisms_left(),
            "flint" => self.flint_left(),
            _ => self.stock_mat(good),
        }
    }

    /// Takes this out of the shared stock for good.
    pub(crate) fn give_away(&mut self, good: &str, count: i64) {
        self.add_stock_mat(good, -count);
        // Fittings and mechanisms were booked as used iron when they were made.
        if matches!(good, "iron" | "steel") {
            self.save.stock.spent += count;
        }
    }

    /// Pays for one and wears the price down a little.
    fn pay_for_one(&mut self, number: usize) {
        self.save.stock.coin += self.price(number);
        let most = ((1.0 - LOWEST) / FALL).ceil() as i64;
        let glut = &mut self.save.stock.glut[number];
        *glut = (*glut + 1).min(most);
    }

    /// Sells from the shared stock. All or nothing.
    pub(crate) fn sell(&mut self, number: i64, count: i64) -> Outcome {
        let number = self.offer_at(number)?;
        let good = OFFERS[number].good;
        ensure(good != "planks", "Send planks up to a chest on the rim, and sell them from there.")?;
        ensure(count > 0, "Sell at least one.")?;
        let has = self.good_left(good);
        if has < count {
            return refuse(format!("You have {has} {good} to sell."));
        }
        self.give_away(good, count);
        for _ in 0..count {
            self.pay_for_one(number);
        }
        Ok(())
    }

    /// Lets a buyer's cart empty the chests on the rim of one good, or stops it.
    /// Only one buyer gets a good that way.
    pub(crate) fn sell_always(&mut self, number: i64, on: bool) -> Outcome {
        let number = self.offer_at(number)?;
        let cargo = OFFERS[number].cargo;
        ensure(cargo >= 0, "Belts don't carry that. Sell it from the camp's stores.")?;
        self.stop_selling(cargo);
        if on {
            self.stop_tipping(cargo);
        }
        self.save.stock.selling |= i64::from(on) << number;
        Ok(())
    }

    pub(crate) fn buy(&mut self, what: &str) -> Outcome {
        ensure(self.orders_open(), "Buyers come once the quarry has sent 20 ingots up to the rim.")?;
        let price = if what == "crew" {
            ensure(self.save.stock.hired < HIRES, "Nobody else wants the work.")?;
            self.hire_price()
        } else {
            let Some(supply) = SUPPLIES.iter().find(|supply| supply.0 == what) else {
                return refuse("Nobody sells that.");
            };
            supply.2
        };
        let has = self.save.stock.coin;
        ensure(has >= price, &format!("That costs {price} coin, and you have {has}."))?;
        self.save.stock.coin -= price;
        if what == "crew" {
            self.save.stock.hired += 1;
        } else if let Some(supply) = SUPPLIES.iter().find(|supply| supply.0 == what) {
            self.add_stock_mat(supply.0, supply.1);
        }
        Ok(())
    }

    /// An order comes before any sale of what it asks for.
    fn on_order(&self, cargo: i64) -> bool {
        let id = self.save.stock.order;
        id == STEADY && cargo == IRON
            || crate::orders::order(id).is_some_and(|order| {
                order.wants.iter().any(|&(wanted, count)| wanted == cargo && self.order_has(id, cargo) < count)
            })
    }

    pub(crate) fn step_market(&mut self, delta: f64) {
        if !self.orders_open() {
            return;
        }
        self.market_wait.0 += delta;
        if self.market_wait.0 >= CLIMB {
            self.market_wait.0 -= CLIMB;
            self.save.stock.glut.iter_mut().for_each(|sold| *sold = (*sold - 1).max(0));
        }
        self.market_wait.1 += delta;
        if self.market_wait.1 < LOAD || self.save.stock.selling | self.save.stock.tipping == 0 {
            return;
        }
        self.market_wait.1 = 0.0;
        for at in 0..self.save.machines.len() {
            if self.part_at(at).kind != Kind::Chest || self.state_at(at).input == 0 {
                continue;
            }
            let cargo = in_chest(self.state_at(at));
            let sold =
                OFFERS.iter().enumerate().position(|(i, offer)| offer.cargo == cargo && self.sells_always(i));
            let tipped =
                TIPS.iter().enumerate().position(|(i, tip)| tip.cargo == cargo && self.tips_always(i));
            if sold.or(tipped).is_none() || self.on_order(cargo) || !self.on_rim(at) {
                continue;
            }
            self.state_mut(at).input -= 1;
            // Iron that leaves is booked as used, and so is steel.
            self.save.stock.spent += cargo_iron_equiv(cargo) / 2;
            if let Some(number) = sold {
                self.pay_for_one(number);
            } else if let Some(number) = tipped {
                self.count_tip(TIPS[number].worth);
            }
        }
    }
}
