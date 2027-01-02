//! Each goblin's own ore: who may feed it, how much fits, and that none is ever lost.
use factory_rules::{
    Command, Place, World,
    layout::{Layout, Site},
    maths::{Vec3, vec3},
    packs::ARMFUL,
    parts::{Id, Kind, ORE},
};

const HERE: Vec3 = Vec3 { x: 0.0, y: 0.0, z: 0.0 };
const HOST: i64 = 1;
const KYLE: i64 = 77;
const MINE: Command = Command::MineVeinAt { at: HERE };

fn quarry(campaign: bool) -> World {
    let mut world = World::new(Layout {
        spacing: 200.0,
        sites: vec![Site { name: "quarry".into(), origin: HERE, solids: Vec::new() }],
        land: vec![factory_land::Block {
            at: [0.0, -10.0, 0.0],
            half: [36.0, 10.0, 36.0],
            kind: 0,
            rough: 1.0,
            round: 0.2,
            wander: 0.0, brow: 0.0, lean: 0.0,
        }],
        ore_site: 0,
        ore_from: [-1.0, -1.0],
        ore_to: [1.0, 1.0],
        ..Layout::default()
    });
    if campaign {
        world.execute(Command::StartCampaign).unwrap();
        let mut stock = world.save().stock.clone();
        (stock.wood, stock.flint, stock.rope, stock.stone) = (50, 50, 50, 50_000);
        world.set_stock(stock);
    }
    world
}

fn crusher(world: &mut World) -> Id {
    let at = vec3(8.0, 0.5, 8.0);
    world
        .execute(Command::Place(Place { kind: Kind::Crusher, at, yaw: 0, up: false, len: None, wid: None, on: 0 }))
        .unwrap();
    world.last_id
}

fn mine(world: &mut World, actor: i64, times: i64) {
    for _ in 0..times {
        world.execute_as(MINE, actor).unwrap();
    }
}

#[test]
fn arms_hold_only_so_much_and_feeding_empties_them() {
    let mut world = quarry(true);
    let crusher = crusher(&mut world);
    mine(&mut world, HOST, ARMFUL);
    assert!(world.execute(MINE).unwrap_err().contains("arms are full"));
    assert_eq!((world.carried_by(HOST), world.save().stock.ore), (ARMFUL, ORE - ARMFUL));
    world.execute(Command::Feed(crusher)).unwrap();
    world.execute(MINE).unwrap();
    assert_eq!(world.iron_total(), ORE);
}

#[test]
fn free_build_has_no_limit() {
    let mut world = quarry(false);
    mine(&mut world, HOST, 3 * ARMFUL);
    assert_eq!(world.carried_by(HOST), 3 * ARMFUL);
}

#[test]
fn everyone_has_arms_of_their_own() {
    let mut world = quarry(true);
    let crusher = crusher(&mut world);
    mine(&mut world, HOST, ARMFUL);
    assert!(world.execute_as(Command::Feed(crusher), KYLE).unwrap_err().contains("No raw ore carried"));
    mine(&mut world, KYLE, ARMFUL);
    assert!(world.execute_as(MINE, KYLE).is_err());
    world.execute_as(Command::Feed(crusher), KYLE).unwrap();
    assert_eq!((world.carried_by(HOST), world.carried_by(KYLE)), (ARMFUL, ARMFUL - 1));
    assert_eq!(world.iron_total(), ORE);
}

#[test]
fn undo_takes_ore_only_from_who_mined_it() {
    let mut world = quarry(true);
    let crusher = crusher(&mut world);
    mine(&mut world, HOST, 2);
    mine(&mut world, KYLE, 1);
    world.execute_as(Command::Undo, KYLE).unwrap();
    assert_eq!((world.carried_by(HOST), world.carried_by(KYLE)), (2, 0));
    world.execute_as(Command::Redo, KYLE).unwrap();
    assert_eq!((world.carried_by(HOST), world.carried_by(KYLE)), (2, 1));
    // Once it is in the crusher, the host's ore must not pay for taking it back.
    world.execute_as(Command::Feed(crusher), KYLE).unwrap();
    assert!(world.execute_as(Command::Undo, KYLE).is_err());
    assert_eq!((world.carried_by(HOST), world.carried_by(KYLE)), (2, 0));
    // Nor a guest's for the host's.
    mine(&mut world, KYLE, 3);
    world.execute(Command::Feed(crusher)).unwrap();
    world.execute(Command::Feed(crusher)).unwrap();
    assert!(world.execute(Command::Undo).is_err());
    assert_eq!((world.carried_by(HOST), world.carried_by(KYLE)), (0, 3));
    assert_eq!(world.iron_total(), ORE);
}

#[test]
fn a_guest_who_leaves_and_a_loaded_save_hand_the_ore_to_the_host() {
    let mut world = quarry(true);
    mine(&mut world, HOST, 6);
    mine(&mut world, KYLE, 5);
    let save = world.save().clone();
    world.drop_pack(KYLE);
    assert_eq!((world.carried_by(HOST), world.carried_by(KYLE)), (11, 0));
    assert!(world.execute(MINE).is_err(), "nothing is lost, but there is no room for more");
    mine(&mut world, KYLE, 1);
    world.restore(save);
    assert_eq!((world.carried_by(HOST), world.carried_by(KYLE)), (11, 0));
    assert_eq!(world.iron_total(), ORE);
}

#[test]
fn digging_with_full_arms_leaves_the_ore_in_the_seam() {
    let mut world = quarry(true);
    mine(&mut world, HOST, ARMFUL);
    let stone = world.save().stock.stone;
    world.execute(Command::Dig(factory_land::Tool::Carve { at: [0, 0, 0], radius: 1_000 })).unwrap();
    assert!(world.save().stock.stone > stone);
    assert_eq!((world.carried_by(HOST), world.save().stock.ore), (ARMFUL, ORE - ARMFUL));
}
