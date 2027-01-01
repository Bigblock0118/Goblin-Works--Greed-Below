//! Every color in the game's textures, as ramps from shadow to highlight.
//! Shadows lean cool and highlights lean warm. Change a ramp here and every texture that uses it follows.

pub type Ramp = [u32; 5];

pub const OAK: Ramp = [0x281A15, 0x513423, 0x7A5235, 0xA2774C, 0xCAA371];
pub const OAK_OLD: Ramp = [0x27211F, 0x4B3E35, 0x75614C, 0x9C8466, 0xC2AB88];
pub const IRON: Ramp = [0x17191E, 0x2E3238, 0x4A4F55, 0x70757A, 0xA6A8A6];
pub const RUST: Ramp = [0x2A1510, 0x55291A, 0x853F20, 0xAD5E2D, 0xCB8748];
pub const COPPER: Ramp = [0x371A14, 0x6E3724, 0xA35C38, 0xCF8A5C, 0xF2BE94];
pub const VERDIGRIS: Ramp = [0x15302D, 0x27544C, 0x418074, 0x6AAB98, 0xA3D1BC];
pub const BRASS: Ramp = [0x33230F, 0x6B4A1C, 0xA37A2E, 0xD0A64A, 0xF1D588];
pub const STONE: Ramp = [0x25262D, 0x464750, 0x6C6C70, 0x949189, 0xBDB6A4];
pub const BRICK: Ramp = [0x2B1614, 0x5A2C22, 0x8A4631, 0xAE6644, 0xCF8F65];
pub const EARTH: Ramp = [0x21170F, 0x402C1E, 0x634630, 0x866446, 0xAA8863];
pub const MOSS: Ramp = [0x1A2414, 0x34441F, 0x55672C, 0x7D8C40, 0xA9B164];
pub const ORE: Ramp = [0x2E1416, 0x5F2822, 0x94432E, 0xC26A3F, 0xE8A268];
pub const COAL: Ramp = [0x0C0C10, 0x191A1F, 0x2B2C32, 0x44464C, 0x6D6F72];
pub const LEATHER: Ramp = [0x22120D, 0x472618, 0x713F25, 0x985D38, 0xBE8657];
pub const ROPE: Ramp = [0x33261A, 0x65502F, 0x957A49, 0xBFA36A, 0xE0CB98];
pub const CANVAS: Ramp = [0x3B342B, 0x6F6552, 0x9F937A, 0xC6BA9E, 0xE6DDC6];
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
