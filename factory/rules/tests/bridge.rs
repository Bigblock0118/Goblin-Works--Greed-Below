//! Bridges over a gorge: how far each material reaches, and what may be taken away again.
use factory_land::Tool;
use factory_rules::{
    Command, Place, World,
    layout::{Block, Footprint, Layout, Site, Trail, Way},
    maths::vec3,
    parts::{Id, Kind},
};

/// Level ground at 0 with a gorge 40 m deep across it. Stone landings end at x = -23.5 and
/// x = 23.5, and a pier stands from -10.5 to -5.5, so the gaps are 13 m and 29 m.
fn gorge() -> World {
    let stone = |from: f32, to: f32| Block {
        at: [(from + to) / 2.0, -25.0, 0.0],
        half: [(to - from) / 2.0, 25.0, 4.0],
        kind: 1,
        rough: 0.0,
        round: 0.1,
        wander: 0.0, brow: 0.0, lean: 0.0,
    };
    let road = |from: f32, to: f32| Trail {
        from: [from, 0.0, 0.0],
        to: [to, 0.0, 0.0],
        width: 40.0,
        tall: 0.0,
        way: Way::Path,
    };
    World::new(Layout {
        spacing: 200.0,
        sites: vec![Site { name: "quarry".into(), origin: vec3(-96.0, 0.0, 0.0), solids: Vec::new() }],
        land: vec![stone(-40.0, -23.5), stone(-10.5, -5.5), stone(23.5, 40.0)],
        ore_site: 0,
        ore_from: [-8.0, -9.6],
        ore_to: [8.0, 8.0],
        seams: Vec::new(),
        carves: Vec::new(),
        trails: vec![
            road(-120.0, 120.0),
            Trail {
                from: [0.0, -40.0, -100.0],
                to: [0.0, -40.0, 100.0],
                width: 30.0,
                tall: 4.5,
                way: Way::Cut,
            },
        ],
        footprints: Vec::<Footprint>::new(),
        valley: true,
        webs: 12,
    })
}

const TOP: f32 = 0.075;

/// Lays a deck from one x to another, built onto `on`.
fn deck(world: &mut World, from: f32, to: f32, on: Id) -> Result<Id, String> {
    let at = vec3((from + to) / 2.0, TOP, 0.0);
    let (len, wid) = (Some(f64::from(to - from)), Some(2.0));
    world.execute(Command::Place(Place { kind: Kind::Deck, at, yaw: 0, up: false, len, wid, on }))?;
    Ok(world.last_id)
}

fn stronger(world: &mut World, id: Id) {
    world.execute(Command::Retrofit(id)).unwrap();
}

#[test]
fn oak_reaches_six_metres_and_no_gap_can_be_crossed_with_it() {
    let mut world = gorge();
    assert!(deck(&mut world, -25.0, -17.0, 0).unwrap_err().contains("Too far"), "6.5 m out");
    let near = deck(&mut world, -25.0, -18.0, 0).unwrap();
    assert!(deck(&mut world, -18.0, -16.5, near).unwrap_err().contains("Too far"));
    assert!(deck(&mut world, -18.0, -10.0, near).is_err(), "8 m back from the pier is too far too");
    // Out from the pier as well, and the two still do not meet.
    let pier = deck(&mut world, -16.0, -9.0, 0).unwrap();
    assert!(deck(&mut world, -18.0, -16.0, pier).is_err());
    // Nothing hangs free, and elsewhere building is as free as ever.
    assert!(deck(&mut world, 5.0, 7.0, 0).is_err());
    deck(&mut world, -60.0, -56.0, 0).unwrap();
    let high =
        Place { kind: Kind::Deck, at: vec3(-60.0, 9.0, 0.0), yaw: 0, up: false, len: None, wid: None, on: 0 };
    world.execute(Command::Place(high)).unwrap();
}

#[test]
fn strapped_oak_crosses_the_first_gap_and_steel_the_second() {
    let mut world = gorge();
    let first = deck(&mut world, -25.0, -18.0, 0).unwrap();
    stronger(&mut world, first);
    let second = deck(&mut world, -18.0, -10.0, first).unwrap();
    assert_eq!(world.part(second).unwrap().tier, 1, "built on as strong as the last");
    // Strapped oak from both sides of the long gap leaves it open.
    let out = deck(&mut world, -7.0, 0.0, 0).unwrap();
    stronger(&mut world, out);
    let more = deck(&mut world, 0.0, 8.0, out).unwrap();
    assert!(deck(&mut world, 8.0, 9.5, more).unwrap_err().contains("Too far"));
    assert!(deck(&mut world, 8.0, 16.0, more).is_err());
    stronger(&mut world, out);
    stronger(&mut world, more);
    let far = deck(&mut world, 8.0, 16.0, more).unwrap();
    let last = deck(&mut world, 16.0, 24.0, far).unwrap();
    assert_eq!(world.part(last).unwrap().tier, 2);
}

#[test]
fn what_holds_a_bridge_up_stays() {
    let mut world = gorge();
    let first = deck(&mut world, -25.0, -18.0, 0).unwrap();
    stronger(&mut world, first);
    let second = deck(&mut world, -18.0, -12.0, first).unwrap();
    assert!(world.execute(Command::Remove(vec![first])).unwrap_err().contains("holds up"));
    world.execute(Command::Remove(vec![first, second])).unwrap();
    world.execute(Command::Undo).unwrap();
    assert!(world.part(second).is_some());
    world.execute(Command::Remove(vec![second])).unwrap();
    world.execute(Command::Remove(vec![first])).unwrap();
}

#[test]
fn posts_from_below_hold_a_bridge_and_loose_fill_does_not() {
    let mut world = gorge();
    // Upright strapped beams from the bottom, one on top of the other.
    let mut under = 0;
    for i in 0..5 {
        let at = vec3(8.0, -36.0 + 8.0 * i as f32, 0.0);
        let post = Place { kind: Kind::Beam, at, yaw: 0, up: true, len: Some(8.0), wid: None, on: under };
        world.execute(Command::Place(post)).unwrap();
        under = world.last_id;
        if world.part(under).unwrap().tier == 0 {
            stronger(&mut world, under);
        }
    }
    let top = deck(&mut world, 7.0, 9.0, under).unwrap();
    assert!(deck(&mut world, 9.0, 17.0, top).is_err(), "tall posts have little left to give");
    world.execute(Command::Dig(Tool::Carve { at: [-90_000, 0, 20_000], radius: 2000 })).unwrap();
    let fill = Tool::Fill { at: [-22_500, -500, 0], radius: 1500 };
    assert!(world.execute(Command::Dig(fill)).unwrap_err().contains("bridge"));
}

#[test]
fn rails_cross_on_a_bridge_but_not_on_air() {
    let mut world = gorge();
    let rail = |x: f32, on: Id| {
        let at = vec3(x, 0.3, 0.0);
        Command::Place(Place { kind: Kind::Rail, at, yaw: 90, up: false, len: None, wid: None, on })
    };
    let first = deck(&mut world, -25.0, -18.0, 0).unwrap();
    world.execute(rail(-20.0, first)).unwrap();
    assert!(world.execute(rail(-14.0, 0)).is_err());
}
