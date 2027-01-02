//! Undo and redo: they give back and take exactly what an action used, and they leave the other
//! players' work alone.
use factory_land::Tool;
use factory_rules::{
    Command, Place, Stock, World,
    layout::{Layout, Site},
    maths::{Vec3, vec3},
    parts::{Id, Kind, ORE},
};

const HERE: Vec3 = Vec3 { x: 0.0, y: 0.0, z: 0.0 };
const ME: i64 = 1;
const KYLE: i64 = 2;

/// Flat ground with ore in the middle of it, in the campaign, where everything costs something.
fn campaign() -> World {
    let mut world = World::new(Layout {
        spacing: 200.0,
        sites: vec![Site { name: "quarry".into(), origin: HERE, solids: Vec::new() }],
        land: vec![factory_land::Block {
            at: [0.0, -10.0, 0.0],
            half: [36.0, 10.0, 36.0],
            kind: 0,
            rough: 1.0,
            round: 0.2,
            wander: 0.0, brow: 0.0, lean: 0.0,
        }],
        ore_site: 0,
        ore_from: [-1.0, -1.0],
        ore_to: [1.0, 1.0],
        webs: 12,
        ..Layout::default()
    });
    world.execute(Command::StartCampaign).unwrap();
    world
}

fn give(world: &mut World, change: impl FnOnce(&mut Stock)) {
    let mut stock = world.save().stock.clone();
    change(&mut stock);
    world.set_stock(stock);
}

fn stock(world: &World) -> Stock {
    world.save().stock.clone()
}

fn part(kind: Kind, x: f32, y: f32, z: f32) -> Command {
    Command::Place(Place { kind, at: vec3(x, y, z), yaw: 0, up: false, len: None, wid: None, on: 0 })
}

fn build(world: &mut World, kind: Kind, x: f32, y: f32, z: f32) -> Id {
    world.execute_as(part(kind, x, y, z), ME).unwrap();
    world.last_id
}

fn gather(scrap: i64, kind: i64) -> Command {
    Command::Gather { scrap, kind, at: HERE }
}

fn craft(recipe: &str) -> Command {
    Command::Craft { recipe: recipe.into(), near_workbench: true, near_anvil: true, at: Some(HERE) }
}

fn carve(x: i32, y: i32, z: i32, radius: i32) -> Command {
    Command::Dig(Tool::Carve { at: [x, y, z], radius })
}

fn chest_holds(world: &mut World, chest: Id, ingots: i64, cargo: i64) {
    let at = world.find(chest).unwrap();
    let mut state = world.save().machines[at].state.clone();
    (state.input, state.cargo) = (ingots, cargo);
    world.set_state(at, state);
}

fn in_chest(world: &World, chest: Id) -> i64 {
    world.save().machines[world.find(chest).unwrap()].state.input
}

/// Undoing and redoing must be exact, however often it is done.
fn there_and_back(world: &mut World, command: Command) {
    let (before, iron) = (stock(world), world.iron_total());
    let what = format!("{command:?}");
    world.execute_as(command, ME).unwrap();
    let after = stock(world);
    assert_ne!(before, after, "{what} did nothing");
    for _ in 0..2 {
        world.execute_as(Command::Undo, ME).unwrap();
        assert_eq!(stock(world), before, "undo {what}");
        world.execute_as(Command::Redo, ME).unwrap();
        assert_eq!(stock(world), after, "redo {what}");
        assert_eq!(world.iron_total(), iron, "{what} must keep the iron count");
    }
}

#[test]
fn undoing_a_gather_takes_back_what_was_gathered() {
    for kind in 0..=11 {
        let mut world = campaign();
        there_and_back(&mut world, gather(7, kind));
        world.execute(Command::Undo).unwrap();
        assert!(!world.scrap_gathered(7), "the spot is back");
        world.execute(gather(7, kind)).unwrap();
        world.execute(Command::Undo).unwrap();
        assert_eq!(stock(&world), stock(&campaign()), "kind {kind} was duplicated");
    }
}

#[test]
fn every_recipe_can_be_undone_and_redone() {
    for recipe in factory_rules::recipes::CRAFT_RECIPES {
        let mut world = campaign();
        give(&mut world, |s| {
            s.ore -= 40;
            (s.iron, s.steel) = (10, 10);
            (s.wood, s.sticks, s.flint, s.fiber, s.pitch, s.rope, s.canvas) = (50, 50, 50, 50, 50, 50, 50);
            (s.slime, s.clay, s.charcoal, s.copper_ore, s.copper, s.rock_oil) = (50, 50, 50, 50, 50, 50);
            (s.brass, s.coal, s.limestone, s.silk, s.raw_crystal, s.silver_ore) = (50, 50, 50, 50, 50, 50);
            (s.crystal, s.silver, s.slag, s.brick, s.cut_stone) = (50, 50, 50, 50, 50);
        });
        if recipe.tool_tier > 1 {
            world.set_tool_tier(recipe.tool_key, recipe.tool_tier - 1);
        }
        there_and_back(&mut world, craft(recipe.id));
    }
}

