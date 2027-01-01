//! Everything a player can do to the land.
use crate::{Cell, Land, Point, SIDE, STEP, pack};
use std::collections::{BTreeSet, HashMap};

/// Loose pieces up to this many samples fall apart (8 samples are 1 cubic metre).
const LOOSE: usize = 512;
/// Headroom that flattening and grading clear, and how deep they fill hollows, in metres.
const CLEAR: f32 = 3.0;
const FILL: f32 = 1.0;

/// Places are in millimetres, so that they survive the network unchanged.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Tool {
    Carve {
        at: Cell,
        radius: i32,
    },
    Fill {
        at: Cell,
        radius: i32,
    },
    /// A level pad at the height of `at`.
    Flatten {
        at: Cell,
        radius: i32,
    },
    /// An even slope from one point to another.
    Grade {
        from: Cell,
        to: Cell,
        width: i32,
    },
}

#[derive(Debug, Default)]
pub struct Done {
    /// Rock removed, in litres. Negative if land was added.
    pub spoil: i64,
    /// Samples of floating rock that fell apart.
    pub crumbs: usize,
    /// Chunks whose surface needs making again.
    pub chunks: BTreeSet<Cell>,
}

fn metres(at: Cell) -> Point {
    at.map(|v| v as f32 / 1000.0)
}

fn length(v: &[f32]) -> f32 {
    v.iter().map(|x| x * x).sum::<f32>().sqrt()
}

/// How full the half-metre cube around a sample is, in litres.
fn litres(value: i8) -> i64 {
    let share = (0.5 - f32::from(value) / 127.0 / STEP).clamp(0.0, 1.0);
    (share * 125.0).round() as i64
}

impl Tool {
    /// Whether it is small enough, and near enough, to be a player's.
    pub fn allowed(self) -> bool {
        let near = |at: Cell| at.iter().all(|v| v.abs() <= 2_000_000);
        match self {
            Tool::Carve { at, radius } | Tool::Fill { at, radius } => {
                near(at) && (250..=2500).contains(&radius)
            }
            Tool::Flatten { at, radius } => near(at) && (250..=5000).contains(&radius),
            Tool::Grade { from, to, width } => {
                let run = [to[0] - from[0], to[2] - from[2]];
                near(from)
                    && near(to)
                    && (500..=5000).contains(&width)
                    && run.iter().all(|v| v.abs() <= 30_000)
                    && run.iter().any(|v| v.abs() >= 500)
            }
        }
    }

    /// The corners of the space it can change.
    pub fn bounds(self) -> [Point; 2] {
        let around = |at: Cell, side: f32, down: f32, up: f32| {
            let [x, y, z] = metres(at);
            [[x - side, y - down, z - side], [x + side, y + up, z + side]]
        };
        let m = |v: i32| v as f32 / 1000.0;
        match self {
            Tool::Carve { at, radius } | Tool::Fill { at, radius } => {
                around(at, m(radius) + 1.0, m(radius) + 1.0, m(radius) + 1.0)
            }
            Tool::Flatten { at, radius } => around(at, m(radius) + 1.0, FILL + 1.0, CLEAR + 1.0),
            Tool::Grade { from, to, width } => {
                let a = around(from, m(width) + 1.0, FILL + 1.5, CLEAR + 1.5);
                let b = around(to, m(width) + 1.0, FILL + 1.5, CLEAR + 1.5);
                [std::array::from_fn(|i| a[0][i].min(b[0][i])), std::array::from_fn(|i| a[1][i].max(b[1][i]))]
            }
        }
    }

    /// The heights it can change at one place. Saves looking at all the rock above and below a ramp.
    fn column(self, x: f32, z: f32) -> [f32; 2] {
        let Tool::Grade { from, to, width } = self else { return [f32::MIN, f32::MAX] };
        let (a, b) = (metres(from), metres(to));
        let run = [b[0] - a[0], b[2] - a[2]];
        let long = length(&run).max(0.01);
        let (px, pz) = (x - a[0], z - a[2]);
        let along = (px * run[0] + pz * run[1]) / long;
        let side = (px * run[1] - pz * run[0]).abs() / long;
        if side > width as f32 / 2000.0 + 1.0 || along < -1.0 || along > long + 1.0 {
            return [0.0, -1.0];
        }
        let rise = (b[1] - a[1]) / long;
        let (middle, lean) = (a[1] + rise * along, (1.0 + rise * rise).sqrt());
        [middle - (FILL + 1.0) * lean, middle + (CLEAR + 1.0) * lean]
    }

    /// Distances to the space it empties and to the space it fills.
    fn shapes(self, p: Point) -> [Option<f32>; 2] {
        let ball = |at: Cell, radius: i32| {
            let c = metres(at);
            length(&[p[0] - c[0], p[1] - c[1], p[2] - c[2]]) - radius as f32 / 1000.0
        };
        match self {
            Tool::Carve { at, radius } => [Some(ball(at, radius)), None],
            Tool::Fill { at, radius } => [None, Some(ball(at, radius))],
            Tool::Flatten { at, radius } => {
                let c = metres(at);
                let side = length(&[p[0] - c[0], p[2] - c[2]]) - radius as f32 / 1000.0;
                let up = p[1] - c[1];
                [Some(side.max(-up).max(up - CLEAR)), Some(side.max(up).max(-up - FILL))]
            }
            Tool::Grade { from, to, width } => {
                let (a, b) = (metres(from), metres(to));
                let run = [b[0] - a[0], b[2] - a[2]];
                let long = length(&run).max(0.01);
                let (dx, dz) = (run[0] / long, run[1] / long);
                let (px, pz) = (p[0] - a[0], p[2] - a[2]);
                let along = px * dx + pz * dz;
                let side = (px * dz - pz * dx).abs() - width as f32 / 2000.0;
                let rise = (b[1] - a[1]) / long;
                let lean = 1.0 / (1.0 + rise * rise).sqrt();
                let up = (p[1] - a[1] - rise * along) * lean;
                let ends = side.max(-along).max(along - long);
                [Some(ends.max(-up).max(up - CLEAR)), Some(ends.max(up).max(-up - FILL))]
            }
        }
    }

