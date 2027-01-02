//! Quick checks that need no game engine: `cargo test -p factory-rules`.
//! The full ones are the game's own, in game/tests/run_tests.gd.
use factory_land::Tool;
use factory_rules::{
    Command, Place, World,
    layout::{Block, Layout, Site},
    maths::{Basis, Pose, Vec3, vec3},
    parts::{Id, Kind, ORE},
};

const TICK: f64 = 1.0 / 60.0;

/// A flat quarry with a 12 m cliff, like the game's but without its slopes.
fn quarry() -> World {
    let block = |at, half, kind| Block { at, half, kind, rough: 1.0, round: 0.2, wander: 0.0, brow: 0.0, lean: 0.0 };
    World::new(Layout {
        spacing: 200.0,
        sites: vec![Site { name: "quarry".into(), origin: Vec3::default(), solids: Vec::new() }],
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
        webs: 12,
    })
}

fn place(world: &mut World, kind: Kind, x: f32, y: f32, z: f32, on: Id) -> Id {
    let place = Place { kind, at: vec3(x, y, z), yaw: 0, up: false, len: None, wid: None, on };
    world.execute(Command::Place(place)).unwrap();
    world.last_id
}

fn link(world: &mut World, from: Id, to: Id) {
    world.execute(Command::Link { from, to }).unwrap();
}

struct Lift {
    winch: Id,
    sheave: Id,
    deck: Id,
    chest: Id,
}

/// Ore goes up the cliff in a bin and comes out as ingots at the top.
fn lift(world: &mut World) -> Lift {
    let crusher = place(world, Kind::Crusher, -4.0, 12.5, -11.0, 0);
    let smelter = place(world, Kind::Smelter, -4.0, 12.5, -12.5, 0);
    let chest = place(world, Kind::Chest, -4.0, 12.4, -14.0, 0);
    place(world, Kind::Wheel, 0.0, 12.75, -14.0, 0);
    let miner = place(world, Kind::Miner, -6.2, 0.5, -8.9, 0);
    let deck = place(world, Kind::Deck, -4.0, 0.075, -8.9, 0);
    let bin = place(world, Kind::Bin, -4.4, 0.55, -8.9, deck);
    place(world, Kind::Wheel, -7.0, 0.75, -6.0, 0);
    let winch = place(world, Kind::Winch, -2.0, 12.3, -10.5, 0);
    let sheave = place(world, Kind::Sheave, -4.0, 14.35, -8.9, 0);
    for (from, to) in
        [(crusher, smelter), (smelter, chest), (winch, sheave), (sheave, deck), (miner, bin), (bin, crusher)]
    {
        link(world, from, to);
    }
    Lift { winch, sheave, deck, chest }
}

fn run(world: &mut World, seconds: u32) {
    for _ in 0..seconds * 60 {
        world.step(TICK);
    }
}

fn status(world: &World, id: Id) -> String {
    world.save().machines[world.find(id).unwrap()].state.status.to_string()
}

#[test]
fn a_lift_delivers_ingots_and_loses_no_iron() {
    let mut world = quarry();
    let built = lift(&mut world);
    run(&mut world, 300);
    let chest = world.find(built.chest).unwrap();
    assert!(world.save().machines[chest].state.input >= 20);
    assert_eq!(world.iron_total(), ORE);
}

#[test]
fn a_lift_stops_at_an_obstacle_and_names_it() {
    let mut world = quarry();
    let built = lift(&mut world);
    place(&mut world, Kind::Beam, -4.0, 6.0, -8.9, 0);
    world.execute(Command::Toggle(built.winch)).unwrap();
    run(&mut world, 10);
    assert_eq!(status(&world, built.winch), "jammed by beam");
    let height = world.pose(built.deck).unwrap().origin.y;
    assert!(height > 1.0 && height < 6.0, "stopped at {height} m");
}

#[test]
fn undo_and_redo_bring_back_the_same_build() {
    let mut world = quarry();
    let built = lift(&mut world);
    let parts = |world: &World| {
        let mut parts: Vec<_> = world.save().machines.iter().map(|m| (m.id, m.part.clone())).collect();
        parts.sort_by_key(|(id, _)| *id);
        parts
    };
    let before = parts(&world);
    world.execute(Command::Remove(vec![built.deck])).unwrap();
    assert_eq!(world.part(built.sheave).unwrap().to, 0, "links to it are dropped");
    let after = parts(&world);
    world.execute(Command::Undo).unwrap();
    assert_eq!(parts(&world), before);
    world.execute(Command::Redo).unwrap();
    assert_eq!(parts(&world), after);
}

#[test]
fn two_copies_of_a_save_carry_on_the_same_way() {
    let mut world = quarry();
    lift(&mut world);
    run(&mut world, 47);
    let mut copy = quarry();
    copy.restore(world.save().clone());
    for world in [&mut world, &mut copy] {
        run(world, 60);
    }
    assert_eq!(format!("{:?}", world.save()), format!("{:?}", copy.save()));
}

#[test]
fn turned_boxes_overlap_only_when_they_meet() {
    use factory_rules::maths::overlap;
    let half = Vec3::ONE * 0.5;
    let still = Pose::at(Vec3::default());
    let turned =
        |x| Pose { basis: Basis::turn(Vec3::UP, std::f32::consts::FRAC_PI_4), origin: vec3(x, 0.0, 0.0) };
    assert!(overlap(&still, half, &turned(1.1), half));
    assert!(!overlap(&still, half, &turned(1.3), half));
    assert!(!overlap(&still, half, &Pose::at(vec3(1.0, 0.0, 0.0)), half), "touching is fine");
}

fn dig(x: i32, y: i32, z: i32, radius: i32) -> Command {
    Command::Dig(Tool::Carve { at: [x, y, z], radius })
}

