//! What each group of machines asks for. See rules/src/unlocks.rs.
use factory_rules::{
    Command, Machine, Save, World,
    layout::Layout,
    parts::{Kind, Part, State},
    unlocks::{UNLOCKS, unlock},
};

fn campaign() -> World {
    let mut world = World::new(Layout::default());
    world.execute(Command::StartCampaign).unwrap();
    world
}

fn give(world: &mut World, change: impl FnOnce(&mut factory_rules::Stock)) {
    let mut stock = world.save().stock.clone();
    change(&mut stock);
    world.set_stock(stock);
}

fn rich(world: &mut World) {
    give(world, |s| {
        (s.wood, s.iron, s.copper, s.brass, s.brick, s.limestone, s.silver, s.crystal) = (99, 99, 99, 99, 99, 99, 99, 99)
    });
}

#[test]
fn every_part_belongs_to_a_group_that_can_be_unlocked() {
    for kind in Kind::ALL {
        assert!(kind.kit() == 0 || unlock(kind.kit()).is_some(), "{kind:?}");
    }
}

#[test]
fn materials_alone_do_not_unlock_what_has_to_be_earned() {
    for group in UNLOCKS.iter().filter(|group| group.deed.is_some()) {
        let mut world = campaign();
        rich(&mut world);
        let before = world.save().stock.clone();
        assert!(world.execute(Command::UnlockKit { kit: group.kit }).is_err(), "kit {}", group.kit);
        assert_eq!(world.save().stock, before);
        give(&mut world, |s| (s.picked_up, s.crushed_alone, s.quarry_iron, s.orders_done) = (99, 99, 99, 14));
        world.execute(Command::UnlockKit { kit: group.kit }).unwrap();
        assert!(world.kit_unlocked(group.kit));
    }
}

#[test]
fn an_unlock_takes_its_price_once_and_undo_gives_it_back() {
    for group in &UNLOCKS {
        let mut world = campaign();
        rich(&mut world);
        give(&mut world, |s| (s.picked_up, s.crushed_alone, s.quarry_iron, s.orders_done) = (99, 99, 99, 14));
        let had: Vec<i64> = group.goods.iter().map(|&(good, _)| world.unlock_has(good)).collect();
        world.execute(Command::UnlockKit { kit: group.kit }).unwrap();
        for (&(good, count), had) in group.goods.iter().zip(&had) {
            assert_eq!(world.unlock_has(good), had - count, "{good}");
        }
        assert!(world.execute(Command::UnlockKit { kit: group.kit }).is_err());
        world.execute(Command::Undo).unwrap();
        assert!(!world.kit_unlocked(group.kit));
        for (&(good, _), had) in group.goods.iter().zip(&had) {
            assert_eq!(world.unlock_has(good), *had, "{good}");
        }
    }
}

#[test]
fn without_the_materials_nothing_is_taken() {
    for group in &UNLOCKS {
        let mut world = campaign();
        give(&mut world, |s| (s.picked_up, s.crushed_alone, s.quarry_iron, s.orders_done) = (99, 99, 99, 14));
        let before = world.save().stock.clone();
        assert!(world.execute(Command::UnlockKit { kit: group.kit }).is_err());
        assert_eq!(world.save().stock, before);
    }
}

#[test]
fn an_old_save_keeps_every_machine_it_had() {
    let mut save: Save = campaign().save().clone();
    save.stock.unlock_rules = 0;
    save.kits = [1, 2, 3].into();
    let mut world = World::new(Layout::default());
    world.restore(save);
    for kind in [Kind::Winch, Kind::SteamEngine, Kind::Hauler, Kind::Rail, Kind::BlastFurnace, Kind::Gear] {
        assert!(world.kind_unlocked(kind), "{kind:?}");
    }
    assert!(!world.kind_unlocked(Kind::RunicRelay) && !world.kind_unlocked(Kind::Miner));
}

#[test]
fn a_new_save_gets_only_what_it_unlocked() {
    let mut save: Save = campaign().save().clone();
    save.kits = [1, 2].into();
    let mut world = World::new(Layout::default());
    world.restore(save);
    assert!(world.kind_unlocked(Kind::Winch) && !world.kind_unlocked(Kind::Rail));
}

#[test]
fn benches_in_an_old_save_come_down_onto_their_feet() {
    let part = |kind: Kind, y: f64| {
        let size = kind.cut(0.0, 0.0);
        Part {
            kind,
            at: [3.0, y, 4.0],
            yaw: 0,
            up: false,
            len: size.x.into(),
            wid: size.z.into(),
            group: 0,
            on: 0,
            to: 0,
            set: 0.0,
            silk: false,
            from: 0,
            rods: Vec::new(),
            tier: 0,
            alt: 0,
        }
    };
    let lamp = f64::from(Kind::PostLantern.cut(0.0, 0.0).y) / 2.0;
    let mut save: Save = campaign().save().clone();
    for (id, part) in [(1, part(Kind::Workbench, 0.475)), (2, part(Kind::PostLantern, 0.95 + lamp))] {
        save.machines.push(Machine { id, part, state: State::default() });
    }
    save.stock.unlock_rules = 1;
    let mut world = World::new(Layout::default());
    for _ in 0..2 {
        world.restore(save); // The second time it is no longer old, and stays put.
        let low = |at: usize| {
            let part = &world.save().machines[at].part;
            part.at[1] - f64::from(part.size().y) / 2.0
        };
        assert!(low(0).abs() < 0.001, "{}", low(0));
        assert!((low(1) - 0.6).abs() < 0.001, "{}", low(1));
        save = world.save().clone();
    }
}
