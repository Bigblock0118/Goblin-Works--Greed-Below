//! Clamps that hold a cart partway along its track, so that it loads and tips there.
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

fn lay(world: &mut World, points: &[(f32, f32, f32)]) -> Vec<Id> {
    points.iter().map(|&(x, y, z)| place(world, Kind::Rail, vec3(x, y + 0.1, z), 0)).collect()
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

struct Line {
    rails: Vec<Id>,
    cart: Id,
    bins: [Id; 2],
    dock: Id,
}

/// A straight track of 24 m with a clamp in the middle, two bins on the cart, and a winch.
fn line(world: &mut World) -> Line {
    let rails = lay(world, &[(-12.0, 0.0, 12.0), (-4.0, 0.0, 12.0), (4.0, 0.0, 12.0), (12.0, 0.0, 12.0)]);
    let dock = place(world, Kind::Dock, vec3(-4.0, 0.0, 12.5), rails[1]);
    let cart = place(world, Kind::Cart, Vec3::default(), rails[0]);
    let bins = [-0.4, 0.4].map(|x| {
        let at = spot(world, cart) + vec3(x, 0.7, 0.0);
        place(world, Kind::Bin, at, cart)
    });
    let winch = place(world, Kind::Winch, vec3(-15.0, 0.3, 12.0), 0);
    let wheel = place(world, Kind::Wheel, vec3(-15.0, 0.75, 9.0), 0);
    world.execute(Command::Link { from: wheel, to: winch }).unwrap();
    Line { rails, cart, bins, dock }
}

#[test]
fn a_clamp_goes_beside_a_rail_partway_along_on_the_side_aimed_at() {
    let mut world = yard();
    let Line { rails, dock, .. } = line(&mut world);
    assert!(spot(&world, dock).distance_to(vec3(-4.0, 0.4, 12.95)) < 0.01, "{:?}", spot(&world, dock));
    let jaws = world.pose(dock).unwrap().basis * vec3(0.0, 0.0, -1.0);
    assert!(jaws.z < -0.99, "its jaws point at the track");
    assert!(try_place(&mut world, Kind::Dock, vec3(0.0, 0.0, 0.0), 0).unwrap_err().contains("goes on a rail"));
    assert!(try_place(&mut world, Kind::Dock, vec3(0.0, 0.0, 0.0), rails[3]).unwrap_err().contains("ends"));
    assert!(try_place(&mut world, Kind::Dock, vec3(0.0, 0.0, 0.0), rails[1]).unwrap_err().contains("already"));
    let other = place(&mut world, Kind::Dock, vec3(4.0, 0.0, 11.0), rails[2]);
    assert!(spot(&world, other).z < 11.1);
    world.execute(Command::Undo).unwrap();
    assert!(world.find(other).is_none());
}

#[test]
fn a_cart_drops_one_load_at_the_clamp_and_the_other_at_the_end() {
    let mut world = yard();
    let Line { rails, bins, dock, .. } = line(&mut world);
    let halfway = place(&mut world, Kind::Chest, vec3(-4.0, 0.4, 9.9), 0);
    let end = place(&mut world, Kind::Chest, vec3(12.0, 0.4, 9.9), 0);
    world.execute(Command::Link { from: bins[0], to: halfway }).unwrap();
    world.execute(Command::Link { from: bins[1], to: end }).unwrap();
    stock(&mut world, bins[0], 4);
    stock(&mut world, bins[1], 4);
    assert!(until(&mut world, 10.0, |w| state(w, rails[0]).job > 0.0), "the clamp catches it");
    assert!(spot(&world, bins[0]).distance_to(vec3(-4.4, 1.2, 12.0)) < 0.01, "right beside the clamp");
    world.step(TICK);
    assert_eq!(world.machine_state(dock), "Powered");
    // Saved and loaded while it is held, it goes on the same way.
    let save = world.save().clone();
    let mut world = yard();
    world.restore(save);
    assert!(until(&mut world, 5.0, |w| state(w, rails[0]).job == 0.0));
    assert_eq!((state(&world, halfway).input, state(&world, bins[0]).input), (4, 0));
    assert_eq!((state(&world, end).input, state(&world, bins[1]).input), (0, 4), "the other load stays on");
    assert!(until(&mut world, 30.0, |w| state(w, rails[0]).cycles == 1), "it goes there and back");
    assert_eq!(state(&world, end).input, 4);
}

#[test]
fn a_cart_takes_on_a_second_load_at_the_clamp() {
    let mut world = yard();
    let Line { rails, bins, .. } = line(&mut world);
    let full = place(&mut world, Kind::Hopper, vec3(-4.0, 0.5, 10.2), 0);
    let end = place(&mut world, Kind::Chest, vec3(12.0, 0.4, 9.9), 0);
    world.execute(Command::Link { from: full, to: bins[1] }).unwrap();
    for bin in bins {
        world.execute(Command::Link { from: bin, to: end }).unwrap();
    }
    stock(&mut world, bins[0], 4);
    stock(&mut world, full, 6);
    assert!(until(&mut world, 20.0, |w| state(w, rails[0]).progress > 0.5));
    assert_eq!(state(&world, bins[1]).input, 4, "filled on the way");
    assert!(until(&mut world, 30.0, |w| state(w, end).input == 8), "both come to the end");
    // The rest follows on the next trip: the cart doesn't wait at home for what fills at the clamp.
    assert!(until(&mut world, 60.0, |w| state(w, end).input == 10));
}

#[test]
fn nothing_keeps_a_cart_at_a_clamp_for_ever() {
    let mut world = yard();
    let Line { rails, cart, bins, dock } = line(&mut world);
    let halfway = place(&mut world, Kind::Chest, vec3(-4.0, 0.4, 9.9), 0);
    world.execute(Command::Link { from: bins[0], to: halfway }).unwrap();
    world.execute(Command::Adjust { id: dock, direction: -1, wide: false }).unwrap();
    // The chest has no room left.
    stock(&mut world, halfway, 25);
    stock(&mut world, bins[0], 4);
    world.execute(Command::Adjust { id: halfway, direction: -1, wide: false }).unwrap();
    assert!(until(&mut world, 10.0, |w| state(w, rails[0]).job > 0.0));
    assert!(until(&mut world, 6.0, |w| state(w, rails[0]).job == 0.0), "it gives up after a while");
    assert_eq!(state(&world, bins[0]).input, 4);
    assert!(until(&mut world, 60.0, |w| state(w, rails[0]).cycles == 1), "and doesn't get stuck at the end");
    // T sends it on, and the clamp can go while it holds a cart.
    assert!(until(&mut world, 10.0, |w| state(w, rails[0]).job > 0.0));
    world.execute(Command::Toggle(cart)).unwrap();
    assert!(until(&mut world, 1.0, |w| state(w, rails[0]).progress > 0.35));
    assert_eq!(state(&world, rails[0]).goal, 1);
    world.execute(Command::Remove(vec![dock])).unwrap();
    run(&mut world, 30.0);
}
