//! Porters: what they pick up, how much, and that nothing goes missing on the way.
use factory_rules::{
    Command, Place, World,
    goods::*,
    porters::{ANYTHING, BASKET},
    layout::{Block, Layout, Site},
    maths::{Vec3, vec3},
    parts::{Id, Kind, State},
};

const TICK: f64 = 1.0 / 60.0;

fn yard() -> World {
    World::new(Layout {
        sites: vec![Site { name: "quarry".into(), origin: Vec3::default(), solids: Vec::new() }],
        land: vec![Block { at: [0.0, -10.0, 0.0], half: [60.0, 10.0, 60.0], kind: 1, rough: 0.0, round: 0.1, wander: 0.0, brow: 0.0, lean: 0.0 }],
        ore_from: [-8.0, -9.6],
        ore_to: [8.0, 8.0],
        ..Layout::default()
    })
}

/// Places a part with its underside `up` metres above the ground.
fn place(world: &mut World, kind: Kind, x: f32, up: f32, z: f32) -> Id {
    let place = Place { kind, at: vec3(x, up + kind.size().y / 2.0, z), yaw: 0, up: false, len: None, wid: None, on: 0 };
    world.execute(Command::Place(place)).unwrap();
    world.last_id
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

/// Hires a goblin who carries from one part to another, in a world with no fear of the dark.
fn porter(world: &mut World, src: Id, dst: Id) -> i64 {
    let at = world.part(src).unwrap().origin();
    let rescue_id = world.save().workers.len() as i64;
    world.execute(Command::RescueWorker { rescue_id, at: vec3(at.x, 0.0, at.z + 2.0) }).unwrap();
    let worker_id = world.save().workers.last().unwrap().id;
    world.execute(Command::AssignWorker { worker_id, role: 2, src, dst }).unwrap();
    worker_id
}

fn in_hand(world: &World) -> (i64, i64) {
    let w = &world.save().workers[0];
    (w.cargo, w.carried)
}

/// Runs until the first porter sets off with a load, and says what it is.
fn sets_off(world: &mut World) -> (i64, i64) {
    for _ in 0..60 * 60 {
        world.step(TICK);
        if world.save().workers[0].status == "hauling cargo" {
            return in_hand(world);
        }
    }
    panic!("nobody set off: {:?}", world.save().workers[0]);
}

#[test]
fn a_porter_brings_a_whole_basket_and_loses_nothing() {
    let mut world = yard();
    let from = place(&mut world, Kind::Chest, 0.0, 0.0, 0.0);
    let to = place(&mut world, Kind::Chest, 8.0, 0.0, 0.0);
    set(&mut world, from, State { input: 12, cargo: STEEL, ..State::default() });
    porter(&mut world, from, to);
    assert_eq!(sets_off(&mut world), (STEEL, BASKET));
    for _ in 0..60 * 60 {
        world.step(TICK);
        let all = state(&world, from).input + state(&world, to).input + in_hand(&world).1;
        assert_eq!(all, 12);
    }
    assert_eq!((state(&world, to).input, state(&world, to).cargo), (12, STEEL), "the last two come as well");
}

#[test]
fn a_slow_machine_sends_what_it_has_after_a_short_wait() {
    let mut world = yard();
    let from = place(&mut world, Kind::Smelter, 0.0, 0.0, 0.0);
    let to = place(&mut world, Kind::Chest, 8.0, 0.0, 0.0);
    set(&mut world, from, State { output: 2, cargo: 1, ..State::default() });
    porter(&mut world, from, to);
    assert_eq!(sets_off(&mut world), (IRON, 2));
}

#[test]
fn a_porter_leaves_what_the_other_end_has_no_use_for() {
    let mut world = yard();
    let from = place(&mut world, Kind::Chute, 0.0, 0.0, 0.0);
    let to = place(&mut world, Kind::Chest, 8.0, 0.0, 0.0);
    let line = vec![0, CHARCOAL, 0, CHARCOAL];
    set(&mut world, from, State { output: 4, cargo: 0, line, ..State::default() });
    porter(&mut world, from, to);
    assert_eq!(sets_off(&mut world), (CHARCOAL, 2), "a chest takes no raw ore");
    assert_eq!(world.loads(from), [0, 0]);
}

#[test]
fn a_furnace_is_brought_no_more_than_it_has_room_for() {
    let mut world = yard();
    let from = place(&mut world, Kind::Bin, 0.0, 0.0, 0.0);
    let to = place(&mut world, Kind::Smelter, 8.0, 0.0, 0.0);
    world.set_stock({
        let mut stock = world.save().stock.clone();
        stock.charcoal = 0;
        stock
    });
    set(&mut world, from, State { input: 8, cargo: 1, ..State::default() });
    porter(&mut world, from, to);
    assert_eq!(sets_off(&mut world), (1, 4));
    run(&mut world, 30.0);
    assert_eq!((state(&world, to).input, in_hand(&world).1), (4, 0), "and its hands are free for fuel");
    assert_eq!(world.save().workers[0].status, "waiting for room at the other end");
}

#[test]
fn a_porter_can_be_told_what_to_carry() {
    let mut world = yard();
    let from = place(&mut world, Kind::Chute, 0.0, 0.0, 0.0);
    let to = place(&mut world, Kind::Hopper, 8.0, 0.0, 0.0);
    let line = vec![IRON, CHARCOAL, IRON, CHARCOAL];
    set(&mut world, from, State { output: 4, cargo: IRON, line, ..State::default() });
    let worker_id = porter(&mut world, from, to);
    let choices = world.porter_choices(worker_id);
    assert!(choices.contains(&CHARCOAL) && choices.contains(&IRON));
    world.execute(Command::PorterLoad { worker_id, want: CHARCOAL }).unwrap();
    assert_eq!(sets_off(&mut world), (CHARCOAL, 2));
    assert_eq!(world.loads(from), [IRON, IRON]);
    assert!(world.execute(Command::PorterLoad { worker_id, want: 99 }).is_err());
    // A new job starts with a clean slate, and a machine that makes one thing leaves no choice.
    let smelter = place(&mut world, Kind::Smelter, 0.0, 0.0, 6.0);
    world.execute(Command::AssignWorker { worker_id, role: 2, src: smelter, dst: to }).unwrap();
    assert_eq!(world.save().workers[0].want, ANYTHING);
    assert!(world.porter_choices(worker_id).is_empty());
}

#[test]
fn a_porter_goes_on_with_what_it_has_when_the_source_is_taken_away() {
    let mut world = yard();
    let from = place(&mut world, Kind::Chest, 0.0, 0.0, 0.0);
    let to = place(&mut world, Kind::Chest, 8.0, 0.0, 0.0);
    set(&mut world, from, State { input: 9, cargo: FITTINGS, ..State::default() });
    porter(&mut world, from, to);
    while in_hand(&world).1 < 2 {
        world.step(TICK);
    }
    world.execute(Command::Remove(vec![from])).unwrap();
    run(&mut world, 20.0);
    assert_eq!((state(&world, to).input, in_hand(&world).1), (2, 0));
}
