//! Lets Godot use the factory rules. `world.gd` extends the class defined here.
//!
//! The rules hold the real state. Godot sees it as the same dictionaries the saves use,
//! brought up to date only when something asks for them.
mod convert;
mod land;

use convert::*;
use factory_rules::{belt_cost::belts_of, Command, Power, World, goods, market, meters::Doing, orders, parts::*, porters,
    unlocks::{self, Deed, unlock}};
use godot::prelude::*;
use std::collections::HashMap;

struct Extension;

#[gdextension]
unsafe impl ExtensionLibrary for Extension {
    fn on_stage_deinit(stage: InitStage) {
        if stage == InitStage::Scene {
            factory_land::stop_making_ahead();
        }
    }
}

/// A way that is being looked for a bit at a time. See `GoblinFactory.look_for_way`.
fn cost_dict(c: PartCost) -> VarDictionary {
    vdict! {
        "timber" => c.timber,
        "flint" => c.flint,
        "rope" => c.rope,
        "fittings" => c.fittings,
        "mechanisms" => c.mechanisms,
        "frames" => c.frames,
    }
}

fn bill_dict<'a>(parts: impl Iterator<Item = &'a Part>, other: impl Fn(Id) -> Option<&'a Part>) -> VarDictionary {
    let (mut cost, mut count, mut stronger) = (PartCost::default(), 0i64, 0i64);
    let mut kits = std::collections::BTreeSet::new();
    for part in parts {
        cost = cost.add(part.campaign_cost()).add(belts_of(part, &other));
        count += 1;
        stronger += i64::from(part.tier > 0 || part.silk);
        kits.insert(part.kind.kit());
    }
    kits.remove(&0);
    let mut paid = VarDictionary::new();
    for &(good, count) in kits.iter().filter_map(|&kit| unlock(kit)).flat_map(|unlock| unlock.goods) {
        let so_far = paid.get(good).and_then(|n| n.try_to::<i64>().ok()).unwrap_or(0);
        paid.set(good, so_far + count);
    }
    vdict! {
        "parts" => count,
        "timber" => cost.timber,
        "flint" => cost.flint,
        "rope" => cost.rope,
        "fittings" => cost.fittings,
        "mechanisms" => cost.mechanisms,
        "frames" => cost.frames,
        "kits" => &kits.into_iter().collect::<Array<i64>>(),
        "kit_goods" => &paid,
        "stronger" => stronger,
    }
}

#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct WaySearch {
    search: factory_rules::WaySearch,
    /// Whether it is over.
    #[var(get = is_done, no_set)]
    done: bool,
    /// The places to walk through, once it is. Empty if there is no way.
    #[var(get = get_way, no_set)]
    way: PackedVector3Array,
}

#[godot_api]
impl WaySearch {
    #[func]
    fn is_done(&self) -> bool {
        self.done
    }

    #[func]
    fn get_way(&self) -> PackedVector3Array {
        self.way.clone()
    }
}

/// One machine's dictionaries, and what was last written in them.
struct Mirror {
    id: Id,
    key: Variant,
    part: VarDictionary,
    part_seen: Part,
    state: VarDictionary,
    state_seen: State,
    /// Something outside has the state and may have changed it.
    lent: bool,
}

#[derive(GodotClass)]
#[class(init, base = RefCounted)]
pub struct GoblinFactory {
    world: World,
    keys: Keys,

    /// Goes up whenever the build changes.
    #[var(get, set)]
    revision: PhantomVar<i64>,
    /// The id of the last part placed.
    #[var(get, no_set)]
    last_id: PhantomVar<i64>,

    /// The whole state as dictionaries, and the two inside it that hold the machines.
    data: VarDictionary,
    parts: VarDictionary,
    states: VarDictionary,
    /// In the same order as the machines.
    mirrors: Vec<Mirror>,
    /// What has been handed out since it was last checked for changes.
    lent: Vec<usize>,
    data_lent: bool,
    build_lent: bool,
}

#[godot_api]
impl GoblinFactory {
    #[constant]
    const TIMBER: i64 = TIMBER;
    #[constant]
    const ORE: i64 = ORE;
    #[constant]
    const SILK_COST: i64 = SILK_COST;
    #[constant]
    const IRON_COST: i64 = IRON_COST;
    #[constant]
    const WHEEL_RPM: i64 = WHEEL_RPM as i64;
    #[constant]
    const WHEEL_POWER: i64 = WHEEL_POWER as i64;

    /// Call once, with the map. Starts an empty world.
    #[func]
    fn set_up(&mut self, layout: VarDictionary) {
        let Some(layout) = read_layout(&layout) else {
            godot_error!("The factory could not read the map layout.");
            return;
        };
        self.world = World::new(layout);
        self.mirror_all();
    }

    // ------------------------------------------------------------ Numbers and shapes

    /// Each kind's size, what it feeds, its setting as [default, minimum, maximum, step], and what it
    /// needs to run as [least rpm, most rpm, power for each rpm].
    #[func]
    fn rules() -> VarDictionary {
        let (mut sizes, mut feeds, mut settings) =
            (VarDictionary::new(), VarDictionary::new(), VarDictionary::new());
        for kind in Kind::ALL {
            sizes.set(kind.name(), vector(kind.size()));
            if !kind.feeds().is_empty() {
                let names: VarArray = kind.feeds().iter().map(|kind| kind.name().to_variant()).collect();
                feeds.set(kind.name(), &names);
            }
            if let Some(Setting { default, min, max, step }) = kind.setting() {
                settings.set(kind.name(), &varray![default, min, max, step]);
            }
        }
        let lengths: VarDictionary = Kind::ALL
            .iter()
            .filter_map(|kind| {
                let (shortest, longest) = kind.lengths()?;
                Some((kind.name().to_variant(), varray![shortest, longest].to_variant()))
            })
            .collect();
        let titles: VarDictionary =
            Kind::ALL.iter().map(|kind| (kind.name().to_variant(), kind.title().to_variant())).collect();
        let needs: VarDictionary = Kind::ALL
            .iter()
            .filter_map(|kind| {
                let Needs { min, max, per_rpm } = kind.needs()?;
                Some((kind.name().to_variant(), varray![min, max, per_rpm].to_variant()))
            })
            .collect();
        vdict! { "sizes" => &sizes, "feeds" => &feeds, "settings" => &settings, "titles" => &titles,
        "lengths" => &lengths, "needs" => &needs, "armful" => factory_rules::packs::ARMFUL }
    }