#[test]
fn undoing_a_craft_puts_iron_back_in_the_chest_it_came_from() {
    let mut world = campaign();
    give(&mut world, |s| {
        (s.wood, s.fittings, s.ore, s.iron) = (50, 50, ORE - 6, 0);
    });
    let chest = build(&mut world, Kind::Chest, 4.0, 0.5, 4.0);
    chest_holds(&mut world, chest, 3, 2);
    let before = stock(&world);
    world.execute(craft("iron_fittings")).unwrap();
    assert_eq!((in_chest(&world, chest), world.iron_total()), (2, ORE));
    world.execute(Command::Undo).unwrap();
    assert_eq!(stock(&world), before);
    assert_eq!((in_chest(&world, chest), world.iron_total()), (3, ORE));
    world.execute(Command::Redo).unwrap();
    assert_eq!((in_chest(&world, chest), world.iron_total()), (2, ORE));

    // Somebody takes the chest away. The iron comes back to hand, and redo uses it from there.
    world.execute_as(Command::Collect(chest), KYLE).unwrap();
    world.execute_as(Command::Remove(vec![chest]), KYLE).unwrap();
    world.execute(Command::Undo).unwrap();
    assert_eq!((stock(&world).iron, world.iron_total()), (3, ORE));
    world.execute(Command::Redo).unwrap();
    assert_eq!((stock(&world).iron, world.iron_total()), (2, ORE));
}

#[test]
fn redoing_a_craft_needs_the_iron_to_still_be_in_the_chest() {
    let mut world = campaign();
    give(&mut world, |s| (s.wood, s.fittings, s.ore) = (50, 50, ORE - 2));
    let chest = build(&mut world, Kind::Chest, 4.0, 0.5, 4.0);
    chest_holds(&mut world, chest, 1, 2);
    world.execute(craft("iron_fittings")).unwrap();
    world.execute(Command::Undo).unwrap();
    world.execute_as(craft("iron_fittings"), KYLE).unwrap();
    let before = stock(&world);
    assert!(world.execute(Command::Redo).is_err());
    assert_eq!((stock(&world), in_chest(&world, chest), world.iron_total()), (before, 0, ORE));
}

#[test]
fn crafting_does_not_use_steel_from_a_chest_as_iron() {
    let mut world = campaign();
    give(&mut world, |s| (s.wood, s.fittings, s.ore) = (50, 50, ORE - 2));
    let chest = build(&mut world, Kind::Chest, 4.0, 0.5, 4.0);
    chest_holds(&mut world, chest, 1, 5);
    assert_eq!(world.nearby_chest_iron(Some(HERE)), 0);
    assert!(world.execute(craft("iron_fittings")).is_err());
    assert_eq!(in_chest(&world, chest), 1);
}

#[test]
fn undoing_my_dig_leaves_a_teammates_dig_alone() {
    let mut only_kyle = campaign();
    only_kyle.execute_as(carve(8000, 0, 0, 1500), KYLE).unwrap();

    // Near enough to be in the same chunk of land, but the two holes do not meet.
    let mut world = campaign();
    world.execute_as(carve(2000, 0, 0, 1500), ME).unwrap();
    world.execute_as(carve(8000, 0, 0, 1500), KYLE).unwrap();
    let both = (world.land().checksum(), stock(&world));
    world.execute_as(Command::Undo, ME).unwrap();
    assert_eq!(world.land().checksum(), only_kyle.land().checksum());
    assert_eq!(stock(&world), stock(&only_kyle));
    world.execute_as(Command::Redo, ME).unwrap();
    assert_eq!((world.land().checksum(), stock(&world)), both);

    world.execute_as(Command::Undo, KYLE).unwrap();
    world.execute_as(Command::Undo, ME).unwrap();
    assert_eq!(world.land().checksum(), campaign().land().checksum());
}

