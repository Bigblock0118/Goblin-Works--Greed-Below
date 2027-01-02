//! What one dig changed, sample by sample, so that it can be taken back without touching
//! anything that was dug somewhere else since.
use crate::{Cell, Land, Point, SIDE, STEP};
use std::{
    collections::{BTreeMap, BTreeSet},
    sync::Arc,
};

#[derive(Clone, Debug, PartialEq)]
struct Sample {
    slot: u16,
    before: i8,
    after: i8,
}

#[derive(Clone, Debug, Default, PartialEq)]
pub struct Patch {
    chunks: BTreeMap<Cell, Vec<Sample>>,
}

impl Patch {
    /// The corners of a box around everything that it changes.
    pub fn bounds(&self) -> [Point; 2] {
        let (mut low, mut high) = ([f32::INFINITY; 3], [f32::NEG_INFINITY; 3]);
        for (chunk, samples) in &self.chunks {
            for sample in samples {
                let slot = i32::from(sample.slot);
                let inside = [slot % SIDE, slot / SIDE % SIDE, slot / (SIDE * SIDE)];
                for i in 0..3 {
                    // A sample counts for the space up to the next ones.
                    let at = (chunk[i] * SIDE + inside[i]) as f32 * STEP;
                    low[i] = low[i].min(at - STEP);
                    high[i] = high[i].max(at + STEP);
                }
            }
        }
        [low, high]
    }
}

impl Land {
    /// What was changed to get here from `before`, an earlier copy of the same land.
    pub fn changes_since(&self, before: &Land) -> Patch {
        let mut chunks = BTreeMap::new();
        for (&chunk, now) in &self.changed {
            let Some(old) = before.chunk(chunk).filter(|old| !Arc::ptr_eq(old, now)) else { continue };
            let pairs = old.iter().zip(now.iter()).enumerate();
            let samples: Vec<Sample> = pairs
                .filter(|(_, (before, after))| before != after)
                .map(|(slot, (&before, &after))| Sample { slot: slot as u16, before, after })
                .collect();
            if !samples.is_empty() {
                chunks.insert(chunk, samples);
            }
        }
        Patch { chunks }
    }

    /// Takes a patch back, or makes it again, and returns the chunks whose surface needs making
    /// again. Nothing, with nothing changed, if any of that ground was changed since.
    pub fn apply_patch(&mut self, patch: &Patch, back: bool) -> Option<BTreeSet<Cell>> {
        let ends = |sample: &Sample| {
            if back { (sample.after, sample.before) } else { (sample.before, sample.after) }
        };
        let mut made = Vec::new();
        for (&chunk, samples) in &patch.chunks {
            let mut values = self.chunk(chunk)?;
            if samples.iter().any(|sample| values[usize::from(sample.slot)] != ends(sample).0) {
                return None;
            }
            let writable = Arc::make_mut(&mut values);
            for sample in samples {
                writable[usize::from(sample.slot)] = ends(sample).1;
            }
            made.push((chunk, values));
        }
        let mut again = BTreeSet::new();
        for (chunk, values) in made {
            // Ground that is as it was at the start is not saved.
            if self.map.chunk(chunk).as_ref() == Some(&values) {
                self.changed.remove(&chunk);
            } else {
                self.changed.insert(chunk, values);
            }
            // Neighbours read this chunk's edge.
            for i in 0..27 {
                again.insert([chunk[0] + i % 3 - 1, chunk[1] + i / 3 % 3 - 1, chunk[2] + i / 9 - 1]);
            }
        }
        Some(again)
    }
}
