//! Turns Godot's dictionaries into the rules' own types and back.
//! The dictionary layout is the save format, so its keys must not change.
use factory_land::Tool;
use factory_rules::{
    Command, Machine, Place, Save, Stock, Worker,
    layout::{Block, Footprint, Layout, Site, Solid, Trail, Way},
    maths::{self, Pose, Vec3, vec3},
    parts::*,
    seams::Seam,
    stamps::Join,
};
use godot::prelude::*;
use std::collections::{BTreeMap, BTreeSet};

const VERSION: i64 = 2;

/// Key names, kept ready because making them anew for every part is slow.
pub struct Keys {
    part: [Variant; 15],
    state: [Variant; 16],
}

impl Default for Keys {
    fn default() -> Keys {
        Keys {
            part: ["k", "p", "yaw", "up", "len", "wid", "group", "on", "to", "set", "silk", "from", "rods", "tier", "alt"]
                .map(|key| key.to_variant()),
            state: [
                "in", "out", "t", "wait", "belt", "prog", "goal", "cycles", "status", "hand", "free", "speed",
                "cargo", "made", "hold", "line",
            ]
            .map(|key| key.to_variant()),
        }
    }
}

pub fn vector(v: Vec3) -> Vector3 {
    Vector3::new(v.x, v.y, v.z)
}

pub fn from_vector(v: Vector3) -> Vec3 {
    vec3(v.x, v.y, v.z)
}

pub fn transform(pose: Pose) -> Transform3D {
    let [a, b, c] = pose.basis.0.map(vector);
    Transform3D::new(Basis::from_rows(a, b, c), vector(pose.origin))
}

pub fn from_transform(xf: Transform3D) -> Pose {
    Pose { basis: maths::Basis(xf.basis.rows.map(from_vector)), origin: from_vector(xf.origin) }
}

// ---------------------------------------------------------------- To Godot

/// Links that something new would have, each [from, to, drives, the part that is there already].
pub fn joins_array(joins: &[Join]) -> VarArray {
    let list = |join: &Join| varray![vector(join.from), vector(join.to), join.drives, join.old].to_variant();
    joins.iter().map(list).collect()
}

pub fn part_dict(part: &Part, keys: &Keys) -> VarDictionary {
    let values = [
        part.kind.name().to_variant(),
        numbers(&part.at).to_variant(),
        part.yaw.to_variant(),
        part.up.to_variant(),
        part.len.to_variant(),
        part.wid.to_variant(),
        part.group.to_variant(),
        part.on.to_variant(),
        part.to.to_variant(),
        part.set.to_variant(),
        part.silk.to_variant(),
        part.from.to_variant(),
        part.rods.iter().map(|id| id.to_variant()).collect::<VarArray>().to_variant(),
        part.tier.to_variant(),
        part.alt.to_variant(),
    ];
    let mut dict = VarDictionary::new();
    for (key, value) in keys.part.iter().zip(&values) {
        dict.set(key, value);
    }
    dict
}

fn numbers(values: &[f64]) -> VarArray {
    values.iter().map(|value| value.to_variant()).collect()
}

/// Writes only what differs from `seen`, which then matches `state`. With nothing seen, writes all.
pub fn write_state(dict: &mut VarDictionary, state: &State, seen: Option<&State>, keys: &Keys) {
    let mut put = |key: usize, changed: bool, value: &dyn Fn() -> Variant| {
        if seen.is_none() || changed {
            dict.set(&keys.state[key], &value());
        }
    };
    let blank = State::default();
    let old = seen.unwrap_or(&blank);
    put(0, old.input != state.input, &|| state.input.to_variant());
    put(1, old.output != state.output, &|| state.output.to_variant());
    put(2, old.job != state.job, &|| state.job.to_variant());
    put(3, old.wait != state.wait, &|| state.wait.to_variant());
    put(4, old.belt != state.belt, &|| numbers(&state.belt).to_variant());
    put(5, old.progress != state.progress, &|| state.progress.to_variant());
    put(6, old.goal != state.goal, &|| state.goal.to_variant());
    put(7, old.cycles != state.cycles, &|| state.cycles.to_variant());
    put(8, old.status != state.status, &|| state.status.to_string().to_variant());
    put(9, old.hand != state.hand, &|| state.hand.to_variant());
    put(10, old.free != state.free, &|| state.free.to_variant());
    put(11, old.speed != state.speed, &|| state.speed.to_variant());
    put(12, old.cargo != state.cargo, &|| state.cargo.to_variant());
    put(13, old.made != state.made, &|| state.made.to_variant());
    put(14, old.hold != state.hold, &|| state.hold.iter().map(|n| n.to_variant()).collect::<VarArray>().to_variant());
    put(15, old.line != state.line, &|| state.line.iter().map(|n| n.to_variant()).collect::<VarArray>().to_variant());
}