    /// Data-driven resource and recipe registry covering Tiers 1–5.
    #[func]
    fn catalog() -> VarDictionary {
        let mut resources = VarArray::new();
        for res in factory_rules::recipes::RESOURCES {
            let cargo = res.cargo_code.map_or(-1, |c| c);
            let item = vdict! {
                "id" => res.id,
                "title" => res.title,
                "tier" => res.tier as i64,
                "cargo_code" => cargo,
                "iron_ore_equiv" => res.iron_ore_equiv,
            };
            resources.push(&item.to_variant());
        }
        let mut recipes = VarArray::new();
        for rec in factory_rules::recipes::RECIPES {
            let item = vdict! {
                "id" => rec.id,
                "machine" => rec.machine.name(),
                "input_cargo" => rec.input_cargo,
                "input_count" => rec.input_count,
                "fuel_charcoal" => rec.fuel_charcoal,
                "output_cargo" => rec.output_cargo,
                "output_count" => rec.output_count,
                "seconds" => rec.seconds,
                "max_input" => rec.max_input,
                "max_output" => rec.max_output,
                "rpm_scaled" => rec.rpm_scaled,
            };
            recipes.push(&item.to_variant());
        }
        let mut craft_recipes = VarArray::new();
        for cr in factory_rules::recipes::CRAFT_RECIPES {
            let mut extra_in = VarDictionary::new();
            for &(key, amt) in cr.extra_in {
                extra_in.set(key, amt);
            }
            let mut extra_out = VarDictionary::new();
            for &(key, amt) in cr.extra_out {
                extra_out.set(key, amt);
            }
            let item = vdict! {
                "id" => cr.id,
                "title" => cr.title,
                "category" => cr.category,
                "station" => cr.station,
                "sticks" => cr.sticks,
                "flint" => cr.flint,
                "fiber" => cr.fiber,
                "pitch" => cr.pitch,
                "timber" => cr.timber,
                "rope" => cr.rope,
                "iron" => cr.iron,
                "canvas" => cr.canvas,
                "out_rope" => cr.out_rope,
                "out_fittings" => cr.out_fittings,
                "out_mechanisms" => cr.out_mechanisms,
                "out_torches" => cr.out_torches,
                "out_canvas" => cr.out_canvas,
                "tool_key" => cr.tool_key,
                "tool_tier" => cr.tool_tier,
                "extra_in" => &extra_in,
                "extra_out" => &extra_out,
            };
            craft_recipes.push(&item.to_variant());
        }
        vdict! { "resources" => &resources, "recipes" => &recipes, "craft_recipes" => &craft_recipes }
    }

    /// An empty world, as saved.
    #[func]
    fn fresh() -> VarDictionary {
        save_dict(&Default::default(), &Keys::default())
    }

    /// The size of a part, placed or not. Needs only k, len and wid.
    #[func]
    fn size_of(spec: VarDictionary) -> Vector3 {
        read_size(&spec).map_or(Vector3::ZERO, vector)
    }

    /// The timber a part takes, placed or not. Needs only k, len and wid.
    #[func]
    fn cost_of(spec: VarDictionary) -> i64 {
        read_cost(&spec).unwrap_or(0)
    }

    /// Where a part was built, before any movement. Needs only k, p, yaw and up.
    #[func]
    fn base_of(spec: VarDictionary) -> Transform3D {
        read_base(&spec).map_or(Transform3D::IDENTITY, transform)
    }

    // ------------------------------------------------------------ The state

    /// The whole state as a dictionary: what is saved and sent to co-op players.
    /// Changes made to it count from the next step or command. After changing its parts,
    /// add 1 to `revision`.
    #[func]
    fn read_all(&mut self) -> VarDictionary {
        self.take_back();
        for at in 0..self.mirrors.len() {
            self.refresh(at);
        }
        write_stock(&mut self.data, &self.world.save().stock);
        // Goblins walk and carry as time passes, and a save is made from what is read here.
        self.data.set("workers", &workers_array(&self.world.save().workers));
        self.data_lent = true;
        self.build_lent = true;
        self.data.clone()
    }

    #[func]
    fn get_revision(&self) -> i64 {
        self.world.revision
    }

    #[func]
    fn set_revision(&mut self, revision: i64) {
        if self.build_lent {
            let data = self.read_all();
            self.restore(data);
        }
        self.world.revision = revision;
    }

    #[func]
    fn get_last_id(&self) -> i64 {
        self.world.last_id
    }

    /// Replaces the whole state. Returns false, with nothing changed, if the dictionary is damaged.
    #[func]
    fn restore(&mut self, data: VarDictionary) -> bool {
        let Some(save) = read_save(&data, &self.keys) else {
            return false;
        };
        let build_changed = self.world.restore(save);
        if build_changed {
            self.mirror_all();
        } else {
            self.nothing_lent();
            // `data` may be the handed-out dictionaries, changed in place. Note what they say now.
            for at in 0..self.mirrors.len() {
                self.refresh(at);
            }
            self.mirror_extras(true);
        }
        true
    }

    /// Nothing before this can be undone.
    #[func]
    fn forget_history(&mut self) {
        self.world.forget_history();
    }

    /// Counts for the whole world, without the parts. Much quicker than `data`.
    #[func]
    fn stock(&mut self) -> VarDictionary {
        self.take_back();
        let mut dict = VarDictionary::new();
        write_stock(&mut dict, &self.world.save().stock);
        dict
    }

    /// What can be sold and bought, or {} until buyers come: {coin, offers: [{offer, buyer, good, price, full,
    /// have, always (or null if belts don't carry it)}], supplies: [{what, count, price}], hire (the
    /// price of room for one more goblin, or 0 if nobody is left)}. See rules/src/market.rs.
    #[func]
    fn market(&self) -> VarDictionary {
        let world = &self.world;
        if !world.orders_open() {
            return VarDictionary::new();
        }
        let offers = market::OFFERS.iter().enumerate().map(|(i, offer)| {
            let always = if offer.cargo < 0 { Variant::nil() } else { world.sells_always(i).to_variant() };
            vdict! { "offer" => i as i64, "buyer" => offer.buyer, "good" => offer.good, "price" => world.price(i),
            "full" => offer.coin, "have" => world.good_left(offer.good), "always" => &always }
        });
        let supplies = market::SUPPLIES.iter().map(|&(what, count, price)| {
            vdict! { "what" => what, "count" => count, "price" => price }
        });
        let hire = if world.save().stock.hired < market::HIRES { world.hire_price() } else { 0 };
        vdict! { "coin" => world.save().stock.coin, "offers" => &offers.collect::<Array<VarDictionary>>(),
        "supplies" => &supplies.collect::<Array<VarDictionary>>(), "hire" => hire }
    }