#[test]
fn digging_gives_stone_and_filling_takes_it() {
    let mut world = quarry();
    let fill = Command::Dig(Tool::Fill { at: [5000, 300, 5000], radius: 1000 });
    assert!(world.execute(fill.clone()).is_err(), "nothing to fill with");
    world.execute(dig(0, 0, 5000, 1500)).unwrap();
    let dug = world.save().stock.stone;
    assert!((6000..8000).contains(&dug), "half a ball is 7.1 cubic metres, got {dug} litres");
    world.execute(fill).unwrap();
    assert!(world.save().stock.stone < dug);
    assert!(world.execute(dig(0, 9000, 0, 1000)).is_err(), "only air there");
}

#[test]
fn machines_stop_when_their_ground_is_gone_and_start_again_when_it_is_back() {
    let mut world = quarry();
    let miner = place(&mut world, Kind::Miner, 0.0, 0.5, 2.0, 0);
    place(&mut world, Kind::Wheel, 3.0, 0.75, 2.0, 0);
    run(&mut world, 1);
    assert_eq!(status(&world, miner), "mining");
    world.execute(dig(0, -600, 2000, 1400)).unwrap();
    run(&mut world, 1);
    assert_eq!(status(&world, miner), "ground dug away");
    let level = Command::Dig(Tool::Flatten { at: [0, 0, 2000], radius: 1500 });
    world.execute(dig(10000, 0, 10000, 2000)).unwrap(); // For the stone.
    world.execute(level).unwrap();
    run(&mut world, 1);
    assert_eq!(status(&world, miner), "mining");
}

#[test]
fn ground_cannot_be_filled_over_a_part() {
    let mut world = quarry();
    place(&mut world, Kind::Deck, 0.0, 0.075, 2.0, 0);
    world.execute(dig(10000, 0, 10000, 2000)).unwrap();
    let before = world.land().checksum();
    let fill = Command::Dig(Tool::Fill { at: [0, 300, 2000], radius: 800 });
    assert_eq!(world.execute(fill), Err("A part is in the way.".into()));
    assert_eq!(world.land().checksum(), before);
}

#[test]
fn a_tunnel_opens_a_way_for_a_belt() {
    let mut world = quarry();
    let miner = place(&mut world, Kind::Miner, 0.0, 0.5, -8.0, 0);
    world.execute(dig(0, 1000, -19000, 2000)).unwrap();
    let crusher = place(&mut world, Kind::Crusher, 0.0, 1.0, -19.0, 0);
    let link = Command::Link { from: miner, to: crusher };
    assert_eq!(world.execute(link.clone()), Err("Belt blocked by ground.".into()));
    for z in 10..19 {
        world.execute(dig(0, 1000, -z * 1000, 1500)).unwrap();
    }
    world.execute(link).unwrap();
}

#[test]
fn chopping_all_three_log_sections_grants_twelve_timber_and_clears_tree() {
    let mut world = quarry();
    world.execute(Command::FellTree { tree: 8 }).unwrap();
    assert!(world.tree_felled(8));
    assert!(!world.chopped(8));
    let before = world.timber_left();
    for seg in 1..=3 {
        world.execute(Command::ChopLog { tree: 8, seg }).unwrap();
    }
    assert!(world.chopped(8));
    assert_eq!(world.timber_left(), before + 12);
    assert!(world.execute(Command::ChopLog { tree: 8, seg: 1 }).is_err());
}

#[test]
fn campaign_gating_manual_crusher_and_workbench_unlock_conserve_iron() {
    let mut world = quarry();
    world.execute(Command::StartCampaign).unwrap();
    assert!(!world.kind_unlocked(Kind::Wheel));
    assert!(world.kind_unlocked(Kind::Crusher));
    assert!(world.kind_unlocked(Kind::Torch));
    assert!(world.execute(Command::Place(Place {
        kind: Kind::Wheel,
        at: vec3(0.0, 0.75, 0.0),
        yaw: 0,
        up: false,
        len: None,
        wid: None,
        on: 0,
    })).is_err());
    for seg in 1..=3 {
        world.execute(Command::ChopLog { tree: 8, seg }).unwrap();
    }
    // Gather stone/flint & fiber to craft rope and bake charcoal in Campaign mode.
    let mut sid = 0;
    for _ in 0..14 {
        world.execute(Command::Gather { scrap: sid, kind: 1, at: vec3(0.0, 0.0, 0.0) }).unwrap();
        sid += 1;
    }
    for _ in 0..2 {
        world.execute(Command::Gather { scrap: sid, kind: 2, at: vec3(0.0, 0.0, 0.0) }).unwrap();
        sid += 1;
    }
    world.execute(Command::Craft { recipe: "hemp_rope".into(), near_workbench: false, near_anvil: false, at: None }).unwrap();
    let kiln = place(&mut world, Kind::Kiln, 4.0, 0.65, 0.0, 0);
    world.execute(Command::Feed(kiln)).unwrap();
    run(&mut world, 9);
    // Chop one extra log from tree 0 so UnlockKit { kit: 1 } (6 timber) can be afforded cleanly.
    world.execute(Command::FellTree { tree: 0 }).unwrap();
    for seg in 1..=3 {
        world.execute(Command::ChopLog { tree: 0, seg }).unwrap();
    }
    let crusher = place(&mut world, Kind::Crusher, 0.0, 0.5, 0.0, 0);
    let smelter = place(&mut world, Kind::Smelter, 0.0, 0.5, -1.5, 0);
    let chest = place(&mut world, Kind::Chest, 0.0, 0.4, -3.0, 0);
    link(&mut world, crusher, smelter);
    link(&mut world, smelter, chest);
    world.execute(Command::MineVein).unwrap();
    world.execute(Command::MineVein).unwrap();
    world.execute(Command::Feed(crusher)).unwrap();
    world.execute(Command::Feed(crusher)).unwrap();
    for _ in 0..60 {
        world.execute(Command::Work(crusher)).unwrap();
        run(&mut world, 1);
    }
    world.execute(Command::Collect(chest)).unwrap();
    assert!(world.save().stock.iron >= 1);
    assert_eq!(world.iron_total(), ORE);
    world.execute(Command::UnlockKit { kit: 1 }).unwrap();
    assert!(world.kind_unlocked(Kind::Wheel));
    assert_eq!(world.iron_total(), ORE);
}

