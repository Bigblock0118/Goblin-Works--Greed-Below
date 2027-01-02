//! Copies: what they join when they are put down, and that looking at one changes nothing.
use factory_rules::{
    Command, Place, World,
    layout::{Block, Layout, Site},
    maths::{Vec3, vec3},
    parts::{Id, Kind, Part},
};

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

fn link(world: &mut World, from: Id, to: Id) {
    world.execute(Command::Link { from, to }).unwrap();
}

fn copy(world: &mut World, ids: &[Id]) {
    world.execute(Command::Blueprint { name: "copy".into(), ids: ids.to_vec() }).unwrap();
}

fn stamp(x: f32, y: f32, z: f32) -> Command {
    Command::Stamp { name: "copy".into(), at: vec3(x, y, z), yaw: 0, mirror: false }
}

/// A crusher that feeds a smelter, off to one side with nothing else near, and a copy of them.
fn mill(world: &mut World) -> (Id, Id) {
    let crusher = place(world, Kind::Crusher, -30.0, 0.0, 0.0);
    let smelter = place(world, Kind::Smelter, -27.0, 0.0, 0.0);
    if world.part(crusher).unwrap().to == 0 {
        link(world, crusher, smelter);
    }
    copy(world, &[crusher, smelter]);
    (crusher, smelter)
}

/// Everything that is built and how it is linked, to see whether anything changed.
fn built(world: &World) -> Vec<(Id, Part)> {
    world.save().machines.iter().map(|m| (m.id, m.part.clone())).collect()
}

#[test]
fn a_copy_joins_what_it_is_put_beside_and_one_undo_takes_it_all_back() {
    let mut world = yard();
    let (crusher, _) = mill(&mut world);
    let up = world.part(crusher).unwrap().origin().y;
    let wheel = place(&mut world, Kind::Wheel, 0.0, 0.0, 4.0);
    let hopper = place(&mut world, Kind::Hopper, 0.0, 2.2, 0.0);
    let chest = place(&mut world, Kind::Chest, 6.0, 0.0, 0.0);
    if world.part(hopper).unwrap().to != 0 {
        world.execute(Command::Unlink(hopper)).unwrap();
    }
    let before = built(&world);

    let look = world.look_at_stamp("copy", vec3(0.0, up, 0.0), 0, false);
    assert_eq!(look.problem, None);
    assert_eq!(look.parts.len(), 2);
    assert_eq!(look.joins.len(), 3, "{:?}", look.joins);
    assert_eq!(look.joins.iter().filter(|(_, _, drives)| *drives).count(), 1);
    assert_eq!(built(&world), before, "looking changes nothing");

    world.execute(stamp(0.0, up, 0.0)).unwrap();
    let (new_crusher, new_smelter) = (world.last_id, world.last_id + 1);
    assert_eq!(world.part(new_crusher).unwrap().origin(), look.parts[0].origin());
    assert_eq!(world.part(new_crusher).unwrap().from, wheel);
    assert_eq!(world.part(new_crusher).unwrap().to, new_smelter);
    assert_eq!(world.part(hopper).unwrap().to, new_crusher);
    assert_eq!(world.part(new_smelter).unwrap().to, chest);

    world.execute(Command::Undo).unwrap();
    assert_eq!(built(&world), before, "one undo takes back the copy and its links");
    world.execute(Command::Redo).unwrap();
    assert_eq!(world.part(hopper).unwrap().to, new_crusher);
}

#[test]
fn what_was_left_apart_in_a_copy_stays_apart() {
    let mut world = yard();
    let (crusher, smelter) = mill(&mut world);
    world.execute(Command::Unlink(crusher)).unwrap();
    copy(&mut world, &[crusher, smelter]);
    let up = world.part(crusher).unwrap().origin().y;
    world.execute(stamp(0.0, up, 0.0)).unwrap();
    assert_eq!(world.part(world.last_id).unwrap().to, 0);
}

