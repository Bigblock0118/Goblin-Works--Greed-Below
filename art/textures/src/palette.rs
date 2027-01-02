//! Every color in the game's textures, as ramps from shadow to highlight.
//! Shadows lean cool and highlights lean warm. Change a ramp here and every texture that uses it follows.

pub type Ramp = [u32; 5];

pub const OAK: Ramp = [0x281A15, 0x513423, 0x7A5235, 0xA2774C, 0xCAA371];
pub const OAK_OLD: Ramp = [0x27211F, 0x4B3E35, 0x75614C, 0x9C8466, 0xC2AB88];
pub const BRASS: Ramp = [0x33230F, 0x6B4A1C, 0xA37A2E, 0xD0A64A, 0xF1D588];
pub const STONE: Ramp = [0x25262D, 0x464750, 0x6C6C70, 0x949189, 0xBDB6A4];
pub const COAL: Ramp = [0x0C0C10, 0x191A1F, 0x2B2C32, 0x44464C, 0x6D6F72];
/// Knapped flint, nearly black with a blue cast.
pub const FLINT: Ramp = [0x0B0D10, 0x16191E, 0x262B31, 0x3E444B, 0x666B6E];
/// Pine pitch, dark amber.
pub const PITCH: Ramp = [0x160A03, 0x2E1505, 0x542807, 0x7E420D, 0xA9651C];
/// Damp dug clay.
pub const CLAY: Ramp = [0x2A1C16, 0x4C3528, 0x6E503C, 0x8E6D55, 0xAC8E74];
pub const LEATHER: Ramp = [0x22120D, 0x472618, 0x713F25, 0x985D38, 0xBE8657];
pub const ROPE: Ramp = [0x33261A, 0x65502F, 0x957A49, 0xBFA36A, 0xE0CB98];
pub const SILK: Ramp = [0x55586A, 0x888C9D, 0xB4B8C4, 0xD8DADF, 0xF6F4EE];
pub const GOBLIN: Ramp = [0x1E2A14, 0x3B5420, 0x5F8030, 0x8AA848, 0xBACB78];
/// Burning coals and hot metal.
pub const FIRE: Ramp = [0x3A0A04, 0x8E2208, 0xE2560F, 0xFF9A2E, 0xFFE08A];
/// Carved runes and anything magical. Nothing else glows this color.
pub const RUNE: Ramp = [0x0B3A3A, 0x138077, 0x2CC9AE, 0x7FF0D2, 0xD6FFF0];

/// The ramp's color at `tone`, 0 to 1, as sRGB from 0 to 1.
pub fn at(ramp: &Ramp, tone: f32) -> [f32; 3] {
    let place = tone.clamp(0.0, 1.0) * 4.0;
    let low = (place as usize).min(3);
    let part = place - low as f32;
    [16, 8, 0].map(|shift| {
        let channel = |i: usize| ((ramp[i] >> shift) & 255) as f32 / 255.0;
        channel(low) + (channel(low + 1) - channel(low)) * part
    })
}
