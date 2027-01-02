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
    ResourceSpec { id: "charcoal", title: "Charcoal", tier: 1, cargo_code: None, iron_ore_equiv: 0 },
    ResourceSpec { id: "timber", title: "Timber", tier: 1, cargo_code: None, iron_ore_equiv: 0 },
    ResourceSpec { id: "stone", title: "Stone", tier: 1, cargo_code: None, iron_ore_equiv: 0 },
    ResourceSpec { id: "pine_pitch", title: "Pine Pitch", tier: 1, cargo_code: None, iron_ore_equiv: 0 },
    // Tier 2 — Mechanical
    ResourceSpec { id: "copper_ore", title: "Copper Ore", tier: 2, cargo_code: Some(3), iron_ore_equiv: 0 },
    ResourceSpec { id: "copper_ingot", title: "Copper Ingot", tier: 2, cargo_code: Some(4), iron_ore_equiv: 0 },
    ResourceSpec { id: "leather", title: "Leather", tier: 2, cargo_code: None, iron_ore_equiv: 0 },
    ResourceSpec { id: "rock_oil", title: "Rock Oil", tier: 2, cargo_code: None, iron_ore_equiv: 0 },
    ResourceSpec { id: "marsh_slime", title: "Marsh Slime", tier: 2, cargo_code: None, iron_ore_equiv: 0 },
    // Tier 3 — Heavy Industry
    ResourceSpec { id: "coal", title: "Coal", tier: 3, cargo_code: None, iron_ore_equiv: 0 },
    ResourceSpec { id: "limestone", title: "Limestone", tier: 3, cargo_code: None, iron_ore_equiv: 0 },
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
];

/// Iron-ore equivalent mass for one unit of `cargo_code`.
pub fn cargo_iron_equiv(cargo_code: i64) -> i64 {
    if let Some(spec) = RESOURCES.iter().find(|r| r.cargo_code == Some(cargo_code)) {
        return spec.iron_ore_equiv;
    }
    if cargo_code < 0 { 1 } else { 0 }
}

/// Active processing recipe for a processor machine kind, if any.
pub fn machine_recipe(kind: Kind) -> Option<&'static RecipeSpec> {
    RECIPES.iter().find(|r| r.machine == kind)
}
