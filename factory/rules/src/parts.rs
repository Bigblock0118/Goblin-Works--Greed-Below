//! What can be built, what each thing costs, and how a placed machine is stored.
use crate::maths::{Basis, Pose, Vec3, vec3};
use std::{f64::consts::PI, fmt, sync::Arc};

pub type Id = i64;

// All numbers here are placeholders to be tuned by playtesting.
pub const TIMBER: i64 = 200;
pub const ORE: i64 = 60;
pub const CHARCOAL: i64 = 30;
/// How far one belt reaches, and one length of rope.
pub const BELT_REACH: f64 = 15.0;
pub const ROPE_REACH: f64 = 15.0;
/// Seconds of cranking or pushing that one press gives. Holding the key keeps it up.
pub const HAND_TIME: f64 = 0.3;
pub const RAM_ARM: f64 = 0.88;
/// How far one rod reaches, and one driveshaft between two universal joints.
pub const ROD_REACH: f64 = 10.0;
pub const DRIVESHAFT_REACH: f64 = 8.0;
pub const GEAR_THICK: f32 = 0.2;
/// How fast every waterwheel turns, and the power it gives. See `Kind::needs`.
pub const WHEEL_RPM: f64 = 20.0;
pub const WHEEL_POWER: f64 = 100.0;
/// When a linkage pulls: with any of its rods pulled, all, none, or the other way each time.
pub const ANY: f64 = 1.0;
pub const ALL: f64 = 2.0;
pub const NONE: f64 = 3.0;
pub const FLIP: f64 = 4.0;
pub const SILK_COST: i64 = 6;
pub const IRON_COST: i64 = 5;

/// Cost of an Act 1 Camp Workbench machine kit as (timber, iron ingots).
pub fn kit_cost(kit: i64) -> Option<(i64, i64)> {
    match kit {
        1 => Some((6, 1)),
        2 => Some((8, 2)),
        3 => Some((8, 2)),
        4 => Some((10, 3)),
        5 => Some((6, 2)),
        _ => None,
    }
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct PartCost {
    pub timber: i64,
    pub flint: i64,
    pub rope: i64,
    pub fittings: i64,
    pub mechanisms: i64,
    pub frames: i64,
}

impl PartCost {
    pub fn add(self, other: PartCost) -> PartCost {
        PartCost {
            timber: self.timber + other.timber,
            flint: self.flint + other.flint,
            rope: self.rope + other.rope,
            fittings: self.fittings + other.fittings,
            mechanisms: self.mechanisms + other.mechanisms,
            frames: self.frames + other.frames,
        }
    }

    pub fn sub(self, other: PartCost) -> PartCost {
        PartCost {
            timber: self.timber - other.timber,
            flint: self.flint - other.flint,
            rope: self.rope - other.rope,
            fittings: self.fittings - other.fittings,
            mechanisms: self.mechanisms - other.mechanisms,
            frames: self.frames - other.frames,
        }
    }
}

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
    Pulley,
    Clutch,
    Sheave,
    Gear,
    Bevel,
    Shaft,
    Joint,
    Lever,
    Trip,
    Governor,
    Linkage,
    Timer,
    Torch,
    PostLantern,
    WorkLamp,
    Hopper,
    Chute,
    SlatBelt,
    Tipper,
    Workbench,
    Kiln,
    Anvil,
    Sawmill,
    TripHammer,
    /// Puts two goods together. See `joins`.
    JoiningBench,
    Ladder,
    Stairs,
    Guardrail,
    SlimePad,
    CampBell,
    SoupCauldron,
    Windmill,
    Pump,
    WaterPipe,
    SteamEngine,
    CamHammer,
    CrushingRollers,
    Bellows,
    BlastFurnace,
    RunicRelay,
    Rail,
    Cart,
    Dock,
    Hauler,
    /// Passes what comes to it on to one of two outlets.
    FlapGate,
}
use Kind::*;

/// Adjustable setting of a kind.
pub struct Setting {
    pub default: f64,
    pub min: f64,
    pub max: f64,
    pub step: f64,
}

/// The speeds a machine runs at, in turns a minute, and the power it takes for each of those.
pub struct Needs {
    pub min: f64,
    pub max: f64,
    pub per_rpm: f64,
}

