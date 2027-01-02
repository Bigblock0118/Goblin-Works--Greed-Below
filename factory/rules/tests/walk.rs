//! Getting about: round walls, up ladders, and down when the ground goes.
use factory_land::Tool;
use factory_rules::{
    Command, Place, World,
    layout::{Block, Layout, Site, Solid},
    maths::{Basis, Pose, Vec3, vec3},
    parts::{Id, Kind},
};

const TICK: f64 = 1.0 / 60.0;

/// Flat ground, with whatever boxes are given built on it.
fn yard(boxes: &[(Vec3, Vec3)]) -> World {
    let solids = boxes
        .iter()
        .map(|&(at, half)| Solid::new(Pose { origin: at, basis: Basis::IDENTITY }, half, "wall".into()))
        .collect();
    World::new(Layout {
        spacing: 200.0,
        sites: vec![Site { name: "quarry".into(), origin: Vec3::default(), solids }],
        land: vec![Block {
            at: [0.0, -10.0, 0.0],
            half: [36.0, 10.0, 36.0],
            kind: 0,
            rough: 0.0,
            round: 0.2,
            wander: 0.0, brow: 0.0, lean: 0.0,
        }],
        ore_site: 0,
        ore_from: [-8.0, -9.6],
        ore_to: [8.0, 8.0],
        seams: Vec::new(),
        carves: Vec::new(),
        trails: Vec::new(),
        footprints: Vec::new(),
        valley: false,
        webs: 12,
    })
}

fn place(world: &mut World, kind: Kind, at: Vec3, len: Option<f64>) -> Id {
    let place = Place { kind, at, yaw: 0, up: false, len, wid: None, on: 0 };
    world.execute(Command::Place(place)).unwrap();
    world.last_id
}

/// A worker standing at `from`, told to crank what is at `post`.
fn worker(world: &mut World, from: Vec3, post: Id) {
    world.execute(Command::RescueWorker { rescue_id: 0, at: from }).unwrap();
    let id = world.save().workers[0].id;
    world.execute(Command::AssignWorker { worker_id: id, role: 1, src: 0, dst: post }).unwrap();
}

fn at(world: &World) -> Vec3 {
    let pos = world.save().workers[0].pos;
    vec3(pos[0] as f32, pos[1] as f32, pos[2] as f32)
}

/// Every place the worker passes in `seconds`.
fn watch(world: &mut World, seconds: usize) -> Vec<Vec3> {
    (0..seconds * 60)
        .map(|_| {
            world.step(TICK);
            at(world)
        })
        .collect()
}

#[test]
fn goes_round_a_wall_not_through_it() {
    let mut world = yard(&[(vec3(0.0, 1.0, 0.0), vec3(3.0, 1.0, 0.25))]);
    let crusher = place(&mut world, Kind::Crusher, vec3(0.0, 0.5, -4.0), None);
    worker(&mut world, vec3(0.0, 0.0, 4.0), crusher);
    let walked = watch(&mut world, 10);
    let in_wall = |p: &Vec3| p.x.abs() < 3.1 && p.z.abs() < 0.35;
    assert!(!walked.iter().any(in_wall), "walked through the wall");
    assert!(at(&world).distance_to(vec3(0.0, 0.0, -4.0)) < 1.6, "ended at {:?}", at(&world));
    assert!(walked.iter().all(|p| p.y.abs() < 0.15), "left the ground");
}

#[test]
fn climbs_a_ladder_to_a_high_post() {
    // A ledge 3 m up, too high to step onto.
    let mut world = yard(&[(vec3(0.0, 1.5, -5.0), vec3(3.0, 1.5, 3.0))]);
    let crusher = place(&mut world, Kind::Crusher, vec3(0.0, 3.5, -5.0), None);
    worker(&mut world, vec3(0.0, 0.0, 4.0), crusher);
    watch(&mut world, 10);
    assert!(at(&world).y < 0.2, "went up without a ladder: {:?}", at(&world));
    assert_eq!(world.save().workers[0].status, "can't find a way there");

    place(&mut world, Kind::Ladder, vec3(0.0, 1.5, -1.85), Some(3.0));
    let walked = watch(&mut world, 12);
    assert!((at(&world).y - 3.0).abs() < 0.15, "ended at {:?}", at(&world));
    // Up in the air only at the ladder or on the ledge, never through it.
    let floating = |p: &Vec3| p.y > 0.3 && p.y < 2.7 && (p.x.abs() > 0.1 || (p.z + 1.85).abs() > 0.1);
    assert!(!walked.iter().any(floating), "left the ladder on the way up");
}

#[test]
fn drops_when_the_ground_is_dug_away() {
    let mut world = yard(&[]);
    let crusher = place(&mut world, Kind::Crusher, vec3(0.0, 0.5, 0.0), None);
    worker(&mut world, vec3(1.2, 0.0, 0.0), crusher);
    watch(&mut world, 1);
    world.execute(Command::Dig(Tool::Carve { at: [1200, -300, 0], radius: 1200 })).unwrap();
    watch(&mut world, 2);
    assert!(at(&world).y < -0.5, "hung in the air at {:?}", at(&world));
}

#[test]
fn a_way_found_bit_by_bit_is_the_same_way() {
    let world = yard(&[(vec3(0.0, 1.0, 0.0), vec3(3.0, 1.0, 0.25))]);
    let (from, to) = (vec3(0.0, 0.0, 3.0), vec3(0.0, 0.0, -3.0));
    let mut search = world.start_walk(from, to, 0.4);
    let mut bits = 1;
    let way = loop {
        match world.look_for_way(&mut search, 5) {
            Some(way) => break way,
            None => bits += 1,
        }
    };
    assert!(bits > 2, "it took {bits}");
    assert!(!way.is_empty());
    assert_eq!(way, world.walk_route(from, to, 0.4));
}

#[test]
fn a_hopeless_search_is_spread_out_and_gives_up() {
    // Four walls, too high to climb, around where it wants to go.
    let wall = |x: f32, z: f32| (vec3(x * 2.0, 2.0, z * 2.0), vec3(0.3 + z.abs() * 2.0, 2.0, 0.3 + x.abs() * 2.0));
    let world = yard(&[wall(1.0, 0.0), wall(-1.0, 0.0), wall(0.0, 1.0), wall(0.0, -1.0)]);
    let mut search = world.start_walk(vec3(8.0, 0.0, 8.0), vec3(0.0, 0.0, 0.0), 0.4);
    assert_eq!(world.look_for_way(&mut search, 200), None, "it isn't done in one go");
    let end = (0..100).find_map(|_| world.look_for_way(&mut search, 200));
    assert_eq!(end, Some(Vec::new()));
}