    /// What each group of machines asks for: {kit, open, goods: [[good, needed, had]], deed, done, needed}.
    /// `deed` is "" if it only wants goods. See rules/src/unlocks.rs, and game/unlocks.gd for the words.
    #[func]
    fn unlocks(&self) -> Array<VarDictionary> {
        let world = &self.world;
        let tell = |unlock: &unlocks::Unlock| {
            let goods: VarArray = unlock
                .goods
                .iter()
                .map(|&(good, count)| varray![good, count, world.unlock_has(good)].to_variant())
                .collect();
            let (done, needed) = unlock.deed.map_or((0, 0), |deed| world.deed_done(deed));
            let deed = match unlock.deed {
                None => "",
                Some(Deed::PickUp(_)) => "pick_up",
                Some(Deed::CrushAlone(_)) => "crush_alone",
                Some(Deed::Deliver(_)) => "deliver",
                Some(Deed::Orders(_)) => "orders",
                Some(Deed::Order(_)) => "order",
            };
            vdict! { "kit" => unlock.kit, "open" => world.kit_unlocked(unlock.kit), "goods" => &goods,
            "deed" => deed, "done" => done, "needed" => needed }
        };
        unlocks::UNLOCKS.iter().map(tell).collect()
    }

    /// Every order: {id, done, active, wants: [[cargo, count, had so far]], crew, cables, steel}.
    /// The steady one wants so many within a minute. Empty until the quarry's first order is filled.
    #[func]
    fn orders(&self) -> Array<VarDictionary> {
        let world = &self.world;
        if !world.orders_open() {
            return Array::new();
        }
        let tell = |order: &orders::Order| {
            let steady = [(goods::IRON, orders::STEADY_INGOTS)];
            let list = if order.id == orders::STEADY { &steady[..] } else { order.wants };
            let wants: VarArray = list
                .iter()
                .map(|&(cargo, count)| varray![cargo, count, world.order_has(order.id, cargo)].to_variant())
                .collect();
            vdict! { "id" => order.id, "done" => world.order_done(order.id), "active" => world.save().stock.order == order.id,
            "wants" => &wants, "crew" => order.pay.crew, "cables" => order.pay.cables, "steel" => order.pay.steel }
        };
        orders::ORDERS.iter().map(tell).collect()
    }

    /// The ore in this player's arms. 1 is the host.
    #[func]
    fn carried(&self, actor: i64) -> i64 {
        self.world.carried_by(actor)
    }

    /// What each guest carries, by peer id.
    #[func]
    fn packs(&self) -> VarDictionary {
        self.world.packs().map(|(actor, ore)| (actor.to_variant(), ore.to_variant())).collect()
    }

    #[func]
    fn set_packs(&mut self, packs: VarDictionary) {
        let read = |(actor, ore): (Variant, Variant)| Some((actor.try_to().ok()?, ore.try_to().ok()?));
        self.world.set_packs(packs.iter_shared().filter_map(read));
    }

    #[func]
    fn drop_pack(&mut self, actor: i64) {
        self.world.drop_pack(actor);
    }

    #[func]
    fn ids(&self) -> Array<i64> {
        self.mirrors.iter().map(|mirror| mirror.id).collect()
    }

    #[func]
    fn part(&mut self, id: i64) -> VarDictionary {
        let Some(at) = self.world.find(id) else { return VarDictionary::new() };
        self.build_lent = true;
        self.mirrors[at].part.clone()
    }

    /// A machine's state. Changes made to it count from the next step or command.
    #[func]
    fn state(&mut self, id: i64) -> VarDictionary {
        let Some(at) = self.world.find(id) else { return VarDictionary::new() };
        self.refresh(at);
        let mirror = &mut self.mirrors[at];
        if !mirror.lent {
            mirror.lent = true;
            self.lent.push(at);
        }
        mirror.state.clone()
    }

    // ------------------------------------------------------------ Questions

    #[func]
    fn pose(&self, id: i64) -> Transform3D {
        self.world.pose(id).map_or(Transform3D::IDENTITY, transform)
    }

    #[func]
    fn assembly(&self, id: i64) -> Array<i64> {
        self.world.assembly(id).into_iter().collect()
    }

    /// The ram or winch that powers a hinge, or 0.
    #[func]
    fn motor_of(&self, hinge: i64) -> i64 {
        self.world.motor_of(hinge)
    }

    /// The hinge, winch or ram that moves a part, or 0.
    #[func]
    fn driver_of(&self, id: i64) -> i64 {
        self.world.driver_of(id)
    }

    /// The hinge, winch or ram that pressing T on this part works, or 0.
    #[func]
    fn mover_of(&self, id: i64) -> i64 {
        self.world.mover_of(id).unwrap_or(0)
    }

    /// The hinge that this is, moves or is moved by, or 0.
    #[func]
    fn hinge_of(&self, id: i64) -> i64 {
        self.world.hinge_of(id).unwrap_or(0)
    }

    /// What a hinge, winch or ram is connected to, past any rope pulleys, or 0.
    #[func]
    fn load_of(&self, id: i64) -> i64 {
        self.world.load_of(id)
    }

    /// The winch whose rope goes over a rope pulley, or 0.
    #[func]
    fn winch_over(&self, sheave: i64) -> i64 {
        self.world.winch_over(sheave)
    }

    /// Do belts from a running waterwheel turn this?
    #[func]
    fn turning(&self, id: i64) -> bool {
        self.world.turning(id)
    }

    /// How fast a part turns, in turns of a waterwheel. Negative is backwards.
    #[func]
    fn speed(&self, id: i64) -> f64 {
        self.world.speed(id)
    }

    /// A part's speed and power: see `Power` in the rules. Empty if no waterwheel is joined to it.
    #[func]
    fn power(&self, id: i64) -> VarDictionary {
        let Some(Power { rpm, geared, takes, needs, gives }) = self.world.power(id) else {
            return VarDictionary::new();
        };
        vdict! { "rpm" => rpm, "geared" => geared, "takes" => takes, "needs" => needs, "gives" => gives }
    }

    /// For drawing a turning part: [what it turns with, its speed about its own axle compared
    /// with that, its angle at the start, the speed of what it turns with].
    #[func]
    fn spin_of(&self, id: i64) -> PackedFloat64Array {
        let (with, rate, start, speed) = self.world.spin_of(id).unwrap_or_default();
        [with as f64, rate, start, speed].into_iter().collect()
    }

    /// Is the rod between two parts pulled?
    #[func]
    fn rod_is_pulled(&self, from: i64, to: i64) -> bool {
        self.world.rod_is_pulled(from, to)
    }

