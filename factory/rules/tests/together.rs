//! What goes better with two goblins, and still goes alone.
use factory_rules::{
    Command, Place, World,
    layout::{Block, Layout, Site},
    maths::{Vec3, vec3},
    parts::{Id, Kind, ORE},
    together::pay_of,
};

const TICK: f64 = 1.0 / 60.0;

fn yard() -> World {
    let block = |at: [f32; 3], half: [f32; 3]| Block { at, half, kind: 1, rough: 0.0, round: 0.1, wander: 0.0 };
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

fn place(world: &mut World, kind: Kind, at: Vec3, on: Id) -> Id {
    let place = Place { kind, at, yaw: 0, up: false, len: None, wid: None, on };
    world.execute(Command::Place(place)).unwrap();
    world.last_id
}

/// A cart on a level track of 24 m. Gives the rail that moves it, and the cart.
fn cart(world: &mut World) -> (Id, Id) {
    let rails: Vec<Id> = (0..4).map(|i| place(world, Kind::Rail, vec3(-12.0 + i as f32 * 8.0, 0.1, 12.0), 0)).collect();
    let cart = place(world, Kind::Cart, Vec3::default(), rails[0]);
    world.execute(Command::Toggle(cart)).unwrap();
    (rails[0], cart)
}

fn progress(world: &World, id: Id) -> f64 {
    world.save().machines[world.find(id).unwrap()].state.progress
}

fn work(world: &mut World, id: Id, who: &[i64], seconds: f64) {
    for i in 0..(seconds / TICK) as i32 {
        if i % 10 == 0 {
            for &actor in who {
                world.execute_as(Command::Work(id), actor).unwrap();
            }
        }
        world.step(TICK);
        assert_eq!(world.iron_total(), ORE);
    }
}

#[test]
fn two_push_a_cart_faster_than_one() {
    let far = |who: &[i64]| {
        let mut world = yard();
        let (rail, cart) = cart(&mut world);
        work(&mut world, cart, who, 4.0);
        progress(&world, rail)
    };
    let (alone, twice) = (far(&[1]), far(&[1, 2]));
    assert!(alone > 0.2 && twice > alone * 1.6 && twice < alone * 1.9, "{alone} {twice}");
}

#[test]
fn a_find_weighs_on_its_cart_and_two_still_move_it() {
    let mut world = yard();
    let (rail, cart) = cart(&mut world);
    world.set_burdens([(cart, 150)].into_iter());
    work(&mut world, cart, &[1], 2.0);
    assert!(progress(&world, rail) < 0.1, "too heavy for one");
    work(&mut world, cart, &[1, 2], 2.0);
    assert!(progress(&world, rail) > 0.1);
    world.set_burdens([].into_iter());
    let before = progress(&world, rail);
    work(&mut world, cart, &[1], 2.0);
    assert!(progress(&world, rail) > before);
}

#[test]
fn a_find_pays_what_its_kind_is_worth() {
    let mut world = yard();
    let before = world.save().stock.clone();
    assert!(world.pay_for_find("silver"));
    assert_eq!(world.save().stock.coin, before.coin + pay_of("silver").unwrap()[0].1);
    assert!(world.pay_for_find("gear"));
    assert!(world.save().stock.coin > before.coin + pay_of("silver").unwrap()[0].1);
    assert!(!world.pay_for_find("turnip"));
    assert!(world.execute(Command::Undo).is_err(), "what a find paid is not taken back");
    assert_eq!(world.iron_total(), ORE);
}