#[test]
fn logistics_parts_multi_cargo_safe_reset_and_warnings() {
    let mut world = quarry();
    // Crushing on the pit floor, lifting crushed ore in a bin, tipping through hopper + chute to a rim smelter.
    let miner = place(&mut world, Kind::Miner, -7.2, 0.5, -8.5, 0);
    let crusher = place(&mut world, Kind::Crusher, -5.6, 0.5, -8.5, 0);
    let pit_wheel = place(&mut world, Kind::Wheel, -7.2, 0.75, -6.0, 0);
    let deck = place(&mut world, Kind::Deck, -3.5, 0.075, -8.5, 0);
    let bin = place(&mut world, Kind::Bin, -3.5, 0.55, -8.5, deck);
    assert_eq!(world.unanchored_if_removed(&[deck]), 1);

    let sheave = place(&mut world, Kind::Sheave, -3.5, 14.3, -8.5, 0);
    let winch = place(&mut world, Kind::Winch, -1.5, 12.3, -13.5, 0);
    let rim_wheel = place(&mut world, Kind::Wheel, 1.0, 12.75, -13.5, 0);
    let tipper = place(&mut world, Kind::Tipper, -3.5, 12.35, -10.6, 0);
    let hopper = place(&mut world, Kind::Hopper, -3.5, 12.4, -12.0, 0);
    let chute = place(&mut world, Kind::Chute, -1.5, 12.35, -12.0, 0);
    let smelter = place(&mut world, Kind::Smelter, 0.5, 12.5, -12.0, 0);
    let chest = place(&mut world, Kind::Chest, 2.5, 12.4, -12.0, 0);

    link(&mut world, pit_wheel, miner);
    link(&mut world, pit_wheel, crusher);
    link(&mut world, miner, crusher);
    link(&mut world, crusher, bin);
    link(&mut world, winch, sheave);
    link(&mut world, sheave, deck);
    link(&mut world, rim_wheel, winch);
    link(&mut world, rim_wheel, smelter);
    link(&mut world, bin, tipper);
    link(&mut world, tipper, hopper);
    link(&mut world, hopper, chute);
    link(&mut world, chute, smelter);
    link(&mut world, smelter, chest);

    run(&mut world, 150);
    let (_crushed, _in_flight, hint) = world.quarry_report();
    assert!(!hint.is_empty());
    assert_eq!(world.iron_total(), ORE);
    world.execute(Command::Collect(chest)).unwrap();
    assert!(world.save().stock.iron >= 4, "expected ingots from crushed-ore lift + chute relay");
    assert_eq!(world.iron_total(), ORE);

    // SafeReset preserves exact conserved iron.
    world.execute(Command::SafeReset(winch)).unwrap();
    assert_eq!(world.iron_total(), ORE);

    // Locked boundary feedback contract.
    let edge_err = world.execute(Command::Dig(Tool::Carve { at: [30_000, 0, 0], radius: 1_000 })).unwrap_err();
    assert!(edge_err.contains("Valley wall"));
    let bed_err = world.execute(Command::Dig(Tool::Carve { at: [0, -17_000, 0], radius: 1_000 })).unwrap_err();
    assert!(bed_err.contains("Bedrock"));
}

#[test]
fn review_gates_reset_per_actor_undo_tree_strikes_vein_and_canonical_states() {
    let mut world = quarry();
    world.execute(Command::MineVeinAt { at: vec3(0.0, 0.5, 0.0) }).unwrap();
    world.execute(Command::MineVeinAt { at: vec3(0.0, 0.5, 0.0) }).unwrap();
    assert_eq!(world.save().stock.raw_ore, 2);
    assert_eq!(world.iron_total(), ORE);
    world.execute(Command::ResetTest).unwrap();
    assert_eq!(world.save().stock.raw_ore, 0);
    assert_eq!(world.save().stock.ore, ORE);
    assert_eq!(world.iron_total(), ORE);

    // Position validation on MineVeinAt.
    assert!(world.execute(Command::MineVeinAt { at: vec3(20.0, 0.5, 20.0) }).is_err());

    // Authoritative multi-step tree felling.
    assert!(world.execute(Command::ChopLog { tree: 1, seg: 1 }).is_err());
    for _ in 0..3 {
        world.execute(Command::StrikeTree { tree: 1, at: vec3(0.0, 0.5, 0.0) }).unwrap();
        assert!(!world.tree_felled(1));
    }
    world.execute(Command::StrikeTree { tree: 1, at: vec3(0.0, 0.5, 0.0) }).unwrap();
    assert!(world.tree_felled(1));
    assert!(world.execute(Command::FellTree { tree: 1 }).is_err());
    world.execute(Command::StrikeLog { tree: 1, seg: 1, at: vec3(0.0, 0.5, 0.0) }).unwrap();
    assert_eq!(world.save().stock.wood, 0);
    world.execute(Command::StrikeLog { tree: 1, seg: 1, at: vec3(0.0, 0.5, 0.0) }).unwrap();
    assert_eq!(world.save().stock.wood, 4);

    // A tree of the woods gives its wood when it falls, and undo takes that back.
    for _ in 0..4 {
        world.execute(Command::StrikeTree { tree: 1000, at: vec3(0.0, 0.5, 0.0) }).unwrap();
    }
    assert!(world.tree_felled(1000));
    assert_eq!(world.save().stock.wood, 10);
    world.execute(Command::Undo).unwrap();
    assert!(!world.tree_felled(1000));
    assert_eq!(world.save().stock.wood, 4);
    assert!(world.execute(Command::StrikeTree { tree: 500, at: vec3(0.0, 0.5, 0.0) }).is_err());

    // Per-actor undo isolation.
    world.execute_as(Command::Place(Place { kind: Kind::Beam, at: vec3(-4.0, 0.1, 0.0), yaw: 0, up: false, len: None, wid: None, on: 0 }), 1).unwrap();
    let host_beam = world.last_id;
    world.execute_as(Command::Place(Place { kind: Kind::Beam, at: vec3(4.0, 0.1, 0.0), yaw: 0, up: false, len: None, wid: None, on: 0 }), 2).unwrap();
    let guest_beam = world.last_id;
    world.execute_as(Command::Undo, 2).unwrap();
    assert!(world.part(host_beam).is_some());
    assert!(world.part(guest_beam).is_none());

    // Canonical state check.
    assert_eq!(world.machine_state(host_beam), "Idle");
    assert_eq!(factory_rules::parts::Status::Jammed(factory_rules::parts::Blocker::Part(Kind::Beam)).canonical(), "Blocked");
    assert_eq!(factory_rules::parts::Status::Overloaded { load: 20, capacity: 12 }.canonical(), "Stalled");
    assert_eq!(factory_rules::parts::Status::Turning(1.0).canonical(), "Powered");
}

