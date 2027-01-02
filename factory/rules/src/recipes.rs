//! Data-driven resource and recipe registry covering Tiers 1–5.
//!
//! New materials and processing recipes can be added here without rewriting
//! transfer, buffer-capacity, or mass-conservation logic in the engine.
use crate::parts::Kind;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct ResourceSpec {
    pub id: &'static str,
    pub title: &'static str,
    pub tier: u8,
    /// Cargo code carried in `State.cargo` when transportable on belts, chutes, or bins.
    pub cargo_code: Option<i64>,
    /// Mass-conservation weight in raw-iron-ore equivalents (1 = raw/crushed ore, 2 = iron/steel ingot).
    pub iron_ore_equiv: i64,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct RecipeSpec {
    pub id: &'static str,
    pub machine: Kind,
    pub input_cargo: i64,
    pub input_count: i64,
    pub fuel_charcoal: i64,
    pub output_cargo: i64,
    pub output_count: i64,
    pub seconds: f64,
    pub max_input: i64,
    pub max_output: i64,
    pub rpm_scaled: bool,
}

pub const RESOURCES: &[ResourceSpec] = &[
    // Tier 1 — Salvage
    ResourceSpec { id: "raw_ore", title: "Raw Iron Ore", tier: 1, cargo_code: Some(0), iron_ore_equiv: 1 },
    ResourceSpec { id: "crushed_ore", title: "Crushed Iron Ore", tier: 1, cargo_code: Some(1), iron_ore_equiv: 1 },
    ResourceSpec { id: "iron_ingot", title: "Iron Ingot", tier: 1, cargo_code: Some(2), iron_ore_equiv: 2 },
    ResourceSpec { id: "charcoal", title: "Charcoal", tier: 1, cargo_code: Some(8), iron_ore_equiv: 0 },
    ResourceSpec { id: "timber", title: "Timber", tier: 1, cargo_code: Some(11), iron_ore_equiv: 0 },
    ResourceSpec { id: "planks", title: "Planks", tier: 1, cargo_code: Some(14), iron_ore_equiv: 0 },
    ResourceSpec { id: "stone", title: "Stone", tier: 1, cargo_code: None, iron_ore_equiv: 0 },
    ResourceSpec { id: "sticks", title: "Pit-Prop Sticks", tier: 1, cargo_code: None, iron_ore_equiv: 0 },
    ResourceSpec { id: "flint", title: "Flint & Cobbles", tier: 1, cargo_code: None, iron_ore_equiv: 0 },
    ResourceSpec { id: "fiber", title: "Creek Reeds & Fiber", tier: 1, cargo_code: None, iron_ore_equiv: 0 },
    ResourceSpec { id: "hemp_rope", title: "Hemp Rope", tier: 1, cargo_code: None, iron_ore_equiv: 0 },
    ResourceSpec { id: "iron_fittings", title: "Iron Fittings", tier: 1, cargo_code: Some(12), iron_ore_equiv: 0 },
    ResourceSpec { id: "iron_mechanism", title: "Iron Mechanism", tier: 1, cargo_code: Some(13), iron_ore_equiv: 0 },
    ResourceSpec { id: "braced_frame", title: "Braced Frame", tier: 1, cargo_code: Some(15), iron_ore_equiv: 0 },
    ResourceSpec { id: "scouting_torch", title: "Scouting Torch", tier: 1, cargo_code: None, iron_ore_equiv: 0 },
    ResourceSpec { id: "canvas", title: "Woven Canvas", tier: 1, cargo_code: None, iron_ore_equiv: 0 },
    ResourceSpec { id: "pine_pitch", title: "Pine Pitch", tier: 1, cargo_code: None, iron_ore_equiv: 0 },
    // Tier 2 — Mechanical
    ResourceSpec { id: "copper_ore", title: "Copper Ore", tier: 2, cargo_code: Some(3), iron_ore_equiv: 0 },
    ResourceSpec { id: "copper_ingot", title: "Copper Ingot", tier: 2, cargo_code: Some(4), iron_ore_equiv: 0 },
    ResourceSpec { id: "leather", title: "Leather", tier: 2, cargo_code: None, iron_ore_equiv: 0 },
    ResourceSpec { id: "rock_oil", title: "Rock Oil", tier: 2, cargo_code: None, iron_ore_equiv: 0 },
    ResourceSpec { id: "marsh_slime", title: "Marsh Slime", tier: 2, cargo_code: None, iron_ore_equiv: 0 },
    // Tier 3 — Heavy Industry
    ResourceSpec { id: "coal", title: "Coal", tier: 3, cargo_code: Some(9), iron_ore_equiv: 0 },
    ResourceSpec { id: "limestone", title: "Limestone", tier: 3, cargo_code: Some(10), iron_ore_equiv: 0 },
    ResourceSpec { id: "steel_ingot", title: "Steel Ingot", tier: 3, cargo_code: Some(5), iron_ore_equiv: 2 },
    ResourceSpec { id: "slag", title: "Slag", tier: 3, cargo_code: None, iron_ore_equiv: 0 },
    ResourceSpec { id: "furnace_brick", title: "Furnace Brick", tier: 3, cargo_code: None, iron_ore_equiv: 0 },
    // Tier 4 — Advanced Materials
    ResourceSpec { id: "spider_silk", title: "Spider Silk", tier: 4, cargo_code: None, iron_ore_equiv: 0 },
    ResourceSpec { id: "braided_cable", title: "Braided Cable", tier: 4, cargo_code: None, iron_ore_equiv: 0 },
    // Tier 5 — Arcane Industry
    ResourceSpec { id: "raw_crystal", title: "Raw Crystal", tier: 5, cargo_code: None, iron_ore_equiv: 0 },
    ResourceSpec { id: "silver_ore", title: "Silver Ore", tier: 5, cargo_code: Some(6), iron_ore_equiv: 0 },
    ResourceSpec { id: "silver_ingot", title: "Silver Ingot", tier: 5, cargo_code: Some(7), iron_ore_equiv: 0 },
    ResourceSpec { id: "runic_core", title: "Runic Core", tier: 5, cargo_code: None, iron_ore_equiv: 0 },
];

pub const RECIPES: &[RecipeSpec] = &[
    RecipeSpec {
        id: "crush_iron_ore",
        machine: Kind::Crusher,
        input_cargo: 0,
        input_count: 1,
        fuel_charcoal: 0,
        output_cargo: 1,
        output_count: 1,
        seconds: 5.0,
        max_input: 8,
        max_output: 2,
        rpm_scaled: true,
    },
    RecipeSpec {
        id: "smelt_iron_ingot",
        machine: Kind::Smelter,
        input_cargo: 1,
        input_count: 2,
        fuel_charcoal: 1,
        output_cargo: 2,
        output_count: 1,
        seconds: 10.0,
        max_input: 4,
        max_output: 2,
        rpm_scaled: false,
    },
    RecipeSpec {
        id: "cam_crush_iron_ore",
        machine: Kind::CamHammer,
        input_cargo: 0,
        input_count: 2,
        fuel_charcoal: 0,
        output_cargo: 1,
        output_count: 2,
        seconds: 6.0,
        max_input: 8,
        max_output: 4,
        rpm_scaled: true,
    },
    RecipeSpec {
        id: "roller_crush_iron_ore",
        machine: Kind::CrushingRollers,
        input_cargo: 0,
        input_count: 1,
        fuel_charcoal: 0,
        output_cargo: 1,
        output_count: 1,
        seconds: 3.2,
        max_input: 10,
        max_output: 4,
        rpm_scaled: true,
    },
];

/// Iron-ore equivalent mass for one unit of `cargo_code`.
pub fn cargo_iron_equiv(cargo_code: i64) -> i64 {
    if let Some(spec) = RESOURCES.iter().find(|r| r.cargo_code == Some(cargo_code)) {
        return spec.iron_ore_equiv;
    }
    if cargo_code < 0 { 1 } else { 0 }
}

/// What a furnace makes of an ore. Two of it and some fuel give one ingot.
pub fn smelts(ore: i64) -> Option<i64> {
    match ore {
        1 => Some(2),
        3 => Some(4),
        6 => Some(7),
        _ => None,
    }
}

/// Active processing recipe for a processor machine kind, if any.
pub fn machine_recipe(kind: Kind) -> Option<&'static RecipeSpec> {
    RECIPES.iter().find(|r| r.machine == kind)
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct CraftRecipeSpec {
    pub id: &'static str,
    pub title: &'static str,
    pub category: &'static str,
    /// `"pocket"`, `"workbench"`, or `"anvil"`.
    pub station: &'static str,
    pub sticks: i64,
    pub flint: i64,
    pub fiber: i64,
    pub pitch: i64,
    pub timber: i64,
    pub rope: i64,
    pub iron: i64,
    pub canvas: i64,
    pub out_rope: i64,
    pub out_fittings: i64,
    pub out_mechanisms: i64,
    pub out_torches: i64,
    pub out_canvas: i64,
    pub tool_key: &'static str,
    pub tool_tier: i64,
    pub extra_in: &'static [(&'static str, i64)],
    pub extra_out: &'static [(&'static str, i64)],
}

