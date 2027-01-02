//! Ore seams that never run out, next to the scored pit that does.
use factory_land::Tool;
use factory_rules::{
    Command, Place, World,
    layout::{Block, Layout, Site},
    maths::{Vec3, vec3},
    parts::{Id, Kind, ORE, State},
    seams::Seam,
};

const TICK: f64 = 1.0 / 60.0;

/// Flat ground with its top at 0. The pit is in the middle, with an endless seam on each side.
fn world() -> World {
    let seam = |name: &str, x: f32, pace: f64| Seam {
        name: name.into(),
        from: vec3(x, -18.0, -8.0),
        to: vec3(x + 12.0, 1.5, 8.0),
        pace,
        cargo: 0,
    };
    World::new(Layout {
        sites: vec![Site { name: "quarry".into(), origin: Vec3::default(), solids: Vec::new() }],
        land: vec![Block { at: [0.0, -10.0, 0.0], half: [60.0, 10.0, 60.0], kind: 1, rough: 0.0, round: 0.1, wander: 0.0 }],
        ore_from: [-8.0, -9.6],
        ore_to: [8.0, 8.0],
        seams: vec![seam("lean", 20.0, 0.5), seam("rich", -32.0, 2.0)],
        ..Layout::default()
    })
}

fn place(world: &mut World, kind: Kind, x: f32, y: f32, z: f32) -> Id {
    let place = Place { kind, at: vec3(x, y, z), yaw: 0, up: false, len: None, wid: None, on: 0 };
    world.execute(Command::Place(place)).unwrap();
    // As if the player ran every belt at once.
    world.wire_up(world.last_id);
    world.last_id
}

fn state(world: &World, id: Id) -> State {
    world.save().machines.iter().find(|m| m.id == id).unwrap().state.clone()
}

fn run(world: &mut World, seconds: f64) {
    for _ in 0..(seconds / TICK).round() as i32 {
        world.step(TICK);
        assert_eq!(world.iron_total(), ORE);
    }
}

/// A miner with a wheel beside it, and nothing to pass its ore to. It holds 4.
fn mine(world: &mut World, x: f32) -> Id {
    let miner = place(world, Kind::Miner, x, 0.5, 2.0);
    place(world, Kind::Wheel, x + 3.0, 0.75, 2.0);
    miner
}

/// Seconds until a miner has dug this many.
fn time_to(world: &mut World, miner: Id, count: i64) -> f64 {
    for tick in 0..60 * 120 {
        if state(world, miner).output >= count {
            return f64::from(tick) * TICK;
        }
        run(world, TICK);
    }
    panic!("dug only {}", state(world, miner).output);
}

fn drain_the_pit(world: &mut World) {
    while world.save().stock.ore > 0 {
        world.execute(Command::MineVeinAt { at: vec3(0.0, 0.0, 0.0) }).unwrap();
    }
}

#[test]
fn a_seam_sets_how_fast_a_miner_works() {
    let pace = |x: f32| {
        let mut world = world();
        let miner = mine(&mut world, x);
        time_to(&mut world, miner, 4)
    };
    assert!((pace(0.0) - 20.0).abs() < 0.5, "12 a minute in the pit, as the scored test needs");
    assert!((pace(24.0) - 40.0).abs() < 0.5);
    assert!((pace(-28.0) - 10.0).abs() < 0.5);
}

#[test]
fn only_the_pit_runs_out() {
    let mut world = world();
    drain_the_pit(&mut world);
    let at = vec3(24.0, 0.0, 4.0);
    assert!(world.execute(Command::MineVeinAt { at: vec3(0.0, 0.0, 0.0) }).is_err(), "the pit is empty");
    for _ in 0..3 * ORE {
        world.execute(Command::MineVeinAt { at }).unwrap();
    }
    let stock = &world.save().stock;
    assert_eq!((stock.ore, stock.drawn, stock.raw_ore), (0, 3 * ORE, 4 * ORE));
    assert_eq!(world.iron_total(), ORE, "ore from an endless seam is counted apart");

    let (pit, lean) = (mine(&mut world, 0.0), mine(&mut world, 24.0));
    run(&mut world, 30.0);
    assert_eq!((state(&world, pit).output, state(&world, lean).output), (0, 3));
}

#[test]
fn digging_an_endless_seam_leaves_the_pit_alone_and_can_be_undone() {
    let mut world = world();
    world.execute(Command::Dig(Tool::Carve { at: [-26000, 0, 0], radius: 1000 })).unwrap();
    let count = |world: &World| {
        let stock = &world.save().stock;
        (stock.ore, stock.drawn, stock.raw_ore)
    };
    assert_eq!(count(&world), (ORE, 1, 1));
    world.execute(Command::Undo).unwrap();
    assert_eq!(count(&world), (ORE, 0, 0));
    assert_eq!(world.iron_total(), ORE);
    world.execute(Command::Redo).unwrap();
    assert_eq!(count(&world), (ORE, 1, 1));
    assert_eq!(world.iron_total(), ORE);
}

/// A lift at each of two miners, with the pit empty. One miner has more ore coming, the other doesn't.
#[test]
fn a_lift_still_waits_for_a_full_load_from_an_endless_seam() {
    let mut world = world();
    drain_the_pit(&mut world);
    let mut lift = |x: f32| {
        let miner = mine(&mut world, x);
        let deck = place(&mut world, Kind::Deck, x, 0.075, 5.0);
        let bin = {
            let on = Place { kind: Kind::Bin, at: vec3(x, 0.65, 5.0), yaw: 0, up: false, len: None, wid: None, on: deck };
            world.execute(Command::Place(on)).unwrap();
            world.last_id
        };
        let winch = place(&mut world, Kind::Winch, x, 6.0, 5.0);
        for (from, to) in [(miner, bin), (winch, deck)] {
            let _ = world.execute(Command::Link { from, to });
        }
        world.execute(Command::Feed(bin)).unwrap();
        (bin, winch)
    };
    let (lean_bin, lean) = lift(24.0);
    let (_, pit) = lift(0.0);
    run(&mut world, 3.0);
    assert_eq!(state(&world, lean).goal, 0, "the lift on the endless seam waits for a full bin");
    assert!(state(&world, lean_bin).input > 0);
    assert_eq!(state(&world, pit).goal, 1, "nothing more is coming from the pit");
}
