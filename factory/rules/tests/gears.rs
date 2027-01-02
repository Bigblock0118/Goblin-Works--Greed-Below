//! Gears, driveshafts and the mechanical logic that works them.
use factory_rules::{
    Command, Place, World,
    layout::{Block, Layout, Site},
    maths::{Vec3, vec3},
    parts::{ALL, FLIP, Id, Kind, NONE},
};

fn yard() -> World {
    let land = Block { at: [0.0, -10.0, 0.0], half: [36.0, 10.0, 36.0], kind: 0, rough: 1.0, round: 0.2, wander: 0.0 };
    World::new(Layout {
        spacing: 200.0,
        sites: vec![Site { name: "yard".into(), origin: Vec3::default(), solids: Vec::new() }],
        land: vec![land],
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

/// Places one on its own, turned `yaw` degrees and cut to `len`.
fn put(world: &mut World, kind: Kind, at: [f32; 3], yaw: i64, len: f64) -> Id {
    let at = vec3(at[0], at[1], at[2]);
    let place = Place { kind, at, yaw, up: false, len: Some(len), wid: None, on: 0 };
    world.execute(Command::Place(place)).unwrap_or_else(|why| panic!("{kind:?} at {at:?}: {why}"));
    // As if the player ran every belt at once.
    world.wire_up(world.last_id);
    world.last_id
}

fn link(world: &mut World, from: Id, to: Id) {
    world.execute(Command::Link { from, to }).unwrap();
}

/// Points at a part and places another on it, as a player does.
fn mount(world: &mut World, kind: Kind, len: f64, on: Id, hit: Vec3, normal: Vec3) -> Id {
    let place = Place { kind, at: hit, yaw: 0, up: false, len: Some(len), wid: None, on };
    let mut why = String::from("nowhere to go");
    for place in world.mounts(&place, hit, normal) {
        match world.execute(Command::Place(place)) {
            Ok(()) => return world.last_id,
            Err(problem) => why = problem,
        }
    }
    panic!("{kind:?}: {why}");
}

fn run(world: &mut World, seconds: f64) {
    for _ in 0..(seconds * 60.0).round() as usize {
        world.step(1.0 / 60.0);
    }
}

fn status(world: &World, id: Id) -> String {
    world.save().machines[world.find(id).unwrap()].state.status.to_string()
}

fn at(world: &World, id: Id) -> Vec3 {
    world.pose(id).unwrap().origin
}

fn near(a: Vec3, b: Vec3, why: &str) {
    assert!(a.distance_to(b) < 0.001, "{why}: {a:?} is not {b:?}");
}

fn speed(world: &World, id: Id, wanted: f64) {
    let speed = world.speed(id);
    assert!(
        (speed - wanted).abs() < 0.001,
        "{:?} turns at {speed}, not {wanted}",
        world.part(id).unwrap().kind
    );
}

fn adjust(world: &mut World, id: Id, times: usize) {
    for _ in 0..times {
        world.execute(Command::Adjust { id, direction: 1, wide: false }).unwrap();
    }
}

/// A waterwheel at 5 m with a driveshaft out of its front, along z.
fn driven_shaft(world: &mut World) -> (Id, Id) {
    let wheel = put(world, Kind::Wheel, [0.0, 5.0, 0.0], 0, 1.0);
    let shaft = mount(world, Kind::Shaft, 4.0, wheel, vec3(0.0, 5.0, 0.25), Vec3::BACK);
    speed(world, shaft, 1.0);
    (wheel, shaft)
}

#[test]
fn gears_trade_speed_for_strength_and_reverse_each_other() {
    let mut world = yard();
    let (_, shaft) = driven_shaft(&mut world);
    let small = mount(&mut world, Kind::Gear, 0.5, shaft, vec3(0.06, 5.0, 1.27), Vec3::RIGHT);
    near(at(&world, small), vec3(0.0, 5.0, 1.25), "it threads onto the shaft");
    let big = mount(&mut world, Kind::Gear, 1.0, small, vec3(0.25, 5.0, 1.25), Vec3::RIGHT);
    near(at(&world, big), vec3(0.75, 5.0, 1.25), "its teeth meet the small one's");
    speed(&world, small, 1.0);
    speed(&world, big, -0.5);
    let idler = mount(&mut world, Kind::Gear, 1.0, big, vec3(1.25, 5.0, 1.25), Vec3::RIGHT);
    speed(&world, idler, 0.5);
    let out = mount(&mut world, Kind::Shaft, 2.0, idler, vec3(1.75, 5.0, 1.35), Vec3::BACK);
    speed(&world, out, 0.5);
    let winch = mount(&mut world, Kind::Winch, 1.0, out, vec3(1.75, 5.0, 3.35), Vec3::BACK);
    speed(&world, winch, 0.5);
    assert_eq!(world.capacity_of(winch), 24, "half as fast, twice as strong");
    assert_eq!(world.part(winch).unwrap().from, 0, "a shaft is enough");
    run(&mut world, 0.1);
    assert_eq!(status(&world, big), "turning backwards at 10 rpm");
}

#[test]
fn a_reversed_winch_runs_the_other_way() {
    let mut world = yard();
    let (_, shaft) = driven_shaft(&mut world);
    let first = mount(&mut world, Kind::Gear, 1.0, shaft, vec3(0.06, 5.0, 4.0), Vec3::RIGHT);
    let second = mount(&mut world, Kind::Gear, 1.0, first, vec3(0.5, 5.0, 4.0), Vec3::RIGHT);
    let middle = at(&world, second);
    let winch = mount(&mut world, Kind::Winch, 1.0, second, middle, Vec3::BACK);
    let z = at(&world, winch).z;
    let deck = put(&mut world, Kind::Deck, [1.0, 0.075, z], 0, 1.0);
    assert_eq!(world.load_of(winch), deck);
    run(&mut world, 5.0);
    assert!(at(&world, deck).y > 1.0, "backwards, it goes up while it is set to go down");
}

#[test]
fn bevel_gears_turn_a_corner() {
    let mut world = yard();
    let (_, shaft) = driven_shaft(&mut world);
    let first = mount(&mut world, Kind::Bevel, 1.0, shaft, vec3(0.0, 5.0, 4.25), Vec3::BACK);
    let end = at(&world, first) + vec3(0.4, 0.0, 0.1);
    let second = mount(&mut world, Kind::Bevel, 0.5, first, end, Vec3::BACK);
    speed(&world, second, if world.speed(second) > 0.0 { 2.0 } else { -2.0 });
    let middle = at(&world, second);
    let out = mount(&mut world, Kind::Shaft, 2.0, second, middle + vec3(0.1, 0.0, 0.0), Vec3::RIGHT);
    speed(&world, out, world.speed(second));
    let axis = world.pose(out).unwrap().basis * Vec3::RIGHT;
    assert!(axis.x.abs() > 0.99, "the new shaft leaves sideways: {axis:?}");
    let middle = at(&world, first);
    let up = mount(&mut world, Kind::Bevel, 1.0, first, middle + vec3(0.0, 0.4, 0.1), Vec3::BACK);
    assert!(world.part(up).unwrap().up && world.speed(up).abs() == 1.0, "and one leads straight up");
}

#[test]
fn gears_in_a_triangle_are_stuck_and_say_so() {
    let mut world = yard();
    let (_, shaft) = driven_shaft(&mut world);
    let a = mount(&mut world, Kind::Gear, 1.0, shaft, vec3(0.06, 5.0, 2.0), Vec3::RIGHT);
    let b = mount(&mut world, Kind::Gear, 1.0, a, vec3(0.5, 5.0, 2.0), Vec3::RIGHT);
    speed(&world, b, -1.0);
    let c = put(&mut world, Kind::Gear, [0.5, 5.0 + 0.866, 2.0], 0, 1.0);
    run(&mut world, 0.1);
    for id in [a, b, c, shaft] {
        assert_eq!(status(&world, id), "stuck, its gears fight each other");
    }
    world.execute(Command::Remove(vec![c])).unwrap();
    speed(&world, b, -1.0);
}

#[test]
fn a_driveshaft_runs_at_an_angle_between_universal_joints() {
    let mut world = yard();
    let (_, shaft) = driven_shaft(&mut world);
    let near = mount(&mut world, Kind::Joint, 1.0, shaft, vec3(0.0, 5.0, 4.25), Vec3::BACK);
    let far = put(&mut world, Kind::Joint, [2.0, 3.0, 9.0], 90, 1.0);
    let end = mount(&mut world, Kind::Shaft, 1.0, far, vec3(2.0, 3.0, 9.15), Vec3::BACK);
    speed(&world, end, 0.0);
    link(&mut world, far, near);
    speed(&world, end, 1.0);
    let steep = put(&mut world, Kind::Joint, [6.0, 5.0, 6.0], 90, 1.0);
    let why = world.execute(Command::Link { from: near, to: steep }).unwrap_err();
    assert!(why.contains("already has"), "{why}");
    world.execute(Command::Unlink(near)).unwrap();
    world.execute(Command::Unlink(far)).unwrap();
    speed(&world, end, 0.0);
    let why = world.execute(Command::Link { from: near, to: steep }).unwrap_err();
    assert!(why.contains("45 degrees"), "{why}");
}

#[test]
fn a_shaft_drives_a_machine_and_a_belt_runs_across_it() {
    let mut world = yard();
    let (_, shaft) = driven_shaft(&mut world);
    let crusher = put(&mut world, Kind::Crusher, [0.0, 5.0, 4.75], 0, 1.0);
    speed(&world, crusher, 1.0);
    assert_eq!(world.part(crusher).unwrap().from, 0);
    let along = put(&mut world, Kind::Pulley, [0.0, 7.0, 15.0], 0, 1.0);
    let why = world.execute(Command::Link { from: shaft, to: along }).unwrap_err();
    assert!(why.contains("across a driveshaft"), "{why}");
    let across = put(&mut world, Kind::Pulley, [8.0, 5.0, 2.0], 0, 1.0);
    link(&mut world, shaft, across);
    speed(&world, across, 1.0);
}

#[test]
fn an_overloaded_waterwheel_slows_down() {
    let mut world = yard();
    let wheel = put(&mut world, Kind::Wheel, [0.0, 5.0, 0.0], 0, 1.0);
    let crushers: Vec<Id> =
        (0..10).map(|i| put(&mut world, Kind::Crusher, [i as f32 - 5.0, 0.5, 6.0], 0, 1.0)).collect();
    speed(&world, crushers[0], 0.5);
    run(&mut world, 0.1);
    assert_eq!(status(&world, wheel), "overloaded, 10 rpm, needs 200 of 100 power");
    world.execute(Command::Remove(crushers[5..].to_vec())).unwrap();
    speed(&world, crushers[0], 1.0);
}

#[test]
fn machines_run_only_between_their_least_and_most_speed() {
    // A gear on the waterwheel's shaft, one that it turns, and a winch on that.
    let geared = |first: f64, second: f64| {
        let mut world = yard();
        let (wheel, shaft) = driven_shaft(&mut world);
        let a = mount(&mut world, Kind::Gear, first, shaft, vec3(0.06, 5.0, 4.0), Vec3::RIGHT);
        let rim = vec3(first as f32 * 0.5, 5.0, 4.0);
        let b = mount(&mut world, Kind::Gear, second, a, rim, Vec3::RIGHT);
        let middle = at(&world, b);
        let winch = mount(&mut world, Kind::Winch, 1.0, b, middle, Vec3::BACK);
        let z = at(&world, winch).z;
        let deck = put(&mut world, Kind::Deck, [middle.x, 0.075, z], 0, 1.0);
        assert_eq!(world.load_of(winch), deck);
        run(&mut world, 3.0);
        (at(&world, deck).y > 0.2, status(&world, winch), world.power(winch).unwrap(), status(&world, wheel))
    };
    let (moved, _, power, wheel) = geared(1.0, 2.0);
    assert!(moved);
    assert_eq!((power.rpm, power.takes, power.needs, power.gives), (-10.0, 10.0, 10.0, 100.0));
    assert_eq!(wheel, "20 rpm, 10 of 100 power used");
    let (moved, why, power, _) = geared(2.0, 0.5);
    assert!(!moved && power.takes == 80.0, "what is joined counts, running or not");
    assert_eq!(why, "too fast, 80 of at most 60 rpm");
}

#[test]
fn a_badly_overloaded_waterwheel_runs_nothing_and_its_numbers_still_add_up() {
    let mut world = yard();
    let wheel = put(&mut world, Kind::Wheel, [0.0, 5.0, 0.0], 0, 1.0);
    let crushers: Vec<Id> =
        (0..12).map(|i| put(&mut world, Kind::Crusher, [i as f32 - 6.0, 0.5, 6.0], 0, 1.0)).collect();
    run(&mut world, 0.1);
    assert_eq!(status(&world, crushers[0]), "too slow, 8.3 of at least 10 rpm");
    for stopped in [false, true] {
        if stopped {
            world.execute(Command::Power).unwrap();
        }
        let sum: f64 = crushers.iter().map(|&id| world.power(id).unwrap().takes).sum();
        let power = world.power(wheel).unwrap();
        assert_eq!((sum, power.needs, power.gives), (240.0, 240.0, 100.0));
        assert_eq!(world.power(crushers[0]).unwrap().geared, 20.0);
    }
}

#[test]
fn chained_waterwheels_add_up() {
    let mut world = yard();
    let first = put(&mut world, Kind::Wheel, [0.0, 5.0, 0.0], 0, 1.0);
    let crushers: Vec<Id> =
        (0..15).map(|i| put(&mut world, Kind::Crusher, [i as f32 - 7.0, 0.5, 6.0], 0, 1.0)).collect();
    speed(&world, crushers[0], 1.0 / 3.0);
    let beside = mount(&mut world, Kind::Wheel, 1.0, first, vec3(0.3, 5.0, 0.25), Vec3::BACK);
    near(at(&world, beside), vec3(0.0, 5.0, 0.5), "side by side on one axle");
    speed(&world, crushers[0], 2.0 / 3.0);
    let apart = put(&mut world, Kind::Wheel, [-8.0, 5.0, 0.0], 0, 1.0);
    speed(&world, crushers[0], 2.0 / 3.0);
    for _ in 0..2 {
        link(&mut world, apart, first); // A second time changes nothing.
        speed(&world, crushers[0], 1.0);
    }
    run(&mut world, 0.1);
    assert_eq!(status(&world, apart), "20 rpm, 300 of 300 power used");
}

#[test]
fn a_waterwheel_can_join_a_belt_that_already_runs() {
    for swap in [false, true] {
        let mut world = yard();
        let first = put(&mut world, Kind::Wheel, [0.0, 5.0, 0.0], 0, 1.0);
        let pulley = put(&mut world, Kind::Pulley, [5.0, 5.0, 0.0], 0, 1.0);
        let second = put(&mut world, Kind::Wheel, [10.0, 5.0, 0.0], 0, 1.0);
        assert_eq!(world.part(pulley).unwrap().from, first);
        let (from, to) = if swap { (second, pulley) } else { (pulley, second) };
        link(&mut world, from, to);
        link(&mut world, pulley, first); // Already joined, whichever is named first.
        run(&mut world, 0.1);
        assert_eq!(status(&world, first), "20 rpm, 0 of 200 power used");
        assert_eq!(world.part(pulley).unwrap().from, first);
    }
}

/// Two speeds from one shaft: each pair of gears has a clutch, and a lever lets one out at a time.
fn gearbox(world: &mut World) -> [Id; 2] {
    driven_shaft(world);
    // A 1 to 1 pair and a 1 to 2 pair, each onto its own clutch. Both end on the output shaft.
    let pairs = [(1.25, 1.0, 1.0), (3.25, 0.5, 1.5)];
    let mut clutches = Vec::new();
    for (z, first, second) in pairs {
        put(world, Kind::Gear, [0.0, 5.0, z], 0, first);
        put(world, Kind::Gear, [1.0, 5.0, z], 0, second);
        clutches.push(put(world, Kind::Clutch, [1.0, 5.0, z + 0.35], 90, 1.0));
    }
    [clutches[0], clutches[1]]
}

#[test]
fn a_lever_shifts_a_gearbox_built_from_gears_and_clutches() {
    let mut world = yard();
    let clutches = gearbox(&mut world);
    // Each clutch turns a gear that meshes with one on the output shaft, 1 m further along x.
    let output = put(&mut world, Kind::Shaft, [2.0, 5.0, 3.0], 90, 4.0);
    for (clutch, z) in clutches.into_iter().zip([1.95, 3.95]) {
        put(&mut world, Kind::Gear, [1.0, 5.0, z], 0, 1.0);
        put(&mut world, Kind::Gear, [2.0, 5.0, z], 0, 1.0);
        assert!(world.part(clutch).unwrap().from == 0, "in line with a gear, it needs no belt");
    }
    run(&mut world, 0.1);
    assert_eq!(status(&world, output), "stuck, its gears fight each other", "both speeds at once");

    let lever = put(&mut world, Kind::Lever, [4.0, 0.35, 2.0], 0, 1.0);
    let not = put(&mut world, Kind::Linkage, [4.0, 0.2, 4.0], 0, 1.0);
    link(&mut world, lever, clutches[0]);
    link(&mut world, lever, not);
    adjust(&mut world, not, 2);
    assert_eq!(world.part(not).unwrap().set, NONE);
    link(&mut world, clutches[1], not); // Named in either order.
    run(&mut world, 0.1);
    speed(&world, output, 1.0);
    world.execute(Command::Toggle(lever)).unwrap();
    run(&mut world, 0.1);
    speed(&world, output, 1.0 / 3.0);
    assert!(world.execute(Command::Toggle(clutches[0])).is_err(), "the rod holds it");

    let mut copy = yard();
    copy.restore(world.save().clone());
    speed(&copy, output, 1.0 / 3.0);
}

#[test]
fn linkages_do_logic() {
    let mut world = yard();
    let levers = [0.0, 1.0].map(|x| put(&mut world, Kind::Lever, [x, 0.35, 0.0], 0, 1.0));
    let gates: Vec<Id> = (0..4)
        .map(|i| {
            let gate = put(&mut world, Kind::Linkage, [i as f32, 0.2, 3.0], 0, 1.0);
            adjust(&mut world, gate, i);
            for lever in levers {
                link(&mut world, lever, gate);
            }
            gate
        })
        .collect();
    assert_eq!((world.part(gates[1]).unwrap().set, world.part(gates[3]).unwrap().set), (ALL, FLIP));
    let timer = put(&mut world, Kind::Timer, [5.0, 0.3, 3.0], 0, 1.0);
    link(&mut world, gates[1], timer);
    let pulled = |world: &World, id: Id| world.save().machines[world.find(id).unwrap()].state.goal == 1;
    let read = |world: &World| [0, 1, 2, 3].map(|i| pulled(world, gates[i]));
    let mut expect = |throw: Option<usize>, wanted: [bool; 4]| {
        if let Some(lever) = throw {
            world.execute(Command::Toggle(levers[lever])).unwrap();
        }
        run(&mut world, 0.1);
        assert_eq!(read(&world), wanted);
    };
    // Any, all, none, and the other way each time.
    expect(None, [false, false, true, false]);
    expect(Some(0), [true, false, false, true]);
    expect(Some(1), [true, true, false, true]);
    run(&mut world, 2.5);
    assert!(!pulled(&world, timer) && status(&world, timer) == "counting");
    run(&mut world, 0.6);
    assert!(pulled(&world, timer));
    for lever in levers {
        world.execute(Command::Toggle(lever)).unwrap();
    }
    run(&mut world, 0.1);
    assert_eq!(read(&world), [false, false, true, true], "it remembers");
    assert!(!pulled(&world, timer));
}

#[test]
fn a_lift_runs_itself_with_trip_plates_and_a_linkage() {
    let mut world = yard();
    put(&mut world, Kind::Wheel, [6.0, 0.75, 6.0], 0, 1.0);
    let deck = put(&mut world, Kind::Deck, [0.0, 0.075, 0.0], 0, 2.0);
    let winch = put(&mut world, Kind::Winch, [0.0, 8.0, 0.0], 0, 1.0);
    let high = world.part(winch).unwrap().set as f32 + 0.075;
    let trips = [0.1, high].map(|y| put(&mut world, Kind::Trip, [1.3, y, 0.0], 0, 1.0));
    // Either plate changes the way it goes.
    let flip = put(&mut world, Kind::Linkage, [3.0, 4.0, 0.0], 0, 1.0);
    for trip in trips {
        link(&mut world, trip, flip);
    }
    adjust(&mut world, flip, 3);
    link(&mut world, flip, winch);
    let (mut low, mut top, mut turns, mut last) = (9.0f32, 0.0f32, 0, 0);
    for _ in 0..60 * 60 {
        world.step(1.0 / 60.0);
        let y = at(&world, deck).y;
        (low, top) = (low.min(y), top.max(y));
        let goal = world.save().machines[world.find(winch).unwrap()].state.goal;
        turns += i32::from(goal != last);
        last = goal;
    }
    assert!(turns >= 8 && low < 0.3 && top > high - 0.3, "{turns} turns between {low} and {top}");
}

#[test]
fn a_governor_and_a_rod_work_a_hinge() {
    let mut world = yard();
    let (_, shaft) = driven_shaft(&mut world);
    let governor = mount(&mut world, Kind::Governor, 1.0, shaft, vec3(0.06, 5.0, 2.0), Vec3::RIGHT);
    let hinge = put(&mut world, Kind::Hinge, [6.0, 4.0, 2.0], 0, 1.0);
    let deck = put(&mut world, Kind::Deck, [7.075, 4.0, 2.0], 0, 2.0);
    assert_eq!(world.driver_of(deck), hinge);
    world.execute(Command::Power).unwrap();
    link(&mut world, governor, hinge);
    run(&mut world, 1.0);
    assert!(at(&world, deck).y > 3.99, "the shaft stands still, so it is locked");
    world.execute(Command::Power).unwrap();
    run(&mut world, 1.0);
    assert!(at(&world, deck).y < 3.9, "the shaft turns, so the lock is drawn");
}

#[test]
fn rods_and_gears_are_copied_removed_and_undone_together() {
    let mut world = yard();
    let (_, shaft) = driven_shaft(&mut world);
    let governor = mount(&mut world, Kind::Governor, 1.0, shaft, vec3(0.06, 5.0, 2.0), Vec3::RIGHT);
    let linkage = put(&mut world, Kind::Linkage, [3.0, 4.0, 2.0], 0, 1.0);
    link(&mut world, governor, linkage);
    let ids = vec![governor, linkage];
    world.execute(Command::Blueprint { name: "copy".into(), ids }).unwrap();
    world.execute(Command::Stamp { name: "copy".into(), at: vec3(-6.0, 5.0, 2.0), yaw: 90, mirror: false }).unwrap();
    assert_eq!(world.part(world.last_id + 1).unwrap().rods, [world.last_id]);
    world.execute(Command::Undo).unwrap();
    world.execute(Command::Remove(vec![governor])).unwrap();
    assert!(world.part(linkage).unwrap().rods.is_empty());
    world.execute(Command::Undo).unwrap();
    assert_eq!(world.part(linkage).unwrap().rods, [governor]);
    world.execute(Command::Unlink(linkage)).unwrap();
    assert!(world.part(linkage).unwrap().rods.is_empty());
}

/// Teeth must sit in the gaps of the gear they meet, however both are turned.
#[test]
fn teeth_fit_together() {
    for (yaw, way) in [(0, vec3(1.0, 0.0, 0.0)), (180, vec3(1.0, 0.0, 0.0)), (0, vec3(0.0, 1.0, 0.0))] {
        let mut world = yard();
        let a = put(&mut world, Kind::Gear, [0.0, 5.0, 0.0], 0, 1.0);
        let middle = vec3(0.0, 5.0, 0.0) + way * 1.25;
        let b = put(&mut world, Kind::Gear, [middle.x, middle.y, middle.z], yaw, 1.5);
        let place = |id: Id, turned: f64| {
            let (_, rate, start, _) = world.spin_of(id).unwrap();
            let teeth = world.part(id).unwrap().len * 16.0;
            let angle = start + rate * turned;
            // Where each tooth is when the gears have turned this far.
            (0..teeth as usize).map(move |i| angle + i as f64 * std::f64::consts::TAU / teeth)
        };
        for turned in [0.0, 0.37, 1.1] {
            let meet = way * 0.5 + vec3(0.0, 5.0, 0.0);
            let nearest = |id: Id, radius: f64| {
                let pose = world.pose(id).unwrap();
                let tips = place(id, turned).map(|angle| {
                    pose * vec3((angle.cos() * radius) as f32, (angle.sin() * radius) as f32, 0.0)
                });
                let side = way.cross(Vec3::BACK);
                let mut past: Vec<f32> = tips
                    .filter(|tip| tip.distance_to(meet) < 0.2)
                    .map(|tip| (tip - meet).dot(side))
                    .collect();
                past.sort_by(|a, b| a.abs().total_cmp(&b.abs()));
                past[0]
            };
            let gap = (nearest(a, 0.5) - nearest(b, 0.75)).abs();
            assert!((gap - 0.098).abs() < 0.02, "teeth {gap} m apart at {turned}, yaw {yaw}");
        }
    }
}