impl Kind {
    #[rustfmt::skip]
    pub const ALL: [Kind; 56] = [
        Beam, Deck, Hinge, Ram, Winch, Wheel, Miner, Crusher, Smelter, Chest, Bin, Pulley, Clutch, Sheave,
        Gear, Bevel, Shaft, Joint, Lever, Trip, Governor, Linkage, Timer, Torch, PostLantern, WorkLamp,
        Hopper, Chute, SlatBelt, Tipper, Workbench, Kiln, Anvil, Sawmill, TripHammer, JoiningBench,
        Ladder, Stairs, Guardrail, SlimePad, CampBell, SoupCauldron,
        Windmill, Pump, WaterPipe, SteamEngine, CamHammer, CrushingRollers, Bellows, BlastFurnace,
        RunicRelay, Rail, Cart, Dock, Hauler, FlapGate,
    ];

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
            Pulley => "pulley",
            Clutch => "clutch",
            Sheave => "sheave",
            Gear => "gear",
            Bevel => "bevel",
            Shaft => "shaft",
            Joint => "joint",
            Lever => "lever",
            Trip => "trip",
            Governor => "governor",
            Linkage => "linkage",
            Timer => "timer",
            Torch => "torch",
            PostLantern => "post_lantern",
            WorkLamp => "work_lamp",
            Hopper => "hopper",
            Chute => "chute",
            SlatBelt => "slat_belt",
            Tipper => "tipper",
            Workbench => "workbench",
            Kiln => "kiln",
            Anvil => "anvil",
            Sawmill => "sawmill",
            TripHammer => "trip_hammer",
            JoiningBench => "joining_bench",
            Ladder => "ladder",
            Stairs => "stairs",
            Guardrail => "guardrail",
            SlimePad => "slime_pad",
            CampBell => "camp_bell",
            SoupCauldron => "soup_cauldron",
            Windmill => "windmill",
            Pump => "pump",
            WaterPipe => "water_pipe",
            SteamEngine => "steam_engine",
            CamHammer => "cam_hammer",
            CrushingRollers => "crushing_rollers",
            Bellows => "bellows",
            BlastFurnace => "blast_furnace",
            RunicRelay => "runic_relay",
            Rail => "rail",
            Cart => "cart",
            Dock => "dock",
            Hauler => "hauler",
            FlapGate => "flap_gate",
        }
    }

    /// What players call it.
    pub fn title(self) -> &'static str {
        match self {
            Wheel => "waterwheel",
            Sheave => "rope pulley",
            FlapGate => "flap gate",
            Bevel => "bevel gear",
            Shaft => "driveshaft",
            Joint => "universal joint",
            Trip => "trip plate",
            Torch => "wall torch",
            PostLantern => "post lantern",
            WorkLamp => "hanging work-lamp",
            Chute => "gravity chute",
            SlatBelt => "powered slat belt",
            Tipper => "tipper coupler",
            Workbench => "field workbench",
            Kiln => "charcoal kiln",
            Anvil => "blacksmith anvil",
            Sawmill => "water sawmill",
            TripHammer => "trip-hammer forge",
            JoiningBench => "joining bench",
            Ladder => "wooden ladder",
            Stairs => "catwalk stairs",
            Guardrail => "wooden guardrail",
            SlimePad => "marsh-slime bounce pad",
            CampBell => "foreman's camp bell",
            SoupCauldron => "camp soup cauldron",
            Windmill => "canvas windmill",
            Pump => "water pump",
            WaterPipe => "copper water pipe",
            SteamEngine => "copper steam boiler",
            CamHammer => "cam-driven drop hammer",
            CrushingRollers => "twin crushing rollers",
            Bellows => "mechanical bellows",
            BlastFurnace => "blast furnace",
            RunicRelay => "runic relay",
            Cart => "mine cart",
            Dock => "docking clamp",
            _ => self.name(),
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
            Winch => vec3(0.6, 0.6, 0.9),
            Wheel => vec3(1.5, 1.5, 0.5),
            Miner | Crusher | Smelter => vec3(1.0, 1.0, 1.0),
            Chest => vec3(1.0, 0.8, 1.0),
            Bin => vec3(0.8, 0.8, 0.8),
            Pulley => vec3(0.5, 0.6, 0.3),
            Clutch => vec3(0.5, 0.6, 0.5),
            Sheave => vec3(0.3, 0.4, 0.3),
            Gear | Bevel => vec3(1.0, 1.0, GEAR_THICK),
            Shaft => vec3(2.0, 0.12, 0.12),
            Joint => vec3(0.3, 0.3, 0.3),
            Lever => vec3(0.3, 0.7, 0.3),
            Trip => vec3(0.5, 0.12, 0.5),
            Governor => vec3(0.3, 0.5, 0.5),
            Linkage => vec3(0.5, 0.4, 0.25),
            Timer => vec3(0.3, 0.6, 0.3),
            Torch => vec3(0.3, 0.7, 0.3),
            PostLantern => vec3(0.5, 1.4, 0.5),
            WorkLamp => vec3(0.4, 0.7, 0.4),
            Hopper => vec3(0.9, 0.8, 0.9),
            Chute => vec3(2.0, 0.35, 0.6),
            SlatBelt => vec3(3.0, 0.35, 0.7),
            Tipper => vec3(0.9, 0.7, 0.9),
            Workbench => vec3(1.6, 0.95, 0.9),
            Kiln => vec3(1.2, 1.3, 1.2),
            Anvil => vec3(1.0, 0.9, 0.7),
            Sawmill => vec3(1.6, 1.1, 1.2),
            TripHammer => vec3(1.4, 1.3, 1.0),
            JoiningBench => vec3(1.8, 1.3, 1.0),
            Ladder => vec3(0.75, 2.5, 0.22),
            Stairs => vec3(1.4, 1.5, 2.0),
            Guardrail => vec3(2.0, 0.95, 0.16),
            SlimePad => vec3(1.6, 0.30, 1.6),
            CampBell => vec3(0.9, 1.8, 0.9),
            SoupCauldron => vec3(1.1, 1.1, 1.1),
            Windmill => vec3(1.6, 2.8, 1.6),
            Pump => vec3(1.0, 1.1, 1.0),
            WaterPipe => vec3(2.0, 0.36, 0.36),
            SteamEngine => vec3(1.6, 1.5, 1.2),
            CamHammer => vec3(1.4, 1.5, 1.2),
            CrushingRollers => vec3(1.3, 1.1, 1.2),
            Bellows => vec3(1.1, 0.95, 0.9),
            BlastFurnace => vec3(1.5, 1.9, 1.5),
            RunicRelay => vec3(0.6, 0.9, 0.6),
            Rail => vec3(0.6, 0.2, 0.6),
            Cart => vec3(1.6, 0.6, 1.1),
            Dock => vec3(0.5, 0.8, 0.4),
            Hauler => vec3(2.8, 0.7, 1.5),
            FlapGate => vec3(0.9, 0.8, 0.7),
        }
    }

    /// The size of one cut to this length and width, for the kinds that can be.
    pub fn cut(self, len: f64, wid: f64) -> Vec3 {
        let size = self.size();
        match self {
            Beam | Shaft | Chute | SlatBelt | Guardrail | WaterPipe => vec3(len as f32, size.y, size.z),
            Ladder => vec3(size.x, len as f32, size.z),
            Gear | Bevel => vec3(len as f32, len as f32, size.z),
            Deck => vec3(len as f32, size.y, wid as f32),
            _ => size,
        }
    }

    /// The shortest and longest it can be cut. For a gear this is how wide it is.
    pub fn lengths(self) -> Option<(f64, f64)> {
        match self {
            Beam | Deck | Shaft => Some((0.5, 8.0)),
            Ladder => Some((1.0, 8.0)),
            Guardrail | WaterPipe => Some((0.5, 6.0)),
            Chute => Some((0.5, 6.0)),
            SlatBelt => Some((1.0, 8.0)),
            Gear | Bevel => Some((0.5, 2.0)),
            _ => None,
        }
    }

    /// Timber for one of this length and width in free-build sandbox mode.
    pub fn cost(self, len: f64, wid: f64) -> i64 {
        match self {
            Beam | Shaft | Guardrail => (len / 3.0).ceil() as i64,
            Ladder => (len / 2.5).ceil() as i64,
            Stairs => 2,
            SlimePad | Rail => 1,
            CampBell | SoupCauldron | Pump | Bellows | RunicRelay | Cart | Dock => 2,
            WaterPipe => (len / 2.0).ceil() as i64,
            CrushingRollers => 3,
            Windmill | SteamEngine | CamHammer | BlastFurnace => 4,
            Chute | SlatBelt => (len / 2.0).ceil() as i64,
            Gear | Bevel => len.ceil() as i64,
            Deck => (len * wid / 2.0).ceil() as i64,
            Torch | PostLantern | WorkLamp | Hopper | Tipper | FlapGate => 1,
            Workbench => 3,
            Kiln | Anvil => 2,
            Sawmill | TripHammer | JoiningBench => 4,
            _ => 0,
        }
    }

    /// Full Campaign construction cost (100% refunded on removal).
    pub fn campaign_cost(self, len: f64, wid: f64) -> PartCost {
        match self {
            Beam | Deck | Chute => PartCost { timber: self.cost(len, wid), ..PartCost::default() },
            Torch => PartCost { timber: 1, ..PartCost::default() },
            PostLantern => PartCost { timber: 1, flint: 1, ..PartCost::default() },
            WorkLamp => PartCost { timber: 1, fittings: 1, ..PartCost::default() },
            Chest => PartCost { timber: 2, ..PartCost::default() },
            Bin | Hopper | FlapGate => PartCost { timber: 1, rope: 1, ..PartCost::default() },
            Workbench => PartCost { timber: 3, flint: 2, rope: 1, ..PartCost::default() },
            Kiln => PartCost { timber: 2, flint: 4, ..PartCost::default() },
            Crusher => PartCost { timber: 3, flint: 4, rope: 1, ..PartCost::default() },
            Smelter => PartCost { timber: 2, flint: 6, ..PartCost::default() },
            Anvil => PartCost { timber: 2, flint: 4, ..PartCost::default() },
            Hinge | Lever | Trip | Tipper => PartCost { timber: 1, fittings: 1, ..PartCost::default() },
            Pulley | Sheave => PartCost { timber: 1, rope: 1, fittings: 1, ..PartCost::default() },
            Wheel => PartCost { timber: 4, fittings: 2, ..PartCost::default() },
            Gear | Bevel | Shaft => {
                PartCost { timber: self.cost(len, wid).max(1), fittings: 1, ..PartCost::default() }
            }
            SlatBelt => {
                PartCost { timber: self.cost(len, wid).max(1), rope: 1, fittings: 1, ..PartCost::default() }
            }
            Clutch | Winch => PartCost { timber: 2, rope: 1, fittings: 1, mechanisms: 1, ..PartCost::default() },
            Ram => PartCost { timber: 1, fittings: 2, mechanisms: 1, ..PartCost::default() },
            Joint => PartCost { fittings: 1, mechanisms: 1, ..PartCost::default() },
            Governor | Linkage | Timer => {
                PartCost { timber: 1, fittings: 1, mechanisms: 1, ..PartCost::default() }
            }
            Miner => PartCost { timber: 3, fittings: 2, mechanisms: 2, ..PartCost::default() },
            Sawmill => PartCost { timber: 4, fittings: 2, mechanisms: 1, ..PartCost::default() },
            TripHammer => PartCost { timber: 4, flint: 4, fittings: 2, mechanisms: 2, ..PartCost::default() },
            JoiningBench => PartCost { timber: 5, fittings: 3, mechanisms: 1, ..PartCost::default() },
            Ladder => PartCost { timber: self.cost(len, wid).max(1), rope: 1, ..PartCost::default() },
            Stairs => PartCost { timber: 2, ..PartCost::default() },
            Guardrail => PartCost { timber: self.cost(len, wid).max(1), ..PartCost::default() },
            SlimePad => PartCost { timber: 1, rope: 1, ..PartCost::default() },
            CampBell => PartCost { timber: 2, fittings: 1, ..PartCost::default() },
            SoupCauldron => PartCost { timber: 2, flint: 3, fittings: 1, ..PartCost::default() },
            Windmill => PartCost { timber: 4, rope: 2, fittings: 1, ..PartCost::default() },
            Pump => PartCost { timber: 2, fittings: 2, mechanisms: 1, ..PartCost::default() },
            WaterPipe => PartCost {
                timber: 1,
                fittings: (len / 2.0).ceil() as i64,
                ..PartCost::default()
            },
            SteamEngine => {
                PartCost { timber: 2, flint: 4, fittings: 3, mechanisms: 2, ..PartCost::default() }
            }
            CamHammer => {
                PartCost { timber: 3, flint: 4, fittings: 3, mechanisms: 2, ..PartCost::default() }
            }
            CrushingRollers => {
                PartCost { timber: 2, fittings: 3, mechanisms: 2, ..PartCost::default() }
            }
            Bellows => PartCost { timber: 2, rope: 1, fittings: 1, mechanisms: 1, ..PartCost::default() },
            BlastFurnace => {
                PartCost { timber: 2, flint: 8, fittings: 3, mechanisms: 1, ..PartCost::default() }
            }
            RunicRelay => {
                PartCost { timber: 1, fittings: 1, mechanisms: 1, ..PartCost::default() }
            }
            Rail => PartCost { timber: 1, fittings: 1, ..PartCost::default() },
            Hauler => PartCost { timber: 2, frames: 2, mechanisms: 1, ..PartCost::default() },
            Cart => PartCost { timber: 1, frames: 1, ..PartCost::default() },
            Dock => PartCost { timber: 2, fittings: 2, ..PartCost::default() },
        }
    }

    /// Which Act 1 reverse-engineering kit unlocks this part (0 = starter).
    pub fn kit(self) -> i64 {
        match self {
            Beam | Deck | Hinge | Crusher | Smelter | Chest | Bin | Torch | PostLantern | WorkLamp | Hopper
            | Chute | Workbench | Kiln | Anvil | Ladder | Stairs | Guardrail | SlimePad | CampBell
            | SoupCauldron | FlapGate => 0,
            Wheel | Pulley | Clutch | SlatBelt | Sawmill | Windmill => 1,
            Winch | Sheave | Ram | Tipper | Pump | WaterPipe | SteamEngine | Rail | Cart | Dock
            | Hauler => 2,
            Gear | Bevel | Shaft | Joint | TripHammer | JoiningBench | CamHammer | CrushingRollers | Bellows
            | BlastFurnace => 3,
            Miner => 4,
            Lever | Trip | Governor | Linkage | Timer | RunicRelay => 5,
        }
    }

    pub fn setting(self) -> Option<Setting> {
        let (default, min, max, step) = match self {
            Winch => (12.0, 0.5, 14.0, 0.5),
            Ram => (0.88, 0.22, 1.54, 0.11),
            Bin => (4.0, 1.0, 6.0, 1.0),
            Hopper => (6.0, 2.0, 12.0, 2.0),
            Chest => (30.0, 5.0, 60.0, 5.0),
            Governor => (1.0, 0.25, 8.0, 0.25),
            Linkage => (ANY, ANY, FLIP, 1.0),
            Timer => (3.0, 1.0, 60.0, 1.0),
            Dock => (5.0, 1.0, 60.0, 1.0),
            RunicRelay => (1.0, 1.0, 8.0, 1.0),
            // See `flap`. From `SORT` up there is one for each cargo.
            FlapGate => {
                (crate::flap::SHARE, crate::flap::SHARE, (crate::flap::SORT + crate::goods::LAST) as f64, 1.0)
            }
            _ => return None,
        };
        Some(Setting { default, min, max, step })
    }

    /// Which machines this one may pass material to.
    pub fn feeds(self) -> &'static [Kind] {
        match self {
            Miner => &[
                Crusher,
                CamHammer,
                CrushingRollers,
                Bin,
                Hopper,
                Chute,
                SlatBelt,
                FlapGate,
                // What needs no crushing. See `World::miner_feeds`.
                Smelter,
                BlastFurnace,
                SteamEngine,
                Chest,
            ],
            Bin => &[
                Crusher,
                CamHammer,
                CrushingRollers,
                Smelter,
                BlastFurnace,
                Chest,
                Bin,
                Hopper,
                Chute,
                SlatBelt,
                Tipper,
                TripHammer,
                Kiln,
                Sawmill,
                JoiningBench,
                SteamEngine,
                FlapGate,
            ],
            Crusher | CamHammer | CrushingRollers => {
                &[Smelter, BlastFurnace, Bin, Hopper, Chute, SlatBelt, FlapGate]
            }
            Smelter | BlastFurnace => {
                &[Chest, Bin, Hopper, Chute, SlatBelt, TripHammer, BlastFurnace, FlapGate]
            }
            Hopper | Chute | SlatBelt | Tipper | FlapGate => &[
                Crusher,
                CamHammer,
                CrushingRollers,
                Smelter,
                BlastFurnace,
                Chest,
                Bin,
                Hopper,
                Chute,
                SlatBelt,
                TripHammer,
                Kiln,
                Sawmill,
                JoiningBench,
                SteamEngine,
                FlapGate,
            ],
            Kiln => &[Smelter, BlastFurnace, SteamEngine, Chest, Bin, Hopper, Chute, SlatBelt, FlapGate],
            Sawmill => &[Kiln, JoiningBench, Chest, Bin, Hopper, Chute, SlatBelt, FlapGate],
            TripHammer => &[JoiningBench, Chest, Bin, Hopper, Chute, SlatBelt, FlapGate],
            JoiningBench => &[Chest, Bin, Hopper, Chute, SlatBelt, FlapGate],
            _ => &[],
        }
    }

    pub fn is_prime_mover(self) -> bool {
        matches!(self, Wheel | Windmill | SteamEngine)
    }

    /// These move other parts. A rail moves the cart that starts on it,
    /// and a hauler itself.
    pub fn drives(self) -> bool {
        matches!(self, Winch | Hinge | Ram | Rail | Hauler)
    }

    /// Machines with moving jaws, drums or doors that a creature can wedge itself into.
    pub fn can_wedge(self) -> bool {
        matches!(
            self,
            Winch
                | Hinge
                | Ram
                | Miner
                | Crusher
                | Smelter
                | Sawmill
                | TripHammer
                | JoiningBench
                | CamHammer
                | CrushingRollers
                | BlastFurnace
        )
    }

    /// These pass turning on, over belts.
    pub fn gives_power(self) -> bool {
        matches!(self, Wheel | Windmill | SteamEngine | Pulley | Clutch | Shaft)
    }

    /// These can be turned by a belt. Two prime movers joined by one share their strength.
    pub fn takes_power(self) -> bool {
        matches!(
            self,
            Wheel
                | Windmill
                | SteamEngine
                | Winch
                | Ram
                | Hinge
                | Miner
                | Crusher
                | Smelter
                | Pulley
                | Clutch
                | Shaft
                | SlatBelt
                | Sawmill
                | TripHammer
                | JoiningBench
                | Kiln
                | Pump
                | CamHammer
                | CrushingRollers
                | Bellows
                | BlastFurnace
        )
    }

    /// These do nothing without one, so they get it as they are placed.
    pub fn wants_power(self) -> bool {
        matches!(
            self,
            Winch
                | Ram
                | Miner
                | Crusher
                | Pulley
                | Clutch
                | SlatBelt
                | Sawmill
                | TripHammer
                | JoiningBench
                | Pump
                | CamHammer
                | CrushingRollers
                | Bellows
        )
    }

    /// The line it turns about, before it is turned itself. Two of these in line turn together.
    pub fn axle(self) -> Option<Vec3> {
        match self {
            Shaft | Joint | Pulley | Clutch | Governor => Some(Vec3::RIGHT),
            Gear | Bevel | Wheel | Windmill | SteamEngine | Winch | Hinge => Some(Vec3::BACK),
            _ => None,
        }
    }

    /// The end of a shaft drives these from any side.
    pub fn has_socket(self) -> bool {
        matches!(
            self,
            Miner
                | Crusher
                | Smelter
                | Ram
                | SlatBelt
                | Sawmill
                | TripHammer
                | JoiningBench
                | Pump
                | CamHammer
                | CrushingRollers
                | Bellows
                | BlastFurnace
        )
    }

    /// These do nothing but pass turning on, so nothing swings or lifts them unless asked to.
    pub fn is_gearing(self) -> bool {
        matches!(self, Gear | Bevel | Shaft | Joint | Governor)
    }

    /// How many teeth a gear this wide has. Any two gears have teeth of the same size.
    pub fn teeth(self, len: f64) -> f64 {
        (len * 16.0).round()
    }

    /// What a machine needs to run. Nothing else takes any power.
    pub fn needs(self) -> Option<Needs> {
        let (min, max, per_rpm) = match self {
            Miner | Crusher | Sawmill | JoiningBench => (10.0, 40.0, 1.0),
            TripHammer => (10.0, 40.0, 1.5),
            CamHammer => (5.0, 25.0, 1.8),
            CrushingRollers => (20.0, 60.0, 1.0),
            Pump => (8.0, 50.0, 0.5),
            Bellows => (8.0, 50.0, 0.6),
            Winch => (5.0, 60.0, 1.0),
            Ram | Hinge | Smelter | BlastFurnace | Kiln => (10.0, 40.0, 0.5),
            SlatBelt => (8.0, 50.0, 0.5),
            _ => return None,
        };
        Some(Needs { min, max, per_rpm })
    }

    /// These can pull a rod.
    pub fn pulls(self) -> bool {
        matches!(self, Lever | Trip | Governor | Linkage | Timer | RunicRelay | Bin | Hopper | Chest)
    }

    /// A rod can work these.
    pub fn is_pulled(self) -> bool {
        matches!(self, Linkage | Timer | RunicRelay | Clutch | Winch | Ram | Hinge | FlapGate)
    }

    /// These can also move a hinge.
    pub fn is_motor(self) -> bool {
        matches!(self, Winch | Ram)
    }

    /// A winch on one of these works it, rather than lifting it.
    pub fn takes_motor(self) -> bool {
        matches!(self, Hinge | Rail)
    }
}

