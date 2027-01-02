//! What belts joined by hand cost in a campaign.
use factory_rules::{
    Command, Place, World,
    layout::{Block, Layout, Site},
    maths::{Vec3, vec3},
    parts::{Id, Kind, PartCost},
};

fn campaign() -> World {
    let mut world = World::new(Layout {
        spacing: 200.0,
        sites: vec![Site { name: "quarry".into(), origin: Vec3::default(), solids: Vec::new() }],
        land: vec![Block { at: [0.0, -10.0, 0.0], half: [36.0, 10.0, 36.0], kind: 0, rough: 1.0, round: 0.2, wander: 0.0, brow: 0.0, lean: 0.0 }],
        ore_site: 0,
        ore_from: [-8.0, -9.6],
        ore_to: [8.0, 8.0],
        seams: Vec::new(),
        carves: Vec::new(),
        trails: Vec::new(),
        footprints: Vec::new(),
        valley: false,
        webs: 12,
    });
    world.execute(Command::UnlockAllKits).unwrap();
    world.execute(Command::StartCampaign).unwrap();
    let mut stock = world.save().stock.clone();
    (stock.wood, stock.flint, stock.rope, stock.fittings, stock.mechanisms) = (40, 40, 10, 20, 10);
    world.set_stock(stock);
    world
}

/// Puts a part down and takes off any belt it was given.
fn place(world: &mut World, kind: Kind, x: f32) -> Id {
    let place = Place { kind, at: vec3(x, 0.55, 0.0), yaw: 0, up: false, len: None, wid: None, on: 0 };
    world.execute(Command::Place(place)).unwrap();
    let id = world.last_id;
    for id in world.save().machines.iter().map(|m| m.id).collect::<Vec<_>>() {
        let _ = world.execute(Command::Unlink(id));
    }
    id
}

fn used(before: PartCost, world: &World) -> (i64, i64) {
    let now = world.components_left();
    (before.timber - now.timber, before.fittings - now.fittings)
}

#[test]
fn a_conveyor_costs_more_the_longer_it_is_and_gives_it_all_back() {
    for (apart, price) in [(2.0, (0, 0)), (4.0, (2, 0)), (12.0, (6, 2)), (20.0, (10, 3))] {
        let mut world = campaign();
        let crusher = place(&mut world, Kind::Crusher, -10.0);
        let smelter = place(&mut world, Kind::Smelter, -10.0 + apart);
        let before = world.components_left();
        let shown = world.link_cost(crusher, smelter);
        world.execute(Command::Link { from: crusher, to: smelter }).unwrap();
        assert_eq!(used(before, &world), price, "{apart} m");
        assert_eq!((shown.timber, shown.fittings), price, "the price shown for {apart} m");
        world.execute(Command::Undo).unwrap();
        assert_eq!(world.components_left(), before);
        world.execute(Command::Redo).unwrap();
        assert_eq!(used(before, &world), price);
        world.execute(Command::Unlink(crusher)).unwrap();
        assert_eq!(world.components_left(), before);
        world.execute(Command::Link { from: crusher, to: smelter }).unwrap();
        world.execute(Command::Remove(vec![smelter])).unwrap();
        world.execute(Command::Undo).unwrap();
        assert_eq!(used(before, &world), price, "a machine back from undo has its belt again");
    }
}

#[test]
fn a_drive_belt_takes_a_fitting_and_none_is_made_without_one() {
    let mut world = campaign();
    let pulley = place(&mut world, Kind::Pulley, 0.0);
    let crusher = place(&mut world, Kind::Crusher, 9.0);
    let before = world.components_left();
    world.execute(Command::Link { from: pulley, to: crusher }).unwrap();
    assert_eq!(used(before, &world), (0, 1));
    world.execute(Command::Unlink(crusher)).unwrap();
    let mut stock = world.save().stock.clone();
    stock.fittings -= before.fittings;
    world.set_stock(stock);
    let why = world.execute(Command::Link { from: pulley, to: crusher }).unwrap_err();
    assert!(why.contains("iron fittings"), "{why}");
    assert_eq!(world.link_problem(pulley, crusher).unwrap_err(), why);
    assert_eq!(world.part(crusher).unwrap().from, 0);
}

/// Belts were free once. A save from then must not wake up in debt.
#[test]
fn belts_in_an_old_save_count_as_paid() {
    let mut world = campaign();
    let crusher = place(&mut world, Kind::Crusher, -10.0);
    let smelter = place(&mut world, Kind::Smelter, 2.0);
    let free = world.components_left();
    world.execute(Command::Link { from: crusher, to: smelter }).unwrap();
    let mut old = world.save().clone();
    old.stock.belts_paid = false;
    world.restore(old);
    assert_eq!(world.components_left(), free);
    let again = world.save().clone();
    world.restore(again);
    assert_eq!(world.components_left(), free, "only once");
}
