//! What each group of machines asks for. See rules/src/unlocks.rs.
use factory_rules::{
    Command, Save, World,
    layout::Layout,
    parts::Kind,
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
        (s.wood, s.iron, s.copper, s.brass, s.brick, s.limestone, s.silver, s.crystal) =
            (99, 99, 99, 99, 99, 99, 99, 99);
        s.buttons = 99;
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
