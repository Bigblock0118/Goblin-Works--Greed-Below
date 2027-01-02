//! How far a bridge reaches over the gorge.
//!
//! Elsewhere parts may hang in the air. Over a sheer drop, everything has to be held, through the
//! parts it touches, by solid ground. Each metre out from there uses up some of what the material
//! can bear, and no point may need more than all of it. A bridge held at both ends is held from
//! the nearer one. Posts carry well, so a metre upwards counts for much less than one outwards.
use crate::{
    commands::{Change, Outcome, Place, ensure},
    ground::{FOOTING, reaches},
    maths::{Bounds, Pose, Vec3, overlap, vec3},
    parts::{Id, Kind, Part},
    world::World,
};
use factory_land::{SHEER, Way};
use std::collections::VecDeque;

/// How far oak, iron-strapped oak and steel reach out from solid ground, in metres.
pub const SPANS: [f64; 3] = [6.0, 14.0, 30.0];
/// What a metre of height counts as, in metres outwards.
const UPRIGHT: f64 = 0.25;
/// Nearer the bottom than this, parts stand as freely as anywhere else.
const LOW: f32 = 6.0;
/// How far apart the points are that stand for a part.
const STEP: f32 = 0.5;

const TOO_FAR: &str = "Too far from solid rock. Oak reaches 6 m out, iron-strapped 14 m and steel 30 m.";
const STILL_HOLDS: &str = "That still holds up other parts of the bridge. Take those down first.";

/// One part, as the points that have to be held.
struct Piece {
    id: Id,
    pose: Pose,
    half: Vec3,
    bounds: Bounds,
    span: f64,
    points: Vec<Vec3>,
    /// How much of its strength each point needs, 1 being all of it.
    need: Vec<f64>,
}

fn cost(a: Vec3, b: Vec3, span: f64) -> f64 {
    let [x, y, z] = [b.x - a.x, b.y - a.y, b.z - a.z].map(f64::from);
    (x * x + z * z + y * y * UPRIGHT * UPRIGHT).sqrt() / span
}

impl Piece {
    fn new(id: Id, part: &Part) -> Piece {
        let (pose, half) = (part.base(), part.size() * 0.5);
        let along = |half: f32| -> Vec<f32> {
            if half * 2.0 <= STEP {
                return vec![0.0];
            }
            let gaps = (half * 2.0 / STEP).ceil();
            (0..=gaps as i32).map(|i| half * (i as f32 * 2.0 / gaps - 1.0)).collect()
        };
        let [xs, ys, zs] = [half.x, half.y, half.z].map(along);
        let mut points = Vec::new();
        for &x in &xs {
            for &y in &ys {
                points.extend(zs.iter().map(|&z| pose * vec3(x, y, z)));
            }
        }
        Piece {
            id,
            pose,
            half,
            bounds: Bounds::around(pose.origin, Vec3::ONE * half.length()),
            span: SPANS[part.tier.clamp(0, 2) as usize],
            need: vec![f64::INFINITY; points.len()],
            points,
        }
    }

    /// Carries what some held points offer through the whole part. True if it helped.
    fn lean_on(&mut self, mut held: Vec<(Vec3, f64)>) -> bool {
        let mut better = false;
        held.sort_by(|a, b| a.1.total_cmp(&b.1));
        for (at, need) in self.points.iter().zip(&mut self.need) {
            for &(from, used) in &held {
                if used >= *need {
                    break; // Nothing further on can help either.
                }
                let new = used + cost(from, *at, self.span);
                if new < *need - 1e-6 {
                    *need = new;
                    better = true;
                }
            }
        }
        better
    }

    fn touches(&self, other: &Piece) -> bool {
        let grown = |half: Vec3| half + Vec3::ONE * 0.06;
        self.bounds.near(&other.bounds)
            && overlap(&self.pose, grown(self.half), &other.pose, grown(other.half))
    }

    /// The points that lie in or against another part.
    fn against(&self, other: &Piece) -> Vec<(Vec3, f64)> {
        let inside = other.pose.inverse();
        let space = other.half + Vec3::ONE * 0.3;
        let meets = |at: Vec3| {
            let q = (inside * at).abs();
            q.x <= space.x && q.y <= space.y && q.z <= space.z
        };
        self.points
            .iter()
            .zip(&self.need)
            .filter(|(at, _)| meets(**at))
            .map(|(at, need)| (*at, *need))
            .collect()
    }

    fn hangs(&self) -> bool {
        self.need.iter().any(|&need| need > 1.001)
    }
}

impl World {
    /// Whether a place is in the open air of a gorge, well above its bottom.
    pub(crate) fn over_gorge(&self, at: Vec3) -> bool {
        self.layout.trails.iter().filter(|t| t.way == Way::Cut && t.tall >= SHEER).any(|gorge| {
            let (side, floor, _) = gorge.beside(at.x, at.z);
            let up = at.y - floor;
            up > LOW && side - gorge.width / 2.0 < up / gorge.tall
        })
    }