pub fn write_stock(dict: &mut VarDictionary, stock: &Stock) {
    dict.set("next", stock.next);
    dict.set("ore", stock.ore);
    dict.set("drawn", stock.drawn);
    dict.set("raw_ore", stock.raw_ore);
    dict.set("charcoal", stock.charcoal);
    dict.set("salvage", stock.salvage);
    dict.set("iron", stock.iron);
    dict.set("quarry_iron", stock.quarry_iron);
    dict.set("loot", stock.loot);
    dict.set("loot_cargo", stock.loot_cargo);
    dict.set("order", stock.order);
    dict.set("orders_done", stock.orders_done);
    dict.set("order_steady", stock.order_steady);
    dict.set("order_planks", stock.order_planks);
    dict.set("order_ingots", stock.order_ingots);
    dict.set("order_fittings", stock.order_fittings);
    dict.set("order_mechanisms", stock.order_mechanisms);
    dict.set("silk", stock.silk);
    dict.set("stone", stock.stone);
    dict.set("wood", stock.wood);
    dict.set("timber_spent", stock.timber_spent);
    dict.set("spent", stock.spent);
    dict.set("sticks", stock.sticks);
    dict.set("flint", stock.flint);
    dict.set("fiber", stock.fiber);
    dict.set("rope", stock.rope);
    dict.set("fittings", stock.fittings);
    dict.set("mechanisms", stock.mechanisms);
    dict.set("pitch", stock.pitch);
    dict.set("torches", stock.torches);
    dict.set("canvas", stock.canvas);
    dict.set("slime", stock.slime);
    dict.set("coal", stock.coal);
    dict.set("limestone", stock.limestone);
    dict.set("steel", stock.steel);
    dict.set("slag", stock.slag);
    dict.set("clay", stock.clay);
    dict.set("brick", stock.brick);
    dict.set("cut_stone", stock.cut_stone);
    dict.set("copper_ore", stock.copper_ore);
    dict.set("copper", stock.copper);
    dict.set("rock_oil", stock.rock_oil);
    dict.set("brass", stock.brass);
    dict.set("braided_cable", stock.braided_cable);
    dict.set("raw_crystal", stock.raw_crystal);
    dict.set("crystal", stock.crystal);
    dict.set("silver_ore", stock.silver_ore);
    dict.set("silver", stock.silver);
    dict.set("motherlode_tier", stock.motherlode_tier);
    dict.set("pick_tier", stock.pick_tier);
    dict.set("axe_tier", stock.axe_tier);
    dict.set("shovel_tier", stock.shovel_tier);
    dict.set("mallet_tier", stock.mallet_tier);
    dict.set("wrench_tier", stock.wrench_tier);
    dict.set("candle_cap_tier", stock.candle_cap_tier);
    dict.set("goggles_tier", stock.goggles_tier);
    dict.set("pot_hat_tier", stock.pot_hat_tier);
    dict.set("rag_chute_tier", stock.rag_chute_tier);
    dict.set("skillet_tier", stock.skillet_tier);
    dict.set("boot_tier", stock.boot_tier);
    dict.set("kettle_tier", stock.kettle_tier);
    dict.set("slime_jars", stock.slime_jars);
    dict.set("kegs", stock.kegs);
    dict.set("unlocked", stock.unlocked);
    dict.set("gated", stock.gated);
    dict.set("belts_paid", stock.belts_paid);
    dict.set("unlock_rules", stock.unlock_rules);
    dict.set("picked_up", stock.picked_up);
    dict.set("crushed_alone", stock.crushed_alone);
    dict.set("coin", stock.coin);
    dict.set("hired", stock.hired);
    dict.set("selling", stock.selling);
    dict.set("glut", &stock.glut.iter().copied().collect::<Array<i64>>());
    dict.set("power", stock.power);
}

pub fn loose_array(loose: &BTreeSet<Id>) -> Array<i64> {
    loose.iter().copied().collect()
}

pub fn webs_dict(webs: &BTreeSet<i64>) -> VarDictionary {
    webs.iter().map(|web| (web.to_string().to_variant(), true.to_variant())).collect()
}

pub fn hits_dict(hits: &BTreeMap<i64, i64>) -> VarDictionary {
    hits.iter().map(|(k, v)| (k.to_string().to_variant(), (*v).to_variant())).collect()
}

pub fn blueprints_dict(blueprints: &[(String, Vec<Part>)], keys: &Keys) -> VarDictionary {
    let parts =
        |parts: &[Part]| -> VarArray { parts.iter().map(|p| part_dict(p, keys).to_variant()).collect() };
    blueprints.iter().map(|(name, list)| (name.to_variant(), parts(list).to_variant())).collect()
}

pub fn workers_array(workers: &[Worker]) -> VarArray {
    workers
        .iter()
        .map(|w| {
            vdict! {
                "id" => w.id,
                "name" => w.name.as_str(),
                "look_seed" => w.look_seed,
                "pos" => &numbers(&w.pos),
                "role" => w.role,
                "src" => w.src,
                "dst" => w.dst,
                "cargo" => w.cargo,
                "carried" => w.carried,
                "want" => w.want,
                "nap" => w.nap,
                "status" => w.status.as_str(),
            }
            .to_variant()
        })
        .collect()
}

