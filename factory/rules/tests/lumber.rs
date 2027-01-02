//! Lumberjack camps: what they make, what their trees need, and where the timber goes.
use factory_rules::{
    Command, Place, World,
    goods::TIMBER,
    layout::{Block, Layout, Site},
    lumber::{NO_ROOM, STAND},
    maths::{Vec3, vec3},
    parts::{Id, Kind, State},
};

const TICK: f64 = 1.0 / 60.0;

/// Flat ground all round, with a cave far under it.
fn field() -> World {
    World::new(Layout {
        sites: vec![Site { name: "quarry".into(), origin: Vec3::default(), solids: Vec::new() }],
        land: vec![Block { at: [0.0, -10.0, 0.0], half: [60.0, 10.0, 60.0], kind: 1, rough: 0.0, round: 0.1, wander: 0.0 }],
        ore_from: [-8.0, -9.6],
        ore_to: [8.0, 8.0],
        ..Layout::default()
    })
}

fn try_place(world: &mut World, kind: Kind, x: f32, z: f32, yaw: i64) -> Result<Id, String> {
    let at = vec3(x, kind.size().y / 2.0, z);
    world.execute(Command::Place(Place { kind, at, yaw, up: false, len: None, wid: None, on: 0 }))?;
    Ok(world.last_id)
}

fn place(world: &mut World, kind: Kind, x: f32, z: f32) -> Id {
    try_place(world, kind, x, z, 0).unwrap()
}

fn state(world: &World, id: Id) -> &State {
    &world.save().machines.iter().find(|m| m.id == id).unwrap().state
}

fn run(world: &mut World, seconds: f64) {
    for _ in 0..(seconds / TICK).round() as i32 {
        world.step(TICK);
        world.watch(TICK);
    }
}

fn trees(world: &World, id: Id) -> usize {
    world.camp_trees(id).iter().flatten().count()
}

#[test]
fn a_camp_fills_the_stock_and_cuts_none_of_the_valleys_trees() {
    let mut world = field();
    let camp = place(&mut world, Kind::LumberCamp, 0.0, 0.0);
    assert_eq!(trees(&world, camp), STAND);
    let before = world.timber_left();
    let (felled, hits) = (world.save().trees.clone(), world.save().tree_hits.clone());
    run(&mut world, 60.5);
    assert_eq!(world.timber_left() - before, 12, "four trees of three in a minute");
    assert_eq!((world.save().trees.clone(), world.save().tree_hits.clone()), (felled, hits));
    let report = world.report(camp).unwrap();
    assert!(report.makes && report.best == Some(12.0), "{report:?}");
}

#[test]
fn a_timber_line_runs_from_camp_to_sawmill_to_chest() {
    let mut world = field();
    let camp = place(&mut world, Kind::LumberCamp, 0.0, 0.0);
    let mill = place(&mut world, Kind::Sawmill, 0.0, 9.0);
    let chest = place(&mut world, Kind::Chest, 0.0, 11.5);
    let wheel = place(&mut world, Kind::Wheel, 5.0, 6.0);
    for (from, to) in [(camp, mill), (mill, chest), (wheel, mill), (wheel, camp)] {
        world.execute(Command::Link { from, to }).unwrap();
    }
    assert_eq!(trees(&world, camp), STAND, "the front is open for belts");
    let before = world.timber_left();
    run(&mut world, 150.0);
    assert!(state(&world, chest).input >= 30, "planks in the chest: {}", state(&world, chest).input);
    assert_eq!(world.timber_left(), before, "none of it went to the stock");
}

#[test]
fn a_full_camp_waits_and_loses_nothing() {
    let mut world = field();
    let camp = place(&mut world, Kind::LumberCamp, 0.0, 0.0);
    let chest = place(&mut world, Kind::Chest, 0.0, 2.5);
    for _ in 0..5 {
        world.execute(Command::Adjust { id: chest, direction: -1, wide: false }).unwrap();
    }
    world.execute(Command::Link { from: camp, to: chest }).unwrap();
    run(&mut world, 90.0);
    assert_eq!(state(&world, camp).status.to_string(), "output full");
    let (kept, made) = (state(&world, camp).output + state(&world, chest).input, state(&world, camp).made);
    assert_eq!(kept, made, "every log is in one place");
    assert_eq!(state(&world, chest).cargo, TIMBER);
    let before = world.timber_left();
    world.execute(Command::Remove(vec![camp])).unwrap();
    world.execute(Command::Remove(vec![chest])).unwrap();
    assert_eq!(world.timber_left() - before, made, "taking it down gives the logs back");
}

#[test]
fn what_is_built_in_the_stand_slows_it() {
    let mut world = field();
    let camp = place(&mut world, Kind::LumberCamp, 0.0, 0.0);
    let spots: Vec<Vec3> = world.camp_trees(camp).iter().flatten().copied().collect();
    for spot in &spots[..4] {
        place(&mut world, Kind::Chest, spot.x, spot.z);
    }
    assert_eq!(trees(&world, camp), 4);
    let before = world.timber_left();
    run(&mut world, 60.5);
    assert_eq!(world.timber_left() - before, 6, "half the trees, half the timber");
    for spot in &spots[4..] {
        place(&mut world, Kind::Chest, spot.x, spot.z);
    }
    run(&mut world, 1.0);
    assert_eq!(state(&world, camp).status.to_string(), NO_ROOM);
    assert_eq!(state(&world, camp).status.canonical(), "Blocked");
}

#[test]
fn two_camps_cannot_share_a_stand() {
    let mut world = field();
    let first = place(&mut world, Kind::LumberCamp, 0.0, 0.0);
    let second = place(&mut world, Kind::LumberCamp, 3.0, 0.0);
    assert_eq!(trees(&world, first) + trees(&world, second), {
        let all: Vec<Vec3> = [first, second].iter().flat_map(|&id| world.camp_trees(id).iter().flatten().copied()).collect();
        for (i, a) in all.iter().enumerate() {
            assert!(all[i + 1..].iter().all(|b| (*a - *b).length() > 2.3), "two trees on one spot");
        }
        all.len()
    });
    assert!(trees(&world, first) >= 7 && trees(&world, second) < STAND, "{} and {}", trees(&world, first), trees(&world, second));
}

#[test]
fn digging_the_stand_away_takes_its_trees() {
    let mut world = field();
    let camp = place(&mut world, Kind::LumberCamp, 0.0, 0.0);
    let spot = world.camp_trees(camp)[4].unwrap();
    for deep in 0..4 {
        let at = [(spot.x * 1000.0) as i32, -deep * 800, (spot.z * 1000.0) as i32];
        world.execute(Command::Dig(factory_land::Tool::Carve { at, radius: 1500 })).unwrap();
    }
    assert!(world.camp_trees(camp)[4].is_none(), "a hole is no place for a tree");
}
