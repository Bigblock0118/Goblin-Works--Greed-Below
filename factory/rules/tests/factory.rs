//! Quick checks that need no game engine: `cargo test -p factory-rules`.
//! The full ones are the game's own, in game/tests/run_tests.gd.
use factory_rules::{
    Command, Place, World,
    layout::{Layout, Patch, Site, Solid},
    maths::{Basis, Pose, Vec3, vec3},
    parts::{Id, Kind, ORE},
};

const TICK: f64 = 1.0 / 60.0;

/// A flat quarry with a 12 m cliff, like the game's but without its slopes.
fn quarry() -> World {
    let solid = |x, y, z, half, name: &str| Solid::new(Pose::at(vec3(x, y, z)), half, name.into());
    World::new(Layout {
        spacing: 200.0,
        sites: vec![Site {
            name: "quarry".into(),
            origin: Vec3::default(),
            solids: vec![
                solid(0.0, -0.5, 0.0, vec3(30.0, 0.5, 30.0), "ground"),
                solid(0.0, 6.0, -20.0, vec3(16.0, 6.0, 10.0), "cliff"),
            ],
            patch: Some(Patch { origin: vec3(-15.0, 0.0, -2.0), size: [5, 3, 4] }),
        }],
        ore_site: 0,
        ore_from: [-8.0, -9.6],
        ore_to: [8.0, 8.0],
        webs: 12,
    })
}

fn place(world: &mut World, kind: Kind, x: f32, y: f32, z: f32, on: Id) -> Id {
    let place = Place { kind, at: vec3(x, y, z), yaw: 0, up: false, len: None, wid: None, on };
    world.execute(Command::Place(place)).unwrap();
    world.last_id
}

fn link(world: &mut World, from: Id, to: Id) {
    world.execute(Command::Link { from, to }).unwrap();
}

struct Lift {
    winch: Id,
    deck: Id,
    chest: Id,
}

/// Ore goes up the cliff in a bin and comes out as ingots at the top.
fn lift(world: &mut World) -> Lift {
    let crusher = place(world, Kind::Crusher, -4.0, 12.5, -11.0, 0);
    let smelter = place(world, Kind::Smelter, -4.0, 12.5, -12.5, 0);
    let chest = place(world, Kind::Chest, -4.0, 12.4, -14.0, 0);
    place(world, Kind::Wheel, 0.0, 12.75, -14.0, 0);
    let miner = place(world, Kind::Miner, -6.2, 0.5, -8.9, 0);
    let deck = place(world, Kind::Deck, -4.0, 0.075, -8.9, 0);
    let bin = place(world, Kind::Bin, -4.4, 0.55, -8.9, deck);
    let winch = place(world, Kind::Winch, -2.0, 12.3, -10.5, 0);
    for (from, to) in [(crusher, smelter), (smelter, chest), (winch, deck), (miner, bin), (bin, crusher)] {
        link(world, from, to);
    }
    Lift { winch, deck, chest }
}

fn run(world: &mut World, seconds: u32) {
    for _ in 0..seconds * 60 {
        world.step(TICK);
    }
}

fn status(world: &World, id: Id) -> String {
    world.save().machines[world.find(id).unwrap()].state.status.to_string()
}

#[test]
fn a_lift_delivers_ingots_and_loses_no_iron() {
    let mut world = quarry();
    let built = lift(&mut world);
    run(&mut world, 300);
    let chest = world.find(built.chest).unwrap();
    assert!(world.save().machines[chest].state.input >= 20);
    assert_eq!(world.iron_total(), ORE);
}

#[test]
fn a_lift_stops_at_an_obstacle_and_names_it() {
    let mut world = quarry();
    let built = lift(&mut world);
    place(&mut world, Kind::Beam, -4.0, 6.0, -8.9, 0);
    world.execute(Command::Toggle(built.winch)).unwrap();
    run(&mut world, 10);
    assert_eq!(status(&world, built.winch), "jammed by beam");
    let height = world.pose(built.deck).unwrap().origin.y;
    assert!(height > 1.0 && height < 6.0, "stopped at {height} m");
}

#[test]
fn undo_and_redo_bring_back_the_same_build() {
    let mut world = quarry();
    let built = lift(&mut world);
    let parts = |world: &World| {
        let mut parts: Vec<_> = world.save().machines.iter().map(|m| (m.id, m.part.clone())).collect();
        parts.sort_by_key(|(id, _)| *id);
        parts
    };
    let before = parts(&world);
    world.execute(Command::Remove(vec![built.deck])).unwrap();
    assert_eq!(world.part(built.winch).unwrap().to, 0, "links to it are dropped");
    let after = parts(&world);
    world.execute(Command::Undo).unwrap();
    assert_eq!(parts(&world), before);
    world.execute(Command::Redo).unwrap();
    assert_eq!(parts(&world), after);
}

#[test]
fn two_copies_of_a_save_carry_on_the_same_way() {
    let mut world = quarry();
    lift(&mut world);
    run(&mut world, 47);
    let mut copy = quarry();
    copy.restore(world.save().clone());
    for world in [&mut world, &mut copy] {
        run(world, 60);
    }
    assert_eq!(format!("{:?}", world.save()), format!("{:?}", copy.save()));
}

#[test]
fn turned_boxes_overlap_only_when_they_meet() {
    use factory_rules::maths::overlap;
    let half = Vec3::ONE * 0.5;
    let still = Pose::at(Vec3::default());
    let turned =
        |x| Pose { basis: Basis::turn(Vec3::UP, std::f32::consts::FRAC_PI_4), origin: vec3(x, 0.0, 0.0) };
    assert!(overlap(&still, half, &turned(1.1), half));
    assert!(!overlap(&still, half, &turned(1.3), half));
    assert!(!overlap(&still, half, &Pose::at(vec3(1.0, 0.0, 0.0)), half), "touching is fine");
}