const BLANK_CRAFT: CraftRecipeSpec = CraftRecipeSpec {
    id: "",
    title: "",
    category: "tools",
    station: "pocket",
    sticks: 0,
    flint: 0,
    fiber: 0,
    pitch: 0,
    timber: 0,
    rope: 0,
    iron: 0,
    canvas: 0,
    out_rope: 0,
    out_fittings: 0,
    out_mechanisms: 0,
    out_torches: 0,
    out_canvas: 0,
    tool_key: "",
    tool_tier: 0,
    extra_in: &[],
    extra_out: &[],
};

pub const CRAFT_RECIPES: &[CraftRecipeSpec] = &[
    // Stage 1 — Pocket Crafting (anywhere, no bench needed)
    CraftRecipeSpec {
        id: "crude_pick",
        title: "Crude Stone Pick",
        sticks: 2,
        flint: 3,
        fiber: 1,
        tool_key: "pick",
        tool_tier: 1,
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "crude_axe",
        title: "Crude Stone Hatchet",
        sticks: 2,
        flint: 2,
        fiber: 1,
        tool_key: "axe",
        tool_tier: 1,
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "wooden_spade",
        title: "Wooden Spade",
        sticks: 2,
        flint: 1,
        fiber: 1,
        tool_key: "shovel",
        tool_tier: 1,
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "hemp_rope",
        title: "Hemp Rope",
        category: "components",
        fiber: 2,
        out_rope: 1,
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "wooden_mallet",
        title: "Wooden Mallet (Build Mode)",
        timber: 2,
        rope: 1,
        tool_key: "mallet",
        tool_tier: 1,
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "scouting_torch",
        title: "Scouting Torches (x2)",
        sticks: 1,
        fiber: 1,
        out_torches: 2,
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "pitch_torch",
        title: "Pine-Pitch Torches (x4)",
        sticks: 1,
        pitch: 1,
        out_torches: 4,
        ..BLANK_CRAFT
    },
    // Stage 2 — Workbench
    CraftRecipeSpec {
        id: "rope_bundle",
        title: "Twisted Rope Bundle (x2)",
        category: "components",
        station: "workbench",
        fiber: 3,
        out_rope: 2,
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "iron_fittings",
        title: "Forged Iron Fittings (x3)",
        category: "components",
        station: "workbench",
        iron: 1,
        out_fittings: 3,
        ..BLANK_CRAFT
    },
    // A joining bench makes these by itself, from half the timber because a sawmill cuts it into planks.
    CraftRecipeSpec {
        id: "braced_frame",
        title: "Braced Frame",
        category: "components",
        station: "workbench",
        timber: 2,
        extra_in: &[("fittings", 2)],
        extra_out: &[("frames", 1)],
        ..BLANK_CRAFT
    },
    // Stage 3 — Blacksmith Anvil
    CraftRecipeSpec {
        id: "iron_mechanism",
        title: "Precision Iron Mechanism",
        category: "components",
        station: "anvil",
        iron: 1,
        timber: 1,
        out_mechanisms: 1,
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "iron_pick",
        title: "Forged Iron Pickaxe",
        station: "anvil",
        iron: 2,
        timber: 1,
        rope: 1,
        tool_key: "pick",
        tool_tier: 2,
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "iron_axe",
        title: "Forged Iron Felling Axe",
        station: "anvil",
        iron: 2,
        timber: 1,
        rope: 1,
        tool_key: "axe",
        tool_tier: 2,
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "iron_shovel",
        title: "Iron Shovel, Rake & Grader",
        station: "anvil",
        iron: 2,
        timber: 2,
        tool_key: "shovel",
        tool_tier: 2,
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "iron_wrench",
        title: "Iron Builder's Wrench",
        station: "anvil",
        iron: 2,
        timber: 1,
        tool_key: "wrench",
        tool_tier: 2,
        ..BLANK_CRAFT
    },
    // Functional Goblin Workwear (Workbench)
    CraftRecipeSpec {
        id: "candle_cap",
        title: "Miner's Candle-Cap (Headlamp)",
        station: "workbench",
        sticks: 1,
        rope: 1,
        tool_key: "candle_cap",
        tool_tier: 1,
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "tinker_goggles",
        title: "Brass Tinker's Goggles (RPM Overlay)",
        station: "workbench",
        iron: 1,
        rope: 1,
        tool_key: "goggles",
        tool_tier: 1,
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "pot_helmet",
        title: "Copper Cooking-Pot Helmet",
        station: "workbench",
        iron: 1,
        tool_key: "pot_hat",
        tool_tier: 1,
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "woven_canvas",
        title: "Woven Canvas",
        category: "components",
        station: "pocket",
        fiber: 3,
        out_canvas: 1,
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "rag_chute",
        title: "Patched Canvas Rag-Chute (Hold Space)",
        station: "workbench",
        canvas: 2,
        rope: 2,
        tool_key: "rag_chute",
        tool_tier: 1,
        ..BLANK_CRAFT
    },
    // Acts 2–5 Material Refining & Dressing
    CraftRecipeSpec {
        id: "cut_stone",
        title: "Cut-Stone Masonry Block",
        category: "components",
        station: "pocket",
        flint: 2,
        extra_out: &[("cut_stone", 1)],
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "furnace_brick",
        title: "Furnace Bricks (x2)",
        category: "components",
        station: "workbench",
        extra_in: &[("clay", 2), ("charcoal", 1)],
        extra_out: &[("brick", 2)],
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "smelt_copper",
        title: "Copper Ingot",
        category: "components",
        station: "workbench",
        extra_in: &[("copper_ore", 2), ("charcoal", 1)],
        extra_out: &[("copper", 1)],
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "alloy_brass",
        title: "Brass Alloy (x2)",
        category: "components",
        station: "workbench",
        iron: 1,
        extra_in: &[("copper", 1)],
        extra_out: &[("brass", 2)],
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "braided_cable",
        title: "Braided Spider-Silk Cable",
        category: "components",
        station: "workbench",
        extra_in: &[("silk", 2)],
        extra_out: &[("braided_cable", 1)],
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "cut_runic_crystal",
        title: "Cut Runic Crystal",
        category: "components",
        station: "anvil",
        extra_in: &[("raw_crystal", 1)],
        extra_out: &[("crystal", 1)],
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "smelt_silver",
        title: "Silver Ingot",
        category: "components",
        station: "anvil",
        extra_in: &[("silver_ore", 2), ("charcoal", 1)],
        extra_out: &[("silver", 1)],
        ..BLANK_CRAFT
    },
    // Act 3 Steel Hand Tools (Anvil)
    CraftRecipeSpec {
        id: "steel_pick",
        title: "Forged Steel Pickaxe",
        station: "anvil",
        timber: 1,
        tool_key: "pick",
        tool_tier: 3,
        extra_in: &[("steel", 2)],
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "steel_axe",
        title: "Forged Steel Felling Axe",
        station: "anvil",
        timber: 1,
        tool_key: "axe",
        tool_tier: 3,
        extra_in: &[("steel", 2)],
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "steel_shovel",
        title: "Forged Steel Shovel Set",
        station: "anvil",
        timber: 1,
        tool_key: "shovel",
        tool_tier: 3,
        extra_in: &[("steel", 2)],
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "steel_wrench",
        title: "Forged Steel Builder's Wrench",
        station: "anvil",
        timber: 1,
        tool_key: "wrench",
        tool_tier: 3,
        extra_in: &[("steel", 2)],
        ..BLANK_CRAFT
    },
    // Weapons for the deep
    CraftRecipeSpec {
        id: "skillet",
        title: "Cast-Iron Skillet & Pot-Lid (hold right click to block)",
        station: "workbench",
        timber: 1,
        iron: 2,
        tool_key: "skillet",
        tool_tier: 1,
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "spring_boot",
        title: "Over-Wound Spring-Boot Launcher",
        station: "workbench",
        timber: 2,
        rope: 2,
        iron: 2,
        tool_key: "boot",
        tool_tier: 1,
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "steam_kettle",
        title: "Screaming Kettle Steam-Lance",
        station: "workbench",
        timber: 1,
        tool_key: "kettle",
        tool_tier: 1,
        extra_in: &[("copper", 3), ("brass", 1)],
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "slime_jar",
        title: "Fermented Marsh-Slime Jars (2)",
        station: "pocket",
        extra_in: &[("clay", 1), ("slime", 1)],
        extra_out: &[("slime_jars", 2)],
        ..BLANK_CRAFT
    },
    CraftRecipeSpec {
        id: "blasting_keg",
        title: "\"Do Not Light Indoors\" Blasting Keg",
        station: "workbench",
        pitch: 1,
        timber: 1,
        extra_in: &[("coal", 2)],
        extra_out: &[("kegs", 1)],
        ..BLANK_CRAFT
    },
];

pub fn craft_recipe(id: &str) -> Option<&'static CraftRecipeSpec> {
    CRAFT_RECIPES.iter().find(|r| r.id == id)
}
