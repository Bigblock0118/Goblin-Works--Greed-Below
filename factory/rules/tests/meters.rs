//! What each machine says it did in the last minute.
use factory_rules::{
    Command, Place, World,
    layout::{Block, Layout, Site},
    maths::{Vec3, vec3},
    meters::{Doing, Report},
    parts::{Id, Kind},
};

const TICK: f64 = 1.0 / 60.0;

fn quarry() -> World {
    World::new(Layout {
        sites: vec![Site { name: "quarry".into(), origin: Vec3::default(), solids: Vec::new() }],
        land: vec![Block { at: [0.0, -10.0, 0.0], half: [60.0, 10.0, 60.0], kind: 1, rough: 0.0, round: 0.1, wander: 0.0, brow: 0.0, lean: 0.0 }],
        ore_from: [-8.0, -9.6],
        ore_to: [8.0, 8.0],
        ..Layout::default()
    })
}

fn place(world: &mut World, kind: Kind, x: f32, y: f32, z: f32) -> Id {
    let place = Place { kind, at: vec3(x, y, z), yaw: 0, up: false, len: None, wid: None, on: 0 };
    world.execute(Command::Place(place)).unwrap();
    world.last_id
}

fn run(world: &mut World, seconds: f64) {
    for _ in 0..(seconds / TICK).round() as i32 {
        world.step(TICK);
        world.watch(TICK);
    }
}

fn spent(report: &Report, doing: Doing) -> f64 {
    report.spent[doing as usize]
}

/// A miner that feeds a crusher that feeds a smelter that feeds a chest, and a wheel for each belt.
fn line(world: &mut World) -> [Id; 4] {
    let miner = place(world, Kind::Miner, 0.0, 0.5, 0.0);
    let crusher = place(world, Kind::Crusher, 2.5, 0.5, 0.0);
    let smelter = place(world, Kind::Smelter, 5.0, 0.5, 0.0);
    let chest = place(world, Kind::Chest, 7.5, 0.4, 0.0);
    for (x, machine) in [(0.0, miner), (2.5, crusher), (5.0, smelter)] {
        let wheel = place(world, Kind::Wheel, x, 0.75, 4.0);
        let _ = world.execute(Command::Link { from: wheel, to: machine });
    }
    for (from, to) in [(miner, crusher), (crusher, smelter), (smelter, chest)] {
        let _ = world.execute(Command::Link { from, to });
    }
    [miner, crusher, smelter, chest]
}

#[test]
fn a_working_line_shows_what_it_makes_each_minute() {
    let mut world = quarry();
    let [miner, crusher, smelter, chest] = line(&mut world);
    run(&mut world, 120.0);
    let of = |id| world.report(id).unwrap();
    assert_eq!((of(miner).seconds, of(miner).made, of(miner).best), (60.0, 12, Some(12.0)));
    assert_eq!(spent(&of(miner), Doing::Working), 60.0);
    assert_eq!(of(smelter).best, Some(6.0), "a smelter keeps its own pace");
    assert!((11..=12).contains(&of(crusher).made), "{:?}", of(crusher));
    assert!((5..=6).contains(&of(smelter).made), "{:?}", of(smelter));
    assert!((5..=6).contains(&of(chest).made), "a chest counts what reaches it");
    assert!(of(smelter).makes && !of(chest).makes && of(chest).best.is_none());
}

#[test]
fn it_says_what_held_a_machine_up() {
    let mut world = quarry();
    let miner = place(&mut world, Kind::Miner, 0.0, 0.5, 0.0);
    let crusher = place(&mut world, Kind::Crusher, 20.0, 0.5, 0.0);
    let _ = world.execute(Command::Unlink(miner));
    run(&mut world, 10.0);
    assert_eq!(world.report(miner).unwrap().doing, Some(Doing::Unpowered));
    for (x, machine) in [(0.0, miner), (20.0, crusher)] {
        let wheel = place(&mut world, Kind::Wheel, x, 0.75, 4.0);
        let _ = world.execute(Command::Link { from: wheel, to: machine });
    }
    run(&mut world, 40.0);
    let report = world.report(miner).unwrap();
    // Ten seconds without a belt, twenty to fill its four places, and then nowhere to put more.
    assert!((report.seconds - 50.0).abs() < 0.6);
    assert_eq!((report.made, report.doing), (4, Some(Doing::Blocked)));
    assert!((spent(&report, Doing::Unpowered) - 10.0).abs() < 0.6, "{report:?}");
    assert!((spent(&report, Doing::Working) - 20.0).abs() < 0.6, "{report:?}");
    assert!((spent(&report, Doing::Blocked) - 20.0).abs() < 0.6, "{report:?}");
    assert_eq!(world.report(crusher).unwrap().doing, Some(Doing::Starved));
    run(&mut world, 60.0);
    assert_eq!(world.report(miner).unwrap().made, 0, "only the last minute counts");
}

#[test]
fn parts_that_neither_make_nor_carry_say_nothing() {
    let mut world = quarry();
    let wheel = place(&mut world, Kind::Wheel, 0.0, 0.75, 0.0);
    run(&mut world, 1.0);
    assert_eq!(world.report(wheel), None);
}

#[test]
fn resetting_the_test_starts_the_minute_again() {
    let mut world = quarry();
    let [miner, ..] = line(&mut world);
    run(&mut world, 30.0);
    world.execute(Command::ResetTest).unwrap();
    run(&mut world, 1.0);
    let report = world.report(miner).unwrap();
    assert_eq!((report.seconds, report.made), (1.0, 0));
}
