//! What each machine did in the last minute: how much it made, and what kept it from making more.
//! It only watches. Nothing here changes the factory, and none of it is saved.
//! Guests in a co-op game watch what the host sends them in the same way.
use crate::parts::{Id, Kind, State, Status};
use crate::recipes;
use crate::world::{Machine, World};
use std::collections::{HashMap, VecDeque};

/// Seconds between looks, and how many looks make a minute.
const LOOK: f64 = 0.25;
const LOOKS: usize = 240;

/// What a machine was doing at one look.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Doing {
    Working,
    /// Waiting for ore, iron or fuel.
    Starved,
    /// Has nowhere to put what it made.
    Blocked,
    /// Turns too slowly, too fast or not at all.
    Unpowered,
    /// Will not run until somebody mends or moves it.
    Broken,
}

impl Doing {
    pub const ALL: [Doing; 5] =
        [Doing::Working, Doing::Starved, Doing::Blocked, Doing::Unpowered, Doing::Broken];

    pub fn name(self) -> &'static str {
        match self {
            Doing::Working => "working",
            Doing::Starved => "starved",
            Doing::Blocked => "blocked",
            Doing::Unpowered => "unpowered",
            Doing::Broken => "broken",
        }
    }

    pub fn of(status: &Status) -> Doing {
        match status {
            Status::TooSlow { .. } | Status::TooFast { .. } => Doing::Unpowered,
            Status::NoRoute(_) => Doing::Blocked,
            Status::Says(text) => Doing::from_words(text),
            Status::Saved(text) => Doing::from_words(text),
            _ => Doing::Working,
        }
    }

    /// Guests only get the wording, so this has to know it.
    fn from_words(text: &str) -> Doing {
        const UNPOWERED: [&str; 7] =
            ["no belt", "no power", "conveyor is not turning", "needs powered bellows", "stuck", "too slow", "too fast"];
        const BLOCKED: [&str; 6] =
            ["output full", "full", "belt ", "out of reach", "leads nowhere", "that outlet"];
        const STARVED: [&str; 4] = ["waiting for", "seam empty", "out of c", "empty"];
        const BROKEN: [&str; 4] = ["ground dug away", "no ore here", "jammed", crate::lumber::NO_ROOM];
        let starts = |with: &[&str]| with.iter().any(|with| text.starts_with(with));
        if starts(&UNPOWERED) {
            Doing::Unpowered
        } else if starts(&BLOCKED) {
            Doing::Blocked
        } else if starts(&STARVED) {
            Doing::Starved
        } else if starts(&BROKEN) || text == crate::parts::GRUB_JAM {
            Doing::Broken
        } else {
            Doing::Working
        }
    }
}

/// The last minute of one machine, oldest look first.
#[derive(Clone, Debug)]
pub(crate) struct Meter {
    made: i64,
    looks: VecDeque<(i64, Doing)>,
}

/// What a machine did lately.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Report {
    /// How long it has been watched, 60 seconds at most.
    pub seconds: f64,
    /// Items made, or passed on by a part that only carries them.
    pub made: i64,
    /// The most it could make in a minute at the speed it turns now. Nothing for parts that only carry.
    pub best: Option<f64>,
    /// Seconds spent on each of `Doing::ALL`.
    pub spent: [f64; 5],
    /// True if it makes things. Otherwise it only holds or carries them.
    pub makes: bool,
    pub doing: Option<Doing>,
}

/// How many items one job makes.
pub(crate) fn batch(kind: Kind, state: &State) -> i64 {
    match kind {
        Kind::Kiln | Kind::Sawmill => 2,
        Kind::LumberCamp => crate::lumber::TREE,
        Kind::TripHammer => if state.goal == 0 { 3 } else { 1 },
        Kind::BlastFurnace => if state.goal == 1 { 2 } else { 1 },
        _ => recipes::machine_recipe(kind).map_or(1, |recipe| recipe.output_count),
    }
}

fn makes(kind: Kind) -> bool {
    matches!(
        kind,
        Kind::Miner | Kind::Kiln | Kind::Sawmill | Kind::TripHammer | Kind::BlastFurnace | Kind::LumberCamp
    ) || recipes::machine_recipe(kind).is_some()
}

pub(crate) fn carries(kind: Kind) -> bool {
    matches!(kind, Kind::Bin | Kind::Hopper | Kind::Chute | Kind::SlatBelt | Kind::Tipper | Kind::Chest | Kind::FlapGate)
}

impl World {
    /// Looks at every machine now and then. Call it each frame, whether or not this copy of the game
    /// runs the factory itself.
    pub fn watch(&mut self, delta: f64) {
        self.since_look += delta;
        if self.since_look < LOOK {
            return;
        }
        self.since_look = (self.since_look - LOOK).min(LOOK);
        let mut old = std::mem::take(&mut self.meters);
        let mut meters = HashMap::with_capacity(old.len());
        for Machine { id, part, state } in &self.save.machines {
            if !makes(part.kind) && !carries(part.kind) {
                continue;
            }
            // A lower count means another game was loaded, or the test was reset.
            let meter = old.remove(id).filter(|meter| meter.made <= state.made);
            let mut meter = meter.unwrap_or_else(|| Meter { made: state.made, looks: VecDeque::new() });
            if meter.looks.len() == LOOKS {
                meter.looks.pop_front();
            }
            meter.looks.push_back((state.made - meter.made, Doing::of(&state.status)));
            meter.made = state.made;
            meters.insert(*id, meter);
        }
        self.meters = meters;
    }

    /// What a machine did in the last minute. Nothing for parts that neither make nor carry anything.
    pub fn report(&self, id: Id) -> Option<Report> {
        let at = self.find(id)?;
        let meter = self.meters.get(&id)?;
        let kind = self.part_at(at).kind;
        let mut report = Report { makes: makes(kind), best: self.best_rate(at), ..Report::default() };
        for &(made, doing) in &meter.looks {
            report.made += made;
            report.spent[doing as usize] += LOOK;
            report.seconds += LOOK;
        }
        report.doing = meter.looks.back().map(|look| look.1);
        Some(report)
    }

    /// Items a minute if it never had to wait, at the speed it turns now.
    fn best_rate(&self, at: usize) -> Option<f64> {
        let kind = self.part_at(at).kind;
        let turns = self.runs_at(at).abs();
        let (seconds, speed) = match kind {
            Kind::Miner => {
                let seam = self.layout.seam_at(self.wiring.nodes[at].pose.origin);
                (5.0, turns * seam.map_or(1.0, |seam| seam.pace))
            }
            Kind::Kiln => (8.0, 1.0),
            Kind::Sawmill => (5.0, turns),
            Kind::LumberCamp => (crate::lumber::FELLING, self.stand_share(at)),
            Kind::TripHammer => (6.0, turns),
            Kind::BlastFurnace if self.state_at(at).goal == 1 => (6.0, 1.0),
            Kind::BlastFurnace => (if self.has_bellows(at) { 5.0 } else { 10.0 }, 1.0),
            _ => {
                let recipe = recipes::machine_recipe(kind)?;
                (recipe.seconds, if recipe.rpm_scaled { turns } else { 1.0 })
            }
        };
        Some(60.0 / seconds * speed * batch(kind, self.state_at(at)) as f64)
    }
}