pub fn read_workers(arr: &VarArray) -> Vec<Worker> {
    arr.iter_shared()
        .filter_map(|v| {
            let d = v.try_to::<VarDictionary>().ok()?;
            let pos_a: VarArray = get(&d, "pos")?;
            if pos_a.len() != 3 {
                return None;
            }
            Some(Worker {
                id: get_whole(&d, "id")?,
                name: text(&d.get("name")?)?,
                look_seed: get_whole(&d, "look_seed").unwrap_or(1),
                pos: [number(&pos_a.at(0))?, number(&pos_a.at(1))?, number(&pos_a.at(2))?],
                role: get_whole(&d, "role").unwrap_or(0),
                src: get_whole(&d, "src").unwrap_or(0),
                dst: get_whole(&d, "dst").unwrap_or(0),
                cargo: get_whole(&d, "cargo").unwrap_or(0),
                carried: get_whole(&d, "carried").unwrap_or(0),
                want: get_whole(&d, "want").unwrap_or(-1),
                loading: false,
                wait: 0.0,
                nap: d.get("nap").and_then(|n| number(&n)).unwrap_or(0.0),
                status: d.get("status").and_then(|s| text(&s)).unwrap_or_default(),
            })
        })
        .collect()
}

/// A whole save, except its parts and their states, in the order the keys are saved.
pub fn save_dict(save: &Save, keys: &Keys) -> VarDictionary {
    let mut dict =
        vdict! { "version" => VERSION, "parts" => &VarDictionary::new(), "state" => &VarDictionary::new() };
    write_stock(&mut dict, &save.stock);
    dict.set("loose", &loose_array(&save.loose));
    dict.set("jammed", &loose_array(&save.jammed));
    dict.set("webs", &webs_dict(&save.webs));
    dict.set("scraps", &webs_dict(&save.scraps));
    dict.set("rescued", &webs_dict(&save.rescued));
    dict.set("workers", &workers_array(&save.workers));
    dict.set("trees", &webs_dict(&save.trees));
    dict.set("tree_logs", &webs_dict(&save.tree_logs));
    dict.set("tree_hits", &hits_dict(&save.tree_hits));
    dict.set("kits", &webs_dict(&save.kits));
    dict.set("blueprints", &blueprints_dict(&save.blueprints, keys));
    dict
}

// ---------------------------------------------------------------- From Godot

// JSON turns every number into a float, so both kinds are accepted everywhere.
fn number(value: &Variant) -> Option<f64> {
    match value.get_type() {
        VariantType::INT => Some(value.to::<i64>() as f64),
        VariantType::FLOAT => Some(value.to()),
        _ => None,
    }
}

fn whole(value: &Variant) -> Option<i64> {
    match value.get_type() {
        VariantType::INT => Some(value.to()),
        VariantType::FLOAT => Some(value.to::<f64>() as i64),
        _ => None,
    }
}

fn get<T: FromGodot>(dict: &VarDictionary, key: &str) -> Option<T> {
    dict.get(key)?.try_to().ok()
}

fn get_whole(dict: &VarDictionary, key: &str) -> Option<i64> {
    whole(&dict.get(key)?)
}

fn text(value: &Variant) -> Option<String> {
    Some(value.try_to::<GString>().ok()?.to_string())
}

pub fn read_part(dict: &VarDictionary, keys: &Keys) -> Option<Part> {
    let [k, p, yaw, up, len, wid, group, on, to, set, silk, from, rods, tier, alt] = &keys.part;
    let at: VarArray = dict.get(p)?.try_to().ok()?;
    if at.len() != 3 {
        return None;
    }
    Some(Part {
        kind: Kind::named(&text(&dict.get(k)?)?)?,
        at: [number(&at.at(0))?, number(&at.at(1))?, number(&at.at(2))?],
        yaw: whole(&dict.get(yaw)?)?,
        up: dict.get(up)?.try_to().ok()?,
        len: number(&dict.get(len)?)?,
        wid: number(&dict.get(wid)?)?,
        group: whole(&dict.get(group)?)?,
        on: whole(&dict.get(on)?)?,
        to: whole(&dict.get(to)?)?,
        set: number(&dict.get(set)?)?,
        silk: dict.get(silk)?.try_to().ok()?,
        // Saves from before belts have none.
        from: dict.get(from).and_then(|from| whole(&from)).unwrap_or(0),
        // Nor do those from before mechanical logic have any rods.
        rods: match dict.get(rods) {
            Some(rods) => {
                rods.try_to::<VarArray>().ok()?.iter_shared().map(|id| whole(&id)).collect::<Option<_>>()?
            }
            None => Vec::new(),
        },
        tier: dict.get(tier).and_then(|t| whole(&t)).unwrap_or(0),
        alt: dict.get(alt).and_then(|alt| whole(&alt)).unwrap_or(0),
    })
}