    /// Commands that place a part so that it turns with the one aimed at, best first.
    #[func]
    fn mounts(&self, command: VarDictionary, hit: Vector3, normal: Vector3) -> Array<VarDictionary> {
        let Some(place) = read_place(&command) else { return Array::new() };
        let mounts = self.world.mounts(&place, from_vector(hit), from_vector(normal));
        let changed = mounts.into_iter().map(|place| {
            let mut out = command.duplicate_shallow();
            out.set("p", vector(place.at));
            out.set("yaw", place.yaw.rem_euclid(360));
            out.set("up", place.up);
            out
        });
        changed.collect()
    }

    /// Where a rope or ram's rod runs, as points from the machine to what it holds.
    #[func]
    fn line(&self, id: i64) -> PackedVector3Array {
        self.world.line(id).0.into_iter().map(vector).collect()
    }

    /// Every track, as the line its carts follow.
    #[func]
    fn tracks(&self) -> Array<PackedVector3Array> {
        self.world.tracks().into_iter().map(|line| line.into_iter().map(vector).collect()).collect()
    }

    /// How far a cart has rolled, in metres, and how steeply it climbs, in radians.
    #[func]
    fn cart_ride(&self, id: i64) -> Vector2 {
        let (far, climb) = self.world.cart_ride(id);
        Vector2::new(far as f32, climb as f32)
    }

    /// How fast a mine cart rolls with goblins on it, in metres a second along its own X axis.
    #[func]
    fn cart_speed(&self, id: i64) -> f64 {
        self.world.cart_speed(id)
    }

    /// Keeps ridden carts rolling on a guest's computer until the host says more.
    #[func]
    fn glide(&mut self, delta: f64) {
        self.world.glide(delta);
    }

    /// How fast a hauler goes, in metres a second, and how far its front wheels are turned, in radians.
    #[func]
    fn hauler_ride(&self, id: i64) -> Vector2 {
        let (speed, turn) = self.world.hauler_ride(id);
        Vector2::new(speed as f32, turn as f32)
    }

    /// Why a rail on its own could not join the nearest track, or "".
    #[func]
    fn rail_problem(&self, id: i64) -> String {
        self.world.rail_problem(id)
    }

    /// The weight that a winch has to move, and for a cart, how hard that is to roll.
    #[func]
    fn strain_of(&self, winch: i64) -> i64 {
        self.world.strain_of(winch)
    }

    /// The corners that a hanging load is slung by. Empty if nothing hangs from it.
    #[func]
    fn slings(&self, id: i64) -> PackedVector3Array {
        self.world.line(id).1.into_iter().map(vector).collect()
    }

    /// Everything a hinge, winch or ram moves.
    #[func]
    fn moves(&self, driver: i64) -> Array<i64> {
        self.world.moves(driver).into_iter().collect()
    }

    #[func]
    fn swing_angle(&self, hinge: i64) -> f64 {
        self.world.swing_angle(hinge)
    }

    /// Where a part would be if this driver were at progress 0 to 1.
    #[func]
    fn pose_if(&self, id: i64, driver: i64, progress: f64) -> Transform3D {
        self.world.pose_if(id, driver, progress).map_or(Transform3D::IDENTITY, transform)
    }

    /// Why two parts cannot be connected, or "".
    #[func]
    fn link_problem(&self, from: i64, to: i64) -> String {
        self.world.link_problem(from, to).err().unwrap_or_default()
    }

    #[func]
    fn capacity_of(&self, winch: i64) -> i64 {
        self.world.capacity_of(winch)
    }

    #[func]
    fn timber_left(&self) -> i64 {
        self.world.timber_left()
    }

    #[func]
    fn components_left(&self) -> VarDictionary {
        let c = self.world.components_left();
        vdict! {
            "timber" => c.timber,
            "flint" => c.flint,
            "rope" => c.rope,
            "fittings" => c.fittings,
            "mechanisms" => c.mechanisms,
            "frames" => c.frames,
        }
    }

    /// The machine kit that unlocks a kind of part, or 0 if it needs none.
    #[func]
    fn part_kit(kind: GString) -> i64 {
        Kind::named(&kind.to_string()).map_or(0, Kind::kit)
    }

    /// What the parts of a copy would take in a campaign: each material, how many `parts`, the
    /// `kits` that unlock them and their price, and how many are `stronger` than they were built.
    #[func]
    fn bill_of(copy: VarArray) -> VarDictionary {
        let keys = Keys::default();
        let parts = copy.iter_shared().map_while(|part| read_part(&part.try_to().ok()?, &keys));
        let parts: Vec<Part> = parts.collect();
        // A link in a copy is a place in its list, counted from 1.
        bill_dict(parts.iter(), |at| parts.get(at as usize - 1))
    }

    /// The same for everything standing within `near` metres of `at`.
    #[func]
    fn bill_near(&self, at: Vector3, near: f64) -> VarDictionary {
        let here = |part: &&Part| f64::from((vector(part.origin()) - at).length()) <= near;
        bill_dict(self.world.save().machines.iter().map(|m| &m.part).filter(here), |id| self.world.part(id))
    }

    /// What joining two parts uses up in a campaign, or would. All zero if nothing, or if they can't be.
    #[func]
    fn link_cost(&self, from: i64, to: i64) -> VarDictionary {
        cost_dict(self.world.link_cost(from, to))
    }

    /// What a part uses up when it is placed. Free-Build (not `gated`) charges nothing. Needs only
    /// k, and len and wid if it is not the usual size.
    #[func]
    fn part_cost_of(spec: VarDictionary, gated: bool) -> VarDictionary {
        let mut spec = spec.duplicate_shallow();
        if !spec.contains_key("p") {
            spec.set("p", Vector3::ZERO);
        }
        let Some(place) = read_place(&spec) else { return VarDictionary::new() };
        cost_dict(if gated { place.part().campaign_cost() } else { PartCost::default() })
    }

    #[func]
    fn scrap_gathered(&self, scrap: i64) -> bool {
        self.world.scrap_gathered(scrap)
    }

    /// What a goblin at `at` stands on, or `at.y` if there is nothing under it.
    #[func]
    fn floor_under(&self, at: Vector3) -> f64 {
        f64::from(self.world.floor_under(from_vector(at)).unwrap_or(at.y as f32))
    }

    /// The places to walk through to get within `near` metres of `to`. Empty if there is no way.
    #[func]
    fn walk_route(&self, from: Vector3, to: Vector3, near: f64) -> PackedVector3Array {
        self.world.walk_route(from_vector(from), from_vector(to), near as f32).into_iter().map(vector).collect()
    }

