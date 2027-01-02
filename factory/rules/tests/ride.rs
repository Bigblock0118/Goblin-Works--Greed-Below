//! Goblins riding a mine cart: pumping it, braking it, and never losing what it carries.
use factory_rules::{
    Command, Place, World,
    layout::{Block, Layout, Site},
    maths::{Vec3, vec3},
    parts::{Id, Kind, ORE, State},
};

const TICK: f64 = 1.0 / 60.0;
/// Given as a push to `ride`, for a rider who drags their feet.
const BRAKE: f64 = 0.5;

/// Flat ground, and a slope of 1 in `fall` down from x = 0.
fn hill() -> World {
    let block = |at: [f32; 3], half: [f32; 3]| Block { at, half, kind: 1, rough: 0.0, round: 0.1, wander: 0.0 };
    World::new(Layout {
        spacing: 400.0,
        sites: vec![Site { name: "quarry".into(), origin: Vec3::default(), solids: Vec::new() }],
        land: vec![block([0.0, -10.0, 0.0], [90.0, 10.0, 60.0])],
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

fn place(world: &mut World, kind: Kind, at: Vec3, on: Id) -> Id {
    let place = Place { kind, at, yaw: 0, up: false, len: None, wid: None, on };
    world.execute(Command::Place(place)).unwrap();
    world.last_id
}

/// Rails 8 m apart that climb or fall by `rise` each, held up by beams, with a cart on the first.
fn track(world: &mut World, rails: i32, from: f32, rise: f32) -> (Id, Id) {
    let mut first = 0;
    for i in 0..rails {
        let at = vec3(-60.0 + i as f32 * 8.0, from + rise * i as f32 + 0.1, 12.0);
        let on = if at.y > 0.2 {
            let high = f64::from(at.y) - 0.1;
            let post = Place {
                kind: Kind::Beam,
                at: vec3(at.x, high as f32 / 2.0, at.z),
                yaw: 0,
                up: true,
                len: Some(high),
                wid: None,
                on: 0,
            };
            world.execute(Command::Place(post)).unwrap();
            world.last_id
        } else {
            0
        };
        let rail = place(world, Kind::Rail, at, on);
        first = if i == 0 { rail } else { first };
    }
    assert_eq!(world.tracks().len(), 1);
    let cart = place(world, Kind::Cart, Vec3::default(), first);
    (first, cart)
}

fn state(world: &World, id: Id) -> State {
    world.save().machines[world.find(id).unwrap()].state.clone()
}

/// Everyone named rides the cart, each pushing one way. Gives the fastest it went.
fn ride(world: &mut World, cart: Id, riders: &[(i64, f64)], seconds: f64) -> f64 {
    let mut fastest: f64 = 0.0;
    for i in 0..(seconds / TICK) as i32 {
        if i % 6 == 0 {
            for &(who, push) in riders {
                world.execute_as(Command::Ride { id: cart, push, brake: push == BRAKE }, who).unwrap();
            }
        }
        world.step(TICK);
        assert_eq!(world.iron_total(), ORE);
        fastest = fastest.max(world.cart_speed(cart).abs());
    }
    fastest
}

#[test]
fn a_cart_waits_for_a_rider_to_shove_off_and_then_runs_away_downhill() {
    let mut world = hill();
    let (rail, cart) = track(&mut world, 6, 8.0, -1.6);
    ride(&mut world, cart, &[], 2.0);
    assert_eq!(state(&world, rail).progress, 0.0, "nobody is on it");
    ride(&mut world, cart, &[(1, 0.0)], 2.0);
    assert_eq!(state(&world, rail).progress, 0.0, "it holds until somebody shoves off");
    ride(&mut world, cart, &[(1, 1.0)], 0.5);
    let fastest = ride(&mut world, cart, &[(1, 0.0)], 9.0);
    assert!(fastest > 7.0 && fastest < 14.0, "{fastest}");
    assert!(state(&world, rail).progress > 0.9, "{:?}", state(&world, rail));
}

#[test]
fn it_stops_by_itself_when_its_riders_are_gone() {
    let mut world = hill();
    let (rail, cart) = track(&mut world, 6, 8.0, -1.6);
    let fastest = ride(&mut world, cart, &[(1, 1.0)], 3.0);
    assert!(fastest > 3.0);
    ride(&mut world, cart, &[], 4.0);
    let left = state(&world, rail);
    assert!(left.speed == 0.0 && !left.free && left.progress < 1.0, "{left:?}");
    ride(&mut world, cart, &[], 2.0);
    assert_eq!(state(&world, rail).progress, left.progress);
    // And then it is pushed by hand as before.
    world.execute(Command::Work(rail)).unwrap();
    world.step(TICK);
    assert!(state(&world, rail).progress > left.progress);
}

#[test]
fn two_pump_it_up_a_slope_that_one_cannot() {
    for (riders, climbs) in [(&[(1, 1.0)][..], false), (&[(1, 1.0), (2, 1.0)][..], true)] {
        let mut world = hill();
        let (rail, cart) = track(&mut world, 4, 0.0, 2.4);
        ride(&mut world, cart, riders, 20.0);
        assert_eq!(state(&world, rail).progress > 0.5, climbs, "{}", state(&world, rail).progress);
    }
    // Alone, pushing by hand is the slow way up.
    let mut world = hill();
    let (rail, cart) = track(&mut world, 4, 0.0, 2.4);
    world.execute(Command::Toggle(cart)).unwrap();
    for i in 0..60 * 20 {
        if i % 10 == 0 {
            world.execute(Command::Work(rail)).unwrap();
        }
        world.step(TICK);
    }
    assert_eq!(state(&world, rail).progress, 1.0);
}

#[test]
fn more_feet_stop_it_sooner() {
    let mut stops = Vec::new();
    for feet in [1, 3] {
        let mut world = hill();
        let (_, cart) = track(&mut world, 6, 8.0, -1.6);
        ride(&mut world, cart, &[(1, 1.0)], 3.0);
        let all: Vec<(i64, f64)> = (1..=feet).map(|who| (who, BRAKE)).collect();
        let mut ticks = 0;
        while world.cart_speed(cart) > 0.0 && ticks < 1200 {
            ride(&mut world, cart, &all, TICK * 1.5);
            ticks += 1;
        }
        stops.push(ticks);
    }
    assert!(stops[1] * 2 < stops[0] && stops[0] < 1200, "{stops:?}");
}

#[test]
fn it_bounces_off_the_end_and_keeps_its_load() {
    let mut world = hill();
    let (rail, cart) = track(&mut world, 4, 0.0, 0.0);
    let on_bed = world.pose(cart).unwrap().origin + vec3(0.0, 0.7, 0.0);
    let bin = place(&mut world, Kind::Bin, on_bed, cart);
    let mut stock = world.save().stock.clone();
    stock.ore -= 8;
    world.set_stock(stock);
    let at = world.find(bin).unwrap();
    world.set_state(at, State { input: 4, cargo: 2, ..State::default() });
    let mut bounced = false;
    for _ in 0..60 * 12 {
        ride(&mut world, cart, &[(1, 1.0), (2, 1.0)], TICK * 1.5);
        bounced |= world.cart_speed(cart) < -0.3;
    }
    assert!(bounced && state(&world, rail).progress > 0.95);
    assert_eq!(state(&world, bin).input, 4);
}

#[test]
fn a_cart_holds_four_and_a_winch_keeps_its_own_pace() {
    let mut world = hill();
    let (rail, cart) = track(&mut world, 4, 0.0, 0.0);
    for who in 1..=4 {
        world.execute_as(Command::Ride { id: cart, push: 0.0, brake: false }, who).unwrap();
    }
    assert!(world.execute_as(Command::Ride { id: cart, push: 0.0, brake: false }, 5).unwrap_err().contains("full"));
    assert!(world.execute_as(Command::Ride { id: rail, push: 0.0, brake: false }, 1).is_err(), "a rail is no cart");
    let winch = place(&mut world, Kind::Winch, vec3(-66.0, 0.3, 12.0), 0);
    assert_eq!(world.motor_of(rail), winch);
    ride(&mut world, cart, &[(1, 1.0)], 2.0);
    assert_eq!(state(&world, rail).progress, 0.0);
}

#[test]
fn a_guest_sees_it_roll_on_between_messages() {
    let mut world = hill();
    let (rail, cart) = track(&mut world, 6, 8.0, -1.6);
    ride(&mut world, cart, &[(1, 1.0)], 3.0);
    let before = state(&world, rail);
    world.glide(0.1);
    let moved = (state(&world, rail).progress - before.progress) * 40.8;
    assert!((moved - before.speed * 0.1).abs() < 0.02, "{moved}");
}
