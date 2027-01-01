//! How parts connect and carry each other.
use factory_rules::{
    Command, Place, World,
    layout::{Layout, Site, Solid},
    maths::{Pose, Vec3, vec3},
    parts::{Id, Kind, ORE},
};

fn yard() -> World {
    let solid = |x, y, z, half, name: &str| Solid::new(Pose::at(vec3(x, y, z)), half, name.into());
    World::new(Layout {
        spacing: 200.0,
        sites: vec![Site {
            name: "yard".into(),
            origin: Vec3::default(),
            solids: vec![
                solid(0.0, -0.5, 0.0, vec3(30.0, 0.5, 30.0), "ground"),
                solid(0.0, 6.0, -20.0, vec3(16.0, 6.0, 10.0), "cliff"),
            ],
            patch: None,
        }],
        ore_site: 0,
        ore_from: [-8.0, -9.6],
        ore_to: [8.0, 8.0],
        webs: 0,
    })
}

fn put(world: &mut World, kind: Kind, at: [f32; 3], on: Id, up: bool) -> Id {
    let at = vec3(at[0], at[1], at[2]);
    world.execute(Command::Place(Place { kind, at, yaw: 0, up, len: None, wid: None, on })).unwrap();
    world.last_id
}

fn place(world: &mut World, kind: Kind, at: [f32; 3], on: Id) -> Id {
    put(world, kind, at, on, false)
}

fn link(world: &mut World, from: Id, to: Id) -> Result<(), String> {
    world.execute(Command::Link { from, to })
}

/// Sets it going and waits for it to finish.
fn work(world: &mut World, id: Id) {
    world.execute(Command::Toggle(id)).unwrap();
    for _ in 0..60 * 20 {
        world.step(1.0 / 60.0);
    }
    let machine = &world.save().machines[world.find(id).unwrap()];
    assert_eq!(machine.state.status.to_string(), "ready");
}

fn at(world: &World, id: Id) -> Vec3 {
    world.pose(id).unwrap().origin
}

fn near(a: Vec3, b: [f32; 3]) {
    assert!(a.distance_to(vec3(b[0], b[1], b[2])) < 0.02, "{a:?} is not {b:?}");
}

#[test]
fn a_part_placed_on_a_hinge_swings_with_no_links_ram_or_power() {
    let mut world = yard();
    let hinge = place(&mut world, Kind::Hinge, [0.0, 2.0, 0.0], 0);
    let deck = place(&mut world, Kind::Deck, [1.075, 2.0, 0.0], hinge);
    assert_eq!(world.driver_of(deck), hinge);
    work(&mut world, hinge);
    near(at(&world, deck), [0.0, 3.075, 0.0]);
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
        work(&mut world, hinge);
        near(at(&world, deck), [-1.075, 3.075, 0.0]);
    }
}

#[test]
fn an_upright_hinge_is_a_door() {
    let mut world = yard();
    let hinge = put(&mut world, Kind::Hinge, [0.0, 1.0, 0.0], 0, true);
    let door = put(&mut world, Kind::Beam, [0.2, 1.6, 0.0], hinge, true);
    work(&mut world, hinge);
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
    world.execute(Command::Unlink(winch)).unwrap();
    link(&mut world, winch, flap).unwrap();
    assert_eq!((world.driver_of(flap), world.motor_of(hinge)), (hinge, winch));
    work(&mut world, hinge);
    near(at(&world, flap), [6.0, 3.075, 0.0]);
}

/// A lift with a hinged arm on it, and a smaller hinged arm on the end of that.
fn arm(world: &mut World) -> [Id; 6] {
    place(world, Kind::Wheel, [5.0, 0.75, 5.0], 0);
    let deck = place(world, Kind::Deck, [0.0, 0.075, 0.0], 0);
    let winch = place(world, Kind::Winch, [-3.0, 8.0, 0.0], 0);
    let shoulder = place(world, Kind::Hinge, [1.0, 0.225, 0.0], deck);
    let upper = place(world, Kind::Deck, [2.075, 0.225, 0.0], shoulder);
    let elbow = place(world, Kind::Hinge, [3.15, 0.225, 0.0], upper);
    let lower = place(world, Kind::Deck, [4.225, 0.225, 0.0], elbow);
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
    let winch = place(&mut world, Kind::Winch, [2.0, 8.0, 0.0], 0);
    world.execute(Command::Unlink(winch)).unwrap();
    link(&mut world, winch, second).unwrap();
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
    let chest = place(&mut world, Kind::Chest, [-4.0, 12.4, -14.0], 0);
    let smelter = place(&mut world, Kind::Smelter, [-4.0, 12.5, -12.5], 0);
    let crusher = place(&mut world, Kind::Crusher, [-4.0, 12.5, -11.0], 0);
    for (from, to) in [(miner, bin), (bin, crusher), (crusher, smelter), (smelter, chest), (winch, deck)] {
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
