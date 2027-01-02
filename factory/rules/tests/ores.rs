//! Copper, silver, coal and limestone: miners that dig them and furnaces that take them.
use factory_rules::{
    Command, Place, World,
    goods::*,
    layout::{Block, Layout, Site},
    maths::{Vec3, vec3},
    parts::{Id, Kind, ORE, State},
    seams::Seam,
};

const TICK: f64 = 1.0 / 60.0;

/// A seam of each ore in a row, 12 m apart, along z = 10.
fn yard() -> World {
    let seam = |(i, &cargo): (usize, &i64)| Seam {
        name: plural(cargo).into(),
        from: vec3(i as f32 * 12.0 - 30.0, -18.0, 6.0),
        to: vec3(i as f32 * 12.0 - 18.0, 1.5, 14.0),
        pace: 1.0,
        cargo,
    };
    World::new(Layout {
        sites: vec![Site { name: "quarry".into(), origin: Vec3::default(), solids: Vec::new() }],
        land: vec![Block { at: [0.0, -10.0, 0.0], half: [60.0, 10.0, 60.0], kind: 1, rough: 0.0, round: 0.1, wander: 0.0 }],
        ore_from: [-8.0, -9.6],
        ore_to: [8.0, 4.0],
        seams: [COPPER, SILVER, COAL, LIMESTONE, 0].iter().enumerate().map(seam).collect(),
        ..Layout::default()
    })
}

const COPPER: i64 = 3;
const SILVER: i64 = 6;

/// A miner on a seam, counted from the left, with a wheel to turn it.
fn miner(world: &mut World, seam: i32) -> (Id, f32) {
    let x = seam as f32 * 12.0 - 24.0;
    let miner = place(world, Kind::Miner, x, 0.0, 10.0);
    let wheel = place(world, Kind::Wheel, x, 0.0, 14.0);
    if world.part(miner).unwrap().from == 0 {
        link(world, wheel, miner);
    }
    (miner, x)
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

fn state(world: &World, id: Id) -> &State {
    &world.save().machines.iter().find(|m| m.id == id).unwrap().state
}

fn set(world: &mut World, id: Id, state: State) {
    let at = world.save().machines.iter().position(|m| m.id == id).unwrap();
    world.set_state(at, state);
}

fn run(world: &mut World, seconds: f64) {
    for _ in 0..(seconds / TICK).round() as i32 {
        world.step(TICK);
    }
}

fn status(world: &World, id: Id) -> String {
    state(world, id).status.to_string()
}


#[test]
fn a_miner_digs_what_its_seam_holds() {
    for (seam, cargo) in [COPPER, SILVER, COAL, LIMESTONE].into_iter().enumerate() {
        let mut world = yard();
        let (miner, _) = miner(&mut world, seam as i32);
        run(&mut world, 25.0);
        assert_eq!((state(&world, miner).output, world.part_cargo(miner)), (4, cargo));
        assert_eq!(world.iron_total(), ORE, "none of it counts as iron");
        assert_eq!((world.save().stock.ore, world.save().stock.drawn), (ORE, 0));
    }
}

#[test]
fn copper_goes_from_the_ground_to_a_chest_by_itself() {
    for (seam, ingot) in [(0, 4), (1, 7)] {
        let mut world = yard();
        let (miner, x) = miner(&mut world, seam);
        let smelter = place(&mut world, Kind::Smelter, x, 0.0, 7.0);
        let chest = place(&mut world, Kind::Chest, x, 0.0, 4.4);
        assert_eq!(world.part(miner).unwrap().to, smelter, "it needs no crushing");
        run(&mut world, 60.0);
        assert!(state(&world, chest).input >= 4, "{}", state(&world, chest).input);
        assert_eq!(state(&world, chest).cargo, ingot);
        assert_eq!(world.iron_total(), ORE);
        world.execute(Command::Collect(chest)).unwrap();
        let stock = &world.save().stock;
        assert!((if ingot == 4 { stock.copper } else { stock.silver }) >= 4);
    }
}

#[test]
fn a_furnace_finishes_one_ore_before_it_takes_another() {
    let mut world = yard();
    let smelter = place(&mut world, Kind::Smelter, 0.0, 0.0, 0.0);
    let hopper = place(&mut world, Kind::Hopper, 0.0, 2.0, 0.0);
    set(&mut world, hopper, State { input: 2, cargo: COPPER, ..State::default() });
    set(&mut world, smelter, State { input: 2, cargo: 1, ..State::default() });
    let total = world.iron_total();
    run(&mut world, 11.0);
    assert_eq!((state(&world, smelter).output, world.part_cargo(smelter)), (1, IRON));
    run(&mut world, 20.0);
    assert_eq!(state(&world, hopper).output, 2, "copper waits while an iron ingot is in the way");
    world.execute(Command::Collect(smelter)).unwrap();
    run(&mut world, 12.0);
    assert_eq!((state(&world, smelter).output, world.part_cargo(smelter)), (1, 4));
    assert_eq!(world.iron_total(), total);
    let copper = world.save().stock.copper;
    world.execute(Command::Remove(vec![smelter])).unwrap();
    assert_eq!(world.save().stock.copper, copper + 1);
}

#[test]
fn coal_and_limestone_miners_feed_a_steel_furnace() {
    let mut world = yard();
    let (coal, _) = miner(&mut world, 2);
    let (stone, _) = miner(&mut world, 3);
    let furnace = place(&mut world, Kind::BlastFurnace, 6.0, 0.0, 10.0);
    for id in [coal, stone] {
        assert_eq!(world.part(id).unwrap().to, furnace);
    }
    world.execute(Command::Toggle(furnace)).unwrap();
    run(&mut world, 60.0);
    assert_eq!(state(&world, furnace).hold, [0, 4, 4]);
    let chest = place(&mut world, Kind::Chest, 0.0, 0.0, 7.0);
    let _ = world.execute(Command::Unlink(coal));
    link(&mut world, coal, chest);
    run(&mut world, 30.0);
    assert!(state(&world, chest).input > 3 && state(&world, chest).cargo == COAL);
}

#[test]
fn a_miner_is_told_what_cannot_use_its_ore() {
    let mut world = yard();
    let (copper, x) = miner(&mut world, 0);
    let crusher = place(&mut world, Kind::Crusher, x, 0.0, 7.0);
    assert_eq!(world.part(copper).unwrap().to, 0);
    assert_eq!(world.link_problem(copper, crusher).unwrap_err(), "A crusher has no use for copper ore.");
    let (iron, x) = miner(&mut world, 4);
    let smelter = place(&mut world, Kind::Smelter, x, 0.0, 7.0);
    assert_eq!(world.part(iron).unwrap().to, 0);
    assert!(world.link_problem(iron, smelter).unwrap_err().starts_with("Iron ore has to be crushed"));
}

#[test]
fn a_pickaxe_takes_what_is_there() {
    let mut world = yard();
    let coal = world.save().stock.coal;
    world.execute(Command::MineVeinAt { at: vec3(0.0, 0.0, 10.0) }).unwrap();
    assert_eq!((world.save().stock.coal, world.save().stock.raw_ore), (coal + 1, 0));
}
