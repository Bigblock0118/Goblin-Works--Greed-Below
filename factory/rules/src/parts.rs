//! What can be built, what each thing costs, and how a placed machine is stored.
use crate::maths::{Basis, Pose, Vec3, vec3};
use std::{f64::consts::PI, fmt, sync::Arc};

pub type Id = i64;

// All numbers here are placeholders to be tuned by playtesting.
pub const TIMBER: i64 = 200;
pub const ORE: i64 = 60;
pub const CHARCOAL: i64 = 30;
pub const POWER_RANGE: f64 = 30.0;
pub const RAM_ARM: f64 = 0.88;
pub const SILK_COST: i64 = 6;
pub const IRON_COST: i64 = 5;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Kind {
    Beam,
    Deck,
    Hinge,
    Ram,
    Winch,
    Wheel,
    Miner,
    Crusher,
    Smelter,
    Chest,
    Bin,
}
use Kind::*;

/// Adjustable setting of a kind.
pub struct Setting {
    pub default: f64,
    pub min: f64,
    pub max: f64,
    pub step: f64,
}

impl Kind {
    pub const ALL: [Kind; 11] = [Beam, Deck, Hinge, Ram, Winch, Wheel, Miner, Crusher, Smelter, Chest, Bin];

    pub fn name(self) -> &'static str {
        match self {
            Beam => "beam",
            Deck => "deck",
            Hinge => "hinge",
            Ram => "ram",
            Winch => "winch",
            Wheel => "wheel",
            Miner => "miner",
            Crusher => "crusher",
            Smelter => "smelter",
            Chest => "chest",
            Bin => "bin",
        }
    }

    pub fn named(name: &str) -> Option<Kind> {
        Kind::ALL.into_iter().find(|kind| kind.name() == name)
    }

    pub fn size(self) -> Vec3 {
        match self {
            Beam => vec3(3.0, 0.2, 0.2),
            Deck => vec3(2.0, 0.15, 2.0),
            Hinge => vec3(0.15, 0.15, 2.0),
            Ram => vec3(0.3, 1.0, 0.3),
            Winch => vec3(0.6, 0.6, 0.6),
            Wheel => vec3(1.5, 1.5, 0.5),
            Miner | Crusher | Smelter => vec3(1.0, 1.0, 1.0),
            Chest => vec3(1.0, 0.8, 1.0),
            Bin => vec3(0.8, 0.8, 0.8),
        }
    }

    /// The size of one cut to this length and width, for the kinds that can be.
    pub fn cut(self, len: f64, wid: f64) -> Vec3 {
        let size = self.size();
        match self {
            Beam => vec3(len as f32, size.y, size.z),
            Deck => vec3(len as f32, size.y, wid as f32),
            _ => size,
        }
    }

    /// Timber for one of this length and width.
    pub fn cost(self, len: f64, wid: f64) -> i64 {
        match self {
            Beam => (len / 3.0).ceil() as i64,
            Deck => (len * wid / 2.0).ceil() as i64,
            _ => 0,
        }
    }

    pub fn setting(self) -> Option<Setting> {
        let (default, min, max, step) = match self {
            Winch => (12.0, 0.5, 14.0, 0.5),
            Ram => (0.88, 0.22, 1.54, 0.11),
            Bin => (4.0, 1.0, 6.0, 1.0),
            Chest => (30.0, 5.0, 60.0, 5.0),
            _ => return None,
        };
        Some(Setting { default, min, max, step })
    }

    /// Which machines this one may pass material to.
    pub fn feeds(self) -> &'static [Kind] {
        match self {
            Miner => &[Crusher, Bin],
            Bin => &[Crusher, Bin],
            Crusher => &[Smelter],
            Smelter => &[Chest],
            _ => &[],
        }
    }

    /// These move other parts.
    pub fn drives(self) -> bool {
        matches!(self, Winch | Hinge | Ram)
    }

    /// These can also power a hinge.
    pub fn is_motor(self) -> bool {
        matches!(self, Winch | Ram)
    }
}