#[test]
fn a_blocked_copy_says_why_and_still_shows_where_it_would_go() {
    let mut world = yard();
    let (crusher, _) = mill(&mut world);
    let up = world.part(crusher).unwrap().origin().y;
    place(&mut world, Kind::Chest, 0.0, 0.0, 0.0);
    let before = built(&world);
    let look = world.look_at_stamp("copy", vec3(0.0, up, 0.0), 0, false);
    assert!(look.problem.unwrap().starts_with("Blueprint blocked"));
    assert_eq!((look.parts.len(), look.joins.len()), (2, 0));
    assert!(world.execute(stamp(0.0, up, 0.0)).is_err());
    assert_eq!(built(&world), before);
}

#[test]
fn a_copy_from_another_game_is_checked_and_needs_the_same_kits() {
    let mut old = yard();
    let (crusher, _) = mill(&mut old);
    let up = old.part(crusher).unwrap().origin().y;
    let parts = old.save().blueprints[0].1.clone();
    let bring = |parts: &[Part]| Command::BringBlueprint { name: "copy".into(), parts: parts.to_vec() };

    let mut world = yard();
    world.execute(bring(&parts)).unwrap();
    world.execute(stamp(0.0, up, 0.0)).unwrap();
    assert_eq!(world.part(world.last_id).unwrap().to, world.last_id + 1);

    let mut astray = parts.clone();
    astray[0].to = 7;
    let mut huge = parts.clone();
    huge[0].at[0] = f64::NAN;
    for bad in [astray, huge, Vec::new()] {
        assert!(world.execute(bring(&bad)).is_err());
    }

    let mut early = yard();
    let mut stock = early.save().stock.clone();
    (stock.gated, stock.wood, stock.fittings, stock.mechanisms, stock.rope, stock.flint) = (true, 90, 90, 90, 90, 90);
    early.set_stock(stock);
    let windmill = Part { kind: Kind::Windmill, to: 0, ..parts[0].clone() };
    early.execute(bring(&[windmill])).unwrap();
    assert!(early.execute(stamp(0.0, 2.0, 0.0)).unwrap_err().contains("Workbench"));
}

#[test]
fn looking_at_one_part_says_what_it_would_join_and_changes_nothing() {
    let mut world = yard();
    let smelter = place(&mut world, Kind::Smelter, 0.0, 0.0, 0.0);
    let wheel = place(&mut world, Kind::Wheel, 0.0, 0.0, 6.0);
    let before = built(&world);
    let crusher = Place { kind: Kind::Crusher, at: vec3(-2.0, 0.5, 0.0), yaw: 0, up: false, len: None, wid: None, on: 0 };
    let joins = world.look_at_place(&crusher);
    assert_eq!(built(&world), before);
    let to = |old: Id| joins.iter().find(|join| join.old == old).expect("a link");
    assert!(!to(smelter).drives && to(smelter).from == crusher.at, "it would feed the smelter");
    assert!(to(wheel).drives && to(wheel).to == crusher.at, "the waterwheel would turn it");
    // Somewhere it can't go, it joins nothing.
    assert!(world.look_at_place(&Place { at: vec3(0.0, 0.5, 0.0), ..crusher.clone() }).is_empty());
    // What was shown is what is built.
    world.execute(Command::Place(crusher)).unwrap();
    let new = world.part(world.last_id).unwrap();
    assert_eq!((new.to, new.from), (smelter, wheel));
}

#[test]
fn a_row_stops_at_whatever_is_in_its_way() {
    let mut world = yard();
    let deck = |i: f32| Place { kind: Kind::Deck, at: vec3(i * 2.0, 0.075, 0.0), yaw: 0, up: false, len: None, wid: None, on: 0 };
    let row: Vec<Place> = (0..5).map(|i| deck(i as f32)).collect();
    assert_eq!(world.row_fits(&row), (5, Ok(())));
    place(&mut world, Kind::Crusher, 6.0, 0.0, 0.0);
    let (count, stop) = world.row_fits(&row);
    assert!(count == 3 && stop.unwrap_err().contains("Blocked"));
    assert!(world.execute(Command::Zoop { places: row.clone() }).is_err());
    world.execute(Command::Zoop { places: row[..3].to_vec() }).unwrap();
    assert_eq!(world.save().machines.len(), 4);
}