/// The size of a part, which may not be placed yet.
pub fn read_size(dict: &VarDictionary) -> Option<Vec3> {
    let (kind, len, wid) = read_cut(dict)?;
    Some(kind.cut(len, wid))
}

pub fn read_cost(dict: &VarDictionary) -> Option<i64> {
    let (kind, len, wid) = read_cut(dict)?;
    Some(kind.cost(len, wid))
}

fn read_cut(dict: &VarDictionary) -> Option<(Kind, f64, f64)> {
    let length = |key: &str| dict.get(key).and_then(|value| number(&value)).unwrap_or(0.0);
    Some((Kind::named(&text(&dict.get("k")?)?)?, length("len"), length("wid")))
}

/// Where a part was built, which may not be placed yet.
pub fn read_base(dict: &VarDictionary) -> Option<Pose> {
    let at: VarArray = get(dict, "p")?;
    let at = |axis: usize| number(&at.get(axis)?);
    let origin = vec3(at(0)? as f32, at(1)? as f32, at(2)? as f32);
    let kind = Kind::named(&text(&dict.get("k")?)?)?;
    Some(stand(kind, origin, get_whole(dict, "yaw")?, get(dict, "up")?))
}

/// Reads everything but the status line, which only the rules write.
pub fn read_state(dict: &VarDictionary, keys: &Keys) -> Option<State> {
    let [input, output, job, wait, belt, progress, goal, cycles, _, hand, free, speed, cargo, made, hold, line] =
        &keys.state;
    let belt: VarArray = dict.get(belt)?.try_to().ok()?;
    let hold = dict.get(hold).and_then(|hold| hold.try_to::<VarArray>().ok()).unwrap_or_default();
    let hold = [0, 1, 2].map(|i| hold.get(i).and_then(|n| whole(&n)).unwrap_or(0));
    let line = dict.get(line).and_then(|line| line.try_to::<VarArray>().ok()).unwrap_or_default();
    Some(State {
        line: line.iter_shared().filter_map(|n| whole(&n)).collect(),
        hold,
        input: whole(&dict.get(input)?)?,
        output: whole(&dict.get(output)?)?,
        cargo: dict.get(cargo).and_then(|c| whole(&c)).unwrap_or(0),
        job: number(&dict.get(job)?)?,
        wait: number(&dict.get(wait)?)?,
        belt: belt.iter_shared().map(|item| number(&item)).collect::<Option<_>>()?,
        progress: number(&dict.get(progress)?)?,
        goal: whole(&dict.get(goal)?)?,
        cycles: whole(&dict.get(cycles)?)?,
        made: dict.get(made).and_then(|made| whole(&made)).unwrap_or(0),
        // Saves from before hinges could be unlocked have none of these.
        hand: dict.get(hand).and_then(|hand| number(&hand)).unwrap_or(0.0),
        free: dict.get(free).and_then(|free| free.try_to().ok()).unwrap_or(false),
        speed: dict.get(speed).and_then(|speed| number(&speed)).unwrap_or(0.0),
        status: Status::Blank,
    })
}

pub fn read_status(dict: &VarDictionary, keys: &Keys) -> Option<Status> {
    let status = text(&dict.get(&keys.state[8])?)?;
    Some(if status.is_empty() { Status::Blank } else { Status::Saved(status.into()) })
}

