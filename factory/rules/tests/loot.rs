//! A thieving creature: what it can take, and that all of it comes back.
use factory_rules::{
    Command, Place, World,
    goods::*,
    layout::{Block, Layout, Site},
    maths::{Vec3, vec3},
    parts::{Id, Kind, ORE, State},
};

fn yard() -> World {
    World::new(Layout {
        sites: vec![Site { name: "quarry".into(), origin: Vec3::default(), solids: Vec::new() }],
        land: vec![Block { at: [0.0, -10.0, 0.0], half: [60.0, 10.0, 60.0], kind: 1, rough: 0.0, round: 0.1, wander: 0.0 }],
        ore_from: [-8.0, -9.6],
        ore_to: [8.0, 8.0],
        ..Layout::default()
    })
}

/// A part that holds something, with its iron taken from the ground so that the total still adds up.
fn holding(world: &mut World, kind: Kind, x: f32, state: State, iron: i64) -> Id {
    let place = Place { kind, at: vec3(x, kind.size().y / 2.0, 0.0), yaw: 0, up: false, len: None, wid: None, on: 0 };
    world.execute(Command::Place(place)).unwrap();
    let id = world.last_id;
    let at = world.save().machines.iter().position(|m| m.id == id).unwrap();
    world.set_state(at, state);
    let mut stock = world.save().stock.clone();
    stock.ore -= iron;
    world.set_stock(stock);
    id
}

#[test]
fn a_thief_takes_from_stores_and_outputs_and_all_of_it_comes_back() {
    let cases = [
        (Kind::Chest, State { input: 6, cargo: IRON, ..State::default() }, 12, IRON),
        (Kind::Bin, State { input: 6, cargo: 1, ..State::default() }, 6, 1),
        (Kind::Smelter, State { output: 3, cargo: 1, ..State::default() }, 6, IRON),
        (Kind::Kiln, State { output: 2, ..State::default() }, 0, CHARCOAL),
    ];
    for (kind, state, iron, cargo) in cases {
        let mut world = yard();
        let id = holding(&mut world, kind, 0.0, state, iron);
        assert_eq!(world.iron_total(), ORE);
        let before = world.save().stock.clone();
        let (what, count) = world.tempting(id).unwrap();
        assert_eq!(what, cargo, "{kind:?}");
        assert!(world.swipe(id, 4));
        let taken = count.min(4);
        assert_eq!((world.save().stock.loot, world.save().stock.loot_cargo), (taken, cargo));
        assert_eq!(world.tempting(id).map_or(0, |(_, left)| left), count - taken);
        assert_eq!(world.iron_total(), ORE, "{kind:?}: what a thief has still counts");
        assert!(!world.swipe(id, 4), "one thief, one load");
        assert!(world.return_loot(0));
        assert_eq!(world.iron_total(), ORE);
        let now = &world.save().stock;
        let gained = now.iron - before.iron + now.salvage - before.salvage + now.charcoal - before.charcoal;
        assert_eq!((gained, now.loot), (taken, 0), "{kind:?}");
        assert!(!world.return_loot(0), "it comes back once");
    }
}

#[test]
fn raw_ore_goes_to_whoever_won_it_back() {
    let mut world = yard();
    let id = holding(&mut world, Kind::Bin, 0.0, State { input: 5, cargo: 0, ..State::default() }, 5);
    assert!(world.swipe(id, 3));
    assert!(world.return_loot(7));
    assert_eq!((world.carried_by(7), world.carried_by(1)), (3, 0));
    assert!(world.swipe(id, 3));
    assert!(world.return_loot(0));
    assert_eq!((world.carried_by(7), world.carried_by(1)), (3, 2));
    assert_eq!(world.iron_total(), ORE);
}

#[test]
fn there_is_nothing_to_take_from_an_empty_or_missing_machine() {
    let mut world = yard();
    let chest = holding(&mut world, Kind::Chest, 0.0, State::default(), 0);
    let furnace = holding(&mut world, Kind::Smelter, 5.0, State { input: 4, cargo: 1, ..State::default() }, 4);
    assert_eq!(world.tempting(chest), None);
    assert_eq!(world.tempting(furnace), None, "what goes into a furnace is too hot to steal");
    assert!(!world.swipe(chest, 4) && !world.swipe(999, 4));
    assert_eq!(world.save().stock.loot, 0);
}