#[test]
fn a_dig_that_a_teammate_dug_further_is_not_undone() {
    let mut world = campaign();
    world.execute_as(carve(4000, 0, 0, 1500), ME).unwrap();
    world.execute_as(carve(5000, -500, 0, 1500), KYLE).unwrap();
    let both = (world.land().checksum(), stock(&world));
    assert!(world.execute_as(Command::Undo, ME).is_err());
    assert_eq!((world.land().checksum(), stock(&world)), both);
    // Once the teammate takes theirs back, mine can be taken back too.
    world.execute_as(Command::Undo, KYLE).unwrap();
    world.execute_as(Command::Undo, ME).unwrap();
    assert_eq!(world.land().checksum(), campaign().land().checksum());
}

#[test]
fn undoing_a_dig_does_not_bury_what_a_teammate_built_in_it() {
    let mut world = campaign();
    give(&mut world, |s| s.wood = 50);
    world.execute_as(carve(4000, 0, 0, 2000), ME).unwrap();
    world.execute_as(part(Kind::Beam, 4.0, -1.0, 0.0), KYLE).unwrap();
    let dug = world.land().checksum();
    assert_eq!(world.execute_as(Command::Undo, ME), Err("A part is in the way.".into()));
    assert_eq!(world.land().checksum(), dug);
}

#[test]
fn undoing_a_dig_keeps_track_of_ground_that_a_teammate_dug_away() {
    let mut world = campaign();
    give(&mut world, |s| s.wood = 50);
    let (mine, theirs) =
        (build(&mut world, Kind::Beam, 5.0, 0.15, 8.0), build(&mut world, Kind::Beam, -8.0, 0.15, -8.0));
    world.execute_as(carve(5000, -400, 8000, 2000), ME).unwrap();
    world.execute_as(carve(-8000, -400, -8000, 2000), KYLE).unwrap();
    let loose = |world: &World| [mine, theirs].map(|id| world.save().loose.contains(&id));
    assert_eq!(loose(&world), [true, true]);
    world.execute_as(Command::Undo, ME).unwrap();
    assert_eq!(loose(&world), [false, true]);
    world.execute_as(Command::Redo, ME).unwrap();
    assert_eq!(loose(&world), [true, true]);
}

#[test]
fn redo_is_refused_once_a_teammate_has_used_the_materials() {
    let mut world = campaign();
    give(&mut world, |s| s.fiber = 2);
    world.execute_as(craft("hemp_rope"), ME).unwrap();
    world.execute_as(Command::Undo, ME).unwrap();
    world.execute_as(craft("hemp_rope"), KYLE).unwrap();
    let before = stock(&world);
    assert!(world.execute_as(Command::Redo, ME).is_err());
    assert_eq!(stock(&world), before);
    assert!(before.fiber >= 0);
}

#[test]
fn redo_does_not_take_what_a_teammate_already_took() {
    let mut world = campaign();
    world.execute_as(gather(3, 5), ME).unwrap();
    world.execute_as(Command::Undo, ME).unwrap();
    world.execute_as(gather(3, 5), KYLE).unwrap();
    assert!(world.execute_as(Command::Redo, ME).is_err());
    assert_eq!(stock(&world).clay, 1);

    world.execute_as(Command::Harvest { web: 2 }, ME).unwrap();
    world.execute_as(Command::Undo, ME).unwrap();
    world.execute_as(Command::Harvest { web: 2 }, KYLE).unwrap();
    assert!(world.execute_as(Command::Redo, ME).is_err());
    assert_eq!(stock(&world).silk, 1);

    give(&mut world, |s| s.ore = 1);
    world.execute_as(Command::MineVein, ME).unwrap();
    world.execute_as(Command::Undo, ME).unwrap();
    world.execute_as(Command::MineVein, KYLE).unwrap();
    assert!(world.execute_as(Command::Redo, ME).is_err());
    assert_eq!((stock(&world).ore, stock(&world).raw_ore), (0, 1));
}

#[test]
fn a_kit_is_not_paid_for_twice_and_its_parts_need_it() {
    let mut world = campaign();
    give(&mut world, |s| {
        (s.wood, s.flint, s.rope, s.iron, s.fittings, s.mechanisms) = (200, 50, 50, 50, 50, 50)
    });
    world.execute_as(Command::UnlockKit { kit: 1 }, ME).unwrap();
    world.execute_as(Command::Undo, ME).unwrap();
    world.execute_as(Command::UnlockKit { kit: 1 }, KYLE).unwrap();
    let paid = stock(&world);
    assert!(world.execute_as(Command::Redo, ME).is_err());
    assert_eq!(stock(&world), paid);

    world.execute_as(part(Kind::Clutch, 6.0, 2.0, 6.0), ME).unwrap();
    world.execute_as(Command::Undo, ME).unwrap();
    world.execute_as(Command::Undo, KYLE).unwrap();
    assert!(world.execute_as(Command::Redo, ME).is_err(), "the kit is locked again");
    assert!(world.save().machines.is_empty());
}