pub fn read_stock(dict: &VarDictionary) -> Option<Stock> {
    Some(Stock {
        next: get_whole(dict, "next")?,
        ore: get_whole(dict, "ore")?,
        raw_ore: get_whole(dict, "raw_ore").unwrap_or(0),
        order: get_whole(dict, "order").unwrap_or(0),
        orders_done: get_whole(dict, "orders_done").unwrap_or(0),
        order_steady: get_whole(dict, "order_steady").unwrap_or(0),
        order_planks: get_whole(dict, "order_planks").unwrap_or(0),
        order_ingots: get_whole(dict, "order_ingots").unwrap_or(0),
        order_fittings: get_whole(dict, "order_fittings").unwrap_or(0),
        order_mechanisms: get_whole(dict, "order_mechanisms").unwrap_or(0),
        charcoal: get_whole(dict, "charcoal")?,
        salvage: get_whole(dict, "salvage")?,
        iron: get_whole(dict, "iron")?,
        drawn: get_whole(dict, "drawn").unwrap_or(0),
        quarry_iron: get_whole(dict, "quarry_iron").unwrap_or(0),
        loot: get_whole(dict, "loot").unwrap_or(0),
        loot_cargo: get_whole(dict, "loot_cargo").unwrap_or(0),
        silk: get_whole(dict, "silk")?,
        // Saves from before smooth land counted whole blocks of a cubic metre.
        stone: get_whole(dict, "stone")? * if dict.contains_key("dug") { 1000 } else { 1 },
        wood: get_whole(dict, "wood").unwrap_or(0),
        timber_spent: get_whole(dict, "timber_spent").unwrap_or(0),
        spent: get_whole(dict, "spent")?,
        sticks: get_whole(dict, "sticks").unwrap_or(0),
        flint: get_whole(dict, "flint").unwrap_or(0),
        fiber: get_whole(dict, "fiber").unwrap_or(0),
        rope: get_whole(dict, "rope").unwrap_or(0),
        fittings: get_whole(dict, "fittings").unwrap_or(0),
        mechanisms: get_whole(dict, "mechanisms").unwrap_or(0),
        pitch: get_whole(dict, "pitch").unwrap_or(0),
        torches: get_whole(dict, "torches").unwrap_or(0),
        canvas: get_whole(dict, "canvas").unwrap_or(0),
        slime: get_whole(dict, "slime").unwrap_or(0),
        coal: get_whole(dict, "coal").unwrap_or(0),
        limestone: get_whole(dict, "limestone").unwrap_or(0),
        steel: get_whole(dict, "steel").unwrap_or(0),
        slag: get_whole(dict, "slag").unwrap_or(0),
        clay: get_whole(dict, "clay").unwrap_or(0),
        brick: get_whole(dict, "brick").unwrap_or(0),
        cut_stone: get_whole(dict, "cut_stone").unwrap_or(0),
        copper_ore: get_whole(dict, "copper_ore").unwrap_or(0),
        copper: get_whole(dict, "copper").unwrap_or(0),
        rock_oil: get_whole(dict, "rock_oil").unwrap_or(0),
        brass: get_whole(dict, "brass").unwrap_or(0),
        braided_cable: get_whole(dict, "braided_cable").unwrap_or(0),
        raw_crystal: get_whole(dict, "raw_crystal").unwrap_or(0),
        crystal: get_whole(dict, "crystal").unwrap_or(0),
        silver_ore: get_whole(dict, "silver_ore").unwrap_or(0),
        silver: get_whole(dict, "silver").unwrap_or(0),
        motherlode_tier: get_whole(dict, "motherlode_tier").unwrap_or(0),
        pick_tier: get_whole(dict, "pick_tier").unwrap_or(0),
        axe_tier: get_whole(dict, "axe_tier").unwrap_or(0),
        shovel_tier: get_whole(dict, "shovel_tier").unwrap_or(0),
        mallet_tier: get_whole(dict, "mallet_tier").unwrap_or(0),
        wrench_tier: get_whole(dict, "wrench_tier").unwrap_or(0),
        candle_cap_tier: get_whole(dict, "candle_cap_tier").unwrap_or(0),
        goggles_tier: get_whole(dict, "goggles_tier").unwrap_or(0),
        pot_hat_tier: get_whole(dict, "pot_hat_tier").unwrap_or(0),
        rag_chute_tier: get_whole(dict, "rag_chute_tier").unwrap_or(0),
        skillet_tier: get_whole(dict, "skillet_tier").unwrap_or(0),
        boot_tier: get_whole(dict, "boot_tier").unwrap_or(0),
        kettle_tier: get_whole(dict, "kettle_tier").unwrap_or(0),
        slime_jars: get_whole(dict, "slime_jars").unwrap_or(0),
        kegs: get_whole(dict, "kegs").unwrap_or(0),
        unlocked: get(dict, "unlocked")?,
        gated: get(dict, "gated").unwrap_or(false),
        belts_paid: get(dict, "belts_paid").unwrap_or(false),
        unlock_rules: get_whole(dict, "unlock_rules").unwrap_or(0),
        picked_up: get_whole(dict, "picked_up").unwrap_or(0),
        crushed_alone: get_whole(dict, "crushed_alone").unwrap_or(0),
        coin: get_whole(dict, "coin").unwrap_or(0),
        hired: get_whole(dict, "hired").unwrap_or(0),
        selling: get_whole(dict, "selling").unwrap_or(0),
        glut: {
            // Typed when it comes from here, untyped when it comes out of a file.
            let old = get::<AnyArray>(dict, "glut");
            std::array::from_fn(|i| old.as_ref().and_then(|old| whole(&old.get(i)?)).unwrap_or(0))
        },
        power: get(dict, "power")?,
    })
}

