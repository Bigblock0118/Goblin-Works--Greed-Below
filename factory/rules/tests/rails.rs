//! Tracks, and carts that carry iron along them without losing any.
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

fn lay(world: &mut World, points: &[(f32, f32, f32)]) -> Vec<Id> {
    points.iter().map(|&(x, y, z)| place(world, Kind::Rail, vec3(x, y + 0.1, z), 0)).collect()
}

/// Around a corner, 20 m in all.
fn bent(world: &mut World) -> Vec<Id> {
    lay(world, &[(-10.0, 0.0, 12.0), (-2.0, 0.0, 12.0), (4.0, 0.0, 16.0), (4.0, 0.0, 22.0)])
}

fn run(world: &mut World, seconds: f64) {
    for _ in 0..(seconds / TICK) as i32 {
        world.step(TICK);
        assert_eq!(world.iron_total(), ORE);
    }
}

fn state(world: &World, id: Id) -> State {
    world.save().machines[world.find(id).unwrap()].state.clone()
}

fn put(world: &mut World, id: Id, state: State) {
    let at = world.find(id).unwrap();
    world.set_state(at, state);
}

fn spot(world: &World, id: Id) -> Vec3 {
    world.pose(id).unwrap().origin
}

/// A cart with a bin of ingots, and a chest to tip them into at the far end.
fn delivery(world: &mut World) -> (Vec<Id>, Id, Id, Id) {
    let rails = bent(world);
    let cart = place(world, Kind::Cart, Vec3::default(), rails[0]);
    let bin = place(world, Kind::Bin, spot(world, cart) + vec3(0.0, 0.7, 0.0), cart);
    let chest = place(world, Kind::Chest, vec3(6.0, 0.4, 22.0), 0);
    world.execute(Command::Link { from: bin, to: chest }).unwrap();
    // Four ingots, taken out of the seam so that the count still comes to the same.
    let mut stock = world.save().stock.clone();
    stock.ore -= 8;
    world.set_stock(stock);
    put(world, bin, State { input: 4, cargo: 2, ..State::default() });
    assert_eq!(world.iron_total(), ORE);
    (rails, cart, bin, chest)
}

#[test]
fn rails_join_as_they_are_laid_and_refuse_what_no_cart_could_follow() {
    let mut world = yard();
    let rails = bent(&mut world);
    assert_eq!(world.tracks().len(), 1);
    let line = &world.tracks()[0];
    assert!(line.windows(2).all(|two| two[0].distance_to(two[1]) < 8.0));
    let ends = [line[0], line[line.len() - 1]];
    assert!(ends.iter().any(|end| end.distance_to(vec3(-10.0, 0.2, 12.0)) < 0.01));
    assert!(ends.iter().any(|end| end.distance_to(vec3(4.0, 0.2, 22.0)) < 0.01));
    // Too far, too sharp and too steep stay on their own.
    place(&mut world, Kind::Rail, vec3(4.0, 0.1, 33.0), 0);
    assert!(world.rail_problem(world.last_id).contains("10 m"));
    world.execute(Command::Undo).unwrap();
    place(&mut world, Kind::Rail, vec3(7.0, 0.1, 20.0), 0);
    assert!(world.rail_problem(world.last_id).contains("sharp"), "{}", world.rail_problem(world.last_id));
    world.execute(Command::Undo).unwrap();
    place(&mut world, Kind::Rail, vec3(4.0, 3.1, 27.0), 0);
    assert!(world.rail_problem(world.last_id).contains("25 degrees"));
    world.execute(Command::Undo).unwrap();
    // One undo takes back a rail and its join.
    world.execute(Command::Undo).unwrap();
    assert_eq!(world.save().machines.len(), 3);
    world.execute(Command::Redo).unwrap();
    assert_eq!(world.tracks().len(), 1);
    // Taken out of the middle, it leaves two pieces, and L joins them up again.
    world.execute(Command::Unlink(rails[1])).unwrap();
    assert_eq!(world.tracks().len(), 1);
    world.execute(Command::Link { from: rails[1], to: rails[0] }).unwrap();
    assert_eq!(world.tracks().len(), 2);
    world.execute(Command::Link { from: rails[1], to: rails[2] }).unwrap();
    assert_eq!(world.tracks().len(), 1);
    assert!(world.execute(Command::Link { from: rails[0], to: rails[3] }).is_err(), "no circles");
}