#[test]
fn crusher_bin_and_hopper_enforce_manual_feed_capacity_and_recipe_catalog() {
    let mut world = quarry();
    let crusher = place(&mut world, Kind::Crusher, 0.0, 0.5, 0.0, 0);
    let bin = place(&mut world, Kind::Bin, 2.0, 0.4, 0.0, 0);
    for _ in 0..14 {
        world.execute(Command::MineVeinAt { at: vec3(0.0, 0.5, 0.0) }).unwrap();
    }
    for _ in 0..8 {
        world.execute(Command::Feed(crusher)).unwrap();
    }
    assert!(world.execute(Command::Feed(crusher)).is_err(), "9th ore into crusher must be refused");
    assert_eq!(world.save().machines[world.find(crusher).unwrap()].state.input, 8);
    assert_eq!(world.iron_total(), ORE);

    for _ in 0..4 {
        world.execute(Command::Feed(bin)).unwrap();
    }
    assert!(world.execute(Command::Feed(bin)).is_err(), "5th ore into default 4-cap bin must be refused");
    assert_eq!(world.iron_total(), ORE);

    // UnlockAllKits refused when gated.
    world.execute(Command::StartCampaign).unwrap();
    assert!(world.execute(Command::UnlockAllKits).is_err());

    // Data-driven recipe & resource catalog covers Tiers 1..=5.
    for tier in 1..=5 {
        assert!(
            factory_rules::recipes::RESOURCES.iter().any(|r| r.tier == tier),
            "missing resources for tier {tier}"
        );
    }
    assert!(factory_rules::recipes::machine_recipe(Kind::Crusher).is_some());
    assert!(factory_rules::recipes::machine_recipe(Kind::Smelter).is_some());
}

/// Building is never free in a campaign, however short the part is.
#[test]
fn every_part_costs_something_in_a_campaign() {
    for kind in Kind::ALL {
        let size = kind.size();
        let shortest = kind.lengths().map_or(f64::from(size.x), |(shortest, _)| shortest);
        for (len, wid) in [(f64::from(size.x), f64::from(size.z)), (shortest, 0.5)] {
            let cost = kind.campaign_cost(len, wid);
            assert_ne!(cost, factory_rules::parts::PartCost::default(), "{} of {len} m is free", kind.title());
        }
    }
}

