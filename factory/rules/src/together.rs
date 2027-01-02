//! What several goblins do better than one: crank a winch, push a cart or turn a crusher together, and
//! haul heavy finds.
//!
//! Where a find lies and who has hold of it is the game's business (game/heavy.gd). The rules know
//! only its weight on what it was put down on, and what it pays.
use crate::{
    parts::{HAND_TIME, Id},
    world::World,
};

/// What each goblin after the first adds to the speed of work done by hand.
const MORE_HANDS: f64 = 0.75;

/// What a find pays once it is up on the rim, by its kind.
const PAYS: &[(&str, &[(&str, i64)])] = &[("gear", &[("coin", 25)]), ("silver", &[("coin", 40)]), ("crystal", &[("coin", 60)])];

/// What each kind of find pays.
pub fn pay_of(find: &str) -> Option<&'static [(&'static str, i64)]> {
    PAYS.iter().find(|(kind, _)| *kind == find).map(|(_, pay)| *pay)
}

impl World {
    /// The player who sent this command has a hand on this machine for a moment longer.
    pub(crate) fn lay_hand_on(&mut self, at: usize) {
        self.state_mut(at).hand = HAND_TIME;
        let (id, who) = (self.save.machines[at].id, self.current_actor);
        self.hands.entry(id).or_default().insert(who, HAND_TIME);
    }

    pub(crate) fn step_hands(&mut self, delta: f64) {
        self.hands.retain(|_, hands| {
            hands.retain(|_, left| {
                *left -= delta;
                *left > 0.0
            });
            !hands.is_empty()
        });
    }

    /// How many work this machine by hand. One crew member counts like one player.
    pub(crate) fn hands_on(&self, at: usize) -> i64 {
        self.hands.get(&self.save.machines[at].id).map_or(1, |hands| hands.len().max(1) as i64)
    }

    /// How much faster that is than one goblin alone.
    pub(crate) fn many_hands(&self, at: usize) -> f64 {
        1.0 + MORE_HANDS * (self.hands_on(at) - 1) as f64
    }

    /// The weight of the finds lying on each part, which a winch or a cart feels. Not saved.
    pub fn set_burdens(&mut self, burdens: impl Iterator<Item = (Id, i64)>) {
        self.burdens = burdens.collect();
    }

    /// Pays for a find that reached the rim, whatever its kind. False if nobody wants that.
    /// No command, so that no player can send it or undo it.
    pub fn pay_for_find(&mut self, kind: &str) -> bool {
        let Some(pay) = pay_of(kind) else { return false };
        let stock = &mut self.save.stock;
        for &(what, count) in pay {
            let pile = match what {
                "coin" => &mut stock.coin,
                "silver" => &mut stock.silver,
                "crystal" => &mut stock.crystal,
                _ => continue,
            };
            *pile += count;
        }
        true
    }
}
