//! Creatures finding their way through dug ground, and wedging machines.
use factory_land::Tool;
use factory_rules::{
    Command, Place, World,
    layout::{Block, Layout, Site},
    maths::{Vec3, vec3},
    parts::{Id, Kind, ORE},
};

fn ground() -> World {
    World::new(Layout {
        spacing: 200.0,
        sites: vec![Site { name: "quarry".into(), origin: Vec3::default(), solids: Vec::new() }],
        land: vec![Block {
            at: [0.0, -10.0, 0.0],
            half: [36.0, 10.0, 36.0],
            kind: 1,
            rough: 0.2,
            round: 0.2,
            wander: 0.0,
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

fn dig(world: &mut World, x: f32, y: f32, z: f32, radius: i32) {
    let at = [x, y, z].map(|v| (v * 1000.0) as i32);
    world.execute(Command::Dig(Tool::Carve { at, radius })).unwrap();
}

/// A tunnel 8 m down, from x = -6 to x = 6.
fn tunnel(world: &mut World) {
    for i in -6..=6 {
        dig(world, i as f32, -8.0, 0.0, 1200);
    }
}

fn place(world: &mut World, kind: Kind, at: Vec3) -> Id {
    let place = Place { kind, at, yaw: 0, up: false, len: None, wid: None, on: 0 };
    world.execute(Command::Place(place)).unwrap();
    // As if the player ran every belt at once.
    world.wire_up(world.last_id);
    world.last_id
}

const WEST: Vec3 = vec3(-6.0, -8.5, 0.0);
const EAST: Vec3 = vec3(6.0, -8.5, 0.0);

fn gap(world: &World) -> f32 {
    world.crawl_path(WEST, EAST).last().map_or(f32::MAX, |end| end.distance_to(EAST))
}

#[test]
fn finds_its_way_through_a_tunnel_that_changes() {
    let mut world = ground();
    tunnel(&mut world);
    let way = world.crawl_path(WEST, EAST);
    assert!(gap(&world) < 1.2, "ends {} m short", gap(&world));
    assert!(way.iter().all(|p| world.land().distance([p.x, p.y, p.z]) > 0.0), "never through rock");
    assert!(way.windows(2).all(|two| two[0].distance_to(two[1]) < 0.75), "no jumps");

    // Filled in, it stops short. Dug around the plug, it gets there again.
    let plug = Tool::Fill { at: [0, -8000, 0], radius: 2000 };
    world.execute(Command::Dig(plug)).unwrap();
    assert!(gap(&world) > 4.0, "a plug holds it");
    for (x, z) in [(-3.0, 1.5), (-2.5, 2.7), (-1.0, 3.5), (0.5, 3.5), (2.0, 2.9), (3.0, 1.5)] {
        dig(&mut world, x, -8.0, z, 1100);
    }
    assert!(gap(&world) < 1.2, "a new way round counts at once");
}

#[test]
fn comes_out_in_open_tunnel_at_a_distance() {
    let mut world = ground();
    tunnel(&mut world);
    let spots = world.crawl_spots(WEST, 5.0, 12.0);
    assert!(!spots.is_empty());
    assert!(spots.iter().all(|p| p.distance_to(WEST) > 1.5 && world.land().distance([p.x, p.y, p.z]) > 0.0));
    assert!(world.crawl_spots(vec3(0.0, -14.0, 9.0), 1.0, 9.0).is_empty(), "never in solid rock");
}

#[test]
fn a_wedged_machine_stops_keeps_its_cargo_and_carries_on() {
    let mut world = ground();
    let miner = place(&mut world, Kind::Miner, vec3(0.0, 0.5, 0.0));
    let wheel = place(&mut world, Kind::Wheel, vec3(0.0, 0.75, 3.0));
    world.execute(Command::Link { from: wheel, to: miner }).unwrap();
    let run = |world: &mut World, seconds: i32| (0..seconds * 60).for_each(|_| world.step(1.0 / 60.0));
    run(&mut world, 12);
    let held = world.save().machines[0].state.output;
    assert!(held > 0);
    assert!(world.wedge(miner) && !world.wedge(miner) && !world.wedge(wheel));
    run(&mut world, 12);
    assert_eq!(world.save().machines[0].state.output, held, "stopped, with its ore");
    assert_eq!(world.machine_state(miner), "Blocked");
    assert_eq!(world.iron_total(), ORE);
    assert!(world.free_jam(miner) && !world.free_jam(miner));
    run(&mut world, 12);
    assert!(world.save().machines[0].state.output > held);
    assert_eq!(world.iron_total(), ORE);
    world.wedge(miner);
    world.execute(Command::Remove(vec![miner])).unwrap();
    assert!(!world.is_jammed(miner));
}

#[test]
fn walks_over_a_trip_plate_and_presses_it() {
    let mut world = ground();
    tunnel(&mut world);
    let plate = place(&mut world, Kind::Trip, vec3(0.0, -9.0, 0.0));
    assert!(gap(&world) < 1.2, "a plate is no wall");
    world.step(0.05);
    assert_eq!(goal(&world, plate), 0);
    world.set_creatures(vec![vec3(0.3, -8.75, 0.2)]);
    world.step(0.05);
    assert_eq!(goal(&world, plate), 1, "a creature presses it");
    world.set_creatures(Vec::new());
    world.step(0.5);
    assert_eq!(goal(&world, plate), 1, "it stays down for a moment");
    world.step(1.5);
    world.step(0.05);
    assert_eq!(goal(&world, plate), 0, "then springs back");
    assert_eq!(world.parts_around(vec3(0.0, -9.0, 0.0), 0.3), [plate]);
}

#[test]
fn an_empty_drop_hammer_still_pounds_and_is_loud() {
    let mut world = ground();
    let wheel = place(&mut world, Kind::Wheel, vec3(0.0, 0.75, 0.0));
    let hammer = place(&mut world, Kind::CamHammer, vec3(3.0, 0.75, 0.0));
    world.step(0.05);
    assert_eq!(world.beats(wheel), 0.0, "only hammers pound");
    assert!(world.beats(hammer) > 0.1, "{}", world.beats(hammer));
    assert!(world.machine_noise(hammer) > world.machine_noise(wheel));
    assert!(world.wedge(hammer));
    world.step(0.05);
    assert_eq!((world.beats(hammer), world.machine_noise(hammer)), (0.0, 0.0), "wedged, it is still");
}

fn goal(world: &World, id: Id) -> i64 {
    world.save().machines.iter().find(|machine| machine.id == id).unwrap().state.goal
}

#[test]
fn jars_and_kegs_are_made_and_used_up_and_the_rest_are_kept() {
    let mut world = ground();
    world.execute(Command::StartCampaign).unwrap();
    let use_one = |world: &mut World, what: &str| world.execute(Command::UseWeapon(what.into()));
    assert!(use_one(&mut world, "jar").is_err(), "none yet");
    let mut save = world.save().clone();
    (save.stock.clay, save.stock.slime) = (1, 1);
    save.stock.skillet_tier = 1;
    world.restore(save);
    let recipe = "slime_jar".to_string();
    world.execute(Command::Craft { recipe, near_workbench: false, near_anvil: false, at: None }).unwrap();
    assert_eq!((world.save().stock.slime_jars, world.save().stock.slime), (2, 0));
    use_one(&mut world, "jar").unwrap();
    use_one(&mut world, "jar").unwrap();
    assert!(use_one(&mut world, "jar").is_err(), "both are gone");
    for _ in 0..3 {
        use_one(&mut world, "skillet").unwrap();
    }
    assert!(use_one(&mut world, "trebuchet").is_err());
}

#[test]
fn a_heavy_creature_goes_through_plain_oak_but_not_iron_straps() {
    let mut world = ground();
    tunnel(&mut world);
    let short =
        |world: &World| world.walk_path(WEST, EAST).last().map_or(f32::MAX, |end| end.distance_to(EAST));
    let way = world.walk_path(WEST, EAST);
    assert!(short(&world) < 1.2, "ends {} m short", short(&world));
    assert!(way.iter().all(|p| world.land().distance([p.x, p.y - 0.6, p.z]) <= 0.0), "it keeps to the floor");
    let posts: Vec<Id> = [-0.7f32, 0.0, 0.7]
        .map(|z| {
            let at = vec3(0.0, -8.0, z);
            let place = Place { kind: Kind::Beam, at, yaw: 0, up: true, len: Some(1.5), wid: None, on: 0 };
            world.execute(Command::Place(place)).unwrap();
            world.last_id
        })
        .to_vec();
    assert!(short(&world) < 1.2, "oak is no wall to it");
    assert!(world.batter(posts[0]) && !world.batter(posts[0]), "once is enough");
    assert!(world.is_jammed(posts[0]) && world.part(posts[0]).is_some(), "loose, and still there");
    assert!(world.free_jam(posts[0]));
    for &post in &posts {
        world.execute(Command::Retrofit(post)).unwrap();
        assert!(!world.batter(post), "straps hold");
    }
    assert!(short(&world) > 4.0, "strapped posts keep it out, {} m short", short(&world));
}