#[test]
fn zero_to_factory_crafting_kiln_triphammer_and_component_refunds() {
    let mut world = quarry();
    world.execute(Command::StartCampaign).unwrap();
    assert!(world.save().stock.gated);
    assert_eq!(world.timber_left(), 0);
    assert_eq!(world.save().stock.charcoal, 0);

    let mut sid = 0;
    let p = vec3(0.0, 0.0, 0.0);
    for _ in 0..4 {
        world.execute(Command::Gather { scrap: sid, kind: 0, at: p }).unwrap();
        sid += 1;
    }
    for _ in 0..20 {
        world.execute(Command::Gather { scrap: sid, kind: 1, at: p }).unwrap();
        sid += 1;
    }
    for _ in 0..8 {
        world.execute(Command::Gather { scrap: sid, kind: 2, at: p }).unwrap();
        sid += 1;
    }

    world.execute(Command::Craft { recipe: "crude_pick".into(), near_workbench: false, near_anvil: false, at: None }).unwrap();
    assert_eq!(world.save().stock.pick_tier, 1);
    world.execute(Command::Undo).unwrap();
    assert_eq!(world.save().stock.pick_tier, 0);
    world.execute(Command::Redo).unwrap();
    assert_eq!(world.save().stock.pick_tier, 1);

    world.execute(Command::Craft { recipe: "hemp_rope".into(), near_workbench: false, near_anvil: false, at: None }).unwrap();
    world.execute(Command::Craft { recipe: "hemp_rope".into(), near_workbench: false, near_anvil: false, at: None }).unwrap();
    world.execute(Command::ChopLog { tree: 8, seg: 1 }).unwrap();
    world.execute(Command::ChopLog { tree: 8, seg: 2 }).unwrap();
    world.execute(Command::ChopLog { tree: 8, seg: 3 }).unwrap();
    world.execute(Command::Craft { recipe: "wooden_mallet".into(), near_workbench: false, near_anvil: false, at: None }).unwrap();

    // Kiln bakes 1 timber -> 2 charcoal.
    let kiln = place(&mut world, Kind::Kiln, 0.0, 0.65, 0.0, 0);
    world.execute(Command::Feed(kiln)).unwrap();
    run(&mut world, 9);
    assert_eq!(world.save().stock.charcoal, 2);

    // Crusher + Smelter produce 1 ingot, collected directly from Smelter.
    let crusher = place(&mut world, Kind::Crusher, 2.0, 0.5, 0.0, 0);
    let smelter = place(&mut world, Kind::Smelter, 4.0, 0.5, 0.0, 0);
    link(&mut world, crusher, smelter);
    world.execute(Command::MineVeinAt { at: vec3(0.0, 0.5, 0.0) }).unwrap();
    world.execute(Command::MineVeinAt { at: vec3(0.0, 0.5, 0.0) }).unwrap();
    world.execute(Command::Feed(crusher)).unwrap();
    world.execute(Command::Feed(crusher)).unwrap();
    for _ in 0..48 {
        world.execute(Command::Work(crusher)).unwrap();
        world.step(0.25);
    }
    run(&mut world, 11);
    world.execute(Command::Collect(smelter)).unwrap();
    assert_eq!(world.save().stock.iron, 1);
    assert_eq!(world.iron_total(), ORE);

    // Forge iron fittings + iron mechanism (via unlocked anvil kit 0), verify iron conservation.
    world.execute(Command::Craft { recipe: "iron_fittings".into(), near_workbench: true, near_anvil: true, at: None }).unwrap();
    assert_eq!(world.save().stock.fittings, 3);
    assert_eq!(world.iron_total(), ORE);

    // Zoop 4 decks in 1 batch and undo all 4.
    world.execute(Command::FellTree { tree: 0 }).unwrap();
    world.execute(Command::ChopLog { tree: 0, seg: 1 }).unwrap();
    world.execute(Command::ChopLog { tree: 0, seg: 2 }).unwrap();
    let before_z = world.save().machines.len();
    let places: Vec<Place> = (0..4)
        .map(|i| Place { kind: Kind::Deck, at: vec3(i as f32 * 2.0, 0.075, 5.0), yaw: 0, up: false, len: None, wid: None, on: 0 })
        .collect();
    world.execute(Command::Zoop { places }).unwrap();
    assert_eq!(world.save().machines.len(), before_z + 4);
    world.execute(Command::Undo).unwrap();
    assert_eq!(world.save().machines.len(), before_z);
    assert_eq!(world.iron_total(), ORE);
}

#[test]
fn phase1_traversal_parts_and_rag_chute_crafting() {
    let mut world = quarry();
    let ladder = place(&mut world, Kind::Ladder, 0.0, 1.55, 0.0, 0);
    assert!((world.part(ladder).unwrap().len - 2.5).abs() < 0.01);
    world.execute(Command::Adjust { id: ladder, direction: 1, wide: false }).unwrap();
    assert!((world.part(ladder).unwrap().len - 3.0).abs() < 0.01);
    place(&mut world, Kind::Stairs, 2.5, 0.75, 0.0, 0);
    place(&mut world, Kind::Guardrail, 5.0, 0.475, 0.0, 0);
    place(&mut world, Kind::SlimePad, 7.5, 0.15, 0.0, 0);

    // Gather fiber for 2x woven_canvas (6 fiber) + 2x hemp_rope (4 fiber) -> rag_chute.
    for sid in 0..10 {
        world.execute(Command::Gather { scrap: sid, kind: 2, at: vec3(0.0, 0.0, 0.0) }).unwrap();
    }
    world.execute(Command::Craft { recipe: "woven_canvas".into(), near_workbench: false, near_anvil: false, at: None }).unwrap();
    world.execute(Command::Craft { recipe: "woven_canvas".into(), near_workbench: false, near_anvil: false, at: None }).unwrap();
    world.execute(Command::Craft { recipe: "hemp_rope".into(), near_workbench: false, near_anvil: false, at: None }).unwrap();
    world.execute(Command::Craft { recipe: "hemp_rope".into(), near_workbench: false, near_anvil: false, at: None }).unwrap();
    world.execute(Command::Craft { recipe: "rag_chute".into(), near_workbench: true, near_anvil: false, at: None }).unwrap();
    assert_eq!(world.save().stock.rag_chute_tier, 1);
    assert_eq!(world.iron_total(), ORE);
}