    /// The parts over a gorge that nothing holds well enough.
    fn hanging_among<'a>(&self, parts: impl Iterator<Item = (Id, &'a Part)>) -> Vec<Id> {
        let mut pieces: Vec<Piece> = parts
            .map(|(id, part)| Piece::new(id, part))
            .filter(|piece| piece.points.iter().any(|&at| self.over_gorge(at)))
            .collect();
        let mut waiting: VecDeque<usize> = VecDeque::new();
        for (i, piece) in pieces.iter_mut().enumerate() {
            let thin = |half: f32| if half * 2.0 <= STEP { half } else { 0.01 };
            let size = vec3(thin(piece.half.x), thin(piece.half.y), thin(piece.half.z));
            let solid = |at: Vec3| {
                let spot = Pose { origin: at, ..piece.pose };
                !self.over_gorge(at) || reaches(&self.land, &spot, size, FOOTING)
            };
            let held: Vec<bool> = piece.points.iter().map(|&at| solid(at)).collect();
            if !held.contains(&true) {
                continue;
            }
            for (need, _) in piece.need.iter_mut().zip(&held).filter(|(_, held)| **held) {
                *need = 0.0;
            }
            let ground = piece.points.iter().zip(&held).filter(|(_, held)| **held);
            let ground = ground.map(|(at, _)| (*at, 0.0)).collect();
            piece.lean_on(ground);
            waiting.push_back(i);
        }
        let beside: Vec<Vec<usize>> = (0..pieces.len())
            .map(|a| (0..pieces.len()).filter(|&b| a != b && pieces[a].touches(&pieces[b])).collect())
            .collect();
        while let Some(a) = waiting.pop_front() {
            for &b in &beside[a] {
                let mut held = pieces[a].against(&pieces[b]);
                // Where the two cross between points, the other one's points find the place.
                let there = pieces[b].against(&pieces[a]).into_iter();
                held.extend(there.filter_map(|(at, _)| {
                    let near = pieces[a].points.iter().zip(&pieces[a].need);
                    let used = near.map(|(from, need)| need + cost(*from, at, pieces[a].span));
                    used.min_by(f64::total_cmp).map(|used| (at, used))
                }));
                if pieces[b].lean_on(held) && !waiting.contains(&b) {
                    waiting.push_back(b);
                }
            }
        }
        pieces.iter().filter(|piece| piece.hangs()).map(|piece| piece.id).collect()
    }

    fn built(&self) -> impl Iterator<Item = (Id, &Part)> {
        self.save.machines.iter().map(|machine| (machine.id, &machine.part))
    }

    pub(crate) fn hanging(&self) -> usize {
        self.hanging_among(self.built()).len()
    }

    /// Refuses changes that would leave something hanging that did not hang before.
    pub(crate) fn holds_up(&self, changes: &[Change]) -> Outcome {
        let over = |part: &Option<Part>| {
            let points = part.as_ref().map(|part| Piece::new(0, part).points);
            points.is_some_and(|points| points.iter().any(|&at| self.over_gorge(at)))
        };
        if !changes.iter().any(|change| over(&change.before) || over(&change.after)) {
            return Ok(());
        }
        let kept = self.built().filter(|(id, _)| changes.iter().all(|change| change.id != *id));
        let new = changes.iter().filter_map(|change| Some((change.id, change.after.as_ref()?)));
        let after = self.hanging_among(kept.chain(new));
        // A part that is new cannot have hung before, and one more part makes no other worse.
        let is_new = |id: Id| changes.iter().any(|change| change.id == id && change.before.is_none());
        ensure(!after.iter().any(|&id| is_new(id)), TOO_FAR)?;
        if after.is_empty() || changes.iter().all(|change| change.before.is_none()) {
            return Ok(());
        }
        let before = self.hanging_among(self.built());
        ensure(after.iter().all(|id| before.contains(id)), STILL_HOLDS)
    }

    /// The part a command asks for. Over a gorge, beams and decks built onto a stronger one are
    /// made just as strong, for the same fittings and steel as strengthening them afterwards.
    pub(crate) fn as_strong(&self, place: &Place) -> Part {
        let bears = |kind: Kind| matches!(kind, Kind::Beam | Kind::Deck);
        let mut part = place.part();
        if let Some(onto) = self.part(place.on).filter(|onto| bears(onto.kind) && bears(part.kind)) {
            if onto.tier > 0 && self.over_gorge(part.origin()) {
                part.tier = onto.tier;
            }
        }
        part
    }

    pub(crate) fn can_strengthen(&self, tier: i64) -> Outcome {
        if !self.save.stock.gated {
            return Ok(());
        }
        ensure(tier < 1 || self.fittings_left() >= 1, "Need 1 iron fitting to build on as strong as this.")?;
        ensure(tier < 2 || self.stock_mat("steel") >= 1, "Need 1 steel to build on as strong as this.")
    }

    pub(crate) fn pay_to_strengthen(&mut self, tier: i64) {
        if !self.save.stock.gated {
            return;
        }
        if tier >= 1 {
            self.save.stock.fittings -= 1;
        }
        if tier >= 2 {
            self.save.stock.spent += 1;
            self.add_stock_mat("steel", -1);
        }
    }
}
