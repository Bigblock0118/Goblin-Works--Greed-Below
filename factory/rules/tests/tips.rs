//! Old Tolliver's button cart, and what the crew starts with. See rules/src/tips.rs and unlocks.rs.
use factory_rules::{
    Command, Place, Save, World,
    layout::{Layout, Site},
    maths::{Vec3, vec3},
    parts::Kind,
    tips::TIPS,
    unlocks::{LIFTS, UNLOCKS, WARES},
};

fn campaign() -> World {
    let mut world = World::new(Layout {
        spacing: 200.0,
        sites: vec![Site { name: "quarry".into(), origin: Vec3::default(), solids: Vec::new() }],
        land: vec![factory_land::Block {
            at: [0.0, 2.0, 0.0],
            half: [36.0, 10.0, 36.0],
            kind: 0,
            rough: 1.0,
            round: 0.2,
            wander: 0.0,
        }],
        ore_site: 0,
        ore_from: [-8.0, -9.6],
        ore_to: [8.0, 8.0],
        ..Layout::default()
    });
    world.execute(Command::StartCampaign).unwrap();
    give(&mut world, |s| {
        (s.wood, s.iron, s.fittings, s.rope, s.flint, s.mechanisms, s.steel) = (99, 99, 99, 99, 99, 99, 99)
    });
    world
}

fn give(world: &mut World, change: impl FnOnce(&mut factory_rules::Stock)) {
    let mut stock = world.save().stock.clone();
    change(&mut stock);
    world.set_stock(stock);
}

fn iron() -> i64 {
    TIPS.iter().position(|tip| tip.good == "iron").unwrap() as i64
}

fn place(kind: Kind, len: Option<f64>) -> Command {
    Command::Place(Place { kind, at: vec3(4.0, 12.3, 4.0), yaw: 0, up: false, len, wid: None, on: 0 })
}

#[test]
fn tips_turn_into_buttons_that_slowly_cost_more() {
    let mut world = campaign();
    let total = world.iron_total();
    world.execute(Command::Tip { good: iron(), count: 2 }).unwrap();
    assert_eq!((world.save().stock.buttons, world.save().stock.tipped), (0, 8));
    world.execute(Command::Tip { good: iron(), count: 1 }).unwrap();
    assert_eq!((world.save().stock.buttons, world.save().stock.tipped, world.button_takes()), (1, 2, 11));
    world.execute(Command::Tip { good: iron(), count: 90 }).unwrap();
    assert_eq!(world.save().stock.iron, 6);
    assert_eq!(world.iron_total(), total);
    assert!(world.execute(Command::Tip { good: iron(), count: 7 }).is_err());
    give(&mut world, |s| s.buttons_made = 500);
    assert_eq!(world.button_takes(), 30);
}

#[test]
fn buttons_buy_parts_and_undo_gives_them_back() {
    let mut world = campaign();
    let stairs = Kind::Stairs.kit();
    assert!(world.execute(place(Kind::Stairs, None)).unwrap_err().contains("Tolliver"));
    assert!(world.execute(Command::UnlockKit { kit: stairs }).is_err());
    give(&mut world, |s| s.buttons = 5);
    world.execute(Command::UnlockKit { kit: stairs }).unwrap();
    assert_eq!(world.save().stock.buttons, 3);
    world.execute(Command::Undo).unwrap();
    assert_eq!(world.save().stock.buttons, 5);
    assert!(!world.kind_unlocked(Kind::Stairs));
}

#[test]
fn nothing_on_the_way_through_the_game_costs_buttons() {
    for unlock in UNLOCKS.iter().filter(|unlock| unlock.kit < WARES) {
        assert!(unlock.goods.iter().all(|(good, _)| *good != "buttons"), "kit {}", unlock.kit);
    }
}

#[test]
fn long_timbers_wait_for_the_winches() {
    let mut world = campaign();
    assert!(world.execute(place(Kind::Beam, Some(6.0))).is_err());
    world.execute(place(Kind::Beam, Some(4.0))).unwrap();
    let id = world.last_id;
    assert!(world.execute(Command::Adjust { id, direction: 1, wide: false }).is_err());
    world.execute(Command::Adjust { id, direction: -1, wide: false }).unwrap();
    give(&mut world, |s| s.picked_up = 9);
    world.execute(Command::UnlockKit { kit: LIFTS }).unwrap();
    world.execute(Command::Remove(vec![id])).unwrap();
    world.execute(place(Kind::Beam, Some(6.0))).unwrap();
}

#[test]
fn an_older_campaign_keeps_every_part_it_could_build() {
    let mut save: Save = campaign().save().clone();
    save.stock.unlock_rules = 1;
    let mut world = World::new(Layout::default());
    world.restore(save);
    for kind in [Kind::Bin, Kind::Hopper, Kind::Stairs, Kind::Guardrail, Kind::PostLantern, Kind::SlimePad] {
        assert!(world.kind_unlocked(kind), "{kind:?}");
    }
    assert_eq!(world.longest(Kind::Deck), 8.0);
    assert!(!world.kit_unlocked(LIFTS));
}

#[test]
fn a_free_build_has_every_part() {
    let world = World::new(Layout::default());
    assert!(Kind::ALL.iter().all(|&kind| world.kind_unlocked(kind)));
    assert_eq!(world.longest(Kind::Beam), 8.0);
}
