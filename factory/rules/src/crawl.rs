//! How creatures get about: over any surface of the land, through whatever players have dug,
//! and around whatever they have built. Nothing is stored, so a new tunnel or a shut gate
//! counts from the next search.
use crate::{
    maths::{Basis, Pose, Vec3, vec3},
    world::World,
};
use std::{
    cmp::Reverse,
    collections::{BinaryHeap, HashMap, VecDeque},
};

/// Metres between the places a creature can be.
const PACE: f32 = 0.5;
/// Half the width of the gap it needs.
const BODY: f32 = 0.24;
/// A surface this near is near enough to hold on to. The land measures up to one metre.
const GRIP: f32 = 0.95;
/// Places looked at before a search gives up.
const MOST: usize = 4000;

type Spot = [i32; 3];

fn middle(spot: Spot) -> Vec3 {
    let [x, y, z] = spot.map(|v| (v as f32 + 0.5) * PACE);
    vec3(x, y, z)
}

fn spot_at(at: Vec3) -> Spot {
    [at.x, at.y, at.z].map(|v| (v / PACE).floor() as i32)
}

/// The 18 places that share a side or an edge, and what it costs to go there.
fn around(spot: Spot) -> impl Iterator<Item = (Spot, u32)> {
    (0..27).filter_map(move |i| {
        let step = [i % 3 - 1, i / 3 % 3 - 1, i / 9 - 1];
        let cost = match step.iter().map(|v: &i32| v.abs()).sum::<i32>() {
            1 => 10,
            2 => 14,
            _ => return None,
        };
        Some(([spot[0] + step[0], spot[1] + step[1], spot[2] + step[2]], cost))
    })
}

fn gap(a: Spot, b: Spot) -> u32 {
    let d: [f32; 3] = std::array::from_fn(|i| (a[i] - b[i]) as f32);
    ((d[0] * d[0] + d[1] * d[1] + d[2] * d[2]).sqrt() * 10.0) as u32
}

/// Remembers which places are free during one search.
struct Burrow<'a> {
    world: &'a World,
    free: HashMap<Spot, bool>,
}

impl Burrow<'_> {
    fn free(&mut self, spot: Spot) -> bool {
        let world = self.world;
        *self.free.entry(spot).or_insert_with(|| {
            let at = middle(spot);
            let away = world.land.distance([at.x, at.y, at.z]);
            let pose = Pose { basis: Basis::IDENTITY, origin: at };
            away > 0.0 && away < GRIP && world.blocker(&pose, Vec3::ONE * BODY, &[]).is_none()
        })
    }

    /// The nearest free place to a point, which may be inside a player, a machine or a wall.
    fn near(&mut self, at: Vec3) -> Option<Spot> {
        let base = spot_at(at);
        let mut all: Vec<Spot> = (0..343)
            .map(|i| [base[0] + i % 7 - 3, base[1] + i / 7 % 7 - 3, base[2] + i / 49 - 3])
            .collect();
        all.sort_by_key(|&spot| gap(spot, base));
        all.into_iter().find(|&spot| self.free(spot))
    }
}

impl World {
    /// The way from one point to another, or as near to it as a creature can get.
    /// Empty if it has nowhere to go.
    pub fn crawl_path(&self, from: Vec3, to: Vec3) -> Vec<Vec3> {
        let mut burrow = Burrow { world: self, free: HashMap::new() };
        let Some(start) = burrow.near(from) else { return Vec::new() };
        let goal = burrow.near(to).unwrap_or_else(|| spot_at(to));
        let mut came: HashMap<Spot, (Spot, u32)> = HashMap::from([(start, (start, 0))]);
        let mut open = BinaryHeap::from([Reverse((gap(start, goal), 0u32, start))]);
        let mut best = (gap(start, goal), start);
        let mut looked = 0;
        while let Some(Reverse((_, cost, spot))) = open.pop() {
            if cost > came[&spot].1 {
                continue;
            }
            best = best.min((gap(spot, goal), spot));
            looked += 1;
            if spot == goal || looked > MOST {
                break;
            }
            for (next, step) in around(spot) {
                let cost = cost + step;
                if came.get(&next).is_none_or(|&(_, known)| cost < known) && burrow.free(next) {
                    came.insert(next, (spot, cost));
                    open.push(Reverse((cost + gap(next, goal), cost, next)));
                }
            }
        }
        let mut way = vec![middle(best.1)];
        let mut spot = best.1;
        while spot != start {
            spot = came[&spot].0;
            way.push(middle(spot));
        }
        way.reverse();
        way
    }

    /// Places a creature could come out at: joined to `from` by open tunnel, and between
    /// `least` and `most` metres away along it.
    pub fn crawl_spots(&self, from: Vec3, least: f32, most: f32) -> Vec<Vec3> {
        let mut burrow = Burrow { world: self, free: HashMap::new() };
        let Some(start) = burrow.near(from) else { return Vec::new() };
        let mut steps: HashMap<Spot, u32> = HashMap::from([(start, 0)]);
        let mut queue = VecDeque::from([start]);
        let mut out = Vec::new();
        while let Some(spot) = queue.pop_front() {
            let walked = steps[&spot];
            if walked as f32 * PACE >= least {
                out.push(middle(spot));
            }
            if (walked + 1) as f32 * PACE > most || steps.len() > MOST {
                continue;
            }
            for (next, _) in around(spot) {
                if !steps.contains_key(&next) && burrow.free(next) {
                    steps.insert(next, walked + 1);
                    queue.push_back(next);
                }
            }
        }
        out
    }
}
