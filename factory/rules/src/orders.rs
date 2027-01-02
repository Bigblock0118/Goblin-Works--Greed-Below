//! Orders after the quarry's first 20 ingots. Each one needs a factory that the last one didn't.
//! Who sends them, and in what words, is in game/orders.gd.
use crate::{
    commands::{Outcome, ensure},
    goods::{FITTINGS, IRON, MECHANISMS, PLANKS, STEEL},
    parts::Kind,
    world::World,
};

/// The order that wants a steady load instead of a pile: this many ingots within a minute.
pub const STEADY: i64 = 1;
pub const STEADY_INGOTS: i64 = 8;
const MINUTE: f64 = 60.0;
/// The quarry's own order, which comes first.
pub const FIRST: i64 = 20;
/// How high above the quarry floor the rim is.
const RIM: f32 = 6.0;

/// What an order pays.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Pay {
    /// More goblins that the camp bell can call.
    pub crew: i64,
    pub cables: i64,
    pub steel: i64,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Order {
    pub id: i64,
    /// Cargo and how many of it, which the buyer keeps. Nothing for the steady one.
    pub wants: &'static [(i64, i64)],
    pub pay: Pay,
}

pub const ORDERS: [Order; 3] = [
    Order { id: STEADY, wants: &[], pay: Pay { crew: 2, cables: 0, steel: 0 } },
    Order { id: 2, wants: &[(PLANKS, 12), (IRON, 12)], pay: Pay { crew: 0, cables: 4, steel: 0 } },
    Order { id: 3, wants: &[(FITTINGS, 18), (MECHANISMS, 4)], pay: Pay { crew: 0, cables: 0, steel: 8 } },
];

pub fn order(id: i64) -> Option<&'static Order> {
    ORDERS.iter().find(|order| order.id == id)
}

impl World {
    pub fn orders_open(&self) -> bool {
        self.save.stock.gated && self.save.stock.quarry_iron >= FIRST
    }

    pub fn order_done(&self, id: i64) -> bool {
        self.save.stock.orders_done & (1 << id) != 0
    }

    /// How many of a good an order has had so far, or for the steady one, in the last minute.
    pub fn order_has(&self, id: i64, cargo: i64) -> i64 {
        let stock = &self.save.stock;
        match (id, cargo) {
            (STEADY, _) => stock.order_steady,
            (2, PLANKS) => stock.order_planks,
            (2, IRON) => stock.order_ingots,
            (3, FITTINGS) => stock.order_fittings,
            (3, MECHANISMS) => stock.order_mechanisms,
            _ => 0,
        }
    }

    fn order_pile(&mut self, cargo: i64) -> Option<&mut i64> {
        let stock = &mut self.save.stock;
        Some(match cargo {
            PLANKS => &mut stock.order_planks,
            IRON => &mut stock.order_ingots,
            FITTINGS => &mut stock.order_fittings,
            MECHANISMS => &mut stock.order_mechanisms,
            _ => return None,
        })
    }

    /// Starts an order, or puts it back with 0. What was handed over for another one stays counted.
    pub(crate) fn take_order(&mut self, id: i64) -> Outcome {
        ensure(self.orders_open(), "Fill the quarry's first order of 20 ingots before you take another.")?;
        if id != 0 {
            ensure(order(id).is_some(), "No such order.")?;
            ensure(!self.order_done(id), "That order is filled.")?;
        }
        self.save.stock.order = id;
        self.forget_load();
        Ok(())
    }

    /// True for a chest on the quarry's rim, where orders are picked up.
    pub(crate) fn on_rim(&self, at: usize) -> bool {
        let at = self.wiring.nodes[at].pose.origin;
        let site = self.layout.sites.get(self.layout.site_at(at));
        site.is_some_and(|site| site.name == "quarry" && at.y - site.origin.y >= RIM)
    }

    /// The buyer's share of what was in a chest on the rim. The rest is the crew's.
    pub(crate) fn hand_over(&mut self, cargo: i64, count: i64) -> i64 {
        let Some(order) = order(self.save.stock.order) else { return 0 };
        let Some(&(_, wanted)) = order.wants.iter().find(|(wanted, _)| *wanted == cargo) else { return 0 };
        let Some(pile) = self.order_pile(cargo) else { return 0 };
        let given = count.min(wanted - *pile).max(0);
        *pile += given;
        if cargo == IRON {
            self.save.stock.spent += given;
        }
        if order.wants.iter().all(|&(cargo, count)| self.order_has(order.id, cargo) >= count) {
            self.fill_order(order);
        }
        given
    }

    /// A belt, cart or porter brought something to a chest.
    pub(crate) fn note_arrival(&mut self, at: usize, cargo: i64) {
        if self.save.stock.order != STEADY || cargo != IRON || self.part_at(at).kind != Kind::Chest || !self.on_rim(at)
        {
            return;
        }
        self.load.push_back(0.0);
        self.save.stock.order_steady = self.load.len() as i64;
        if self.save.stock.order_steady >= STEADY_INGOTS
            && let Some(order) = order(STEADY)
        {
            self.fill_order(order);
        }
    }

    /// Somebody fed or cranked something by hand, so the minute starts again.
    pub(crate) fn forget_load(&mut self) {
        self.load.clear();
        self.save.stock.order_steady = 0;
    }

    pub(crate) fn step_orders(&mut self, delta: f64) {
        if self.save.stock.order != STEADY {
            return;
        }
        self.load.iter_mut().for_each(|age| *age += delta);
        while self.load.front().is_some_and(|age| *age > MINUTE) {
            self.load.pop_front();
        }
        self.save.stock.order_steady = self.load.len() as i64;
    }

    fn fill_order(&mut self, order: &Order) {
        let stock = &mut self.save.stock;
        stock.orders_done |= 1 << order.id;
        stock.order = 0;
        stock.braided_cable += order.pay.cables;
        // Steel from outside is booked like ore from an endless seam, so the iron still adds up.
        stock.store(STEEL, order.pay.steel);
        stock.drawn += 2 * order.pay.steel;
        self.forget_load();
    }

    /// How many more goblins the bell can call, for orders filled.
    pub(crate) fn crew_earned(&self) -> i64 {
        ORDERS.iter().filter(|order| self.order_done(order.id)).map(|order| order.pay.crew).sum()
    }
}