/// Reads a whole save. Nothing if any of it is missing or damaged.
pub fn read_save(dict: &VarDictionary, keys: &Keys) -> Option<Save> {
    if get_whole(dict, "version")? != VERSION {
        return None;
    }
    let states: VarDictionary = get(dict, "state")?;
    let parts: VarDictionary = get(dict, "parts")?;
    let machine = |(key, part): (Variant, Variant)| {
        let state: VarDictionary = states.get(&key)?.try_to().ok()?;
        Some(Machine {
            id: text(&key)?.parse().ok()?,
            part: read_part(&part.try_to().ok()?, keys)?,
            state: State { status: read_status(&state, keys)?, ..read_state(&state, keys)? },
        })
    };
    let blueprint = |(name, parts): (Variant, Variant)| {
        let parts: VarArray = parts.try_to().ok()?;
        let read = |part: Variant| read_part(&part.try_to().ok()?, keys);
        Some((text(&name)?, parts.iter_shared().map(read).collect::<Option<_>>()?))
    };
    let web = |key: Variant| text(&key)?.parse().ok();
    Some(Save {
        machines: parts.iter_shared().map(machine).collect::<Option<_>>()?,
        stock: read_stock(dict)?,
        loose: get::<AnyArray>(dict, "loose")
            .map_or(Some(BTreeSet::new()), |ids| ids.iter_shared().map(|id| whole(&id)).collect())?,
        jammed: get::<AnyArray>(dict, "jammed")
            .map_or(Some(BTreeSet::new()), |ids| ids.iter_shared().map(|id| whole(&id)).collect())?,
        webs: get::<VarDictionary>(dict, "webs")?.keys_shared().map(web).collect::<Option<_>>()?,
        scraps: dict
            .get("scraps")
            .and_then(|v| v.try_to::<VarDictionary>().ok())
            .map_or(Some(BTreeSet::new()), |d| d.keys_shared().map(web).collect::<Option<_>>())?,
        rescued: dict
            .get("rescued")
            .and_then(|v| v.try_to::<VarDictionary>().ok())
            .map_or(Some(BTreeSet::new()), |d| d.keys_shared().map(web).collect::<Option<_>>())?,
        workers: dict
            .get("workers")
            .and_then(|v| v.try_to::<VarArray>().ok())
            .map_or_else(Vec::new, |a| read_workers(&a)),
        trees: dict
            .get("trees")
            .and_then(|v| v.try_to::<VarDictionary>().ok())
            .map_or(Some(BTreeSet::new()), |d| d.keys_shared().map(web).collect::<Option<_>>())?,
        tree_logs: dict
            .get("tree_logs")
            .and_then(|v| v.try_to::<VarDictionary>().ok())
            .map_or(Some(BTreeSet::new()), |d| d.keys_shared().map(web).collect::<Option<_>>())?,
        tree_hits: dict
            .get("tree_hits")
            .and_then(|v| v.try_to::<VarDictionary>().ok())
            .map_or(Some(BTreeMap::new()), |d| {
                d.iter_shared()
                    .map(|(k, v)| Some((text(&k)?.parse().ok()?, whole(&v)?)))
                    .collect::<Option<_>>()
            })?,
        kits: dict
            .get("kits")
            .and_then(|v| v.try_to::<VarDictionary>().ok())
            .map_or(Some(BTreeSet::new()), |d| d.keys_shared().map(web).collect::<Option<_>>())?,
        blueprints: get::<VarDictionary>(dict, "blueprints")?
            .iter_shared()
            .map(blueprint)
            .collect::<Option<_>>()?,
    })
}

/// Reads a box as geo.gd describes it. Anything after ":" in its tag only matters for drawing.
fn read_solid(value: Variant) -> Option<Solid> {
    let dict: VarDictionary = value.try_to().ok()?;
    let tag = text(&dict.get("tag")?)?;
    let name = tag.split(':').next()?;
    let pose = from_transform(get(&dict, "xf")?);
    Some(Solid::new(pose, from_vector(get(&dict, "half")?), name.into()))
}

fn read_site(value: Variant) -> Option<Site> {
    let dict: VarDictionary = value.try_to().ok()?;
    Some(Site {
        name: text(&dict.get("name")?)?,
        origin: from_vector(get(&dict, "origin")?),
        solids: get::<AnyArray>(&dict, "boxes")?.iter_shared().map(read_solid).collect::<Option<_>>()?,
    })
}

/// Reads a piece of land as geo.gd describes it.
fn read_block(value: Variant) -> Option<Block> {
    let dict: VarDictionary = value.try_to().ok()?;
    let point = |key| get::<Vector3>(&dict, key).map(|v| [v.x, v.y, v.z]);
    let or_none = |key: &str| dict.get(key).and_then(|v| number(&v)).unwrap_or(0.0) as f32;
    Some(Block {
        at: point("at")?,
        half: point("half")?,
        kind: get_whole(&dict, "kind")?.clamp(0, 3) as usize,
        rough: number(&dict.get("rough")?)? as f32,
        round: number(&dict.get("round")?)? as f32,
        wander: or_none("wander"),
        brow: or_none("brow"),
        lean: or_none("lean"),
    })
}

