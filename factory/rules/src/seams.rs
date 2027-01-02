//! Where ore comes from. The scored pit holds a counted amount. The seams in `Layout::seams` never
//! run out, and each gives ore at its own pace.
use crate::layout::Layout;
use crate::maths::Vec3;
use crate::parts::Kind;
use crate::wiring::Wiring;
use crate::world::{Machine, World};

/// A box of ground with iron in it that never runs out, in world metres.
#[derive(Clone, Debug, PartialEq)]
pub struct Seam {
    pub name: String,
    pub from: Vec3,
    pub to: Vec3,
    /// How fast a miner works here, next to the scored pit.
    pub pace: f64,
}

impl Seam {
    fn holds(&self, at: Vec3) -> bool {
        (self.from.x..self.to.x).contains(&at.x)
            && (self.from.y..self.to.y).contains(&at.y)
            && (self.from.z..self.to.z).contains(&at.z)
    }
}

impl Layout {
    /// The endless seam at a spot. Nothing in the scored pit, whose ore is counted.
    pub fn seam_at(&self, at: Vec3) -> Option<&Seam> {
        self.seams.iter().find(|seam| seam.holds(at))
    }
}

impl World {
    /// True if ore is left in the ground at a spot where there is some.
    pub(crate) fn ore_left(&self, at: Vec3) -> bool {
        self.layout.seam_at(at).is_some() || self.save.stock.ore > 0
    }

    /// Takes one ore out of the ground. Ask `ore_left` first.
    /// Ore from an endless seam is counted as `drawn`, so that `iron_total` still adds up.
    pub(crate) fn take_ore(&mut self, at: Vec3) {
        if self.layout.seam_at(at).is_some() {
            self.save.stock.drawn += 1;
        } else {
            self.save.stock.ore -= 1;
        }
    }

    /// True if no more ore will reach this part, so a part load is all it will get.
    pub(crate) fn runs_dry(&self, at: usize) -> bool {
        self.save.stock.ore == 0 && !self.wiring.nodes[at].endless
    }

    /// Marks every part that a miner on an endless seam feeds, however many parts lie between.
    pub(crate) fn wire_seams(&self, wiring: &mut Wiring) {
        for (miner, Machine { part, .. }) in self.save.machines.iter().enumerate() {
            if part.kind != Kind::Miner || self.layout.seam_at(wiring.nodes[miner].base.origin).is_none() {
                continue;
            }
            let mut next = vec![miner];
            while let Some(at) = next.pop() {
                let node = &mut wiring.nodes[at];
                if !std::mem::replace(&mut node.endless, true) {
                    next.extend(node.to.into_iter().chain(node.alt));
                }
            }
        }
    }
}
