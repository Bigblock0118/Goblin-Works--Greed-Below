//! Haulers: wagons that somebody steers, which carry iron without losing any.
use factory_land::Tool;
use factory_rules::{
    Command, Place, World,
    layout::{Block, Layout, Site},
    maths::{Vec3, vec3},
    parts::{Id, Kind, ORE, State},
};

const TICK: f64 = 1.0 / 60.0;

/// Flat ground with its top at 0.
fn yard() -> World {
    let block = |at: [f32; 3], half: [f32; 3]| Block { at, half, kind: 1, rough: 0.0, round: 0.1, wander: 0.0, brow: 0.0, lean: 0.0 };
    World::new(Layout {
        spacing: 200.0,
        sites: vec![Site { name: "quarry".into(), origin: Vec3::default(), solids: Vec::new() }],
        land: vec![block([0.0, -10.0, 0.0], [60.0, 10.0, 60.0])],
        ore_site: 0,
        ore_from: [-8.0, -9.6],
        ore_to: [8.0, 8.0],
        seams: Vec::new(),
        carves: Vec::new(),
        trails: Vec::new(),
        footprints: Vec::new(),
        valley: false,
        webs: 0,
    })
}

fn try_place(world: &mut World, kind: Kind, at: Vec3, on: Id) -> Result<Id, String> {
    let place = Place { kind, at, yaw: 0, up: false, len: None, wid: None, on };
    world.execute(Command::Place(place)).map(|()| world.last_id)
}

fn place(world: &mut World, kind: Kind, at: Vec3, on: Id) -> Id {
    try_place(world, kind, at, on).unwrap()
}

fn run(world: &mut World, seconds: f64) {
    for _ in 0..(seconds / TICK) as i32 {
        world.step(TICK);
        assert_eq!(world.iron_total(), ORE);
    }
}

fn until(world: &mut World, seconds: f64, done: impl Fn(&World) -> bool) -> bool {
    for _ in 0..(seconds / TICK) as i32 {
        world.step(TICK);
        assert_eq!(world.iron_total(), ORE);
        if done(world) {
            return true;
        }
    }
    false
}

fn state(world: &World, id: Id) -> State {
    world.save().machines[world.find(id).unwrap()].state.clone()
}

/// Puts ingots somewhere, out of the seam so that the count still comes to the same.
fn stock(world: &mut World, id: Id, ingots: i64) {
    let mut stock = world.save().stock.clone();
    stock.ore -= ingots * 2;
    world.set_stock(stock);
    let at = world.find(id).unwrap();
    world.set_state(at, State { input: ingots, cargo: 2, ..State::default() });
}

fn spot(world: &World, id: Id) -> Vec3 {
    world.pose(id).unwrap().origin
}

/// A ramp 2 m up along x, from 10 to 20 m.
fn slope(world: &mut World) {
    let ramp = Tool::Grade { from: [10_000, 0, 0], to: [20_000, 2_000, 0], width: 5_000 };
    let mut stock = world.save().stock.clone();
    stock.stone = 1_000_000;
    world.set_stock(stock);
    world.execute(Command::Dig(ramp)).unwrap();
}

/// A hauler with a bin of ingots on its bed.
fn loaded(world: &mut World) -> (Id, Id) {
    let hauler = place(world, Kind::Hauler, vec3(0.0, 0.35, 0.0), 0);
    let bin = place(world, Kind::Bin, vec3(-0.6, 1.1, 0.0), hauler);
    stock(world, bin, 4);
    (hauler, bin)
}

fn ride(world: &mut World, hauler: Id, seconds: f64, pedal: f64, turn: f64) {
    for _ in 0..(seconds / 0.1) as i32 {
        world.execute(Command::Steer { id: hauler, pedal, turn }).unwrap();
        run(world, 0.1);
        let bin = world.save().machines.iter().find(|m| m.part.kind == Kind::Bin && m.part.on == hauler);
        if let Some(bin) = bin.map(|bin| bin.id) {
            let back = world.pose(hauler).unwrap().inverse() * spot(world, bin);
            assert!(back.distance_to(vec3(-0.6, 0.75, 0.0)) < 0.01, "its load never slips: {back:?}");
        }
    }
}

#[test]
fn a_hauler_goes_where_it_is_steered_and_stops_when_let_go() {
    let mut world = yard();
    let (hauler, bin) = loaded(&mut world);
    run(&mut world, 1.0);
    assert_eq!(spot(&world, hauler), vec3(0.0, 0.35, 0.0));
    ride(&mut world, hauler, 3.0, 1.0, 0.0);
    let here = spot(&world, hauler);
    assert!(here.x > 8.0 && here.z.abs() < 0.01 && (here.y - 0.35).abs() < 0.02, "{here:?}");
    run(&mut world, 2.0);
    let here = spot(&world, hauler);
    run(&mut world, 1.0);
    assert_eq!(spot(&world, hauler), here, "parked");
    assert_eq!(state(&world, hauler).status.to_string(), "parked");
    // Right is +z when it points along x.
    ride(&mut world, hauler, 2.0, 1.0, 1.0);
    assert!(spot(&world, hauler).z > 1.0);
    let ahead = world.pose(hauler).unwrap().basis * Vec3::RIGHT;
    assert!(ahead.z > 0.5);
    ride(&mut world, hauler, 1.0, -1.0, 0.0);
    assert!(world.hauler_ride(hauler).0 < 0.0, "and back");
    assert_eq!(state(&world, bin).input, 4);
}

