//! The flap gate, and belts that carry a mixture.
use factory_rules::{
    Command, Place, World,
    flap::{FIRST, SHARE, SORT},
    goods::*,
    layout::{Block, Layout, Site},
    maths::{Vec3, vec3},
    parts::{Id, Kind, ORE, State},
};

const TICK: f64 = 1.0 / 60.0;

fn yard() -> World {
    World::new(Layout {
        sites: vec![Site { name: "quarry".into(), origin: Vec3::default(), solids: Vec::new() }],
        land: vec![Block { at: [0.0, -10.0, 0.0], half: [60.0, 10.0, 60.0], kind: 1, rough: 0.0, round: 0.1, wander: 0.0 }],
        ore_from: [-8.0, -9.6],
        ore_to: [8.0, 8.0],
        ..Layout::default()
    })
}

/// Places a part with its underside `up` metres above the ground.
fn place(world: &mut World, kind: Kind, x: f32, up: f32, z: f32) -> Id {
    let place = Place { kind, at: vec3(x, up + kind.size().y / 2.0, z), yaw: 0, up: false, len: None, wid: None, on: 0 };
    world.execute(Command::Place(place)).unwrap();
    // As if the player ran every belt at once.
    world.wire_up(world.last_id);
    world.last_id
}

fn link(world: &mut World, from: Id, to: Id) {
    world.execute(Command::Link { from, to }).unwrap();
}

fn state(world: &World, id: Id) -> &State {
    &world.save().machines.iter().find(|m| m.id == id).unwrap().state
}

fn set(world: &mut World, id: Id, state: State) {
    let at = world.save().machines.iter().position(|m| m.id == id).unwrap();
    world.set_state(at, state);
}

fn run(world: &mut World, seconds: f64) {
    for _ in 0..(seconds / TICK).round() as i32 {
        world.step(TICK);
    }
}

fn status(world: &World, id: Id) -> String {
    state(world, id).status.to_string()
}


/// A gate that a hopper fills, with a chest on each side. The first outlet is the left chest.
fn sorter(world: &mut World, cargo: i64) -> (Id, Id, Id, Id) {
    let gate = place(world, Kind::FlapGate, 0.0, 1.0, 0.0);
    let (left, right) = (place(world, Kind::Chest, -1.5, 0.0, 0.0), place(world, Kind::Chest, 1.5, 0.0, 0.0));
    let hopper = place(world, Kind::Hopper, 0.0, 2.2, 0.0);
    assert_eq!(world.part(hopper).unwrap().to, gate);
    set(world, hopper, State { input: 6, cargo, ..State::default() });
    (gate, left, right, hopper)
}

fn adjust(world: &mut World, gate: Id, to: f64) {
    while world.part(gate).unwrap().set != to {
        let direction = if world.part(gate).unwrap().set < to { 1 } else { -1 };
        world.execute(Command::Adjust { id: gate, direction, wide: false }).unwrap();
    }
}

fn held(world: &World, ids: [Id; 2]) -> [i64; 2] {
    ids.map(|id| state(world, id).input)
}

#[test]
fn a_gate_shares_evenly_between_two_outlets() {
    let mut world = yard();
    let (gate, left, right, _) = sorter(&mut world, IRON);
    let part = world.part(gate).unwrap();
    assert_eq!((part.to, part.alt, part.set), (left, right, SHARE), "both chests are linked as they are placed");
    let total = world.iron_total();
    run(&mut world, 10.0);
    assert_eq!(held(&world, [left, right]), [3, 3]);
    assert_eq!(world.iron_total(), total);
}

#[test]
fn a_gate_sends_everything_the_other_way_when_one_is_full() {
    let mut world = yard();
    let (_, left, right, _) = sorter(&mut world, IRON);
    set(&mut world, left, State { input: 29, cargo: IRON, ..State::default() });
    run(&mut world, 10.0);
    assert_eq!(held(&world, [left, right]), [30, 5]);
}

#[test]
fn a_gate_can_fill_one_outlet_before_the_other() {
    let mut world = yard();
    let (gate, left, right, hopper) = sorter(&mut world, IRON);
    adjust(&mut world, gate, FIRST);
    set(&mut world, left, State { input: 26, cargo: IRON, ..State::default() });
    run(&mut world, 10.0);
    assert_eq!(held(&world, [left, right]), [30, 2]);
    set(&mut world, right, State { input: 30, cargo: IRON, ..State::default() });
    set(&mut world, hopper, State { input: 3, cargo: IRON, ..State::default() });
    let total = world.iron_total();
    run(&mut world, 5.0);
    assert!(status(&world, gate).starts_with("full"));
    assert_eq!(world.iron_total(), total, "a jam loses nothing");
}