#[test]
fn two_tracks_join_whichever_way_each_was_laid() {
    let mut world = yard();
    let a = lay(&mut world, &[(-20.0, 0.0, 0.0), (-12.0, 0.0, 0.0)]);
    let b = lay(&mut world, &[(12.0, 0.0, 0.0), (5.0, 0.0, 0.0), (-3.0, 0.0, 0.0)]);
    assert_eq!(world.tracks().len(), 2, "the last rail is in reach of both, and joins the nearer");
    world.execute(Command::Link { from: a[1], to: b[2] }).unwrap();
    assert_eq!(world.tracks().len(), 1);
    assert_eq!(world.tracks()[0].len(), 2 + 9 * 3);
}

#[test]
fn a_cart_is_pushed_by_hand_around_a_bend_tips_its_iron_out_and_comes_back() {
    let mut world = yard();
    let (_, cart, bin, chest) = delivery(&mut world);
    let home = spot(&world, cart);
    run(&mut world, 2.0);
    assert_eq!(spot(&world, cart), home, "nothing moves it yet");
    world.execute(Command::Toggle(cart)).unwrap();
    for _ in 0..200 {
        world.execute(Command::Work(bin)).unwrap();
        run(&mut world, 0.1);
        let above = spot(&world, bin) - spot(&world, cart);
        assert!((above - vec3(0.0, 0.7, 0.0)).length() < 0.01, "its load stays on and level");
        if state(&world, chest).input == 4 {
            break;
        }
    }
    assert!(spot(&world, cart).distance_to(vec3(4.0, 0.5, 22.0)) < 0.3, "at the end, or just starting back");
    let along = world.pose(cart).unwrap().basis * Vec3::RIGHT;
    assert!(along.z > 0.99, "it has turned with the track");
    assert_eq!(state(&world, chest).input, 4);
    assert_eq!(state(&world, bin).input, 0);
    for _ in 0..200 {
        world.execute(Command::Work(cart)).unwrap();
        run(&mut world, 0.1);
    }
    assert!(spot(&world, cart).distance_to(home) < 0.01, "empty, it goes back");
}

#[test]
fn a_winch_by_the_track_hauls_it_both_ways_by_itself() {
    let mut world = yard();
    let (rails, cart, bin, chest) = delivery(&mut world);
    let winch = place(&mut world, Kind::Winch, vec3(-13.0, 0.3, 12.0), 0);
    assert_eq!(world.load_of(winch), rails[0], "it takes the cart");
    assert_eq!(world.motor_of(rails[0]), winch);
    let set = world.save().machines[world.find(bin).unwrap()].part.set as i64;
    assert_eq!(state(&world, bin).input, set);
    let wheel = place(&mut world, Kind::Wheel, vec3(-13.0, 0.75, 9.0), 0);
    world.execute(Command::Link { from: wheel, to: winch }).unwrap();
    run(&mut world, 20.0);
    assert_eq!(state(&world, chest).input, 4);
    assert_eq!(state(&world, rails[0]).cycles, 1, "there and back");
    assert_eq!(state(&world, rails[0]).progress, 0.0);
    assert!(!world.line(winch).0.is_empty());
    assert_eq!(world.driver_of(cart), rails[0]);
}