#[test]
fn it_carries_iron_to_where_it_is_parked_and_through_a_save() {
    let mut world = yard();
    let (hauler, bin) = loaded(&mut world);
    let chest = place(&mut world, Kind::Chest, vec3(16.0, 0.4, 2.4), 0);
    world.execute(Command::Link { from: bin, to: chest }).unwrap();
    run(&mut world, 3.0);
    assert_eq!(state(&world, chest).input, 0, "out of reach");
    ride(&mut world, hauler, 2.0, 1.0, 0.0);
    let save = world.save().clone();
    let here = world.pose(bin).unwrap().origin;
    let mut world = yard();
    world.restore(save);
    assert_eq!(spot(&world, bin), here);
    while spot(&world, hauler).x < 14.8 {
        ride(&mut world, hauler, 0.1, 1.0, 0.0);
    }
    assert_eq!(state(&world, chest).input, 0, "it tips nothing while it rolls");
    assert!(until(&mut world, 5.0, |w| state(w, chest).input == 4), "{:?}", spot(&world, hauler));
    // A full one can't be sent home, and an empty one can.
    world.execute(Command::SafeReset(hauler)).unwrap();
    assert_eq!(spot(&world, hauler), vec3(0.0, 0.35, 0.0));
    place(&mut world, Kind::Bin, vec3(0.3, 1.1, 0.0), hauler);
    stock(&mut world, bin, 4);
    ride(&mut world, hauler, 1.0, 1.0, 0.0);
    run(&mut world, 2.0);
    assert!(world.execute(Command::SafeReset(hauler)).unwrap_err().contains("Empty it"));
    let on_top = try_place(&mut world, Kind::Deck, vec3(0.0, 2.0, 0.0), hauler);
    assert!(on_top.unwrap_err().contains("Backspace"));
}

#[test]
fn it_follows_slopes_and_bridges_and_stops_at_walls_and_edges() {
    let mut world = yard();
    slope(&mut world);
    let (hauler, _) = loaded(&mut world);
    ride(&mut world, hauler, 4.0, 1.0, 0.0);
    let ahead = world.pose(hauler).unwrap().basis * Vec3::RIGHT;
    assert!(ahead.y > 0.15, "it climbs: {:?} {ahead:?}", spot(&world, hauler));
    ride(&mut world, hauler, 6.0, 1.0, 0.0);
    let top = spot(&world, hauler);
    assert!(top.x > 18.5 && top.y > 2.0, "up the ramp, and no farther than its end: {top:?}");

    // Over a floor of decks, across a ditch.
    let mut world = yard();
    for z in [-1, 0, 1] {
        let ditch = Tool::Carve { at: [9000, 0, z * 1000], radius: 2000 };
        world.execute(Command::Dig(ditch)).unwrap();
    }
    let (hauler, _) = loaded(&mut world);
    ride(&mut world, hauler, 5.0, 1.0, 0.0);
    assert!(spot(&world, hauler).x < 8.0, "{:?}", spot(&world, hauler));
    let why = state(&world, hauler).status.to_string();
    assert!(why.contains("edge") || why.contains("too steep"), "{why}");
    ride(&mut world, hauler, 1.5, -1.0, 0.0);
    let bridge = Place {
        kind: Kind::Deck, at: vec3(9.0, 0.1, 0.0), yaw: 0, up: false, len: Some(6.0), wid: Some(3.0), on: 0,
    };
    world.execute(Command::Place(bridge)).unwrap();
    ride(&mut world, hauler, 5.0, 1.0, 0.0);
    assert!(spot(&world, hauler).x > 13.0, "{:?} {}", spot(&world, hauler), state(&world, hauler).status);

    // A machine in the way stops it, and it can back off.
    let wall = spot(&world, hauler) + vec3(6.0, 0.15, 0.0);
    place(&mut world, Kind::Crusher, vec3(wall.x, 0.5, 0.0), 0);
    ride(&mut world, hauler, 4.0, 1.0, 0.0);
    assert_eq!(world.machine_state(hauler), "Blocked");
    let here = spot(&world, hauler);
    ride(&mut world, hauler, 2.0, -1.0, 0.0);
    assert!(spot(&world, hauler).x < here.x - 1.0);
}

#[test]
fn it_sinks_with_its_ground_and_can_be_taken_back() {
    let mut world = yard();
    let (hauler, bin) = loaded(&mut world);
    ride(&mut world, hauler, 2.0, 1.0, 0.0);
    run(&mut world, 2.0);
    let here = spot(&world, hauler);
    let middle = [(here.x * 1000.0) as i32, 0, 0];
    world.execute(Command::Dig(Tool::Carve { at: middle, radius: 2500 })).unwrap();
    run(&mut world, 3.0);
    assert!(spot(&world, hauler).y < here.y - 0.5, "{:?}", spot(&world, hauler));
    assert_eq!(state(&world, bin).input, 4);
    world.execute(Command::Remove(vec![hauler, bin])).unwrap();
    assert_eq!(world.iron_total(), ORE);
    world.execute(Command::Undo).unwrap();
    run(&mut world, 1.0);
}
