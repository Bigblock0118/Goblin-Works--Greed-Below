//! Fuel, timber and finished goods on belts, in bins and in porters' hands.
use factory_rules::{
    Command, Place, World,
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
    world.last_id
}

/// Links two parts, and gives the first a wheel so that its belt runs.
fn belt(world: &mut World, from: Id, to: Id) {
    link(world, from, to);
    let at = world.part(from).unwrap().origin();
    if world.part(from).unwrap().from == 0 {
        let wheel = place(world, Kind::Wheel, at.x, 0.0, at.z + 4.0);
        link(world, wheel, from);
    }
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

#[test]
fn a_kiln_keeps_a_smelter_burning_without_the_shared_charcoal() {
    let mut world = yard();
    let mut stock = world.save().stock.clone();
    stock.charcoal = 0;
    world.set_stock(stock);
    let kiln = place(&mut world, Kind::Kiln, 0.0, 0.0, 0.0);
    let smelter = place(&mut world, Kind::Smelter, 4.0, 0.0, 0.0);
    set(&mut world, smelter, State { input: 4, cargo: 1, ..State::default() });
    run(&mut world, 1.0);
    assert_eq!(status(&world, smelter), "out of charcoal");
    belt(&mut world, kiln, smelter);
    world.execute(Command::Feed(kiln)).unwrap();
    run(&mut world, 35.0);
    assert_eq!(state(&world, smelter).output, 2, "two smelts from one timber");
    assert_eq!(world.save().stock.charcoal, 0);
    assert_eq!(state(&world, smelter).hold, [0, 0, 0]);
}

#[test]
fn a_kiln_that_feeds_nothing_still_fills_the_shared_stock() {
    let mut world = yard();
    let before = world.save().stock.charcoal;
    let kiln = place(&mut world, Kind::Kiln, 0.0, 0.0, 0.0);
    place(&mut world, Kind::Smelter, 4.0, 0.0, 0.0);
    assert_eq!(world.part(kiln).unwrap().to, 0, "nothing links a kiln but a player");
    world.execute(Command::Feed(kiln)).unwrap();
    run(&mut world, 10.0);
    assert_eq!(world.save().stock.charcoal, before + 2);
}

#[test]
fn a_furnace_takes_only_so_much_fuel_and_burns_it_before_the_shared_stock() {
    let mut world = yard();
    let bin = place(&mut world, Kind::Hopper, 0.0, 2.0, 0.0);
    let smelter = place(&mut world, Kind::Smelter, 0.0, 0.0, 0.0);
    link(&mut world, bin, smelter);
    set(&mut world, bin, State { input: 8, cargo: COAL, ..State::default() });
    run(&mut world, 10.0);
    assert_eq!(state(&world, smelter).hold, [0, 4, 0]);
    let charcoal = world.save().stock.charcoal;
    set(&mut world, smelter, State { input: 2, cargo: 1, hold: [0, 4, 0], ..State::default() });
    run(&mut world, 11.0);
    assert_eq!(state(&world, smelter).output, 1);
    assert_eq!(world.save().stock.charcoal, charcoal);
}

#[test]
fn a_line_makes_steel_from_coal_and_limestone_that_come_by_themselves() {
    let mut world = yard();
    let furnace = place(&mut world, Kind::BlastFurnace, 0.0, 0.0, 0.0);
    let bellows = place(&mut world, Kind::Bellows, 0.0, 0.0, -2.3);
    let wheel = place(&mut world, Kind::Wheel, 0.0, 0.0, -6.0);
    let _ = world.execute(Command::Link { from: wheel, to: bellows });
    world.execute(Command::Toggle(furnace)).unwrap();
    for (x, cargo) in [(-2.0, COAL), (0.0, LIMESTONE), (2.0, IRON)] {
        let hopper = place(&mut world, Kind::Hopper, x, 0.5, if x == 0.0 { 2.0 } else { 0.0 });
        link(&mut world, hopper, furnace);
        set(&mut world, hopper, State { input: 4, cargo, ..State::default() });
    }
    let _ = world.execute(Command::Unlink(furnace));
    assert_eq!(state(&world, furnace).goal, 1, "taking its belt off doesn't change what it makes");
    let total = world.iron_total();
    run(&mut world, 20.0);
    assert_eq!(state(&world, furnace).output, 4, "{}", status(&world, furnace));
    assert_eq!((world.save().stock.coal, world.save().stock.limestone), (0, 0));
    assert_eq!(world.iron_total(), total);
}

#[test]
fn a_sawmill_feeds_a_kiln_but_never_itself() {
    let mut world = yard();
    let sawmill = place(&mut world, Kind::Sawmill, 0.0, 0.0, 0.0);
    let kiln = place(&mut world, Kind::Kiln, 4.0, 0.0, 0.0);
    belt(&mut world, sawmill, kiln);
    world.execute(Command::Feed(sawmill)).unwrap();
    let charcoal = world.save().stock.charcoal;
    run(&mut world, 30.0);
    assert_eq!(world.save().stock.charcoal, charcoal + 4, "one timber, two planks, four charcoal");
    let other = place(&mut world, Kind::Sawmill, 0.0, 0.0, 12.0);
    let hopper = place(&mut world, Kind::Hopper, 0.0, 2.0, 12.0);
    link(&mut world, hopper, other);
    set(&mut world, hopper, State { input: 2, cargo: PLANKS, ..State::default() });
    run(&mut world, 5.0);
    assert_eq!(state(&world, other).input, 0, "planks are not sawn again");
}

#[test]
fn a_forge_fills_a_chest_with_fittings() {
    let mut world = yard();
    let forge = place(&mut world, Kind::TripHammer, 0.0, 0.0, 0.0);
    let chest = place(&mut world, Kind::Chest, 4.0, 0.0, 0.0);
    belt(&mut world, forge, chest);
    set(&mut world, forge, State { input: 2, cargo: IRON, ..State::default() });
    let total = world.iron_total();
    run(&mut world, 25.0);
    assert_eq!((state(&world, chest).input, state(&world, chest).cargo), (6, FITTINGS));
    assert!(status(&world, chest).ends_with("fittings"), "{}", status(&world, chest));
    assert_eq!(world.iron_total(), total, "iron in fittings counts as spent");
    world.execute(Command::Collect(chest)).unwrap();
    assert_eq!(world.save().stock.fittings, 6);
}

#[test]
fn a_player_loads_what_the_line_runs_on() {
    let mut world = yard();
    let hopper = place(&mut world, Kind::Hopper, 0.0, 2.0, 0.0);
    assert_eq!(world.hand_cargo(hopper), 0);
    let kiln = place(&mut world, Kind::Kiln, 0.0, 0.0, 0.0);
    link(&mut world, hopper, kiln);
    assert_eq!(world.hand_cargo(hopper), TIMBER);
    let timber = world.timber_left();
    world.execute(Command::Feed(hopper)).unwrap();
    assert_eq!((state(&world, hopper).cargo, world.timber_left()), (TIMBER, timber - 1));
    run(&mut world, 12.0);
    assert_eq!(state(&world, kiln).input, 0, "it went down the chute and was burnt");
}

#[test]
fn nothing_is_lost_when_a_loaded_machine_goes() {
    let mut world = yard();
    let count = |world: &World| {
        let stock = &world.save().stock;
        (stock.charcoal, stock.coal, stock.limestone, stock.fittings)
    };
    let before = count(&world);
    let (hopper, furnace, forge) = (
        place(&mut world, Kind::Hopper, 0.0, 0.0, 0.0),
        place(&mut world, Kind::BlastFurnace, 4.0, 0.0, 0.0),
        place(&mut world, Kind::TripHammer, 8.0, 0.0, 0.0),
    );
    set(&mut world, hopper, State { input: 3, output: 1, cargo: CHARCOAL, ..State::default() });
    set(&mut world, furnace, State { hold: [1, 2, 3], ..State::default() });
    set(&mut world, forge, State { output: 3, ..State::default() });
    world.execute(Command::Remove(vec![hopper, furnace, forge])).unwrap();
    let after = (before.0 + 5, before.1 + 2, before.2 + 3, before.3 + 3);
    assert_eq!(count(&world), after);
    world.execute(Command::Undo).unwrap();
    assert_eq!(count(&world), after, "the machines come back empty, so the goods stay");
    world.execute(Command::Redo).unwrap();
    assert_eq!(count(&world), after);
    assert_eq!(world.iron_total(), ORE);
}

/// A joining bench with both trays filled by belts, one from a sawmill and one from a forge.
#[test]
fn a_bench_joins_planks_and_fittings_into_frames() {
    let mut world = yard();
    let bench = place(&mut world, Kind::JoiningBench, 0.0, 0.0, 0.0);
    let sawmill = place(&mut world, Kind::Sawmill, -5.0, 0.0, 0.0);
    let forge = place(&mut world, Kind::TripHammer, 5.0, 0.0, 0.0);
    let chest = place(&mut world, Kind::Chest, 0.0, 0.0, -4.0);
    belt(&mut world, bench, chest);
    belt(&mut world, sawmill, bench);
    belt(&mut world, forge, bench);
    set(&mut world, sawmill, State { input: 4, cargo: TIMBER, ..State::default() });
    run(&mut world, 30.0);
    assert_eq!(status(&world, bench), "waiting for fittings");
    assert_eq!(state(&world, bench).hold[0], 6, "a tray takes three jobs' worth and no more");
    set(&mut world, forge, State { input: 3, cargo: IRON, ..State::default() });
    let total = world.iron_total();
    run(&mut world, 70.0);
    assert_eq!((state(&world, chest).input, state(&world, chest).cargo), (4, FRAMES));
    assert_eq!(world.iron_total(), total);
    world.execute(Command::Collect(chest)).unwrap();
    assert_eq!(world.save().stock.frames, 4);
}

#[test]
fn a_bench_is_loaded_by_hand_and_gives_everything_back() {
    let mut world = yard();
    let bench = place(&mut world, Kind::JoiningBench, 0.0, 0.0, 0.0);
    let refused = (0..6).try_for_each(|_| world.execute(Command::Feed(bench)));
    assert_eq!(refused, Ok(()), "planks can be had from timber");
    assert_eq!(world.execute(Command::Feed(bench)), Err("You have no fittings to load.".into()));
    let mut save = world.save().clone();
    save.stock.fittings = 9;
    world.restore(save);
    (0..6).for_each(|_| world.execute(Command::Feed(bench)).unwrap());
    assert_eq!(world.execute(Command::Feed(bench)), Err("Both trays are full.".into()));
    let timber = world.timber_left();
    world.execute(Command::Remove(vec![bench])).unwrap();
    assert_eq!((world.save().stock.fittings, world.timber_left()), (9, timber + 6));
}

#[test]
fn a_bench_with_nowhere_to_send_frames_puts_them_in_the_stock() {
    let mut world = yard();
    let bench = place(&mut world, Kind::JoiningBench, 0.0, 0.0, 0.0);
    let wheel = place(&mut world, Kind::Wheel, 0.0, 0.0, 4.0);
    link(&mut world, wheel, bench);
    set(&mut world, bench, State { hold: [6, 6, 0], ..State::default() });
    run(&mut world, 37.0);
    assert_eq!(world.save().stock.frames, 3);
    assert_eq!(state(&world, bench).hold, [0, 0, 0]);
}

#[test]
fn a_cart_takes_a_frame_and_gives_it_back() {
    let mut world = yard();
    let mut save = world.save().clone();
    save.stock.gated = true;
    save.stock.wood = 20;
    save.stock.frames = 1;
    world.restore(save);
    assert_eq!(Kind::Cart.campaign_cost(1.6, 1.1).frames, 1);
    let mut left = world.components_left();
    left.frames += 1;
    assert_eq!(left.frames, 2);
    assert!(world.need_part_cost(Kind::Hauler.campaign_cost(0.0, 0.0)).unwrap_err().contains("braced frame"));
}

/// Undoing a built bench gives back what was put in it since.
#[test]
fn undoing_a_bench_gives_back_what_lies_in_its_trays() {
    let mut world = yard();
    let place = Place { kind: Kind::JoiningBench, at: vec3(0.0, 0.66, 0.0), yaw: 0, up: false, len: None, wid: None, on: 0 };
    world.execute(Command::Place(place)).unwrap();
    let bench = world.last_id;
    let before = world.timber_left();
    set(&mut world, bench, State { hold: [3, 2, 0], output: 1, ..State::default() });
    world.execute(Command::Undo).unwrap();
    assert!(world.part(bench).is_none());
    let stock = &world.save().stock;
    assert_eq!((world.timber_left(), stock.fittings, stock.frames), (before + 3, 2, 1));
}

/// The goblin at the bench does the work, so nothing has to turn it. Hot soup makes it faster.
#[test]
fn the_goblin_at_a_bench_needs_no_belt_and_likes_soup() {
    let mut world = yard();
    let bench = place(&mut world, Kind::JoiningBench, 0.0, 0.0, 0.0);
    let full = State { hold: [6, 6, 0], ..State::default() };
    set(&mut world, bench, full.clone());
    run(&mut world, 11.0);
    assert_eq!((world.save().stock.frames, status(&world, bench).as_str()), (0, "joining"));
    run(&mut world, 2.0);
    assert_eq!(world.save().stock.frames, 1);
    let pot = place(&mut world, Kind::SoupCauldron, 6.0, 0.0, 0.0);
    set(&mut world, pot, State { job: 60.0, ..State::default() });
    set(&mut world, bench, full);
    run(&mut world, 10.0);
    assert_eq!(world.save().stock.frames, 2);
}

#[test]
fn a_bench_works_on_until_a_belt_that_stands_still_fills_its_shelf() {
    let mut world = yard();
    let bench = place(&mut world, Kind::JoiningBench, 0.0, 0.0, 0.0);
    let chest = place(&mut world, Kind::Chest, 0.0, 0.0, -6.0);
    link(&mut world, bench, chest);
    let full = State { hold: [6, 6, 0], ..State::default() };
    set(&mut world, bench, full.clone());
    run(&mut world, 5.0);
    assert_eq!(status(&world, bench), "joining");
    for _ in 0..4 {
        let state = State { hold: full.hold, ..state(&world, bench).clone() };
        set(&mut world, bench, state);
        run(&mut world, 40.0);
    }
    assert_eq!(status(&world, bench), "conveyor is not turning");
    assert!(state(&world, bench).output > 1);
}
