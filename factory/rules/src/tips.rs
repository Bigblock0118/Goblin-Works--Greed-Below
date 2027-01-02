//! Old Tolliver's button cart. He takes made goods for nothing but buttons, and sells for buttons what
//! the crew never needs to get on: nicer parts, and hats. What he sells is in `unlocks.rs`, with a price
//! in buttons. To add a good or change what it is worth, change `TIPS`. Nothing else knows them.
use crate::{
    commands::{Outcome, ensure, refuse},
    goods::{FITTINGS, IRON, MECHANISMS, PLANKS, STEEL},
    market::{OFFERS, Offer},
    world::World,
};

/// Something that Tolliver takes. Its place in `TIPS` is its number in saves, so only add at the end.
#[derive(Clone, Copy, Debug)]
pub struct Tip {
    /// As the stock names it. Planks are only taken from a chest, as in market.rs.
    pub good: &'static str,
    /// What belts call it, or -1 if they don't carry it.
    pub cargo: i64,
    pub worth: i64,
}

const fn tip(good: &'static str, cargo: i64, worth: i64) -> Tip {
    Tip { good, cargo, worth }
}

pub const TIPS: [Tip; 9] = [
    tip("iron", IRON, 4),
    tip("planks", PLANKS, 2),
    tip("steel", STEEL, 12),
    tip("fittings", FITTINGS, 2),
    tip("mechanisms", MECHANISMS, 6),
    tip("copper", 4, 5),
    tip("silver", 7, 10),
    tip("brick", -1, 3),
    tip("brass", -1, 4),
];

/// What the first button takes, how much more each further one does, and the most that one ever takes.
const FIRST: i64 = 10;
const MORE: i64 = 1;
const MOST: i64 = 30;

impl World {
    /// How much has to be tipped for the next button.
    pub fn button_takes(&self) -> i64 {
        (FIRST + MORE * self.save.stock.buttons_made).min(MOST)
    }

    pub fn tips_always(&self, number: usize) -> bool {
        self.save.stock.tipping & (1 << number) != 0
    }

    fn tip_at(&self, number: i64) -> Result<usize, String> {
        usize::try_from(number)
            .ok()
            .filter(|&at| at < TIPS.len())
            .ok_or_else(|| "Tolliver has no use for that.".into())
    }

    /// Tips from the shared stock. All or nothing.
    pub(crate) fn tip(&mut self, number: i64, count: i64) -> Outcome {
        let Tip { good, worth, .. } = TIPS[self.tip_at(number)?];
        ensure(good != "planks", "Send planks up to a chest on the rim, and tip them from there.")?;
        ensure(count > 0, "Tip at least one.")?;
        let has = self.good_left(good);
        if has < count {
            return refuse(format!("You have {has} {good} to tip."));
        }
        self.give_away(good, count);
        self.count_tip(worth * count);
        Ok(())
    }

    /// Lets Tolliver empty the chests on the rim of one good, or stops him. No buyer gets it then.
    pub(crate) fn tip_always(&mut self, number: i64, on: bool) -> Outcome {
        let number = self.tip_at(number)?;
        ensure(self.orders_open(), "The rim cart runs once the quarry has sent 20 ingots up to the rim.")?;
        let cargo = TIPS[number].cargo;
        ensure(cargo >= 0, "Belts don't carry that. Tip it from the camp's stores.")?;
        if on {
            self.stop_selling(cargo);
        }
        self.save.stock.tipping = self.save.stock.tipping & !(1 << number) | i64::from(on) << number;
        Ok(())
    }

    /// No buyer's cart takes this from the rim any more.
    pub(crate) fn stop_selling(&mut self, cargo: i64) {
        let held = |offer: &Offer| offer.cargo == cargo;
        for (other, _) in OFFERS.iter().enumerate().filter(|(_, offer)| held(offer)) {
            self.save.stock.selling &= !(1 << other);
        }
    }

    pub(crate) fn stop_tipping(&mut self, cargo: i64) {
        for (other, _) in TIPS.iter().enumerate().filter(|(_, tip)| tip.cargo == cargo) {
            self.save.stock.tipping &= !(1 << other);
        }
    }

    pub(crate) fn count_tip(&mut self, worth: i64) {
        self.save.stock.tipped += worth;
        while self.save.stock.tipped >= self.button_takes() {
            self.save.stock.tipped -= self.button_takes();
            self.save.stock.buttons_made += 1;
            self.save.stock.buttons += 1;
        }
    }
}