    /// The same as `walk_route`, for `look_for_way` to find a bit at a time.
    #[func]
    fn start_walk(&self, from: Vector3, to: Vector3, near: f64) -> Gd<WaySearch> {
        let search = self.world.start_walk(from_vector(from), from_vector(to), near as f32);
        Gd::from_object(WaySearch { search, done: false, way: PackedVector3Array::new() })
    }

    /// Looks at up to `most` more places, and says whether the search is over. Finding out that there
    /// is no way means looking at thousands, which is too much for one frame.
    #[func]
    fn look_for_way(&self, mut search: Gd<WaySearch>, most: i64) -> bool {
        let mut search = search.bind_mut();
        if !search.done && let Some(way) = self.world.look_for_way(&mut search.search, most.max(1) as usize) {
            search.way = way.into_iter().map(vector).collect();
            search.done = true;
        }
        search.done
    }

    #[func]
    fn workers_list(&self) -> VarArray {
        workers_array(&self.world.save().workers)
    }

    /// The kinds of cargo a porter could be told to carry. Empty if there is no choice.
    #[func]
    fn porter_choices(&self, worker_id: i64) -> Array<i64> {
        self.world.porter_choices(worker_id).into_iter().collect()
    }

    /// What a porter told to carry `want` takes, in words.
    #[func]
    fn porter_says(&self, want: i64) -> GString {
        porters::says(want).into()
    }

    /// How many things a porter's basket holds.
    #[func]
    fn basket_size(&self) -> i64 {
        porters::BASKET
    }

    #[func]
    fn worker_rescued(&self, rescue_id: i64) -> bool {
        self.world.save().rescued.contains(&rescue_id)
    }

    #[func]
    fn nearby_chest_iron(&self, at: Vector3) -> i64 {
        self.world.nearby_chest_iron(Some(from_vector(at)))
    }

    #[func]
    fn machine_noise(&self, id: i64) -> f64 {
        self.world.machine_noise(id)
    }

    #[func]
    fn iron_total(&mut self) -> i64 {
        self.take_back();
        self.world.iron_total()
    }

    /// Name of whatever a box would collide with, or "" if the space is free.
    #[func]
    fn blocker(&self, xf: Transform3D, half: Vector3, ignore: AnyArray) -> String {
        let ignore: Vec<Id> = ignore.iter_shared().filter_map(|id| id.try_to().ok()).collect();
        let blocker = self.world.blocker(&from_transform(xf), from_vector(half), &ignore);
        blocker.map_or(String::new(), |blocker| blocker.to_string())
    }

    /// What putting down a copy would do: {problem, parts: [part], joins: [[from, to, drives]]}.
    /// Nothing is built.
    #[func]
    fn look_at_stamp(&mut self, name: GString, at: Vector3, yaw: i64, mirror: bool) -> VarDictionary {
        let look = self.world.look_at_stamp(&name.to_string(), from_vector(at), yaw, mirror);
        let parts: VarArray = look.parts.iter().map(|part| part_dict(part, &self.keys).to_variant()).collect();
        let joins: VarArray =
            look.joins.iter().map(|&(a, b, drives)| varray![vector(a), vector(b), drives].to_variant()).collect();
        vdict! { "problem" => look.problem.unwrap_or_default().as_str(), "parts" => &parts, "joins" => &joins }
    }

    /// What a new part would be joined to if it went here, each [from, to, drives, the other part].
    /// Nothing is built.
    #[func]
    fn look_at_place(&mut self, command: VarDictionary) -> VarArray {
        read_place(&command).map_or_else(VarArray::new, |place| joins_array(&self.world.look_at_place(&place)))
    }

    /// How many parts of a row can be built, from its first on, and why no more: [count, reason].
    #[func]
    fn row_fits(&self, places: VarArray) -> VarArray {
        let wanted = places.iter_shared().map_while(|place| read_place(&place.try_to().ok()?)).collect::<Vec<_>>();
        let (count, stop) = self.world.row_fits(&wanted);
        varray![count as i64, stop.err().unwrap_or_default().as_str()]
    }

    /// Why a player cannot put a new part here, or "". A miner off the ore breaks no rule, and copies and
    /// old saves may hold one, but it would never dig.
    #[func]
    fn place_problem(&self, command: VarDictionary) -> String {
        match read_place(&command) {
            Some(place) if place.kind == Kind::Miner && self.world.place_problem(&place).is_ok() => {
                let dry = !self.world.layout().has_ore(place.at);
                if dry { "No ore here.".into() } else { String::new() }
            }
            Some(place) => self.world.place_problem(&place).err().unwrap_or_default(),
            None => "Unknown part.".into(),
        }
    }

    #[func]
    fn harvested(&self, web: i64) -> bool {
        self.world.save().webs.contains(&web)
    }

    #[func]
    fn tree_chopped(&self, tree: i64) -> bool {
        self.world.chopped(tree)
    }

    #[func]
    fn tree_felled(&self, tree: i64) -> bool {
        self.world.tree_felled(tree)
    }

    #[func]
    fn log_chopped(&self, tree: i64, seg: i64) -> bool {
        self.world.log_chopped(tree, seg)
    }

    #[func]
    fn tree_hit_count(&self, tree: i64) -> i64 {
        self.world.tree_hit_count(tree)
    }

    #[func]
    fn log_hit_count(&self, tree: i64, seg: i64) -> i64 {
        self.world.log_hit_count(tree, seg)
    }

    #[func]
    fn machine_state(&self, id: i64) -> GString {
        GString::from(self.world.machine_state(id))
    }

    /// Keeps the last minute of every machine for `report`. Call it each frame, for guests too.
    #[func]
    fn watch(&mut self, delta: f64) {
        self.world.watch(delta);
    }

    /// What a machine did in the last minute: {seconds, made, best, makes, doing, working, starved,
    /// blocked, unpowered, broken}, the last five in seconds. `best` is the most it could make in a
    /// minute at its speed now, or -1. Empty for parts that neither make nor carry anything.
    #[func]
    fn report(&self, id: i64) -> VarDictionary {
        let Some(report) = self.world.report(id) else { return VarDictionary::new() };
        let mut out = vdict! {
            "seconds" => report.seconds,
            "made" => report.made,
            "best" => report.best.unwrap_or(-1.0),
            "makes" => report.makes,
            "doing" => report.doing.map_or("", Doing::name),
        };
        for doing in Doing::ALL {
            out.set(doing.name(), report.spent[doing as usize]);
        }
        out
    }

    #[func]
    fn kit_unlocked(&self, kit: i64) -> bool {
        self.world.kit_unlocked(kit)
    }

    #[func]
    fn kind_unlocked(&self, kind: GString) -> bool {
        Kind::named(&kind.to_string()).is_some_and(|k| self.world.kind_unlocked(k))
    }