/// Where something stands when turned `yaw` degrees and, if `up`, tipped on its end.
/// A hinge on its end swings like a door, and a gear lies flat.
pub fn stand(kind: Kind, at: Vec3, yaw: i64, up: bool) -> Pose {
    let over = if matches!(kind, Hinge | Gear | Bevel) { Vec3::RIGHT } else { Vec3::BACK };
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
    /// The part this feeds or moves, or that its rope goes over next, or 0.
    pub to: Id,
    /// The second outlet of a flap gate, or 0.
    pub alt: Id,
    /// The part whose belt turns this one, or 0.
    pub from: Id,
    /// What pulls on this by a rod.
    pub rods: Vec<Id>,
    pub set: f64,
    pub silk: bool,
    /// In-place retrofit tier (e.g. 0 = base/leaky, 1 = caulked/iron-strapped, 2 = steel/runic).
    pub tier: i64,
}

impl Part {
    pub fn size(&self) -> Vec3 {
        self.kind.cut(self.len, self.wid)
    }

    /// Oak without iron straps, which a heavy creature can knock loose.
    pub fn is_plain_oak(&self) -> bool {
        self.tier == 0 && matches!(self.kind, Beam | Deck | Stairs | Guardrail | Ladder)
    }

    pub fn cost(&self) -> i64 {
        self.kind.cost(self.len, self.wid)
    }

