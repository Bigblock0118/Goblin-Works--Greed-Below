//! What each group of machines asks for before the crew can build it. Every group asks for something
//! the crew has not done before. What they are called, and in what words they ask, is in game/unlocks.gd.
//! To change a price or a hurdle, or to add a good, change `UNLOCKS`. Nothing else knows them.
use crate::{
    commands::{Outcome, ensure},
    goods::IRON,
    orders,
    world::World,
};

/// Something the crew must have done.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Deed {
    /// This many ingots taken out of a smelter or a chest by hand.
    PickUp(i64),
    /// This much ore crushed by a crusher that nobody was cranking.
    CrushAlone(i64),
    /// This many ingots collected on the quarry's rim.
    Deliver(i64),
    /// This many of the buyers' orders filled.
    Orders(i64),
    /// This very order filled.
    Order(i64),
}

#[derive(Clone, Copy, Debug)]
pub struct Unlock {
    /// What `Kind::kit` says for the parts in it.
    pub kit: i64,
    /// What it uses up, as the stock names it.
    pub goods: &'static [(&'static str, i64)],
    pub deed: Option<Deed>,
    /// The group this one was part of before, or 0. An old save that has that one keeps this one too.
    pub was: i64,
}

/// Long timbers come with the winches that lift them.
pub const LIFTS: i64 = 2;
/// Only in saves from when any length could be cut from the start. It isn't for sale.
pub const LONG: i64 = 11;
/// How long a beam or a deck can be before then.
pub const SHORT: f64 = 4.0;
/// From here on up it is Old Tolliver who sells them, for buttons, and nobody needs them to get on.
pub const WARES: i64 = 20;
/// From here on up they are only for looks.
pub const LOOKS: i64 = 40;

pub const UNLOCKS: [Unlock; 18] = [
    // Water and wind. The tutorial asks for it.
    Unlock { kit: 1, goods: &[("timber", 6), ("iron", 1)], deed: None, was: 0 },
    // Winches, lifts and pumps.
    Unlock { kit: 2, goods: &[("timber", 8), ("iron", 2)], deed: Some(Deed::PickUp(5)), was: 0 },
    // Gears, shafts and the heavy forge.
    Unlock { kit: 3, goods: &[("timber", 8), ("iron", 2)], deed: Some(Deed::CrushAlone(12)), was: 0 },
    // The miner.
    Unlock { kit: 4, goods: &[("timber", 10), ("iron", 3)], deed: Some(Deed::Deliver(10)), was: 0 },
    // Levers, timers and governors.
    Unlock { kit: 5, goods: &[("timber", 6), ("iron", 2)], deed: Some(Deed::Orders(1)), was: 0 },
    // Steam.
    Unlock { kit: 6, goods: &[("copper", 4), ("brass", 2)], deed: None, was: 2 },
    // Rails, carts and haulers.
    Unlock { kit: 7, goods: &[("timber", 10), ("iron", 4)], deed: Some(Deed::Order(orders::STEADY)), was: 2 },
    // The blast furnace.
    Unlock { kit: 8, goods: &[("brick", 4), ("limestone", 4)], deed: None, was: 3 },
    // Runestones.
    Unlock { kit: 9, goods: &[("silver", 1), ("crystal", 1)], deed: None, was: 5 },
    // Bins and hoppers.
    Unlock { kit: 10, goods: &[("timber", 6), ("iron", 2)], deed: Some(Deed::Deliver(4)), was: 0 },
    ware(21, 2), // Stairs.
    ware(22, 2), // Guardrails.
    ware(23, 3), // Lantern posts and work-lamps.
    ware(24, 3), // The flap gate.
    ware(25, 4), // Slime pads.
    ware(41, 2), // Cooking pots for the crew to wear.
    ware(42, 4), // Pointy hats.
    ware(43, 8), // Top hats.
];

const fn ware(kit: i64, buttons: i64) -> Unlock {
    // One price for each number of buttons, since a list this short can't be worked out here.
    let goods: &'static [(&'static str, i64)] = match buttons {
        2 => &[("buttons", 2)],
        3 => &[("buttons", 3)],
        4 => &[("buttons", 4)],
        8 => &[("buttons", 8)],
        _ => panic!("add that price"),
    };
    Unlock { kit, goods, deed: None, was: 0 }
}

/// 1: the five groups became nine. 2: some of what the crew used to start with has to be unlocked.
pub const RULES: i64 = 2;
/// What a save from before that keeps.
const ONCE_FREE: [i64; 7] = [10, LONG, 21, 22, 23, 24, 25];

pub fn unlock(kit: i64) -> Option<&'static Unlock> {
    UNLOCKS.iter().find(|unlock| unlock.kit == kit)
}

impl World {
    /// How much of a deed is done, and how much it takes.
    pub fn deed_done(&self, deed: Deed) -> (i64, i64) {
        let stock = &self.save.stock;
        let (done, needed) = match deed {
            // A save from before these were counted has at least what lies on the rim.
            Deed::PickUp(count) => (stock.picked_up.max(stock.quarry_iron), count),
            Deed::CrushAlone(count) => (stock.crushed_alone, count),
            Deed::Deliver(count) => (stock.quarry_iron, count),
            Deed::Orders(count) => {
                (orders::ORDERS.iter().filter(|order| self.order_done(order.id)).count() as i64, count)
            }
            Deed::Order(id) => (self.order_done(id).into(), 1),
        };
        (done.min(needed), needed)
    }

    /// How much there is of a good that an unlock asks for.
    pub fn unlock_has(&self, good: &str) -> i64 {
        if good == "timber" { self.timber_left() } else { self.stock_mat(good) }
    }

    /// Pays for a group of machines, once its deed is done. All or nothing.
    pub(crate) fn pay_unlock(&mut self, kit: i64) -> Outcome {
        let Some(unlock) = unlock(kit) else { return Err("Unknown machine kit.".into()) };
        ensure(!self.save.kits.contains(&kit), "Already unlocked.")?;
        if let Some(deed) = unlock.deed {
            let (done, needed) = self.deed_done(deed);
            ensure(done >= needed, "The camp has not earned that one yet. The Craft page says how.")?;
        }
        // In Free-Build the hats are there to try on.
        let price = if self.save.stock.gated || kit < LOOKS { unlock.goods } else { &[] };
        for &(good, count) in price {
            let has = self.unlock_has(good);
            ensure(has >= count, &format!("Need {count} {}, and you have {has}.", good.replace('_', " ")))?;
        }
        for &(good, count) in price {
            match good {
                "timber" => self.save.stock.timber_spent += count,
                "iron" => {
                    self.save.stock.iron -= count;
                    self.save.stock.spent += count;
                }
                _ => self.add_stock_mat(good, -count),
            }
        }
        self.save.kits.insert(kit);
        Ok(())
    }

    pub(crate) fn note_picked_up(&mut self, cargo: i64, count: i64) {
        if cargo == IRON {
            self.save.stock.picked_up += count;
        }
    }

    /// Saves from before the groups were split keep every machine they had.
    pub(crate) fn split_old_kits(&mut self) {
        let seen = std::mem::replace(&mut self.save.stock.unlock_rules, RULES);
        if seen < 2 && self.save.stock.gated {
            self.save.kits.extend(ONCE_FREE);
        }
        if seen < 1 {
            for unlock in UNLOCKS.iter().filter(|unlock| unlock.was != 0) {
                if self.save.kits.contains(&unlock.was) {
                    self.save.kits.insert(unlock.kit);
                }
            }
        }
    }
}
