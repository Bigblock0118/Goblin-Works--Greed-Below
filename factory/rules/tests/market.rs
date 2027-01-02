//! Selling to the buyers and what coin buys. See rules/src/market.rs.
use factory_rules::{
    Command, Place, World,
    layout::{Layout, Site},
    market::{OFFERS, SUPPLIES},
    maths::Vec3,
    parts::{Id, Kind, ORE},
};

fn vec3(x: f32, y: f32, z: f32) -> Vec3 {
    Vec3 { x, y, z }
}

/// A quarry whose rim is 12 m up, as in orders.rs.
fn campaign() -> World {
    let mut world = World::new(Layout {
        spacing: 200.0,
        sites: vec![Site { name: "quarry".into(), origin: Vec3::default(), solids: Vec::new() }],
        land: vec![factory_land::Block {
            at: [0.0, 2.0, 0.0],
            half: [36.0, 10.0, 36.0],
            kind: 0,
            rough: 1.0,
            round: 0.2,
            wander: 0.0,
        }],
        ore_site: 0,
        ore_from: [-8.0, -9.6],
        ore_to: [8.0, 8.0],
        ..Layout::default()
    });
    world.execute(Command::StartCampaign).unwrap();
    give(&mut world, |s| {
        (s.quarry_iron, s.iron, s.wood, s.fittings, s.copper, s.silver) = (20, 10, 50, 10, 30, 5);
        s.drawn = 20;
    });
    world
}

fn give(world: &mut World, change: impl FnOnce(&mut factory_rules::Stock)) {
    let mut stock = world.save().stock.clone();
    change(&mut stock);
    world.set_stock(stock);
}

fn number(good: &str) -> i64 {
    OFFERS.iter().position(|offer| offer.good == good).unwrap() as i64
}

fn run(world: &mut World, seconds: f64) {
    for _ in 0..(seconds * 60.0) as i64 {
        world.step(1.0 / 60.0);
    }
}

fn chest(world: &mut World, cargo: i64, count: i64) -> Id {
    let at = vec3(0.0, 12.5, 0.0);
    world
        .execute(Command::Place(Place { kind: Kind::Chest, at, yaw: 0, up: false, len: None, wid: None, on: 0 }))
        .unwrap();
    let last = world.save().machines.len() - 1;
    let mut state = world.save().machines[last].state.clone();
    (state.cargo, state.input) = (cargo, count);
    world.set_state(last, state);
    world.save().machines[last].id
}

#[test]
fn selling_pays_coin_and_the_iron_still_adds_up() {
    let mut world = campaign();
    let before = world.iron_total();
    world.execute(Command::Sell { offer: number("iron"), count: 3 }).unwrap();
    assert_eq!((world.save().stock.iron, world.save().stock.coin), (7, 12));
    assert_eq!(world.iron_total(), before);
}

#[test]
fn nobody_buys_before_the_first_order_or_what_is_not_there() {
    let mut world = campaign();
    assert!(world.execute(Command::Sell { offer: number("iron"), count: 11 }).is_err());
    assert!(world.execute(Command::Sell { offer: number("iron"), count: 0 }).is_err());
    assert!(world.execute(Command::Sell { offer: 99, count: 1 }).is_err());
    assert!(world.execute(Command::Sell { offer: -1, count: 1 }).is_err());
    assert!(world.execute(Command::Sell { offer: number("planks"), count: 1 }).is_err());
    give(&mut world, |s| s.quarry_iron = 19);
    assert!(world.execute(Command::Sell { offer: number("iron"), count: 1 }).is_err());
    assert_eq!(world.save().stock.coin, 0);
}

#[test]
fn fittings_in_standing_machines_are_not_for_sale() {
    let mut world = campaign();
    let at = vec3(4.0, 13.0, 4.0);
    world
        .execute(Command::Place(Place {
            kind: Kind::CampBell,
            at,
            yaw: 0,
            up: false,
            len: None,
            wid: None,
            on: 0,
        }))
        .unwrap();
    assert!(world.execute(Command::Sell { offer: number("fittings"), count: 10 }).is_err());
    world.execute(Command::Sell { offer: number("fittings"), count: 9 }).unwrap();
}