    pub fn campaign_cost(&self) -> PartCost {
        self.kind.campaign_cost(self.len, self.wid)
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
    /// Kind of item carried by a bin or logistics part, as `goods` lists them: 0 is raw ore.
    pub cargo: i64,
    /// The kind of each item that a belt, chute or flap gate carries, next to leave first.
    pub line: Vec<i64>,
    /// Charcoal, coal and limestone that a furnace keeps beside its ore.
    pub hold: [i64; 3],
    /// Seconds into the current job.
    pub job: f64,
    pub wait: f64,
    /// How far each item has travelled along the outgoing belt, front item first.
    pub belt: Vec<f64>,
    /// How far a winch, ram or hinge has moved, 0 to 1, and where it is heading.
    /// A hinge that swings freely may go past either end.
    /// A clutch is let out while its goal is 1. A lever, linkage and so on is pulled.
    pub progress: f64,
    pub goal: i64,
    pub cycles: i64,
    /// Everything it has ever made, or been brought by a belt if it only carries things.
    pub made: i64,
    /// Seconds for which someone is still cranking or pushing it.
    pub hand: f64,
    /// A hinge is locked until it is set free. Then how fast it swings, in radians a second.
    pub free: bool,
    pub speed: f64,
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
            Blocker::Part(kind) => kind.title(),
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
    /// Turning this many times as fast as a waterwheel, backwards if negative.
    Turning(f64),
    /// A machine turned at this many turns a minute, and the least or most it runs at.
    TooSlow {
        rpm: f64,
        min: f64,
    },
    TooFast {
        rpm: f64,
        max: f64,
    },
    /// A waterwheel, the power that everything on it needs, and what it and those with it give.
    Driving {
        rpm: f64,
        needs: f64,
        gives: f64,
    },
    Overloaded {
        load: i64,
        capacity: i64,
    },
    Jammed(Blocker),
    Resting(Blocker),
    Ingots(i64),
    Holding {
        ore: i64,
        room: i64,
        cargo: i64,
    },
    NoRoute(NoRoute),
    /// Text from a save, kept until the machine next runs.
    Saved(Arc<str>),
}

/// What a machine says while a creature's leavings hold it.
pub const GRUB_JAM: &str = "jammed by a creature, press E to free it";

/// Rounded as players see it.
fn neat(number: f64) -> f64 {
    (number.abs() * 10.0).round() / 10.0
}

impl Status {
    /// One of the four canonical machine states (Decision 002 §4):
    /// `Idle`, `Powered`, `Stalled`, or `Blocked`.
    pub fn canonical(&self) -> &'static str {
        match self {
            Status::Overloaded { .. } | Status::TooSlow { .. } | Status::TooFast { .. } => "Stalled",
            Status::Driving { needs, gives, .. } if *needs > *gives => "Stalled",
            Status::Says(s) if s.starts_with("stuck") => "Stalled",
            Status::Jammed(_) | Status::NoRoute(_) => "Blocked",
            Status::Says(
                "output full"
                | "full"
                | "out of charcoal"
                | "ground dug away"
                | GRUB_JAM
                | "seam empty"
                | "no ore here"
                | "leads nowhere"
                | "that outlet leads nowhere"
                | "full — the next item has nowhere to go"
                | "no wind underground"
                | "low water pressure"
                | "dry — connect to water pump"
                | "out of coal or limestone"
                | "needs powered bellows",
            ) => "Blocked",
            Status::Saved(s)
                if s.starts_with("overloaded")
                    || s.starts_with("too heavy")
                    || s.starts_with("too slow")
                    || s.starts_with("too fast")
                    || s.starts_with("stuck") =>
            {
                "Stalled"
            }
            Status::Saved(s)
                if s.starts_with("jammed")
                    || s.starts_with("belt ")
                    || matches!(
                        s.as_ref(),
                        "output full"
                            | "full"
                            | "out of charcoal"
                            | "ground dug away"
                            | "seam empty"
                            | "no ore here"
                            | "out of reach"
                    ) =>
            {
                "Blocked"
            }
            Status::Turning(_) | Status::Driving { .. } => "Powered",
            Status::Says(
                "moving"
                | "swinging"
                | "being pushed"
                | "mining"
                | "crushing"
                | "crushing (by hand)"
                | "smelting"
                | "baking charcoal"
                | "sawing planks"
                | "forging fittings"
                | "forging mechanism"
                | "joining"
                | "bubbling hot soup"
                | "pumping water"
                | "pressurized (slime-caulked)"
                | "pressurized (leak-free)"
                | "leaking joint — E with slime to caulk"
                | "blowing forced draft"
                | "hammer-crushing"
                | "roller-crushing"
                | "blast-smelting iron (2x)"
                | "smelting steel"
                | "turning"
                | "carrying"
                | "pulled"
                | "holding"
                | "docked"
                | "rolling",
            ) => "Powered",
            Status::Saved(s) if s.starts_with("turning") || s.contains("rpm") => "Powered",
            _ => "Idle",
        }
    }
}