/// Where something stands when turned `yaw` degrees and, if `up`, tipped on its end.
/// A hinge on its end swings like a door.
pub fn stand(kind: Kind, at: Vec3, yaw: i64, up: bool) -> Pose {
    let over = if kind == Hinge { Vec3::RIGHT } else { Vec3::BACK };
    let tilt = if up { Basis::turn(over, (PI / 2.0) as f32) } else { Basis::IDENTITY };
    let yaw = yaw as f64 * (PI / 180.0);
    Pose { basis: Basis::turn(Vec3::UP, yaw as f32) * tilt, origin: at }
}

/// What a player built. Changes only through commands.
#[derive(Clone, Debug, PartialEq)]
pub struct Part {
    pub kind: Kind,
    pub at: [f64; 3],
    pub yaw: i64,
    pub up: bool,
    pub len: f64,
    pub wid: f64,
    pub group: Id,
    /// The part this was built on, or 0.
    pub on: Id,
    /// The part this feeds or moves, or 0.
    pub to: Id,
    pub set: f64,
    pub silk: bool,
}

impl Part {
    pub fn size(&self) -> Vec3 {
        self.kind.cut(self.len, self.wid)
    }

    pub fn cost(&self) -> i64 {
        self.kind.cost(self.len, self.wid)
    }

    /// Where it was built, before any movement.
    pub fn base(&self) -> Pose {
        stand(self.kind, self.origin(), self.yaw, self.up)
    }

    pub fn origin(&self) -> Vec3 {
        vec3(self.at[0] as f32, self.at[1] as f32, self.at[2] as f32)
    }
}

/// What a placed part is doing and holding.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct State {
    pub input: i64,
    pub output: i64,
    /// Seconds into the current job.
    pub job: f64,
    pub wait: f64,
    /// How far each item has travelled along the outgoing belt, front item first.
    pub belt: Vec<f64>,
    /// How far a winch or hinge has moved, 0 to 1, and where it is heading.
    pub progress: f64,
    pub goal: i64,
    pub cycles: i64,
    pub status: Status,
}

/// What is in the way.
#[derive(Clone, Debug, PartialEq)]
pub enum Blocker {
    Ground(Arc<str>),
    Part(Kind),
}

impl fmt::Display for Blocker {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        f.write_str(match self {
            Blocker::Ground(name) => name,
            Blocker::Part(kind) => kind.name(),
        })
    }
}

/// Why material cannot get from one machine to another.
#[derive(Clone, Debug, PartialEq)]
pub enum NoRoute {
    OutOfReach,
    TooLong,
    TooSteep,
    Blocked(Arc<str>),
}

impl fmt::Display for NoRoute {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match self {
            NoRoute::OutOfReach => f.write_str("out of reach"),
            NoRoute::TooLong => f.write_str("belt too long (25 m max)"),
            NoRoute::TooSteep => f.write_str("belt too steep (45 degrees max)"),
            NoRoute::Blocked(name) => write!(f, "belt blocked by {name}"),
        }
    }
}

/// The line shown above a machine.
#[derive(Clone, Debug, Default, PartialEq)]
pub enum Status {
    #[default]
    Blank,
    /// A fixed wording.
    Says(&'static str),
    Overloaded {
        load: i64,
        capacity: i64,
    },
    Jammed(Blocker),
    Ingots(i64),
    Holding {
        ore: i64,
        room: i64,
    },
    NoRoute(NoRoute),
    /// Text from a save, kept until the machine next runs.
    Saved(Arc<str>),
}

impl fmt::Display for Status {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match self {
            Status::Blank => Ok(()),
            Status::Says(text) => f.write_str(text),
            Status::Overloaded { load, capacity } => write!(f, "overloaded {load}/{capacity}"),
            Status::Jammed(what) => write!(f, "jammed by {what}"),
            Status::Ingots(count) => write!(f, "{count} ingots"),
            Status::Holding { ore, room } => write!(f, "{ore}/{room} ore"),
            Status::NoRoute(why) => why.fmt(f),
            Status::Saved(text) => f.write_str(text),
        }
    }
}