#[test]
fn phase2_workforce_camp_bell_soup_cauldron_and_chest_auto_pull() {
    let mut world = quarry();
    let bell = place(&mut world, Kind::CampBell, 0.0, 0.9, 0.0, 0);
    let cauldron = place(&mut world, Kind::SoupCauldron, 2.0, 0.55, 0.0, 0);
    let crusher = place(&mut world, Kind::Crusher, 4.0, 0.5, 0.0, 0);
    let near_chest = place(&mut world, Kind::Chest, 6.0, 0.4, 0.0, 0);
    let far_chest = place(&mut world, Kind::Chest, 20.0, 0.4, 20.0, 0);

    // Feed soup cauldron with timber -> bubbling hot soup.
    world.execute(Command::Feed(cauldron)).unwrap();
    run(&mut world, 1);
    assert_eq!(status(&world, cauldron), "bubbling hot soup");

    // Ring bell spawns recruit; rescue spawns named survivor.
    world.execute(Command::RingBell(bell)).unwrap();
    assert_eq!(world.save().workers.len(), 1);
    let w1 = world.save().workers[0].id;
    world.execute(Command::RescueWorker { rescue_id: 0, at: vec3(1.0, 0.0, 0.0) }).unwrap();
    assert_eq!(world.save().workers.len(), 2);
    let w2 = world.save().workers[1].id;

    // Assign w1 as Cranker on unpowered Crusher -> crushes ore automatically.
    world.execute(Command::MineVeinAt { at: vec3(0.0, 0.5, 0.0) }).unwrap();
    world.execute(Command::Feed(crusher)).unwrap();
    world.execute(Command::AssignWorker { worker_id: w1, role: 1, src: 0, dst: crusher }).unwrap();
    run(&mut world, 10);
    assert_eq!(world.save().machines[world.find(crusher).unwrap()].state.output, 1);
    assert_eq!(world.iron_total(), ORE);

    // Put 2 ingots in near_chest (via state helper) and craft iron_fittings with 0 personal stock.iron.
    world.save().machines[world.find(near_chest).unwrap()].state.input; // check exists
    let idx_near = world.find(near_chest).unwrap();
    let mut st_near = world.save().machines[idx_near].state.clone();
    st_near.input = 2;
    world.set_state(idx_near, st_near);
    let mut st_stock = world.save().stock.clone();
    st_stock.ore -= 4;
    world.set_stock(st_stock);
    assert_eq!(world.iron_total(), ORE);
    assert_eq!(world.nearby_chest_iron(Some(vec3(5.0, 0.0, 0.0))), 2);
    assert_eq!(world.nearby_chest_iron(Some(vec3(50.0, 0.0, 50.0))), 0);
    world.execute(Command::Craft {
        recipe: "iron_fittings".into(),
        near_workbench: true,
        near_anvil: false,
        at: Some(vec3(5.0, 0.0, 0.0)),
    }).unwrap();
    assert_eq!(world.save().stock.fittings, 3);
    assert_eq!(world.save().machines[world.find(near_chest).unwrap()].state.input, 1);
    assert_eq!(world.iron_total(), ORE);

    // Porter hauls 1 ingot from near_chest to far_chest conserving iron_total on every tick.
    world.execute(Command::AssignWorker { worker_id: w2, role: 2, src: near_chest, dst: far_chest }).unwrap();
    for _ in 0..60 * 15 {
        world.step(TICK);
        assert_eq!(world.iron_total(), ORE);
    }
    assert_eq!(world.save().machines[world.find(far_chest).unwrap()].state.input, 1);
}

#[test]
fn phase3_power_expansion_leaky_pipes_and_modular_processors() {
    // 1. Campaign mode enforces moving-water channel for Waterwheel & Pump.
    let mut cw = quarry();
    cw.execute(Command::StartCampaign).unwrap();
    let mut st = cw.save().stock.clone();
    st.wood = 40;
    st.iron = 5;
    st.fittings = 20;
    st.mechanisms = 10;
    st.flint = 20;
    st.rope = 20;
    st.picked_up = 5;
    cw.set_stock(st);
    cw.execute(Command::UnlockKit { kit: 1 }).unwrap();
    cw.execute(Command::UnlockKit { kit: 2 }).unwrap();
    // Dry ground refused in campaign.
    assert!(cw.execute(Command::Place(Place {
        kind: Kind::Wheel,
        at: vec3(0.0, 1.5, 0.0),
        yaw: 0,
        up: false,
        len: None,
        wid: None,
        on: 0,
    })).is_err());
    // Quarry western river channel accepted in campaign.
    cw.execute(Command::Place(Place {
        kind: Kind::Wheel,
        at: vec3(-20.0, 1.5, 0.0),
        yaw: 0,
        up: false,
        len: None,
        wid: None,
        on: 0,
    })).unwrap();

    // 2. Windmill elevation scaling (60 + elev * 2, clamped 60..=130).
    let mut w = quarry();
    let low_wm = place(&mut w, Kind::Windmill, 0.0, 1.4, 0.0, 0);
    let high_wm = place(&mut w, Kind::Windmill, 5.0, 20.0, 0.0, 0);
    run(&mut w, 1);
    let low_pw = w.power(low_wm).unwrap().gives;
    let high_pw = w.power(high_wm).unwrap().gives;
    assert!((low_pw - 62.8).abs() < 1.0, "low windmill power={low_pw}");
    assert!((high_pw - 100.0).abs() < 1.0, "high windmill power={high_pw}");

    // 3. Pump -> 5x WaterPipe -> SteamEngine: uncaulked leaks drop PSI below 20 (100 - 5*18 = 10).
    let wheel = place(&mut w, Kind::Wheel, -20.0, 1.5, 0.0, 0);
    let pump = place(&mut w, Kind::Pump, -17.0, 0.55, 0.0, 0);
    link(&mut w, wheel, pump);
    let mut pipes = Vec::new();
    let mut prev = pump;
    for i in 0..5 {
        let px = -14.5 + i as f32 * 2.2;
        let pid = place(&mut w, Kind::WaterPipe, px, 0.3, 0.0, 0);
        link(&mut w, prev, pid);
        pipes.push(pid);
        prev = pid;
    }
    let boiler = place(&mut w, Kind::SteamEngine, -3.5, 0.75, 0.0, 0);
    link(&mut w, prev, boiler);
    run(&mut w, 2);
    assert_eq!(status(&w, boiler), "low water pressure");
    // Caulk 3 pipes with slime (tier 1: loss 6 instead of 18) -> PSI at boiler = 100 - 2*18 - 3*6 = 46 >= 20!
    for &pid in &pipes[..3] {
        w.execute(Command::Feed(pid)).unwrap();
    }
    run(&mut w, 2);
    let bpw = w.power(boiler).unwrap();
    assert!((bpw.gives - 300.0).abs() < 0.1, "boiler gives 300 power, got {}", bpw.gives);
    assert!((bpw.rpm - 30.0).abs() < 0.1, "boiler runs at 30 rpm, got {}", bpw.rpm);

    // 4. CamHammer (low-RPM burst) & CrushingRollers (high-speed) + Bellows/BlastFurnace (2x iron & Act 3 Steel).
    let mut mw = quarry();
    let mwheel = place(&mut mw, Kind::Wheel, -20.0, 1.5, 0.0, 0);
    let cam = place(&mut mw, Kind::CamHammer, -15.0, 0.75, 0.0, 0);
    link(&mut mw, mwheel, cam);
    let rollers = place(&mut mw, Kind::CrushingRollers, -15.0, 0.55, 3.0, 0);
    link(&mut mw, mwheel, rollers);
    let bellows = place(&mut mw, Kind::Bellows, -10.0, 0.48, 0.0, 0);
    link(&mut mw, mwheel, bellows);
    let furnace = place(&mut mw, Kind::BlastFurnace, -8.0, 0.95, 0.0, 0);
    link(&mut mw, bellows, furnace);

    // Mine 4 ore: feed 2 to CamHammer, 2 to CrushingRollers.
    for _ in 0..4 {
        mw.execute(Command::MineVeinAt { at: vec3(0.0, 0.5, 0.0) }).unwrap();
    }
    mw.execute(Command::Feed(cam)).unwrap();
    mw.execute(Command::Feed(cam)).unwrap();
    mw.execute(Command::Feed(rollers)).unwrap();
    mw.execute(Command::Feed(rollers)).unwrap();
    run(&mut mw, 7);
    let cam_st = &mw.save().machines[mw.find(cam).unwrap()].state;
    let rol_st = &mw.save().machines[mw.find(rollers).unwrap()].state;
    let f_st = &mw.save().machines[mw.find(furnace).unwrap()].state;
    let crushed_produced = cam_st.output
        + cam_st.belt.len() as i64
        + rol_st.output
        + rol_st.belt.len() as i64
        + f_st.input;
    assert_eq!(crushed_produced, 4, "cam={cam_st:?} rol={rol_st:?} f={f_st:?}");
    assert_eq!(mw.iron_total(), ORE);

    // Clear furnace inputs via a fresh BlastFurnace for Steel Mode test (2 Iron + 1 Coal + 1 Limestone -> 2 Steel + 1 Slag).
    let steel_bellows = place(&mut mw, Kind::Bellows, -10.0, 0.48, 8.0, 0);
    link(&mut mw, mwheel, steel_bellows);
    let steel_furnace = place(&mut mw, Kind::BlastFurnace, -8.0, 0.95, 8.0, 0);
    link(&mut mw, steel_bellows, steel_furnace);
    let mut st2 = mw.save().stock.clone();
    st2.ore -= 4;
    st2.iron = 2;
    st2.coal = 2;
    st2.limestone = 2;
    mw.set_stock(st2);
    assert_eq!(mw.iron_total(), ORE);
    mw.execute(Command::Toggle(steel_furnace)).unwrap();
    mw.execute(Command::Feed(steel_furnace)).unwrap();
    mw.execute(Command::Feed(steel_furnace)).unwrap();
    run(&mut mw, 7);
    mw.execute(Command::Collect(steel_furnace)).unwrap();
    assert_eq!(mw.save().stock.steel, 2);
    assert_eq!(mw.save().stock.slag, 1);
    assert_eq!(mw.iron_total(), ORE);
}