#[test]
fn a_gate_sorts_a_mixed_belt() {
    let mut world = yard();
    let (gate, left, right, hopper) = sorter(&mut world, IRON);
    world.execute(Command::Remove(vec![hopper])).unwrap();
    let chute = place(&mut world, Kind::Chute, 0.0, 2.2, 0.0);
    assert_eq!(world.part(chute).unwrap().to, gate);
    let mixed = vec![IRON, COAL, COAL, IRON];
    set(&mut world, chute, State { input: 4, cargo: IRON, line: mixed.clone(), ..State::default() });
    assert_eq!(world.loads(chute), mixed);
    adjust(&mut world, gate, (COAL + SORT) as f64);
    run(&mut world, 10.0);
    assert_eq!(held(&world, [left, right]), [2, 2]);
    assert_eq!((state(&world, left).cargo, state(&world, right).cargo), (COAL, IRON));
    world.execute(Command::Toggle(gate)).unwrap();
    assert_eq!(world.part(gate).unwrap().set, SHARE, "taking the sample off shares again");
    world.execute(Command::Toggle(gate)).unwrap();
    assert_eq!(world.part(gate).unwrap().set, (IRON + SORT) as f64, "a sample of what went through last");
    world.execute(Command::Undo).unwrap();
    assert_eq!(world.part(gate).unwrap().set, SHARE);
}

#[test]
fn a_rod_holds_the_flap_over() {
    let mut world = yard();
    let (gate, left, right, hopper) = sorter(&mut world, IRON);
    let lever = place(&mut world, Kind::Lever, 0.0, 0.0, 4.0);
    link(&mut world, lever, gate);
    run(&mut world, 10.0);
    assert_eq!(held(&world, [left, right]), [6, 0]);
    world.execute(Command::Toggle(lever)).unwrap();
    set(&mut world, hopper, State { input: 4, cargo: IRON, ..State::default() });
    run(&mut world, 10.0);
    assert_eq!(held(&world, [left, right]), [6, 4]);
}

#[test]
fn a_belt_keeps_each_item_in_its_turn() {
    let mut world = yard();
    let belt = place(&mut world, Kind::SlatBelt, 0.0, 0.0, 0.0);
    let chest = place(&mut world, Kind::Chest, 8.0, 0.0, 0.0);
    let wheel = place(&mut world, Kind::Wheel, 0.0, 0.0, 4.0);
    if world.part(belt).unwrap().from == 0 {
        link(&mut world, wheel, belt);
    }
    if world.part(belt).unwrap().to == 0 {
        link(&mut world, belt, chest);
    }
    let line = vec![COAL, IRON, IRON, COAL];
    set(&mut world, belt, State { input: 4, line, cargo: COAL, ..State::default() });
    let (total, coal) = (world.iron_total(), world.save().stock.coal);
    run(&mut world, 30.0);
    assert_eq!((state(&world, chest).input, state(&world, chest).cargo), (1, COAL));
    assert_eq!(world.loads(belt), [IRON, IRON, COAL], "the chest holds coal, so iron waits at the end");
    assert_eq!(world.iron_total(), total);
    // Taking the belt off gives back what was on it, each as what it is.
    let moving = state(&world, belt).belt.len() as i64;
    let salvage = world.save().stock.salvage;
    world.execute(Command::Unlink(belt)).unwrap();
    assert_eq!(world.iron_total(), total);
    assert_eq!(world.save().stock.salvage - salvage, 2 * moving.min(2));
    world.execute(Command::Remove(vec![belt])).unwrap();
    assert_eq!((world.iron_total(), world.save().stock.coal), (total, coal + 1));
}

#[test]
fn old_belts_carry_what_they_say() {
    let mut world = yard();
    let chute = place(&mut world, Kind::Chute, 0.0, 0.0, 0.0);
    set(&mut world, chute, State { output: 2, belt: vec![1.0], cargo: 1, ..State::default() });
    assert_eq!(world.loads(chute), [1, 1, 1]);
    assert_eq!(world.iron_total(), ORE + 3);
}

#[test]
fn a_gate_links_what_is_near_and_never_back() {
    let mut world = yard();
    let (gate, left, right, hopper) = sorter(&mut world, IRON);
    let third = place(&mut world, Kind::Chest, 0.0, 0.0, 2.0);
    assert!(world.link_problem(gate, third).unwrap_err().starts_with("Both outlets"));
    world.execute(Command::Unlink(gate)).unwrap();
    assert_eq!((world.part(gate).unwrap().to, world.part(gate).unwrap().alt), (0, 0));
    run(&mut world, 2.0);
    assert_eq!(status(&world, gate), "leads nowhere");
    let far = place(&mut world, Kind::Chest, 12.0, 0.0, 0.0);
    assert!(world.link_problem(gate, far).unwrap_err().contains("within 3 m"));
    link(&mut world, gate, third);
    link(&mut world, gate, right);
    world.execute(Command::Remove(vec![right])).unwrap();
    let part = world.part(gate).unwrap();
    assert_eq!((part.to, part.alt), (third, 0), "removing an outlet takes it off the gate");
    assert_ne!(part.alt, hopper);
    let _ = left;
}

#[test]
fn a_blueprint_keeps_both_outlets() {
    let mut world = yard();
    let (gate, left, right, _) = sorter(&mut world, IRON);
    world.execute(Command::Blueprint { name: "sorter".into(), ids: vec![gate, left, right] }).unwrap();
    world.execute(Command::Stamp { name: "sorter".into(), at: vec3(0.0, 1.4, 20.0), yaw: 90, mirror: false }).unwrap();
    let copy = world.part(world.last_id).unwrap();
    assert_eq!((copy.to, copy.alt), (world.last_id + 1, world.last_id + 2));
}