pub fn read_layout(dict: &VarDictionary) -> Option<Layout> {
    let sites: Vec<Site> =
        get::<AnyArray>(dict, "sites")?.iter_shared().map(read_site).collect::<Option<_>>()?;
    let zone: Rect2 = get(dict, "ore_zone")?;
    let ore_site = text(&dict.get("ore_site")?)?;
    let carves: Vec<Block> = dict
        .get("carves")
        .and_then(|v| v.try_to::<AnyArray>().ok())
        .map(|arr| arr.iter_shared().map(read_block).collect::<Option<Vec<_>>>().unwrap_or_default())
        .unwrap_or_default();
    let trails = read_list(dict, "trails", read_trail)?;
    let footprints = read_list(dict, "footprints", read_footprint)?;
    let valley: bool = get(dict, "valley").unwrap_or(false);
    let seams = read_list(dict, "seams", read_seam)?;
    Some(Layout {
        spacing: number(&dict.get("spacing")?)?,
        ore_site: sites.iter().position(|site| site.name == ore_site)?,
        sites,
        land: get::<AnyArray>(dict, "land")?.iter_shared().map(read_block).collect::<Option<_>>()?,
        carves,
        trails,
        footprints,
        valley,
        ore_from: [zone.position.x, zone.position.y],
        ore_to: [zone.position.x + zone.size.x, zone.position.y + zone.size.y],
        seams,
        webs: get_whole(dict, "webs")?,
    })
}

/// A list that an older map may not have. Nothing if any of it makes no sense.
fn read_list<T>(dict: &VarDictionary, key: &str, read: fn(Variant) -> Option<T>) -> Option<Vec<T>> {
    match dict.get(key) {
        Some(list) => list.try_to::<AnyArray>().ok()?.iter_shared().map(read).collect(),
        None => Some(Vec::new()),
    }
}

fn read_seam(value: Variant) -> Option<Seam> {
    let dict: VarDictionary = value.try_to().ok()?;
    Some(Seam {
        name: text(&dict.get("name")?)?,
        from: from_vector(get(&dict, "from")?),
        to: from_vector(get(&dict, "to")?),
        pace: number(&dict.get("pace")?)?,
        cargo: dict.get("cargo").and_then(|cargo| whole(&cargo)).unwrap_or(0),
    })
}

fn read_trail(value: Variant) -> Option<Trail> {
    let dict: VarDictionary = value.try_to().ok()?;
    let point = |key| get::<Vector3>(&dict, key).map(|v| [v.x, v.y, v.z]);
    Some(Trail {
        from: point("from")?,
        to: point("to")?,
        width: number(&dict.get("width")?)? as f32,
        tall: number(&dict.get("tall")?)? as f32,
        way: match get_whole(&dict, "way")? {
            0 => Way::Path,
            1 => Way::Guide,
            2 => Way::Tunnel,
            3 => Way::Cut,
            _ => return None,
        },
    })
}

fn read_footprint(value: Variant) -> Option<Footprint> {
    let dict: VarDictionary = value.try_to().ok()?;
    let area: Rect2 = get(&dict, "area")?;
    let edges: Vector4 = get(&dict, "edges")?;
    let rise: Vector4 = get(&dict, "rise").unwrap_or_default();
    let or = |key: &str, other: f64| dict.get(key).and_then(|v| number(&v)).unwrap_or(other) as f32;
    Some(Footprint {
        from: [area.position.x, area.position.y],
        to: [area.position.x + area.size.x, area.position.y + area.size.y],
        edges: [edges.x, edges.y, edges.z, edges.w],
        under: number(&dict.get("under")?)? as f32,
        rise: [rise.x, rise.y, rise.z, rise.w],
        lap: or("lap", 2.0),
        sink: or("sink", 0.0),
        apron: or("apron", 0.0),
    })
}

pub fn read_place(c: &VarDictionary) -> Option<Place> {
    Some(Place {
        kind: Kind::named(&text(&c.get("k")?)?)?,
        at: from_vector(get(c, "p")?),
        yaw: get_whole(c, "yaw").unwrap_or(0),
        up: get(c, "up").unwrap_or(false),
        len: c.get("len").and_then(|len| number(&len)),
        wid: c.get("wid").and_then(|wid| number(&wid)),
        on: get_whole(c, "on").unwrap_or(0),
    })
}

