//! How parts connect and carry each other.
use factory_rules::{
    Command, Place, World,
    layout::{Block, Layout, Site},
    maths::{Vec3, vec3},
    parts::{Id, Kind, ORE},
};

fn yard() -> World {
    let block = |at, half, kind| Block { at, half, kind, rough: 1.0, round: 0.2, wander: 0.0 };
    World::new(Layout {
        spacing: 200.0,
        sites: vec![Site { name: "yard".into(), origin: Vec3::default(), solids: Vec::new() }],
        land: vec![
            block([0.0, -10.0, 0.0], [36.0, 10.0, 36.0], 0),
            block([0.0, 2.0, -23.0], [36.0, 10.0, 13.0], 1),
        ],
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

fn put(world: &mut World, kind: Kind, at: [f32; 3], on: Id, up: bool) -> Id {
    let at = vec3(at[0], at[1], at[2]);
    world.execute(Command::Place(Place { kind, at, yaw: 0, up, len: None, wid: None, on })).unwrap();
    // As if the player ran every belt at once.
    world.wire_up(world.last_id);
    world.last_id
}

fn place(world: &mut World, kind: Kind, at: [f32; 3], on: Id) -> Id {
    put(world, kind, at, on, false)
}

fn link(world: &mut World, from: Id, to: Id) -> Result<(), String> {
    world.execute(Command::Link { from, to })
}

fn run(world: &mut World, seconds: f64) {
    for _ in 0..(seconds * 60.0) as usize {
        world.step(1.0 / 60.0);
    }
}

fn status(world: &World, id: Id) -> String {
    world.save().machines[world.find(id).unwrap()].state.status.to_string()
}

fn unlock(world: &mut World, hinge: Id) {
    world.execute(Command::Lock(hinge)).unwrap();
}

/// Sets it going and waits for it to finish.
fn work(world: &mut World, id: Id) {
    world.execute(Command::Toggle(id)).unwrap();
    run(world, 20.0);
    assert_eq!(status(world, id), "ready");
}

/// Keeps pushing or cranking, as a player does by holding T.
fn hold(world: &mut World, id: Id, seconds: f64) {
    world.execute(Command::Toggle(id)).unwrap();
    for _ in 0..(seconds * 10.0) as usize {
        world.execute(Command::Work(id)).unwrap();
        run(world, 0.1);
    }
}

/// A hinge with a deck standing out from it in mid-air, 6 m up.
fn flap(world: &mut World) -> (Id, Id) {
    let hinge = place(world, Kind::Hinge, [0.0, 6.0, 0.0], 0);
    (hinge, place(world, Kind::Deck, [1.075, 6.0, 0.0], hinge))
}

fn at(world: &World, id: Id) -> Vec3 {
    world.pose(id).unwrap().origin
}

fn near(a: Vec3, b: [f32; 3]) {
    assert!(a.distance_to(vec3(b[0], b[1], b[2])) < 0.02, "{a:?} is not {b:?}");
}

#[test]
fn a_locked_hinge_holds_still_and_an_unlocked_one_drops_its_load() {
    let mut world = yard();
    let (hinge, deck) = flap(&mut world);
    assert_eq!(world.driver_of(deck), hinge);
    run(&mut world, 5.0);
    near(at(&world, deck), [1.075, 6.0, 0.0]);
    assert!(world.execute(Command::Toggle(hinge)).is_err(), "it is locked");
    unlock(&mut world, hinge);
    run(&mut world, 0.3);
    let falling = at(&world, deck).y;
    assert!(falling < 5.95 && falling > 5.0, "it takes time to fall: {falling}");
    run(&mut world, 20.0);
    near(at(&world, deck), [0.0, 6.0 - 1.075, 0.0]);

    hold(&mut world, hinge, 4.0);
    near(at(&world, deck), [1.075, 6.0, 0.0]);
    world.execute(Command::Lock(deck)).unwrap();
    run(&mut world, 5.0);
    near(at(&world, deck), [1.075, 6.0, 0.0]);
    world
        .execute(Command::Place(Place {
            kind: Kind::Beam,
            at: vec3(1.5, 6.175, 0.0),
            yaw: 0,
            up: false,
            len: Some(1.0),
            wid: None,
            on: deck,
        }))
        .expect("locked where it was built, it can be built on");
}

#[test]
fn a_loose_deck_comes_to_rest_on_what_is_below_it() {
    let mut world = yard();
    let (hinge, deck) = flap(&mut world);
    place(&mut world, Kind::Beam, [1.5, 5.0, 0.0], 0);
    unlock(&mut world, hinge);
    run(&mut world, 10.0);
    assert_eq!(status(&world, hinge), "resting on beam");
    let low = at(&world, deck).y;
    assert!(low < 5.9 && low > 5.0, "{low}");
    world.execute(Command::Remove(vec![deck])).expect("what hangs loose can still be removed");
    world.execute(Command::Undo).unwrap();
    near(at(&world, deck), [1.075, 6.0, 0.0]);
}

#[test]
fn a_winch_lifts_a_hanging_deck_and_a_lock_stops_even_that() {
    let mut world = yard();
    let (hinge, deck) = flap(&mut world);
    unlock(&mut world, hinge);
    run(&mut world, 20.0);
    place(&mut world, Kind::Wheel, [-5.0, 0.75, 5.0], 0);
    let winch = place(&mut world, Kind::Winch, [-2.0, 9.0, 0.0], 0);
    link(&mut world, winch, deck).unwrap();
    work(&mut world, hinge);
    near(at(&world, deck), [0.0, 7.075, 0.0]);
    unlock(&mut world, hinge);
    assert!(world.execute(Command::Toggle(winch)).is_err());
    run(&mut world, 5.0);
    assert_eq!(status(&world, hinge), "locked");
    near(at(&world, deck), [0.0, 7.075, 0.0]);
}

#[test]
fn a_rope_must_pull_the_right_way() {
    let mut world = yard();
    let (_, deck) = flap(&mut world);
    let winch = place(&mut world, Kind::Winch, [3.0, 0.3, 0.0], 0);
    assert!(link(&mut world, winch, deck).unwrap_err().contains("can't pull it open"));
    let sheave = place(&mut world, Kind::Sheave, [-1.0, 9.0, 0.0], 0);
    assert_eq!(world.part(winch).unwrap().to, sheave, "the idle winch takes the pulley");
    link(&mut world, sheave, deck).unwrap();
    assert_eq!(world.motor_of(world.driver_of(deck)), winch);
}

#[test]
fn a_winch_is_cranked_by_hand_without_a_belt() {
    let mut world = yard();
    let deck = place(&mut world, Kind::Deck, [0.0, 0.075, 0.0], 0);
    let winch = place(&mut world, Kind::Winch, [0.0, 8.0, 0.0], 0);
    assert_eq!(world.load_of(winch), deck);
    hold(&mut world, winch, 2.0);
    run(&mut world, 3.0);
    let height = at(&world, deck).y;
    assert!(height > 1.3 && height < 1.9, "it stops when you let go, and holds: {height}");
    assert_eq!(status(&world, winch), "waiting to be cranked");
}

#[test]
fn belts_carry_power_over_pulleys_and_through_clutches() {
    let mut world = yard();
    place(&mut world, Kind::Wheel, [-20.0, 0.75, 5.0], 0);
    let crusher = place(&mut world, Kind::Crusher, [5.0, 0.5, 5.0], 0);
    run(&mut world, 0.1);
    assert_eq!(status(&world, crusher), "no belt");
    let pulley = place(&mut world, Kind::Pulley, [-7.0, 1.0, 5.0], 0);
    assert_eq!(world.part(crusher).unwrap().from, pulley, "the new pulley reaches both");
    assert!(world.turning(crusher));
    let clutch = place(&mut world, Kind::Clutch, [0.0, 1.0, 5.0], 0);
    assert_eq!(world.part(clutch).unwrap().from, pulley);
    link(&mut world, clutch, crusher).unwrap();
    assert!(world.turning(crusher));
    world.execute(Command::Toggle(clutch)).unwrap();
    assert!(!world.turning(crusher) && world.turning(pulley));
    assert!(link(&mut world, crusher, pulley).is_ok(), "named in either order");
    assert!(world.turning(crusher));
    link(&mut world, pulley, clutch).unwrap();
    let second = place(&mut world, Kind::Pulley, [3.0, 1.0, 8.0], 0);
    link(&mut world, clutch, second).unwrap();
    assert!(link(&mut world, second, clutch).is_err() || world.part(clutch).unwrap().from == pulley);
}

#[test]
fn a_belt_goes_around_the_cliff_not_through_it() {
    let mut world = yard();
    let wheel = place(&mut world, Kind::Wheel, [0.0, 12.75, -14.0], 0);
    let miner = place(&mut world, Kind::Miner, [0.0, 0.5, -8.0], 0);
    assert_eq!(world.part(miner).unwrap().from, 0);
    assert!(link(&mut world, wheel, miner).unwrap_err().contains("would hit the ground"));
    place(&mut world, Kind::Pulley, [0.0, 14.0, -9.0], 0);
    assert!(world.turning(miner));
}

#[test]
fn a_hinge_built_on_the_deck_can_swing_it_named_in_either_order() {
    for swap in [false, true] {
        let mut world = yard();
        let deck = place(&mut world, Kind::Deck, [0.0, 2.0, 0.0], 0);
        let hinge = place(&mut world, Kind::Hinge, [-1.075, 2.0, 0.0], deck);
        assert_eq!(world.driver_of(deck), 0, "it might be meant to hold something else");
        let (from, to) = if swap { (deck, hinge) } else { (hinge, deck) };
        link(&mut world, from, to).unwrap();
        unlock(&mut world, hinge);
        hold(&mut world, hinge, 4.0);
        near(at(&world, deck), [-1.075, 3.075, 0.0]);
    }
}

#[test]
fn an_upright_hinge_is_a_door() {
    let mut world = yard();
    let hinge = put(&mut world, Kind::Hinge, [0.0, 1.0, 0.0], 0, true);
    let door = put(&mut world, Kind::Beam, [0.2, 1.6, 0.0], hinge, true);
    unlock(&mut world, hinge);
    hold(&mut world, hinge, 4.0);
    run(&mut world, 5.0);
    let moved = at(&world, door);
    assert!((moved.y - 1.6).abs() < 0.001 && moved.x.abs() < 0.01 && moved.z.abs() > 0.19, "{moved:?}");
}

#[test]
fn a_ram_pushes_and_a_winch_pulls_a_hinge_open() {
    let mut world = yard();
    place(&mut world, Kind::Wheel, [5.0, 0.75, 5.0], 0);
    let ram = place(&mut world, Kind::Ram, [0.0, 0.5, 0.0], 0);
    let deck = place(&mut world, Kind::Deck, [0.0, 1.075, 0.0], ram);
    work(&mut world, ram);
    near(at(&world, deck), [0.0, 1.955, 0.0]);

    let hinge = place(&mut world, Kind::Hinge, [6.0, 2.0, 0.0], 0);
    let flap = place(&mut world, Kind::Deck, [7.075, 2.0, 0.0], hinge);
    let winch = place(&mut world, Kind::Winch, [4.0, 6.0, 0.0], 0);
    link(&mut world, winch, flap).unwrap();
    unlock(&mut world, hinge);
    assert_eq!((world.driver_of(flap), world.motor_of(hinge)), (hinge, winch));
    work(&mut world, hinge);
    near(at(&world, flap), [6.0, 3.075, 0.0]);
}

/// A lift with a hinged arm on it, and a smaller hinged arm on the end of that.
fn arm(world: &mut World) -> [Id; 6] {
    place(world, Kind::Wheel, [5.0, 0.75, 5.0], 0);
    let deck = place(world, Kind::Deck, [0.0, 0.075, 0.0], 0);
    let winch = place(world, Kind::Winch, [-3.0, 0.3, 4.0], 0);
    place(world, Kind::Sheave, [0.0, 8.0, 0.0], 0);
    let shoulder = place(world, Kind::Hinge, [1.0, 0.225, 0.0], deck);
    let upper = place(world, Kind::Deck, [2.075, 0.225, 0.0], shoulder);
    let elbow = place(world, Kind::Hinge, [3.15, 0.225, 0.0], upper);
    let lower = place(world, Kind::Deck, [4.225, 0.225, 0.0], elbow);
    for _ in 0..6 {
        world.execute(Command::Adjust { id: winch, direction: -1, wide: false }).unwrap(); // Room for the arm.
    }
    for hinge in [shoulder, elbow] {
        let wheel = world.save().machines[0].id;
        link(world, wheel, hinge).unwrap(); // A hinge can be turned straight from a belt.
        unlock(world, hinge);
    }
    [deck, winch, shoulder, upper, elbow, lower]
}

#[test]
fn moving_parts_carry_other_moving_parts() {
    let mut world = yard();
    let [deck, winch, shoulder, upper, elbow, lower] = arm(&mut world);
    let drivers = [deck, shoulder, upper, elbow, lower].map(|id| world.driver_of(id));
    assert_eq!(drivers, [winch, winch, shoulder, shoulder, elbow]);
    work(&mut world, elbow);
    near(at(&world, lower), [3.15, 1.3, 0.0]);
    work(&mut world, shoulder);
    near(at(&world, upper), [1.0, 1.3, 0.0]);
    near(at(&world, lower), [-0.075, 2.375, 0.0]);
    let rise = world.part(winch).unwrap().set as f32;
    work(&mut world, winch);
    near(at(&world, deck), [0.0, 0.075 + rise, 0.0]);
    near(at(&world, lower), [-0.075, 2.375 + rise, 0.0]);

    let mut copy = yard();
    copy.restore(world.save().clone());
    assert_eq!(copy.pose(lower), world.pose(lower), "a reload puts every joint back");
    for id in [winch, shoulder, elbow] {
        work(&mut world, id);
    }
    near(at(&world, lower), [4.225, 0.225, 0.0]);
}

#[test]
fn an_arm_on_a_lift_still_stops_at_what_it_hits() {
    let mut world = yard();
    let [.., shoulder, _, _, lower] = arm(&mut world);
    let beam = place(&mut world, Kind::Beam, [3.0, 3.0, 0.0], 0);
    world.execute(Command::Toggle(shoulder)).unwrap();
    for _ in 0..600 {
        world.step(1.0 / 60.0);
    }
    let shoulder = &world.save().machines[world.find(shoulder).unwrap()].state;
    assert_eq!(shoulder.status.to_string(), "jammed by beam");
    assert!(at(&world, lower).y > 0.5 && world.part(beam).is_some());
}

#[test]
fn nothing_can_move_itself() {
    let mut world = yard();
    let [deck, winch, shoulder, ..] = arm(&mut world);
    assert!(link(&mut world, shoulder, deck).is_err(), "the lift already moves the deck it stands on");
    let save = world.save().clone();
    // A save that says so anyway must not hang or crash.
    let mut looped = save.clone();
    for machine in &mut looped.machines {
        if machine.id == shoulder {
            machine.part.to = winch;
        } else if machine.id == winch {
            machine.part.to = shoulder;
        }
    }
    world.restore(looped);
    world.step(1.0 / 60.0);
}

#[test]
fn what_is_joined_moves_together() {
    let mut world = yard();
    place(&mut world, Kind::Wheel, [5.0, 0.75, 5.0], 0);
    let first = place(&mut world, Kind::Deck, [0.0, 0.075, 0.0], 0);
    let second = place(&mut world, Kind::Deck, [2.0, 0.075, 0.0], first);
    let apart = place(&mut world, Kind::Deck, [-2.0, 0.075, 0.0], 0);
    let chest = place(&mut world, Kind::Chest, [-2.0, 0.55, 0.0], apart);
    world.execute(Command::Group(vec![first, apart])).unwrap();
    let winch = place(&mut world, Kind::Winch, [0.0, 8.0, 0.0], 0);
    assert_eq!(world.part(second).unwrap().on, first);
    let mut moved = world.moves(winch);
    moved.sort();
    assert_eq!(moved, [first, second, apart, chest]);
}

#[test]
fn a_quarry_line_connects_itself() {
    let mut world = yard();
    place(&mut world, Kind::Wheel, [0.0, 12.75, -14.0], 0);
    let miner = place(&mut world, Kind::Miner, [-6.2, 0.5, -8.9], 0);
    let deck = place(&mut world, Kind::Deck, [-4.0, 0.075, -8.9], 0);
    let bin = place(&mut world, Kind::Bin, [-4.4, 0.55, -8.9], deck);
    let winch = place(&mut world, Kind::Winch, [-2.0, 12.3, -10.5], 0);
    let sheave = place(&mut world, Kind::Sheave, [-4.0, 14.35, -8.9], 0);
    place(&mut world, Kind::Wheel, [-7.0, 0.75, -6.0], 0);
    let chest = place(&mut world, Kind::Chest, [-4.0, 12.4, -14.0], 0);
    let smelter = place(&mut world, Kind::Smelter, [-4.0, 12.5, -12.5], 0);
    let crusher = place(&mut world, Kind::Crusher, [-4.0, 12.5, -11.0], 0);
    for (from, to) in
        [(miner, bin), (bin, crusher), (crusher, smelter), (smelter, chest), (winch, sheave), (sheave, deck)]
    {
        assert_eq!(world.part(from).unwrap().to, to, "{:?}", world.part(from).unwrap().kind);
    }
    for _ in 0..300 * 60 {
        world.step(1.0 / 60.0);
    }
    assert!(world.save().machines[world.find(chest).unwrap()].state.input >= 20);
    assert_eq!(world.iron_total(), ORE);
}

#[test]
fn one_undo_takes_back_a_part_and_its_links() {
    let mut world = yard();
    let hinge = place(&mut world, Kind::Hinge, [0.0, 2.0, 0.0], 0);
    let deck = place(&mut world, Kind::Deck, [1.075, 2.0, 0.0], hinge);
    world.execute(Command::Undo).unwrap();
    assert!(world.part(deck).is_none() && world.part(hinge).unwrap().to == 0);
    world.execute(Command::Redo).unwrap();
    assert!(world.part(hinge).unwrap().to == deck && world.driver_of(deck) == hinge);
}