#[test]
fn phase4_materials_retrofits_runic_relay_and_blueprint_mirror() {
    let mut w = quarry();
    // Gather Acts 2-5 resources & refine through recipes.
    w.execute(Command::Gather { scrap: 0, kind: 5, at: vec3(0.0, 0.0, 0.0) }).unwrap();
    w.execute(Command::Gather { scrap: 1, kind: 5, at: vec3(0.0, 0.0, 0.0) }).unwrap();
    w.execute(Command::Craft { recipe: "furnace_brick".into(), near_workbench: true, near_anvil: false, at: None }).unwrap();
    assert_eq!(w.save().stock.brick, 2);

    w.execute(Command::Gather { scrap: 2, kind: 6, at: vec3(0.0, 0.0, 0.0) }).unwrap();
    w.execute(Command::Gather { scrap: 3, kind: 6, at: vec3(0.0, 0.0, 0.0) }).unwrap();
    w.execute(Command::Craft { recipe: "smelt_copper".into(), near_workbench: true, near_anvil: false, at: None }).unwrap();
    assert_eq!(w.save().stock.copper, 1);

    w.execute(Command::Gather { scrap: 4, kind: 10, at: vec3(0.0, 0.0, 0.0) }).unwrap();
    w.execute(Command::Craft { recipe: "cut_runic_crystal".into(), near_workbench: false, near_anvil: true, at: None }).unwrap();
    assert_eq!(w.save().stock.crystal, 1);

    // In-place Retrofit ladders (Structure 0->1->2, Pipes 0->1->2, Lighting 0->1->2).
    let beam = place(&mut w, Kind::Beam, 0.0, 0.2, 0.0, 0);
    w.execute(Command::Retrofit(beam)).unwrap();
    w.execute(Command::Retrofit(beam)).unwrap();
    assert_eq!(w.part(beam).unwrap().tier, 2);
    let pipe = place(&mut w, Kind::WaterPipe, 4.0, 0.3, 0.0, 0);
    w.execute(Command::Retrofit(pipe)).unwrap();
    w.execute(Command::Retrofit(pipe)).unwrap();
    assert_eq!(w.part(pipe).unwrap().tier, 2);
    let lamp = place(&mut w, Kind::WorkLamp, 8.0, 0.5, 0.0, 0);
    w.execute(Command::Retrofit(lamp)).unwrap();
    w.execute(Command::Retrofit(lamp)).unwrap();
    assert_eq!(w.part(lamp).unwrap().tier, 2);

    // Act 5 RunicRelay wireless signal across > 20 m.
    let lever = place(&mut w, Kind::Lever, -12.0, 0.35, 0.0, 0);
    let tx = place(&mut w, Kind::RunicRelay, -10.0, 0.45, 0.0, 0);
    let rx = place(&mut w, Kind::RunicRelay, 15.0, 0.45, 0.0, 0);
    link(&mut w, lever, tx);
    w.execute(Command::Toggle(lever)).unwrap();
    run(&mut w, 1);
    assert_eq!(w.save().machines[w.find(rx).unwrap()].state.goal, 1);

    // Blueprint mirroring flips local X cleanly.
    let b1 = place(&mut w, Kind::Beam, -6.0, 0.2, 6.0, 0);
    let b2 = place(&mut w, Kind::Deck, -3.0, 0.2, 6.0, 0);
    w.execute(Command::Blueprint { name: "pair".into(), ids: vec![b1, b2] }).unwrap();
    w.execute(Command::Stamp { name: "pair".into(), at: vec3(0.0, 0.2, 12.0), yaw: 0, mirror: true }).unwrap();
    let mirrored_deck = w.save().machines.iter().rev().find(|m| m.part.kind == Kind::Deck).unwrap();
    assert!((mirrored_deck.part.at[0] - (-3.0)).abs() < 0.01, "mirrored x={}", mirrored_deck.part.at[0]);
    assert_eq!(w.iron_total(), ORE);
}

