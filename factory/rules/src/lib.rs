//! The factory's rules, with no game engine in them.
//!
//! A [`World`] is a list of machines with ids, and the links between them. Players change
//! it only through [`World::execute`]; time passes only through [`World::step`].
pub mod belt_cost;
mod commands;
mod crawl;
mod docks;
pub mod flap;
pub mod goods;
mod ground;
mod haul;
mod history;
pub mod layout;
mod links;
mod loot;
pub mod market;
pub mod maths;
pub mod meters;
pub mod orders;
pub mod packs;
pub mod parts;
pub mod porters;
mod rails;
pub mod recipes;
pub mod ride;
mod rods;
pub mod seams;
mod simulate;
mod span;
mod spin;
pub mod together;
pub mod stamps;
pub mod unlocks;
mod walk;
mod wiring;
mod world;

pub use commands::{Command, Place};
pub use spin::Power;
pub use walk::WaySearch;
pub use world::{Machine, Save, Stock, Worker, World};