#[test]
fn undo_does_not_undo_a_teammates_better_tool_or_their_logs() {
    let mut world = campaign();
    give(&mut world, |s| (s.wood, s.sticks, s.flint, s.fiber, s.iron, s.rope) = (50, 50, 50, 50, 50, 50));
    world.execute_as(craft("crude_pick"), ME).unwrap();
    world.execute_as(craft("iron_pick"), KYLE).unwrap();
    assert_eq!(stock(&world).pick_tier, 2);
    assert!(world.execute_as(Command::Undo, ME).is_err());
    assert_eq!(stock(&world).pick_tier, 2);

    // A tree is cleared only while all of its logs are.
    let wood = stock(&world).wood;
    world.execute_as(Command::FellTree { tree: 2 }, KYLE).unwrap();
    world.execute_as(Command::ChopLog { tree: 2, seg: 1 }, ME).unwrap();
    world.execute_as(Command::ChopLog { tree: 2, seg: 2 }, KYLE).unwrap();
    world.execute_as(Command::ChopLog { tree: 2, seg: 3 }, KYLE).unwrap();
    assert!(world.chopped(2));
    world.execute_as(Command::Undo, ME).unwrap();
    assert!(!world.log_chopped(2, 1) && world.log_chopped(2, 2));
    world.execute_as(Command::ChopLog { tree: 2, seg: 1 }, KYLE).unwrap();
    assert!(world.chopped(2));
    assert_eq!(stock(&world).wood, wood + 12);
}

#[test]
fn a_retrofit_that_fails_costs_nothing() {
    let mut world = campaign();
    give(&mut world, |s| {
        (s.wood, s.flint, s.rope, s.fittings, s.mechanisms) = (50, 50, 50, 50, 50);
        s.braided_cable = 1;
    });
    give(&mut world, |s| (s.picked_up, s.crushed_alone, s.quarry_iron, s.orders_done) = (99, 99, 99, 14));
    for kit in 1..=5 {
        give(&mut world, |s| (s.wood, s.iron) = (400, 400));
        world.execute(Command::UnlockKit { kit }).unwrap();
    }
    let winch = build(&mut world, Kind::Winch, 0.0, 4.0, 0.0);
    let at = world.find(winch).unwrap();
    let mut state = world.save().machines[at].state.clone();
    state.progress = 0.5;
    world.set_state(at, state.clone());
    let before = stock(&world);
    assert!(world.execute(Command::Retrofit(winch)).is_err(), "it has moved");
    assert_eq!(stock(&world), before);
    state.progress = 0.0;
    world.set_state(at, state);
    there_and_back(&mut world, Command::Retrofit(winch));
    assert_eq!(stock(&world).braided_cable, 0);
}

#[test]
fn undoing_a_retrofit_or_a_sealed_pipe_gives_the_material_back() {
    let mut world = campaign();
    give(&mut world, |s| {
        (s.wood, s.flint, s.rope, s.fittings, s.mechanisms) = (400, 50, 50, 50, 50);
        (s.slime, s.steel, s.ore) = (5, 2, ORE - 4);
        s.iron = 400;
        (s.picked_up, s.crushed_alone, s.quarry_iron, s.orders_done) = (99, 99, 99, 14);
    });
    for kit in 1..=5 {
        world.execute(Command::UnlockKit { kit }).unwrap();
    }
    let beam = build(&mut world, Kind::Beam, 0.0, 0.2, 0.0);
    there_and_back(&mut world, Command::Retrofit(beam));
    there_and_back(&mut world, Command::Retrofit(beam));
    let pipe = build(&mut world, Kind::WaterPipe, 6.0, 0.3, 0.0);
    there_and_back(&mut world, Command::Feed(pipe));

    // A teammate uses the last of it before the redo.
    world.execute_as(Command::Undo, ME).unwrap();
    give(&mut world, |s| s.slime = 0);
    assert!(world.execute_as(Command::Redo, ME).is_err());
    assert_eq!((stock(&world).slime, world.part(pipe).unwrap().tier), (0, 0));
}