impl fmt::Display for Status {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match self {
            Status::Blank => Ok(()),
            Status::Says(text) => f.write_str(text),
            Status::Turning(speed) => {
                let back = if *speed < 0.0 { " backwards" } else { "" };
                write!(f, "turning{back} at {} rpm", neat(speed * WHEEL_RPM))
            }
            Status::TooSlow { rpm, min } => write!(f, "too slow, {} of at least {min} rpm", neat(*rpm)),
            Status::TooFast { rpm, max } => write!(f, "too fast, {} of at most {max} rpm", neat(*rpm)),
            Status::Driving { rpm, needs, gives } => {
                let (rpm, needs) = (neat(*rpm), neat(*needs));
                if needs > *gives {
                    write!(f, "overloaded, {rpm} rpm, needs {needs} of {gives} power")
                } else {
                    write!(f, "{rpm} rpm, {needs} of {gives} power used")
                }
            }
            Status::Overloaded { load, capacity } => write!(f, "too heavy, {load} of at most {capacity}"),
            Status::Jammed(what) => write!(f, "jammed by {what}"),
            Status::Resting(what) => write!(f, "resting on {what}"),
            Status::Ingots(count) => write!(f, "{count} ingots"),
            Status::Holding { ore, room, cargo } => {
                let what = crate::goods::plural(*cargo);
                write!(f, "{ore}/{room} {what}")
            }
            Status::NoRoute(why) => why.fmt(f),
            Status::Saved(text) => f.write_str(text),
        }
    }
}