/// Reads a player's command. Nothing if it is unknown or incomplete.
pub fn read_command(c: &VarDictionary) -> Option<Command> {
    let id = || get_whole(c, "id");
    let ids = || get::<AnyArray>(c, "ids")?.iter_shared().map(|id| whole(&id)).collect::<Option<Vec<Id>>>();
    let word = |key| text(&c.get(key)?);
    // The land works in whole millimetres, so that it is the same on every computer.
    let place = |key| {
        let at: Vector3 = get(c, key)?;
        Some([at.x, at.y, at.z].map(|v| (v * 1000.0).round() as i32))
    };
    let size = || Some((number(&c.get("size")?)? * 1000.0).round() as i32);
    Some(match word("c")?.as_str() {
        "place" => Command::Place(read_place(c)?),
        "remove" => Command::Remove(ids()?),
        "link" => Command::Link { from: get_whole(c, "from")?, to: get_whole(c, "to")? },
        "unlink" => Command::Unlink(id()?),
        "group" => Command::Group(ids()?),
        "ungroup" => Command::Ungroup(ids()?),
        "adjust" => Command::Adjust {
            id: id()?,
            direction: get_whole(c, "dir")?,
            wide: get(c, "wide").unwrap_or(false),
        },
        "toggle" => Command::Toggle(id()?),
        "work" => Command::Work(id()?),
        "ride" => Command::Ride { id: id()?, push: number(&c.get("push")?)?, brake: c.get("brake").is_some_and(|brake| brake.booleanize()) },
        "steer" => Command::Steer { id: id()?, pedal: number(&c.get("pedal")?)?, turn: number(&c.get("turn")?)? },
        "lock" => Command::Lock(id()?),
        "power" => Command::Power,
        "silk" => Command::Silk(id()?),
        "retrofit" => Command::Retrofit(id()?),
        "undo" => Command::Undo,
        "redo" => Command::Redo,
        "bring_blueprint" => Command::BringBlueprint {
            name: word("name")?,
            parts: {
                let keys = Keys::default();
                let parts: VarArray = get(c, "parts")?;
                let read = |part: Variant| read_part(&part.try_to().ok()?, &keys);
                parts.iter_shared().map(read).collect::<Option<_>>()?
            },
        },
        "blueprint" => Command::Blueprint { name: word("name")?, ids: ids()? },
        "stamp" => Command::Stamp {
            name: word("name")?,
            at: from_vector(get(c, "p")?),
            yaw: get_whole(c, "yaw")?,
            mirror: get(c, "mirror").unwrap_or(false),
        },
        "dig" => Command::Dig(Tool::Carve { at: place("p")?, radius: size()? }),
        "fill" => Command::Dig(Tool::Fill { at: place("p")?, radius: size()? }),
        "level" => Command::Dig(Tool::Flatten { at: place("p")?, radius: size()? }),
        "grade" => Command::Dig(Tool::Grade { from: place("from")?, to: place("to")?, width: size()? }),
        "harvest" => Command::Harvest { web: get_whole(c, "web")? },
        "fell_tree" => Command::FellTree { tree: get_whole(c, "tree")? },
        "chop_log" => Command::ChopLog { tree: get_whole(c, "tree")?, seg: get_whole(c, "seg")? },
        "strike_tree" => Command::StrikeTree { tree: get_whole(c, "tree")?, at: from_vector(get(c, "p")?) },
        "strike_log" => Command::StrikeLog {
            tree: get_whole(c, "tree")?,
            seg: get_whole(c, "seg")?,
            at: from_vector(get(c, "p")?),
        },
        "mine_vein" => Command::MineVeinAt { at: from_vector(get(c, "p")?) },
        "start_campaign" => Command::StartCampaign,
        "skip_tutorial" => Command::SkipTutorial,
        "gather" => Command::Gather {
            scrap: get_whole(c, "scrap")?,
            kind: get_whole(c, "kind")?,
            at: from_vector(get(c, "p")?),
        },
        "craft" => Command::Craft {
            recipe: word("recipe")?,
            near_workbench: get(c, "workbench").unwrap_or(false),
            near_anvil: get(c, "anvil").unwrap_or(false),
            at: get::<Vector3>(c, "p").map(from_vector),
        },
        "use_torch" => Command::UseTorch,
        "use_weapon" => Command::UseWeapon(get::<GString>(c, "k")?.to_string()),
        "zoop" => {
            let arr: VarArray = get(c, "places")?;
            let places: Vec<Place> = arr
                .iter_shared()
                .map(|item| read_place(&item.try_to::<VarDictionary>().ok()?))
                .collect::<Option<_>>()?;
            Command::Zoop { places }
        }
        "ring_bell" => Command::RingBell(id()?),
        "rescue_worker" => Command::RescueWorker {
            rescue_id: id()?,
            at: from_vector(get(c, "p")?),
        },
        "assign_worker" => Command::AssignWorker {
            worker_id: get_whole(c, "worker")?,
            role: get_whole(c, "role")?,
            src: get_whole(c, "src").unwrap_or(0),
            dst: get_whole(c, "dst").unwrap_or(0),
        },
        "porter_load" => Command::PorterLoad { worker_id: get_whole(c, "worker")?, want: get_whole(c, "want")? },
        "unlock_kit" => Command::UnlockKit { kit: get_whole(c, "kit")? },
        "sell" => Command::Sell { offer: get_whole(c, "offer")?, count: get_whole(c, "n")? },
        "sell_always" => Command::SellAlways { offer: get_whole(c, "offer")?, on: get(c, "on")? },
        "buy" => Command::Buy(text(&c.get("what")?)?),
        "take_order" => Command::TakeOrder(get_whole(c, "order")?),
        "deliver_motherlode" => Command::DeliverMotherlode,
        "collect" => Command::Collect(id()?),
        "feed" => Command::Feed(id()?),
        "safe_reset" => Command::SafeReset(id()?),
        "unlock" => Command::Unlock,
        "reset_test" => Command::ResetTest,
        _ => return None,
    })
}
