//! Random play: long seeded runs of building, removing, crafting, gathering, digging, undo, redo
//! and restoring, with the rules that must hold after every step. A failure prints its seed and
//! every command up to it, so that it can be played again.
use factory_land::Tool;
use factory_rules::{
    Command, Place, World,
    layout::{Layout, Site},
    maths::{Vec3, vec3},
    parts::{Id, Kind, ORE},
    recipes::CRAFT_RECIPES,
};
use std::collections::BTreeSet;

const HERE: Vec3 = Vec3 { x: 0.0, y: 0.0, z: 0.0 };
const STEPS: usize = 300;

/// SplitMix64.
struct Random(u64);

impl Random {
    fn below(&mut self, limit: i64) -> i64 {
        self.0 = self.0.wrapping_add(0x9e37_79b9_7f4a_7c15);
        let mut x = self.0;
        x = (x ^ (x >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
        x = (x ^ (x >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
        ((x ^ (x >> 31)) % limit as u64) as i64
    }

    fn pick<T: Clone>(&mut self, of: &[T]) -> T {
        of[self.below(of.len() as i64) as usize].clone()
    }
}

/// What has been done so far. It is printed if anything panics.
struct Replay {
    seed: u64,
    log: Vec<String>,
}

impl Drop for Replay {
    fn drop(&mut self) {
        if std::thread::panicking() {
            eprintln!("seed {} failed after:\n{}", self.seed, self.log.join("\n"));
        }
    }
}

fn layout() -> Layout {
    Layout {
        spacing: 200.0,
        sites: vec![Site { name: "quarry".into(), origin: HERE, solids: Vec::new() }],
        land: vec![factory_land::Block {
            at: [0.0, -10.0, 0.0],
            half: [36.0, 10.0, 36.0],
            kind: 0,
            rough: 1.0,
            round: 0.2,
            wander: 0.0,
        }],
        ore_site: 0,
        ore_from: [-1.0, -1.0],
        ore_to: [1.0, 1.0],
        webs: 12,
        ..Layout::default()
    }
}

fn place(kind: Kind, at: Vec3) -> Command {
    Command::Place(Place { kind, at, yaw: 0, up: false, len: None, wid: None, on: 0 })
}

/// A campaign with plenty of materials, and a chest with ingots in it for crafting to draw on.
fn start() -> World {
    let mut world = World::new(layout());
    world.execute(Command::StartCampaign).unwrap();
    let mut s = world.save().stock.clone();
    (s.wood, s.sticks, s.flint, s.fiber, s.pitch, s.rope, s.canvas) = (300, 30, 60, 30, 20, 30, 10);
    (s.fittings, s.mechanisms, s.frames, s.slime, s.clay, s.charcoal, s.rock_oil) = (20, 10, 4, 5, 10, 10, 5);
    (s.copper_ore, s.copper, s.coal, s.limestone, s.silk, s.braided_cable) = (10, 10, 10, 10, 10, 2);
    (s.raw_crystal, s.crystal, s.silver_ore, s.silver) = (5, 3, 5, 3);
    (s.iron, s.steel, s.ore) = (8, 2, ORE - 2 * (8 + 2 + 4));
    (s.picked_up, s.crushed_alone, s.quarry_iron, s.orders_done) = (99, 99, 99, 14);
    (s.brass, s.brick) = (5, 5);
    world.set_stock(s);
    world.execute(place(Kind::Chest, vec3(10.0, 0.5, 10.0))).unwrap();
    let mut state = world.save().machines[0].state.clone();
    (state.input, state.cargo) = (4, 2);
    world.set_state(0, state);
    world.forget_history();
    world
}

/// A command that gets a history entry whenever it works.
fn action(random: &mut Random, world: &World) -> Command {
    use Kind::*;
    let ids: Vec<Id> = world.save().machines.iter().map(|m| m.id).collect();
    let id = if ids.is_empty() { 0 } else { random.pick(&ids) };
    let tree = random.below(3);
    let seg = 1 + random.below(3);
    match random.below(20) {
        0..=4 => {
            let kind = random.pick(&[Beam, Deck, Chest, Crusher, Torch, WaterPipe, Winch, Clutch, Cart, JoiningBench]);
            let (x, z) = (random.below(7) as f32 * 2.0 - 6.0, random.below(7) as f32 * 2.0 - 6.0);
            place(kind, vec3(x, random.pick(&[0.2, 0.5, 1.5]), z))
        }
        5 => Command::Remove(vec![id]),
        6 => Command::Remove(vec![id, ids.first().copied().unwrap_or(0)]),
        7 => Command::Retrofit(id),
        8 => Command::Feed(ids.iter().copied().find(|&id| is(world, id, WaterPipe)).unwrap_or(0)),
        9..=11 => Command::Craft {
            recipe: random.pick(CRAFT_RECIPES).id.into(),
            near_workbench: true,
            near_anvil: true,
            at: Some(HERE),
        },
        12 => Command::Gather { scrap: random.below(40), kind: random.below(12), at: HERE },
        13 => Command::MineVein,
        14 => Command::Harvest { web: random.below(12) },
        15 => random.pick(&[Command::FellTree { tree }, Command::StrikeTree { tree, at: HERE }]),
        16 => random.pick(&[Command::ChopLog { tree, seg }, Command::StrikeLog { tree, seg, at: HERE }]),
        17 => Command::UnlockKit { kit: 1 + random.below(9) },
        _ => {
            let (x, z) = (random.below(13) as i32 - 6, random.below(13) as i32 - 6);
            let at = [x * 1000, -(random.below(3) as i32) * 500, z * 1000];
            Command::Dig(Tool::Carve { at, radius: 1000 + random.below(3) as i32 * 500 })
        }
    }
}

fn is(world: &World, id: Id, kind: Kind) -> bool {
    world.part(id).is_some_and(|part| part.kind == kind)
}

/// Everything, to show that nothing at all changed.
fn all(world: &World) -> String {
    format!("{:?} {}", world.save(), world.land().checksum())
}

/// What undo and redo must bring back exactly. Ids are never given out twice, and what a removed
/// machine held stays behind as salvage, so neither of those is here. Nor is `loose`,
/// which follows the ground as it is now: see the last test.
fn undoable(world: &World) -> String {
    let save = world.save();
    let mut stock = save.stock.clone();
    (stock.next, stock.salvage) = (0, 0);
    let mut parts: Vec<_> = save.machines.iter().map(|m| (m.id, &m.part)).collect();
    parts.sort_by_key(|(id, _)| *id);
    let found = (&save.webs, &save.scraps, &save.kits, &save.trees, &save.tree_logs, &save.tree_hits);
    format!("{stock:?}\n{parts:?}\n{found:?}\nland {}", world.land().checksum())
}

/// Runs one command, and checks what must be true after any command, whoever gave it.
fn run(world: &mut World, replay: &mut Replay, command: Command, actor: i64) -> bool {
    replay.log.push(format!("  actor {actor}: {command:?}"));
    let before = all(world);
    let result = world.execute_as(command, actor);
    if let Err(why) = &result {
        replay.log.push(format!("    refused: {why}"));
        assert_eq!(all(world), before, "a refused command changed something");
    }
    let stock = format!("{:?}", world.save().stock);
    assert!(!stock.contains(": -"), "less than nothing: {stock}");
    let left = world.components_left();
    let parts = [left.timber, left.flint, left.rope, left.fittings, left.mechanisms, left.frames];
    assert!(parts.iter().all(|&n| n >= 0), "more is built than there is material for: {left:?}");
    assert_eq!(world.iron_total(), ORE, "iron was made or lost");
    result.is_ok()
}

/// A restored save is the same save. Restoring in place keeps the history, which the run then goes
/// on to use. A world that only loads the save has none.
fn restore(world: &mut World, replay: &mut Replay) {
    replay.log.push("  save and restore".into());
    let (save, before) = (world.save().clone(), all(world));
    let mut loaded = World::new(layout());
    loaded.restore(save.clone());
    assert_eq!(format!("{:?}", loaded.save()), format!("{save:?}"));
    assert!(loaded.execute(Command::Undo).is_err() && loaded.execute(Command::Redo).is_err());
    assert!(!world.restore(save), "the parts are unchanged");
    assert_eq!(all(world), before, "restore changed something");
}

#[test]
fn one_player_can_always_undo_and_redo_exactly() {
    let mut worked = BTreeSet::new();
    for seed in 1..=12 {
        let (mut world, mut random) = (start(), Random(seed));
        let mut replay = Replay { seed, log: Vec::new() };
        // What it was before and after each action that can be undone, and redone.
        let (mut done, mut undone) = (Vec::<(String, String)>::new(), Vec::new());
        for _ in 0..STEPS {
            match random.below(20) {
                0..=3 => {
                    let ok = run(&mut world, &mut replay, Command::Undo, 1);
                    assert_eq!(ok, !done.is_empty(), "undo");
                    if let Some(step) = done.pop() {
                        assert_eq!(undoable(&world), step.0, "undo");
                        undone.push(step);
                    }
                }
                4..=6 => {
                    let ok = run(&mut world, &mut replay, Command::Redo, 1);
                    assert_eq!(ok, !undone.is_empty(), "redo");
                    if let Some(step) = undone.pop() {
                        assert_eq!(undoable(&world), step.1, "redo");
                        done.push(step);
                    }
                }
                7 => restore(&mut world, &mut replay),
                _ => {
                    let command = action(&mut random, &world);
                    let name = format!("{command:?}");
                    let before = undoable(&world);
                    if run(&mut world, &mut replay, command, 1) {
                        worked.insert(name.split([' ', '(']).next().unwrap().to_string());
                        done.push((before, undoable(&world)));
                        undone.clear();
                    }
                }
            }
        }
        while let Some(step) = done.pop() {
            assert!(run(&mut world, &mut replay, Command::Undo, 1), "undo everything");
            assert_eq!(undoable(&world), step.0, "undo everything");
        }
        assert!(!run(&mut world, &mut replay, Command::Undo, 1), "nothing is left");
    }
    // Every kind of action has to get through sometimes, or it isn't being tested.
    let expected = "ChopLog Craft Dig Feed FellTree Gather Harvest MineVein Place Remove Retrofit \
                    StrikeLog StrikeTree UnlockKit";
    assert_eq!(worked.into_iter().collect::<Vec<_>>().join(" "), {
        let mut names: Vec<_> = expected.split_whitespace().collect();
        names.sort();
        names.join(" ")
    });
}

#[test]
fn two_players_never_leave_less_than_nothing() {
    for seed in 101..=112 {
        let (mut world, mut random) = (start(), Random(seed));
        let mut replay = Replay { seed, log: Vec::new() };
        for _ in 0..STEPS {
            let actor = 1 + random.below(2);
            let command = match random.below(20) {
                0..=4 => Command::Undo,
                5..=8 => Command::Redo,
                9 => {
                    restore(&mut world, &mut replay);
                    continue;
                }
                _ => action(&mut random, &world),
            };
            run(&mut world, &mut replay, command, actor);
        }
    }
}

#[test]
fn undoing_the_removal_of_a_loose_part_leaves_it_loose() {
    let mut world = start();
    world.execute(place(Kind::Beam, vec3(5.0, 0.15, 8.0))).unwrap();
    let beam = world.last_id;
    world.execute(Command::Dig(Tool::Carve { at: [5000, -400, 8000], radius: 2000 })).unwrap();
    assert!(world.save().loose.contains(&beam));
    world.execute(Command::Remove(vec![beam])).unwrap();
    world.execute(Command::Undo).unwrap();
    assert!(world.save().loose.contains(&beam), "the beam came back standing on nothing");
}