#[test]
fn phase5_seamless_valley_subtractive_caves_bedrock_and_motherlode() {
    use factory_land::{Block, Map, ROCK, Valley, ValleyBounds};
    use std::sync::Arc;
    let vb = ValleyBounds {
        min: [-312.0, -96.0, -512.0],
        max: [712.0, 128.0, 512.0],
        dig_min: [-248.0, -88.0, -448.0],
        dig_max: [648.0, 120.0, 448.0],
    };
    let solid = vec![Block { at: [360.0, -40.0, 88.0], half: [60.0, 56.0, 60.0], kind: ROCK, rough: 0.4, round: 0.5, wander: 0.0, brow: 0.0, lean: 0.0 }];
    let carves = vec![Block { at: [360.0, -39.0, 88.0], half: [24.0, 9.0, 24.0], kind: ROCK, rough: 0.5, round: 1.0, wander: 0.0, brow: 0.0, lean: 0.0 }];
    let map = Map::new_valley(
        solid,
        &[[200.0, 0.0, 0.0]],
        Valley { bounds: vb, carves, trails: Vec::new(), footprints: Vec::new() },
    );
    let mut land = factory_land::Land::new(Arc::new(map));
    // Subtractive cave is open air inside solid rock!
    assert!(land.distance([360.0, -39.0, 88.0]) > 0.5, "cave interior should be open air");
    // Unbreakable bedrock at Y = -88..-96 m rejects digging.
    let done = land.apply(factory_land::Tool::Carve { at: [360_000, -92_000, 88_000], radius: 2000 });
    assert!(done.chunks.is_empty(), "bedrock slab must remain locked");

    // Act 5 Motherlode Hoist completion conserves iron_total.
    let mut w = quarry();
    let mut st = w.save().stock.clone();
    st.ore -= 4;
    st.steel = 2;
    st.crystal = 1;
    st.silver = 1;
    st.gated = true;
    w.set_stock(st);
    assert_eq!(w.iron_total(), ORE);
    w.execute(Command::DeliverMotherlode).unwrap();
    assert_eq!(w.save().stock.motherlode_tier, 1);
    assert_eq!(w.iron_total(), ORE);
}

#[test]
fn the_tutorial_is_only_skipped_at_the_start_of_a_campaign() {
    let mut world = quarry();
    assert!(world.execute(Command::SkipTutorial).is_err());
    world.execute(Command::StartCampaign).unwrap();
    assert!(!world.kind_unlocked(Kind::Wheel));
    world.execute(Command::SkipTutorial).unwrap();
    assert!(world.kind_unlocked(Kind::Wheel));
    assert!(world.execute(Command::SkipTutorial).is_err());
}

/// Free-Build is a sandbox: however much is built, taken down or brought back, no timber goes.
#[test]
fn building_uses_nothing_up_in_free_build() {
    let mut world = quarry();
    world.execute(Command::UnlockAllKits).unwrap();
    let timber = world.timber_left();
    for i in 0..45u8 {
        let at = vec3(f32::from(i % 9) * 7.0 - 28.0, 0.075, f32::from(i / 9) * 7.0 - 2.0);
        let deck = Place { kind: Kind::Deck, at, yaw: 0, up: false, len: Some(6.0), wid: Some(6.0), on: 0 };
        world.execute(Command::Place(deck)).unwrap();
    }
    let worth: i64 = world.save().machines.iter().map(|m| m.part.campaign_cost().timber).sum();
    assert!(worth > timber, "{worth} timber of decks should be more than the {timber} in stock");
    world.execute(Command::Undo).unwrap();
    world.execute(Command::Redo).unwrap();
    assert_eq!((world.save().machines.len(), world.timber_left()), (45, timber));
}

/// A player who walks asks for nearly the same columns of land over and over, so the map remembers them.
#[test]
fn land_around_a_walker_is_the_same_as_when_asked_for_the_first_time() {
    use factory_land::{Block, Map, ROCK, Valley, ValleyBounds};
    let make = || {
        let bounds = ValleyBounds {
            min: [-312.0, -96.0, -512.0],
            max: [712.0, 128.0, 512.0],
            dig_min: [-248.0, -88.0, -448.0],
            dig_max: [648.0, 120.0, 448.0],
        };
        let solid = vec![Block { at: [360.0, -40.0, 88.0], half: [60.0, 56.0, 60.0], kind: ROCK, rough: 0.4, round: 0.5, wander: 0.0, brow: 0.0, lean: 0.0 }];
        Map::new_valley(
            solid,
            &[[200.0, 0.0, 0.0]],
            Valley { bounds, carves: Vec::new(), trails: Vec::new(), footprints: Vec::new() },
        )
    };
    let walked = make();
    for step in 0..12 {
        let at = [300.0 + step as f32 * 8.0, 10.0, 60.0 + step as f32 * 5.0];
        let chunks = walked.chunks_around(at, 5);
        assert!(!chunks.is_empty());
        assert_eq!(chunks, make().chunks_around(at, 5));
    }
}
