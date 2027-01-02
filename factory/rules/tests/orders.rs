//! Orders after the first 20 ingots: what fills them, what doesn't, and what they pay.
use factory_rules::{
    Command, Place, Stock, World,
    layout::{Layout, Site},
    maths::{Vec3, vec3},
    orders::{FIRST, STEADY, STEADY_INGOTS},
    parts::{Id, Kind, ORE},
};

const IRON: i64 = 2;
const FITTINGS: i64 = 12;
const MECHANISMS: i64 = 13;
const PLANKS: i64 = 14;

/// Ground that is as high as the rim, in a campaign with everything to build from.
fn rim() -> World {
    let mut world = World::new(Layout {
        spacing: 400.0,
        sites: vec![Site { name: "quarry".into(), origin: vec3(0.0, -8.0, 0.0), solids: Vec::new() }],
        land: vec![factory_land::Block {
            at: [0.0, -10.0, 0.0],
            half: [36.0, 10.0, 36.0],
            kind: 0,
            rough: 0.0,
            round: 0.2,
            wander: 0.0, brow: 0.0, lean: 0.0,
        }],
        ..Layout::default()
    });
    world.execute(Command::StartCampaign).unwrap();
    give(&mut world, |stock| {
        (stock.wood, stock.flint, stock.rope, stock.charcoal) = (200, 200, 50, 200);
        stock.quarry_iron = FIRST;
    });
    world
}

fn give(world: &mut World, change: impl FnOnce(&mut Stock)) {
    let mut stock = world.save().stock.clone();
    change(&mut stock);
    world.set_stock(stock);
}

fn place(world: &mut World, kind: Kind, at: Vec3) -> Id {
    world.execute(Command::Place(Place { kind, at, yaw: 0, up: false, len: None, wid: None, on: 0 })).unwrap();
    world.last_id
}

fn at(world: &World, id: Id) -> usize {
    world.save().machines.iter().position(|machine| machine.id == id).unwrap()
}

/// Puts goods in a chest as if a belt had brought them, and takes them out by hand.
fn collect(world: &mut World, chest: Id, cargo: i64, count: i64) {
    let at = at(world, chest);
    let mut state = world.save().machines[at].state.clone();
    (state.cargo, state.input) = (cargo, count);
    world.set_state(at, state);
    world.execute(Command::Collect(chest)).unwrap();
}

/// This many smelters that send ingots to one chest, which never run out of crushed ore.
fn smelters(world: &mut World, count: usize) -> Vec<Id> {
    let chest = place(world, Kind::Chest, vec3(0.0, 0.5, 0.0));
    (0..count)
        .map(|i| {
            let id = place(world, Kind::Smelter, vec3([-2.2, 2.2][i], 0.8, 0.0));
            world.execute(Command::Unlink(id)).ok();
            world.execute(Command::Link { from: id, to: chest }).unwrap();
            id
        })
        .collect()
}

fn run(world: &mut World, smelters: &[Id], seconds: usize) {
    for _ in 0..seconds {
        for &id in smelters {
            let at = at(world, id);
            let mut state = world.save().machines[at].state.clone();
            state.input = 4;
            world.set_state(at, state);
        }
        for _ in 0..60 {
            world.step(1.0 / 60.0);
        }
    }
}

#[test]
fn orders_wait_for_the_first_twenty() {
    let mut world = rim();
    give(&mut world, |stock| stock.quarry_iron = FIRST - 1);
    assert!(world.execute(Command::TakeOrder(2)).is_err());
    give(&mut world, |stock| stock.quarry_iron = FIRST);
    assert!(world.execute(Command::TakeOrder(9)).is_err());
    world.execute(Command::TakeOrder(2)).unwrap();
    assert_eq!(world.save().stock.order, 2);
}

#[test]
fn one_smelter_is_too_slow_for_the_steady_order_and_two_are_not() {
    let mut world = rim();
    let one = smelters(&mut world, 1);
    world.execute(Command::TakeOrder(STEADY)).unwrap();
    run(&mut world, &one, 180);
    let best = world.save().stock.order_steady;
    assert!(!world.order_done(STEADY) && (5..STEADY_INGOTS).contains(&best), "{best} a minute");

    let mut world = rim();
    let two = smelters(&mut world, 2);
    world.execute(Command::TakeOrder(STEADY)).unwrap();
    run(&mut world, &two, 30);
    let so_far = world.save().stock.order_steady;
    assert!(so_far > 0 && !world.order_done(STEADY));
    // A hand on anything starts the minute again.
    let crusher = place(&mut world, Kind::Crusher, vec3(8.0, 0.5, 8.0));
    world.execute(Command::Work(crusher)).unwrap();
    assert_eq!(world.save().stock.order_steady, 0);
    run(&mut world, &two, 60);
    assert!(world.order_done(STEADY));
    assert_eq!((world.save().stock.order, world.save().stock.order_steady), (0, 0));
}

#[test]
fn a_mixed_order_keeps_only_what_it_wants() {
    let mut world = rim();
    let chest = place(&mut world, Kind::Chest, vec3(0.0, 0.5, 0.0));
    give(&mut world, |stock| (stock.ore, stock.drawn) = (ORE, 2 * 30));
    let wood = world.save().stock.wood;
    world.execute(Command::TakeOrder(2)).unwrap();
    collect(&mut world, chest, IRON, 30);
    let stock = world.save().stock.clone();
    assert_eq!((stock.iron, stock.order_ingots, stock.quarry_iron), (18, 12, FIRST + 30));
    assert_eq!(world.iron_total(), ORE, "what the buyer took is counted as spent");
    // Another order meanwhile doesn't lose what this one had.
    world.execute(Command::TakeOrder(3)).unwrap();
    collect(&mut world, chest, PLANKS, 5);
    assert_eq!(world.save().stock.wood, wood + 5);
    world.execute(Command::TakeOrder(2)).unwrap();
    collect(&mut world, chest, PLANKS, 20);
    let stock = world.save().stock.clone();
    assert_eq!((stock.wood, stock.braided_cable, stock.order), (wood + 13, 4, 0));
    assert!(world.order_done(2) && world.execute(Command::TakeOrder(2)).is_err());
}

#[test]
fn a_forged_order_pays_in_steel_and_the_iron_still_adds_up() {
    let mut world = rim();
    let chest = place(&mut world, Kind::Chest, vec3(0.0, 0.5, 0.0));
    world.execute(Command::TakeOrder(3)).unwrap();
    collect(&mut world, chest, FITTINGS, 18);
    assert!(!world.order_done(3));
    collect(&mut world, chest, MECHANISMS, 4);
    assert!(world.order_done(3));
    assert_eq!(world.save().stock.steel, 8);
    assert_eq!(world.iron_total(), ORE);
}