    /// How many other parts lose support if `ids` are removed.
    #[func]
    fn unanchored_if_removed(&self, ids: AnyArray) -> i64 {
        let targets: Vec<Id> = ids.iter_shared().filter_map(|id| id.try_to().ok()).collect();
        self.world.unanchored_if_removed(&targets)
    }

    /// How many grounded parts stand on ground inside this dig radius.
    #[func]
    fn unanchored_near_dig(&self, at: Vector3, radius: f64) -> i64 {
        self.world.unanchored_near_dig(from_vector(at), radius as f32)
    }

    /// What a machine passes on, by cargo number. See rules/src/goods.rs for the numbers.
    #[func]
    fn out_cargo(&self, id: i64) -> i64 {
        self.world.part_cargo(id)
    }

    /// The cargo number of each item that a belt, chute or flap gate carries, next to leave first.
    #[func]
    fn loads(&self, id: i64) -> PackedInt64Array {
        self.world.loads(id).into_iter().collect()
    }

    /// What a flap gate with this setting does with what comes to it.
    #[func]
    fn flap_says(set: f64) -> GString {
        factory_rules::flap::says(set).as_str().into()
    }

    /// What a player loads by hand into a bin, hopper or chute, by cargo number.
    #[func]
    fn hand_cargo(&self, id: i64) -> i64 {
        self.world.hand_cargo(id)
    }

    /// What is on a joining bench: {makes, seconds, wants, trays: [[cargo, held, most], ...]}. `wants` is what
    /// a player would load by hand, or -1. Empty for other parts.
    #[func]
    fn bench(&self, id: i64) -> VarDictionary {
        let Some(view) = self.world.bench(id) else { return VarDictionary::new() };
        let mut trays = VarArray::new();
        for (cargo, held, most) in view.trays {
            trays.push(&varray![cargo, held, most].to_variant());
        }
        vdict! { "makes" => view.makes, "seconds" => view.seconds, "wants" => view.wants.unwrap_or(-1), "trays" => &trays }
    }

    /// The ore in the ground at a spot: {name, pace, endless, left, cargo}. Empty if there is none.
    /// `pace` is how fast a miner works there, next to the scored pit.
    #[func]
    fn seam_at(&self, at: Vector3) -> VarDictionary {
        let (layout, at) = (self.world.layout(), from_vector(at));
        let left = self.world.save().stock.ore;
        match layout.seam_at(at) {
            Some(seam) => vdict! { "name" => seam.name.as_str(), "pace" => seam.pace, "endless" => true, "left" => 0, "cargo" => seam.cargo },
            None if layout.has_ore(at) => vdict! { "name" => "Iron Seam", "pace" => 1.0, "endless" => false, "left" => left, "cargo" => 0 },
            None => VarDictionary::new(),
        }
    }

    /// Live quarry scoreboard extras: {delivered, crushed, in_flight, active, bottleneck}.
    #[func]
    fn quarry_report(&self) -> VarDictionary {
        let (delivered, crushed, in_flight, active, bottleneck) = self.world.quarry_scoreboard();
        vdict! {
            "delivered" => delivered,
            "crushed" => crushed,
            "in_flight" => in_flight,
            "active" => active,
            "bottleneck" => bottleneck,
        }
    }

    // ------------------------------------------------------------ Creatures

    /// The way a creature would take, as near to `to` as it can get. Empty if it is stuck.
    #[func]
    fn crawl_path(&self, from: Vector3, to: Vector3) -> PackedVector3Array {
        self.world.crawl_path(from_vector(from), from_vector(to)).into_iter().map(vector).collect()
    }

    /// The way for a heavy creature, which keeps to floors and goes through plain oak.
    #[func]
    fn walk_path(&self, from: Vector3, to: Vector3) -> PackedVector3Array {
        self.world.walk_path(from_vector(from), from_vector(to)).into_iter().map(vector).collect()
    }

    /// A creature knocks a plain oak part loose. Only the host's creatures may call this.
    #[func]
    fn batter(&mut self, id: i64) -> bool {
        self.wedge(|world| world.batter(id))
    }

    /// What a thief could take from a machine: (kind of cargo, how much). Nothing is (0, 0).
    #[func]
    fn tempting(&self, id: i64) -> Vector2i {
        self.world.tempting(id).map_or(Vector2i::ZERO, |(cargo, count)| Vector2i::new(cargo as i32, count as i32))
    }

    /// What a thief has: (kind of cargo, how much).
    #[func]
    fn loot(&self) -> Vector2i {
        let stock = &self.world.save().stock;
        Vector2i::new(stock.loot_cargo as i32, stock.loot as i32)
    }

    #[func]
    fn swipe(&mut self, id: i64, most: i64) -> bool {
        self.wedge(|world| world.swipe(id, most))
    }

    #[func]
    fn return_loot(&mut self, actor: i64) -> bool {
        self.wedge(|world| world.return_loot(actor))
    }

    /// Places joined to `from` by open tunnel, `least` to `most` metres away along it.
    #[func]
    fn crawl_spots(&self, from: Vector3, least: f32, most: f32) -> PackedVector3Array {
        self.world.crawl_spots(from_vector(from), least, most).into_iter().map(vector).collect()
    }

    #[func]
    fn can_wedge(&self, id: i64) -> bool {
        self.world.part(id).is_some_and(|part| part.kind.can_wedge())
    }

    #[func]
    fn is_jammed(&self, id: i64) -> bool {
        self.world.is_jammed(id)
    }

    /// Where creatures are, for trip plates. Only the host's creatures may call this.
    #[func]
    fn set_creatures(&mut self, at: PackedVector3Array) {
        self.world.set_creatures(at.as_slice().iter().map(|&at| from_vector(at)).collect());
    }

    /// The parts within `half` metres of a point along each axis.
    #[func]
    fn parts_around(&self, at: Vector3, half: f32) -> PackedInt64Array {
        self.world.parts_around(from_vector(at), half).into_iter().collect()
    }

    /// How many times a second a hammer comes down. 0 if it is still, wedged or no hammer.
    #[func]
    fn beats(&self, id: i64) -> f64 {
        self.world.beats(id)
    }

    /// A creature wedges a machine. Only the host's creatures may call this.
    #[func]
    fn jam(&mut self, id: i64) -> bool {
        self.wedge(|world| world.wedge(id))
    }

    #[func]
    fn free_jam(&mut self, id: i64) -> bool {
        self.wedge(|world| world.free_jam(id))
    }

    // ------------------------------------------------------------ Changes