#[test]
fn a_track_cannot_change_under_a_cart_that_is_away() {
    let mut world = yard();
    let (rails, cart, bin, _) = delivery(&mut world);
    assert!(world.execute(Command::Remove(vec![rails[0]])).is_err(), "its cart stands there");
    assert!(try_place(&mut world, Kind::Cart, Vec3::default(), rails[3]).is_err(), "one cart on a track");
    world.execute(Command::Toggle(cart)).unwrap();
    world.execute(Command::Work(cart)).unwrap();
    run(&mut world, 0.2);
    let here = spot(&world, cart);
    for id in &rails[1..] {
        assert!(world.execute(Command::Remove(vec![*id])).is_err());
        assert!(world.execute(Command::Unlink(*id)).is_err());
    }
    let extra = place(&mut world, Kind::Rail, vec3(4.0, 0.1, 30.0), 0);
    assert!(world.rail_problem(extra).contains("Bring the cart back"));
    assert_eq!(spot(&world, cart), here);
    // The same cart, saved and loaded on the way, is where it was.
    let save = world.save().clone();
    let mut loaded = yard();
    loaded.restore(save);
    assert_eq!(spot(&loaded, cart), here);
    assert_eq!(spot(&loaded, bin), spot(&world, bin));
    // Taken off, its iron is kept, and the next cart starts from the start.
    world.execute(Command::Remove(vec![cart, bin])).unwrap();
    assert_eq!(world.iron_total(), ORE);
    let next = place(&mut world, Kind::Cart, Vec3::default(), rails[0]);
    assert!(spot(&world, next).distance_to(vec3(-10.0, 0.5, 12.0)) < 0.01);
}

#[test]
fn a_cart_stops_for_what_is_in_its_way_and_for_ground_dug_from_under_its_track() {
    let mut world = yard();
    let (rails, cart, _, chest) = delivery(&mut world);
    let crate_ = place(&mut world, Kind::Deck, vec3(-2.0, 1.0, 12.0), 0);
    let push = |world: &mut World, seconds: i32| {
        for _ in 0..seconds * 10 {
            world.execute(Command::Work(cart)).unwrap();
            run(world, 0.1);
        }
    };
    world.execute(Command::Toggle(cart)).unwrap();
    push(&mut world, 8);
    assert_eq!(world.machine_state(cart), "Blocked");
    world.execute(Command::Remove(vec![crate_])).unwrap();
    world.execute(Command::Dig(Tool::Carve { at: [4000, -200, 16000], radius: 1200 })).unwrap();
    let here = spot(&world, cart);
    push(&mut world, 2);
    assert_eq!(spot(&world, cart), here);
    assert_eq!(state(&world, cart).status.to_string(), "ground dug away");
    world.execute(Command::Undo).unwrap();
    push(&mut world, 20);
    assert_eq!(state(&world, chest).input, 4);
    assert_eq!(state(&world, rails[0]).goal, 0);
}

#[test]
fn slopes_take_more_strength() {
    let mut world = yard();
    // On trestles up a 20 degree climb.
    let rails = lay(&mut world, &[(-20.0, 0.0, 0.0), (-12.0, 2.9, 0.0), (-4.0, 5.8, 0.0)]);
    assert_eq!(world.tracks().len(), 1);
    let cart = place(&mut world, Kind::Cart, Vec3::default(), rails[0]);
    let on_cart = spot(&world, cart) + vec3(0.0, 0.7, 0.0);
    let bin = place(&mut world, Kind::Bin, on_cart, cart);
    let mut stock = world.save().stock.clone();
    stock.ore -= 48;
    world.set_stock(stock);
    put(&mut world, bin, State { input: 24, cargo: 2, ..State::default() });
    world.execute(Command::Toggle(cart)).unwrap();
    run(&mut world, 0.1);
    assert!(state(&world, cart).status.to_string().starts_with("too heavy"), "{}", state(&world, cart).status);
    put(&mut world, bin, State { input: 4, cargo: 2, ..State::default() });
    world.execute(Command::Work(cart)).unwrap();
    world.step(TICK);
    assert_eq!(state(&world, cart).status.to_string(), "moving");
    assert!(world.cart_ride(cart).1 > 0.3, "it climbs");
}
