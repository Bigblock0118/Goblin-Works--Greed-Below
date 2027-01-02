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
fn a_copy_keeps_its_own_links_and_leaves_the_rest_to_the_player() {
    let mut world = yard();
    let (crusher, _) = mill(&mut world);
    let up = world.part(crusher).unwrap().origin().y;
    place(&mut world, Kind::Wheel, 0.0, 0.0, 4.0);
    place(&mut world, Kind::Chest, 6.0, 0.0, 0.0);
    let before = built(&world);

    let look = world.look_at_stamp("copy", vec3(0.0, up, 0.0), 0, false);
    assert_eq!((look.problem, look.parts.len(), look.joins.len()), (None, 2, 0));
    assert_eq!(built(&world), before, "looking changes nothing");

    world.execute(stamp(0.0, up, 0.0)).unwrap();
    let (new_crusher, new_smelter) = (world.last_id, world.last_id + 1);
    assert_eq!(world.part(new_crusher).unwrap().origin(), look.parts[0].origin());
    assert_eq!(world.part(new_crusher).unwrap().to, new_smelter);
    assert_eq!((world.part(new_crusher).unwrap().from, world.part(new_smelter).unwrap().to), (0, 0));

    world.execute(Command::Undo).unwrap();
    assert_eq!(built(&world), before, "one undo takes back the copy and its links");
    world.execute(Command::Redo).unwrap();
    assert_eq!(world.part(new_crusher).unwrap().to, new_smelter);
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
    let mut ring = parts.clone();
    (ring[0].from, ring[1].from) = (2, 1);
    let mut far = parts.clone();
    far[1].at[0] += 200.0;
    let mut mismade = parts.clone();
    mismade[1].to = 1;
    let beam = Part { kind: Kind::Beam, len: 400.0, to: 0, ..parts[0].clone() };
    for bad in [astray, huge, Vec::new(), ring, far, mismade, vec![beam]] {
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

/// Places a part as a player does, who then has its belts still to run.
fn by_hand(world: &mut World, kind: Kind, at: Vec3) -> Id {
    world.execute(Command::Place(Place { kind, at, yaw: 0, up: false, len: None, wid: None, on: 0 })).unwrap();
    world.last_id
}

#[test]
fn a_part_runs_no_belt_by_itself() {
    let mut world = yard();
    let wheel = by_hand(&mut world, Kind::Wheel, vec3(0.0, 0.75, 6.0));
    let smelter = by_hand(&mut world, Kind::Smelter, vec3(0.0, 0.5, 0.0));
    let crusher = by_hand(&mut world, Kind::Crusher, vec3(-2.0, 0.5, 0.0));
    let links = |world: &World| (world.part(crusher).unwrap().to, world.part(crusher).unwrap().from);
    assert_eq!(links(&world), (0, 0));
    link(&mut world, crusher, smelter);
    link(&mut world, crusher, wheel);
    assert_eq!(links(&world), (smelter, wheel));
}

#[test]
fn pieces_of_a_line_that_touch_pass_things_on() {
    let mut world = yard();
    let hopper = by_hand(&mut world, Kind::Hopper, vec3(0.0, 1.4, 0.0));
    let belt = Place { kind: Kind::SlatBelt, at: vec3(1.96, 1.2, 0.0), yaw: 0, up: false, len: None, wid: None, on: 0 };
    let before = built(&world);
    assert_eq!(world.place_problem(&belt), Ok(()));
    let joins = world.look_at_place(&belt);
    let seen: Vec<_> = joins.iter().map(|join| (join.old, join.from, join.drives)).collect();
    assert_eq!(seen, [(hopper, vec3(0.0, 1.4, 0.0), false)], "the hopper would fill it");
    assert_eq!(built(&world), before, "looking changes nothing");
    world.execute(Command::Place(belt)).unwrap();
    assert_eq!(world.part(hopper).unwrap().to, world.last_id);
    // Belts laid end to end run on the way that they were laid.
    let next = by_hand(&mut world, Kind::SlatBelt, vec3(4.96, 1.2, 0.0));
    assert_eq!((world.part(next - 1).unwrap().to, world.part(next).unwrap().to), (next, 0));
    // A gap needs a belt.
    let crusher = by_hand(&mut world, Kind::Crusher, vec3(8.0, 0.5, 0.0));
    assert_eq!((crusher, world.part(next).unwrap().to), (next + 1, 0));
    // Somewhere it can't go, a part joins nothing.
    let blocked = Place { kind: Kind::Crusher, at: vec3(0.0, 1.4, 0.0), yaw: 0, up: false, len: None, wid: None, on: 0 };
    assert!(world.look_at_place(&blocked).is_empty());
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

#[test]
fn only_what_runs_between_two_parts_is_cut() {
    let mut world = yard();
    let wheel = by_hand(&mut world, Kind::Wheel, vec3(0.0, 0.75, 6.0));
    let smelter = by_hand(&mut world, Kind::Smelter, vec3(3.5, 0.5, 0.0));
    let crusher = by_hand(&mut world, Kind::Crusher, vec3(0.0, 0.5, 0.0));
    link(&mut world, crusher, smelter);
    link(&mut world, wheel, crusher);
    let links = |world: &World| (world.part(crusher).unwrap().to, world.part(crusher).unwrap().from);
    assert_eq!(links(&world), (smelter, wheel));
    assert!(world.execute(Command::Cut { from: wheel, to: smelter }).is_err());
    assert!(world.execute(Command::Cut { from: 0, to: crusher }).is_err());
    world.execute(Command::Cut { from: smelter, to: crusher }).unwrap();
    assert_eq!(links(&world), (0, wheel));
    world.execute(Command::Undo).unwrap();
    assert_eq!(links(&world), (smelter, wheel));
}