    /// Applies one player command as local/host actor (`1`). Returns "" on success, otherwise the reason.
    #[func]
    fn run_command(&mut self, command: VarDictionary) -> String {
        self.run_command_as(command, 1)
    }

    /// Applies one player command attributed to `actor` (for per-player Undo/Redo).
    #[func]
    fn run_command_as(&mut self, command: VarDictionary, actor: i64) -> String {
        let is_place = command.get("c").is_some_and(|name| name == "place".to_variant());
        let Some(command) = read_command(&command) else {
            return if is_place { "Unknown part." } else { "Unknown command." }.into();
        };
        let extras = matches!(
            command,
            Command::Harvest { .. }
                | Command::Gather { .. }
                | Command::Craft { .. }
                | Command::UseTorch
                | Command::UseWeapon(_)
                | Command::Zoop { .. }
                | Command::RingBell(_)
                | Command::RescueWorker { .. }
                | Command::AssignWorker { .. }
                | Command::PorterLoad { .. }
                | Command::Blueprint { .. }
                | Command::BringBlueprint { .. }
                | Command::FellTree { .. }
                | Command::ChopLog { .. }
                | Command::StrikeTree { .. }
                | Command::StrikeLog { .. }
                | Command::StartCampaign
                | Command::SkipTutorial
                | Command::UnlockKit { .. }
                | Command::UnlockAllKits
                | Command::Undo
                | Command::Redo
                | Command::ResetTest
        );
        self.take_back();
        let outcome = self.world.execute_as(command, actor);
        self.mirror_build();
        self.mirror_extras(extras);
        outcome.err().unwrap_or_default()
    }

    /// Applies a compact co-op delta dictionary without transmitting unchanged parts.
    #[func]
    fn apply_net_delta(&mut self, delta: VarDictionary) -> bool {
        self.take_back();
        let mut save = self.world.save().clone();
        if let Some(stock_v) = delta.get("stock")
            && let Ok(stock_d) = stock_v.try_to::<VarDictionary>()
            && let Some(stock) = read_stock(&stock_d)
        {
            save.stock = stock;
        }
        if let Some(removed_v) = delta.get("removed")
            && let Ok(removed) = removed_v.try_to::<AnyArray>()
        {
            let gone: Vec<Id> = removed.iter_shared().filter_map(|id| id.try_to().ok()).collect();
            save.machines.retain(|m| !gone.contains(&m.id));
        }
        if let Some(parts_v) = delta.get("parts")
            && let Ok(parts_d) = parts_v.try_to::<VarDictionary>()
        {
            for (k, v) in parts_d.iter_shared() {
                let Ok(id) = k.try_to::<GString>().map(|s| s.to_string()).unwrap_or_default().parse::<Id>() else {
                    continue;
                };
                let Ok(pd) = v.try_to::<VarDictionary>() else { continue };
                let Some(part) = read_part(&pd, &self.keys) else { return false };
                if let Some(m) = save.machines.iter_mut().find(|m| m.id == id) {
                    m.part = part;
                } else {
                    save.machines.push(factory_rules::Machine { id, part, state: State::default() });
                }
            }
        }
        if let Some(states_v) = delta.get("states")
            && let Ok(states_d) = states_v.try_to::<VarDictionary>()
        {
            for (k, v) in states_d.iter_shared() {
                let Ok(id) = k.try_to::<GString>().map(|s| s.to_string()).unwrap_or_default().parse::<Id>() else {
                    continue;
                };
                let Ok(sd) = v.try_to::<VarDictionary>() else { continue };
                if let Some(state) = read_state(&sd, &self.keys)
                    && let Some(m) = save.machines.iter_mut().find(|m| m.id == id)
                {
                    let status = sd
                        .get("status")
                        .and_then(|s| s.try_to::<GString>().ok())
                        .map_or(Status::Blank, |s| {
                            let st = s.to_string();
                            if st.is_empty() { Status::Blank } else { Status::Saved(st.into()) }
                        });
                    m.state = State { status, ..state };
                }
            }
        }
        if let Some(extras_v) = delta.get("extras")
            && let Ok(ed) = extras_v.try_to::<VarDictionary>()
        {
            let web_key = |key: Variant| key.try_to::<GString>().ok()?.to_string().parse().ok();
            if let Some(loose_v) = ed.get("loose")
                && let Ok(ids) = loose_v.try_to::<AnyArray>()
            {
                save.loose = ids.iter_shared().filter_map(|v| v.try_to::<i64>().ok()).collect();
            }
            if let Some(jammed_v) = ed.get("jammed")
                && let Ok(ids) = jammed_v.try_to::<AnyArray>()
            {
                save.jammed = ids.iter_shared().filter_map(|v| v.try_to::<i64>().ok()).collect();
            }
            if let Some(d) = ed.get("webs").and_then(|v| v.try_to::<VarDictionary>().ok()) {
                save.webs = d.keys_shared().filter_map(web_key).collect();
            }
            if let Some(d) = ed.get("scraps").and_then(|v| v.try_to::<VarDictionary>().ok()) {
                save.scraps = d.keys_shared().filter_map(web_key).collect();
            }
            if let Some(d) = ed.get("rescued").and_then(|v| v.try_to::<VarDictionary>().ok()) {
                save.rescued = d.keys_shared().filter_map(web_key).collect();
            }
            if let Some(a) = ed.get("workers").and_then(|v| v.try_to::<VarArray>().ok()) {
                save.workers = read_workers(&a);
            }
            if let Some(d) = ed.get("trees").and_then(|v| v.try_to::<VarDictionary>().ok()) {
                save.trees = d.keys_shared().filter_map(web_key).collect();
            }
            if let Some(d) = ed.get("tree_logs").and_then(|v| v.try_to::<VarDictionary>().ok()) {
                save.tree_logs = d.keys_shared().filter_map(web_key).collect();
            }
            if let Some(d) = ed.get("tree_hits").and_then(|v| v.try_to::<VarDictionary>().ok()) {
                save.tree_hits = d
                    .iter_shared()
                    .filter_map(|(k, v)| {
                        let id = k.try_to::<GString>().ok()?.to_string().parse::<i64>().ok()?;
                        let n = v.try_to::<i64>().ok()?;
                        Some((id, n))
                    })
                    .collect();
            }
            if let Some(d) = ed.get("kits").and_then(|v| v.try_to::<VarDictionary>().ok()) {
                save.kits = d.keys_shared().filter_map(web_key).collect();
            }
            if let Some(d) = ed.get("blueprints").and_then(|v| v.try_to::<VarDictionary>().ok()) {
                save.blueprints = d
                    .iter_shared()
                    .filter_map(|(name, parts_v)| {
                        let name_s = name.try_to::<GString>().ok()?.to_string();
                        let arr = parts_v.try_to::<VarArray>().ok()?;
                        let parts: Vec<Part> = arr
                            .iter_shared()
                            .map(|p| read_part(&p.try_to().ok()?, &self.keys))
                            .collect::<Option<_>>()?;
                        Some((name_s, parts))
                    })
                    .collect();
            }
        }
        let build_changed = self.world.restore(save);
        if build_changed {
            self.mirror_all();
        } else {
            self.nothing_lent();
            self.mirror_extras(true);
        }
        true
    }