    /// As bytes for the network: a letter and its numbers.
    pub fn write(self) -> Vec<u8> {
        let (letter, points, size): (u8, &[Cell], i32) = match &self {
            Tool::Carve { at, radius } => (0, std::slice::from_ref(at), *radius),
            Tool::Fill { at, radius } => (1, std::slice::from_ref(at), *radius),
            Tool::Flatten { at, radius } => (2, std::slice::from_ref(at), *radius),
            Tool::Grade { from, to, width } => (3, &[*from, *to], *width),
        };
        let mut out = vec![letter];
        out.extend((size as u16).to_le_bytes());
        points.iter().flatten().for_each(|v| out.extend(v.to_le_bytes()));
        out
    }

    /// Nothing if the bytes make no sense or the tool is not `allowed`.
    pub fn read(bytes: &[u8]) -> Option<Tool> {
        let (&letter, rest) = bytes.split_first()?;
        let size = i32::from(u16::from_le_bytes(rest.get(..2)?.try_into().ok()?));
        let numbers: Vec<i32> = rest[2..]
            .chunks(4)
            .map(|b| b.try_into().map(i32::from_le_bytes))
            .collect::<Result<_, _>>()
            .ok()?;
        let tool = match (letter, numbers[..].try_into().ok(), &numbers[..]) {
            (0, Some(at), _) => Tool::Carve { at, radius: size },
            (1, Some(at), _) => Tool::Fill { at, radius: size },
            (2, Some(at), _) => Tool::Flatten { at, radius: size },
            (3, None, &[a, b, c, d, e, f]) => {
                Tool::Grade { from: [a, b, c], to: [d, e, f], width: size }
            }
            _ => return None,
        };
        tool.allowed().then_some(tool)
    }
}

impl Land {
    pub fn apply(&mut self, tool: Tool) -> Done {
        let [from, to] = tool.bounds();
        let from = from.map(|v| (v / STEP).floor() as i32);
        let to = to.map(|v| (v / STEP).ceil() as i32);
        let mut done = Done::default();
        let mut edge = Vec::new();
        for z in from[2]..=to[2] {
            for x in from[0]..=to[0] {
                let [low, high] = tool.column(x as f32 * STEP, z as f32 * STEP);
                let (low, high) = ((low / STEP).floor() as i32, (high / STEP).ceil() as i32);
                for y in from[1].max(low)..=to[1].min(high) {
                    let at = [x, y, z];
                    if self.map.locked(at) {
                        continue;
                    }
                    let [cut, fill] = tool.shapes(at.map(|v| v as f32 * STEP));
                    let (most, least) = (cut.map_or(-127, |d| pack(-d)), fill.map_or(127, pack));
                    if (most, least) == (-127, 127) {
                        continue; // Out of the tool's reach.
                    }
                    let old = self.raw(at);
                    let new = old.max(most).min(least);
                    if new != old {
                        self.change(at, new, &mut done);
                        edge.push(at);
                    }
                }
            }
        }
        self.drop_crumbs(&edge, &mut done);
        done
    }

    fn change(&mut self, at: Cell, value: i8, done: &mut Done) {
        done.spoil += litres(self.raw(at)) - litres(value);
        self.set(at, value);
        // A chunk's surface also reads one sample before it and one after it.
        let inside = at.iter().all(|v| (1..SIDE - 1).contains(&v.rem_euclid(SIDE)));
        for i in 0..if inside { 1 } else { 8 } {
            let near: Cell = std::array::from_fn(|a| if i >> a & 1 == 0 { at[a] - 1 } else { at[a] + 1 });
            done.chunks.insert(near.map(|v| v.div_euclid(SIDE)));
        }
    }

    /// Removes rock that the dig left hanging in the air.
    fn drop_crumbs(&mut self, edge: &[Cell], done: &mut Done) {
        let sides = [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]];
        let next = |at: Cell, by: Cell| -> Cell { std::array::from_fn(|i| at[i] + by[i]) };
        // Which piece each sample was found to be in.
        let mut seen: HashMap<Cell, usize> = HashMap::new();
        let mut number = 0;
        for &start in edge {
            for start in sides.iter().map(|&by| next(start, by)).chain([start]) {
                if self.raw(start) >= 0 || seen.contains_key(&start) {
                    continue;
                }
                number += 1;
                seen.insert(start, number);
                let mut piece = vec![start];
                let mut looked = 0;
                let mut held = false;
                while looked < piece.len() && !held {
                    let at = piece[looked];
                    looked += 1;
                    held = self.map.locked(at) || piece.len() > LOOSE;
                    for near in sides.map(|by| next(at, by)) {
                        if self.raw(near) < 0 {
                            match seen.get(&near) {
                                None => {
                                    seen.insert(near, number);
                                    piece.push(near);
                                }
                                // Pieces that fell are empty by now, so this one is known to hold.
                                Some(&other) => held |= other != number,
                            }
                        }
                    }
                }
                if !held {
                    done.crumbs += piece.len();
                    for at in piece {
                        self.change(at, 127, done);
                    }
                }
            }
        }
    }
}