#[test]
fn a_price_sinks_with_each_sale_and_climbs_back() {
    let mut world = campaign();
    let copper = number("copper");
    let full = world.price(copper as usize);
    world.execute(Command::Sell { offer: copper, count: 30 }).unwrap();
    let low = world.price(copper as usize);
    assert!(low < full && low * 5 >= full * 2, "{low} of {full}");
    assert_eq!(world.price(number("silver") as usize), OFFERS[number("silver") as usize].coin);
    run(&mut world, 130.0);
    assert_eq!(world.price(copper as usize), full);
}

#[test]
fn a_cart_empties_the_rim_chests_of_what_is_on_sale() {
    let mut world = campaign();
    let id = chest(&mut world, 14, 6);
    run(&mut world, 2.0);
    assert_eq!(world.save().stock.coin, 0, "nothing is sold unasked");
    world.execute(Command::SellAlways { offer: number("planks"), on: true }).unwrap();
    run(&mut world, 5.0);
    assert_eq!(world.save().machines[world.find(id).unwrap()].state.input, 0);
    assert!(world.save().stock.coin >= 10);
}

#[test]
fn iron_sold_from_a_chest_still_adds_up_and_an_order_comes_first() {
    let mut world = campaign();
    chest(&mut world, 2, 4);
    give(&mut world, |s| s.drawn += 8);
    let before = world.iron_total();
    world.execute(Command::SellAlways { offer: number("iron"), on: true }).unwrap();
    world.execute(Command::TakeOrder(2)).unwrap();
    run(&mut world, 3.0);
    assert_eq!(world.save().stock.coin, 0);
    world.execute(Command::TakeOrder(0)).unwrap();
    run(&mut world, 3.0);
    assert!(world.save().stock.coin >= 14);
    assert_eq!(world.iron_total(), before);
}

#[test]
fn only_one_buyer_empties_the_chests_of_a_good() {
    let mut world = campaign();
    world.execute(Command::SellAlways { offer: 0, on: true }).unwrap();
    world.execute(Command::SellAlways { offer: 3, on: true }).unwrap();
    assert!(!world.sells_always(0) && world.sells_always(3));
    world.execute(Command::SellAlways { offer: 3, on: false }).unwrap();
    assert!(!world.sells_always(3));
}

#[test]
fn coin_buys_supplies_and_crew_and_never_more_than_it_covers() {
    let mut world = campaign();
    assert!(world.execute(Command::Buy("clay".into())).is_err());
    assert!(world.execute(Command::Buy("steel".into())).is_err());
    give(&mut world, |s| s.coin = 1000);
    for (what, count, price) in SUPPLIES {
        let (had, coin) = (world.good_left(what), world.save().stock.coin);
        world.execute(Command::Buy(what.into())).unwrap();
        assert_eq!((world.good_left(what), world.save().stock.coin), (had + count, coin - price));
    }
    for _ in 0..4 {
        let price = world.hire_price();
        let coin = world.save().stock.coin;
        world.execute(Command::Buy("crew".into())).unwrap();
        assert_eq!(world.save().stock.coin, coin - price);
    }
    assert!(world.execute(Command::Buy("crew".into())).is_err());
}

#[test]
fn no_supply_can_be_sold_on_for_more() {
    // Brick is the only thing on sale that is made from something bought: 2 clay and a charcoal give 2.
    let clay = SUPPLIES.iter().find(|supply| supply.0 == "clay").unwrap();
    let brick = OFFERS[number("brick") as usize].coin;
    assert!(brick * clay.1 < clay.2);
    for (what, ..) in SUPPLIES {
        assert!(OFFERS.iter().all(|offer| offer.good != what), "{what}");
    }
}

#[test]
fn undo_does_not_bring_back_what_was_sold() {
    let mut world = campaign();
    world.execute(Command::Sell { offer: number("iron"), count: 10 }).unwrap();
    let _ = world.execute(Command::Undo);
    assert_eq!((world.save().stock.iron, world.iron_total()), (0, ORE));
}