    /// Applies what changed in some machines' states and some workers, as {id: {key: value}}.
    /// Ids that are not here are skipped: the guest has yet to hear of them.
    #[func]
    fn apply_net_motion(&mut self, machines: VarDictionary, crew: VarDictionary) {
        self.take_back();
        let mut states = Vec::new();
        for (id, change) in machines.iter_shared() {
            let (Ok(id), Ok(change)) = (id.try_to::<i64>(), change.try_to::<VarDictionary>()) else { continue };
            let Some(at) = self.world.find(id) else { continue };
            self.refresh(at);
            let mut whole = self.mirrors[at].state.duplicate_shallow();
            whole.extend_dictionary(&change, true);
            if let Some(state) = read_state(&whole, &self.keys)
                && let Some(status) = read_status(&whole, &self.keys)
            {
                states.push((at, State { status, ..state }));
            }
        }
        if !states.is_empty() {
            self.world.set_states(states);
        }
        if crew.is_empty() {
            return;
        }
        let workers = workers_array(&self.world.save().workers);
        for worker in workers.iter_shared() {
            let mut worker: VarDictionary = worker.to();
            if let Some(change) = crew.get(&worker.at("id")).and_then(|c| c.try_to::<VarDictionary>().ok()) {
                worker.extend_dictionary(&change, true);
            }
        }
        self.world.set_workers(read_workers(&workers));
    }

    /// Runs the factory for `delta` seconds.
    #[func]
    fn step(&mut self, delta: f64) {
        self.take_back();
        self.world.step(delta);
    }
}

impl GoblinFactory {
    /// Brings one machine's state dictionary up to date.
    fn refresh(&mut self, at: usize) {
        let mirror = &mut self.mirrors[at];
        let state = &self.world.save().machines[at].state;
        if *state != mirror.state_seen {
            write_state(&mut mirror.state, state, Some(&mirror.state_seen), &self.keys);
            mirror.state_seen.clone_from(state);
        }
    }

    /// Picks up any changes made to dictionaries that were handed out.
    fn take_back(&mut self) {
        if self.data_lent {
            self.data_lent = false;
            if let Some(stock) = read_stock(&self.data) {
                self.world.set_stock(stock);
            }
            self.lent = (0..self.mirrors.len()).collect();
        }
        for at in std::mem::take(&mut self.lent) {
            let mirror = &mut self.mirrors[at];
            mirror.lent = false;
            let Some(read) = read_state(&mirror.state, &self.keys) else { continue };
            let state = State { status: mirror.state_seen.status.clone(), ..read };
            if state != mirror.state_seen {
                mirror.state_seen = state.clone();
                self.world.set_state(at, state);
            }
        }
    }

    /// Changes which machines are wedged, so that the dictionaries and guests hear of it.
    fn wedge(&mut self, change: impl FnOnce(&mut World) -> bool) -> bool {
        self.take_back();
        let changed = change(&mut self.world);
        if changed {
            self.world.revision += 1;
            self.mirror_extras(false);
        }
        changed
    }

    /// Builds every dictionary anew.
    fn mirror_all(&mut self) {
        self.data = save_dict(self.world.save(), &self.keys);
        self.parts = self.data.at("parts").to();
        self.states = self.data.at("state").to();
        self.nothing_lent();
        self.mirrors.clear();
        self.mirror_build();
    }

    /// Forgets what was handed out, because it has all been replaced.
    fn nothing_lent(&mut self) {
        for at in self.lent.drain(..) {
            self.mirrors[at].lent = false;
        }
        (self.data_lent, self.build_lent) = (false, false);
    }

    /// Matches the list of parts after the build changed.
    fn mirror_build(&mut self) {
        let machines = &self.world.save().machines;
        let same = self.mirrors.len() == machines.len()
            && self
                .mirrors
                .iter()
                .zip(machines)
                .all(|(mirror, m)| mirror.id == m.id && mirror.part_seen == m.part);
        if same {
            return;
        }
        let mut old: HashMap<Id, Mirror> = self.mirrors.drain(..).map(|mirror| (mirror.id, mirror)).collect();
        for mirror in old.values().filter(|mirror| self.world.find(mirror.id).is_none()) {
            self.parts.remove(&mirror.key);
            self.states.remove(&mirror.key);
        }
        for machine in machines {
            let mirror = match old.remove(&machine.id) {
                Some(mirror) if mirror.part_seen == machine.part => mirror,
                Some(mirror) => {
                    let part = part_dict(&machine.part, &self.keys);
                    self.parts.set(&mirror.key, &part);
                    Mirror { part, part_seen: machine.part.clone(), ..mirror }
                }
                None => {
                    let part = part_dict(&machine.part, &self.keys);
                    let mut state = VarDictionary::new();
                    write_state(&mut state, &machine.state, None, &self.keys);
                    let key = machine.id.to_string().to_variant();
                    self.parts.set(&key, &part);
                    self.states.set(&key, &state);
                    Mirror {
                        id: machine.id,
                        key,
                        part,
                        part_seen: machine.part.clone(),
                        state,
                        state_seen: machine.state.clone(),
                        lent: false,
                    }
                }
            };
            self.mirrors.push(mirror);
        }
    }

    /// Matches the parts without footing, and the webs and blueprints.
    fn mirror_extras(&mut self, extras: bool) {
        let save = self.world.save();
        self.data.set("loose", &loose_array(&save.loose));
        self.data.set("jammed", &loose_array(&save.jammed));
        if extras {
            self.data.set("webs", &webs_dict(&save.webs));
            self.data.set("scraps", &webs_dict(&save.scraps));
            self.data.set("rescued", &webs_dict(&save.rescued));
            self.data.set("workers", &workers_array(&save.workers));
            self.data.set("trees", &webs_dict(&save.trees));
            self.data.set("tree_logs", &webs_dict(&save.tree_logs));
            self.data.set("tree_hits", &hits_dict(&save.tree_hits));
            self.data.set("kits", &webs_dict(&save.kits));
            self.data.set("blueprints", &blueprints_dict(&save.blueprints, &self.keys));
        }
    }
}