#[test]
fn steel_stays_steel_in_a_goblins_hands() {
    let mut world = campaign();
    give(&mut world, |s| (s.wood, s.fittings, s.ore) = (50, 50, ORE - 4));
    let (from, to) =
        (build(&mut world, Kind::Chest, 4.0, 0.4, 4.0), build(&mut world, Kind::Chest, 7.0, 0.4, 4.0));
    chest_holds(&mut world, from, 2, 5);
    world.execute(Command::RescueWorker { rescue_id: 0, at: vec3(4.0, 0.0, 6.0) }).unwrap();
    let worker_id = world.save().workers[0].id;
    let porter = Command::AssignWorker { worker_id, role: 2, src: from, dst: to };
    // So that nobody is afraid of the dark.
    give(&mut world, |s| s.gated = false);
    world.execute(porter.clone()).unwrap();
    let run_until = |world: &mut World, carried: i64| {
        for _ in 0..60 * 60 {
            world.step(1.0 / 60.0);
            assert_eq!(world.iron_total(), ORE);
            if world.save().workers[0].carried == carried {
                return;
            }
        }
        panic!("the porter never got there: {:?}", world.save().workers[0]);
    };
    run_until(&mut world, 1);
    run_until(&mut world, 0);
    let held = &world.save().machines[world.find(to).unwrap()].state;
    assert_eq!((held.input, held.cargo), (2, 5), "a whole basket arrives, as steel");
}

#[test]
fn a_goblin_with_a_new_job_hands_over_whatever_they_carry() {
    for (cargo, kept) in [(0, "raw_ore"), (2, "iron"), (5, "steel")] {
        let mut world = campaign();
        world.execute(Command::RescueWorker { rescue_id: 0, at: HERE }).unwrap();
        let mut save = world.save().clone();
        (save.workers[0].cargo, save.workers[0].carried) = (cargo, 1);
        world.restore(save);
        let iron = world.iron_total();
        let worker_id = world.save().workers[0].id;
        world.execute(Command::AssignWorker { worker_id, role: 0, src: 0, dst: 0 }).unwrap();
        let now = stock(&world);
        assert_eq!(world.iron_total(), iron, "{kept} was lost");
        assert_eq!([now.raw_ore, now.iron, now.steel], [0, 2, 5].map(|each| i64::from(each == cargo)));
    }
}

/// A beam on flat ground, and the dig that takes that ground away.
fn beam_and_dig(world: &mut World) -> (Id, Command) {
    give(world, |s| (s.wood, s.stone) = (50, 100_000));
    (build(world, Kind::Beam, 5.0, 0.15, 8.0), carve(5000, -400, 8000, 2000))
}

#[test]
fn a_loose_part_that_was_removed_comes_back_loose() {
    let mut world = campaign();
    let (beam, dig) = beam_and_dig(&mut world);
    world.execute(dig).unwrap();
    assert!(world.save().loose.contains(&beam));
    for _ in 0..2 {
        world.execute(Command::Remove(vec![beam])).unwrap();
        assert!(!world.save().loose.contains(&beam));
        world.execute(Command::Undo).unwrap();
        assert!(world.save().loose.contains(&beam), "undo");
    }
    world.execute(Command::Redo).unwrap();
    assert!(world.save().loose.is_empty(), "redo removes it again");
    world.execute(Command::Undo).unwrap();
    // Taking back the dig as well gives it its ground again.
    world.execute(Command::Undo).unwrap();
    assert!(world.save().loose.is_empty());
}

#[test]
fn a_part_that_comes_back_looks_at_the_ground_as_it_is_now() {
    // Dug away by a teammate while the part was gone, with undo and then with redo.
    let mut world = campaign();
    let (beam, dig) = beam_and_dig(&mut world);
    world.execute(Command::Remove(vec![beam])).unwrap();
    world.execute_as(dig, KYLE).unwrap();
    world.execute(Command::Undo).unwrap();
    assert!(world.save().loose.contains(&beam), "undo");

    let mut world = campaign();
    let (beam, dig) = beam_and_dig(&mut world);
    world.execute(Command::Undo).unwrap();
    world.execute_as(dig, KYLE).unwrap();
    world.execute(Command::Redo).unwrap();
    assert!(world.save().loose.contains(&beam), "redo");

    // Filled again while it was gone.
    let mut world = campaign();
    let (beam, dig) = beam_and_dig(&mut world);
    world.execute_as(dig, KYLE).unwrap();
    world.execute(Command::Remove(vec![beam])).unwrap();
    world.execute_as(Command::Undo, KYLE).unwrap();
    world.execute(Command::Undo).unwrap();
    assert!(!world.save().loose.contains(&beam), "it stands on the ground again");
}

#[test]
fn a_part_that_never_stood_on_the_ground_does_not_come_back_loose() {
    let mut world = campaign();
    give(&mut world, |s| s.wood = 50);
    let beam = build(&mut world, Kind::Beam, 5.0, 3.0, 8.0);
    world.execute(Command::Remove(vec![beam])).unwrap();
    world.execute(Command::Undo).unwrap();
    assert!(world.part(beam).is_some() && world.save().loose.is_empty());
}
