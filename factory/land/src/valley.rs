//! The ground between the sites: trails, the hills around them and the tunnels below.
//!
//! The map gives a few lines, and the ground is drawn through them. Near a trail it is as high as
//! the trail; farther off it rolls. Only plain arithmetic and `sqrt`, as in `map.rs`.
use crate::{Cell, Point, SIDE, STEP, map::{hash, noise}};
use std::collections::BTreeSet;

/// Nearer to a site than this, the ground heeds the site no more than it does here. So a road that
/// runs into the site's hills gets sloping banks.
const BANKS: f32 = 1.5;
/// Ground far from everything lies about this high.
const PLAIN: f32 = 6.0;
/// How near the edge of the diggable land the valley walls start to rise, and how high they get.
const WALL_FROM: f32 = 32.0;
const WALL_TALL: f32 = 72.0;
/// Farther from a road or a guide than this, the ground takes no notice of it.
const PULL: f32 = 180.0;
/// No cut is so gentle that its sides still lie below the ground this far out.
const CUT_REACH: f32 = 46.0;
/// Where the ground is strewn thickest with outcrops: the middle as x and z, and how far it reaches.
const STONY: [[f32; 3]; 5] =
    [[330.0, -470.0, 240.0], [730.0, -250.0, 220.0], [730.0, 260.0, 200.0], [-360.0, 340.0, 170.0], [300.0, -110.0, 90.0]];
/// Where the ground rises in the stepped red mesas of the canyons: x, z and how far they reach.
const MESAS: [[f32; 3]; 4] = [[740.0, 230.0, 190.0], [770.0, 450.0, 150.0], [800.0, 60.0, 110.0], [640.0, 120.0, 90.0]];
/// Metres between the places where an outcrop may stand.
const SPACING: f32 = 11.0;
/// A cut with sides this steep is a gorge. Anything gentler is the bed of a stream.
pub const SHEER: f32 = 2.0;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Way {
    /// A gravel road. The ground meets it, and it also lies on top of a site's own rock.
    Path,
    /// Only pulls the ground up or down to its height.
    Guide,
    /// An open passage with its floor on the line.
    Tunnel,
    /// A gorge or a stream bed, cut down through whatever else the ground does.
    Cut,
}

#[derive(Clone, Debug, PartialEq)]
pub struct Trail {
    pub from: Point,
    pub to: Point,
    pub width: f32,
    /// Headroom of a tunnel. For a cut, how far its sides climb with each metre outwards.
    pub tall: f32,
    pub way: Way,
}

/// The land a site makes for itself out of blocks. Ground from here stays outside it.
#[derive(Clone, Debug, PartialEq)]
pub struct Footprint {
    /// Corners, as x and z.
    pub from: [f32; 2],
    pub to: [f32; 2],
    /// How high the land outside meets its north, east, south and west edges.
    pub edges: [f32; 4],
    /// Below this it is solid rock down to the bottom of the world.
    pub under: f32,
    /// How far the land outside rises and dips along each of those edges.
    pub rise: [f32; 4],
    /// How far the land outside reaches in under the site's own. At least 2, or a crack opens.
    pub lap: f32,
    /// How steeply it goes down there, with each metre inwards.
    pub sink: f32,
    /// How far out, here more and there less, the hills keep the height of the edge.
    pub apron: f32,
}

/// The whole world, and the part of it that can be dug.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct ValleyBounds {
    pub min: Point,
    pub max: Point,
    pub dig_min: Point,
    pub dig_max: Point,
}

/// Everything about the valley apart from the sites' blocks.
#[derive(Clone, Debug, PartialEq)]
pub struct Valley {
    pub bounds: ValleyBounds,
    /// Caves and shafts cut out of the land.
    pub carves: Vec<crate::Block>,
    pub trails: Vec<Trail>,
    pub footprints: Vec<Footprint>,
}

/// The ground at one place.
#[derive(Clone, Copy, Debug, Default)]
pub(crate) struct Spot {
    pub height: f32,
    /// 0 on trails and at sites, 1 in the open.
    pub wild: f32,
    /// 1 on a trail, 0 beside it.
    pub worn: f32,
    /// 1 on an outcrop of rock.
    pub stone: f32,
}

/// How high an outcrop stands over the ground here, if one does. They come in fields, larger and
/// smaller ones together, and players can dig them away like any other rock.
fn outcrop(x: f32, z: f32, wild: f32) -> f32 {
    if wild < 0.12 {
        return 0.0;
    }
    let (at, row) = ((x / SPACING).floor(), (z / SPACING).floor());
    let mut tall = 0.0f32;
    for dx in -1..=1 {
        for dz in -1..=1 {
            let cell = [(at as i32) + dx, (row as i32) + dz];
            let luck = |salt: i32| hash(cell[0], salt, cell[1]);
            let middle = [(cell[0] as f32 + luck(1)) * SPACING, (cell[1] as f32 + luck(2)) * SPACING];
            let mut thick = noise([middle[0] * 0.013, 61.0, middle[1] * 0.013]) * 0.5 - 0.22;
            for [sx, sz, reach] in STONY {
                let away = ((middle[0] - sx) * (middle[0] - sx) + (middle[1] - sz) * (middle[1] - sz)).sqrt();
                thick += 0.9 * (1.0 - away / reach).max(0.0);
            }
            if luck(3) > thick {
                continue;
            }
            let size = 1.2 + luck(4) * luck(4) * (4.3 + 3.0 * thick.min(1.0));
            // Longer one way than the other, turned any way, and broken at the edges.
            let (lx, lz) = (luck(5) * 2.0 - 1.0, luck(6) * 2.0 - 1.0);
            let long = (lx * lx + lz * lz).sqrt().max(0.05);
            let (ux, uz) = (lx / long, lz / long);
            let (ox, oz) = (x - middle[0], z - middle[1]);
            let (along, across) = (ox * ux + oz * uz, (oz * ux - ox * uz) * (1.25 + luck(7) * 0.6));
            let ragged = noise([x * 0.55, 67.0, z * 0.55]) * 0.35 + noise([x * 1.3, 71.0, z * 1.3]) * 0.12;
            let out = (along * along + across * across).sqrt() / size + ragged;
            if out < 1.0 {
                // A leaning top and steep sides.
                let lean = 1.0 + along / size * (luck(8) - 0.5) * 0.9;
                let side = (1.0 - out.max(0.0) * out.max(0.0) * out.max(0.0)).sqrt();
                tall = tall.max(size * (0.45 + luck(9) * 0.5) * side * lean);
            }
        }
    }
    tall * smooth((wild - 0.12) / 0.2)
}

/// How much higher the canyon country lies at a place: flat-topped mesas that step down to winding
/// dry floors.
fn mesa(x: f32, z: f32, wild: f32) -> f32 {
    let near = MESAS.iter().map(|[mx, mz, reach]| {
        let away = ((x - mx) * (x - mx) + (z - mz) * (z - mz)).sqrt();
        smooth((1.0 - away / reach) * 2.5)
    });
    let much = near.fold(0.0f32, f32::max) * wild;
    if much <= 0.0 {
        return 0.0;
    }
    let lie = noise([x * 0.016, 81.0, z * 0.016]) + noise([x * 0.045, 83.0, z * 0.045]) * 0.35
        + noise([x * 0.16, 87.0, z * 0.16]) * 0.07;
    // Each step is a cliff with a ledge above it.
    let step = |from: f32| smooth((lie - from) / 0.07);
    much * (step(-0.12) * 7.0 + step(0.10) * 8.0 + step(0.34) * 7.0)
}

fn smooth(t: f32) -> f32 {
    let t = t.clamp(0.0, 1.0);
    t * t * (3.0 - 2.0 * t)
}

impl Trail {
    /// Whether a place may lie within `reach` of the line. Quick, to leave most lines out early.
    fn within(&self, x: f32, z: f32, reach: f32) -> bool {
        let reach = reach + self.width / 2.0;
        x >= self.from[0].min(self.to[0]) - reach
            && x <= self.from[0].max(self.to[0]) + reach
            && z >= self.from[2].min(self.to[2]) - reach
            && z <= self.from[2].max(self.to[2]) + reach
    }

    /// Distance to the side of the line, how high the line is there, and how far past its ends.
    pub fn beside(&self, x: f32, z: f32) -> (f32, f32, f32) {
        let run = [self.to[0] - self.from[0], self.to[2] - self.from[2]];
        let (px, pz) = (x - self.from[0], z - self.from[2]);
        let long = (run[0] * run[0] + run[1] * run[1]).sqrt().max(0.001);
        let along = (px * run[0] + pz * run[1]) / long;
        let t = (along / long).clamp(0.0, 1.0);
        let (dx, dz) = (px - run[0] * t, pz - run[1] * t);
        let past = (-along).max(along - long);
        ((dx * dx + dz * dz).sqrt(), self.from[1] + (self.to[1] - self.from[1]) * t, past)
    }

    /// Distance to a road's own solid bed, which may lie on a site's rock.
    fn bed(&self, p: Point) -> f32 {
        let (side, height, _) = self.beside(p[0], p[2]);
        ((p[1] - height) * 0.95).max(side - self.width / 2.0).max(height - 14.0 - p[1])
    }

    /// Distance to the open space of a tunnel.
    fn hollow(&self, p: Point) -> f32 {
        let (side, height, past) = self.beside(p[0], p[2]);
        let up = p[1] - height;
        (side - self.width / 2.0).max(past - self.width / 2.0).max(-up).max(up - self.tall)
    }

    /// Whether it comes near a box.
    fn near(&self, low: Point, high: Point) -> bool {
        let pad = self.width / 2.0 + 3.0;
        let (down, up) = if self.way == Way::Tunnel { (3.0, self.tall + 3.0) } else { (17.0, 3.0) };
        let (from, to) = (self.from, self.to);
        (0..3).all(|i| {
            let (below, above) = if i == 1 { (down, up) } else { (pad, pad) };
            from[i].max(to[i]) + above >= low[i] && from[i].min(to[i]) - below <= high[i]
        })
    }
}

impl Footprint {
    /// Distance to the ground that the site leaves to the valley, negative well inside the site.
    fn outside(&self, x: f32, z: f32) -> f32 {
        let dx = (self.from[0] - x).max(x - self.to[0]) + self.lap;
        let dz = (self.from[1] - z).max(z - self.to[1]) + self.lap;
        dx.max(dz)
    }

    /// Distance from the site's edge, and how high the land outside should be there.
    fn beside(&self, x: f32, z: f32) -> (f32, f32) {
        let (w, e) = (self.from[0] - x, x - self.to[0]);
        let (n, s) = (self.from[1] - z, z - self.to[1]);
        let (dx, ew) = if w > e { (w, 3) } else { (e, 1) };
        let (dz, ns) = if n > s { (n, 0) } else { (s, 2) };
        let (ox, oz) = (dx.max(0.0), dz.max(0.0));
        let sum = ox * ox + oz * oz;
        // How much the east or west edge has to say here, and the north or south one for the rest.
        let side = smooth(0.5 + (dx - dz) / 32.0);
        let blend = |of: &[f32; 4]| of[ew] * side + of[ns] * (1.0 - side);
        let swell = noise([x * 0.045, 23.0, z * 0.045]) + noise([x * 0.14, 27.0, z * 0.14]) * 0.4;
        // It starts down sooner in one place than in the next, and gently, so that no crease shows.
        let bays = noise([x * 0.08, 29.0, z * 0.08]) * 4.0;
        let under = (-dx.max(dz)).clamp(0.0, self.lap);
        // Here at the edge, and not at the far end of it or well outside.
        let near = (1.0 - under / self.lap) * (1.0 - sum.sqrt() / 6.0).max(0.0);
        let inwards = (under + bays * near).max(0.0);
        let down = self.sink * inwards * inwards / (inwards + 4.0);
        (
            sum.sqrt(),
            blend(&self.edges) + blend(&self.rise) * swell - down,
        )
    }

    /// How much nearer the site's hills are than the site itself.
    fn skirt(&self, x: f32, z: f32) -> f32 {
        let lobes = noise([x * 0.021, 73.0, z * 0.021]) * 0.8 + noise([x * 0.06, 77.0, z * 0.06]) * 0.3;
        self.apron * (0.55 + lobes * 0.6).clamp(0.1, 1.0)
    }

    fn near(&self, low: Point, high: Point) -> bool {
        self.to[0] >= low[0] && self.from[0] <= high[0] && self.to[1] >= low[2] && self.from[1] <= high[2]
    }
}

/// What of the valley matters inside one box, found once for many points.
pub(crate) struct Nearby<'a> {
    roads: Vec<&'a Trail>,
    tunnels: Vec<&'a Trail>,
    sites: Vec<&'a Footprint>,
}

impl Nearby<'_> {
    pub fn is_empty(&self) -> bool {
        self.roads.is_empty() && self.tunnels.is_empty() && self.sites.is_empty()
    }

    /// Distance to the valley's ground. `lean` flattens it where the ground is steep.
    pub fn ground(&self, p: Point, height: f32, lean: f32) -> f32 {
        let mut near = (p[1] - height) * lean;
        let mut below = 9.0f32;
        for site in &self.sites {
            let out = site.outside(p[0], p[2]);
            near = near.max(-out);
            below = below.min((p[1] - site.under).max(out));
        }
        self.roads.iter().fold(near.min(below), |near, road| near.min(road.bed(p)))
    }

    pub fn tunnels(&self, p: Point) -> f32 {
        self.tunnels.iter().fold(9.0, |near, tunnel| near.min(tunnel.hollow(p)))
    }
}

impl Valley {
    pub(crate) fn nearby(&self, low: Point, high: Point) -> Nearby<'_> {
        let ways = |way| self.trails.iter().filter(move |t| t.way == way && t.near(low, high));
        let sites: Vec<&Footprint> = self.footprints.iter().filter(|f| f.near(low, high)).collect();
        Nearby {
            // Elsewhere the ground itself already runs through the roads.
            roads: if sites.is_empty() { Vec::new() } else { ways(Way::Path).collect() },
            tunnels: ways(Way::Tunnel).collect(),
            sites,
        }
    }

    pub(crate) fn spot(&self, x: f32, z: f32) -> Spot {
        let weigh = |away: f32| {
            let square = away * away + 0.05;
            1.0 / (square * square)
        };
        let mut total = weigh(90.0);
        let mut sum = PLAIN * total;
        let mut nearest = 1000.0f32;
        let mut worn = 0.0f32;
        let lines = self.trails.iter().filter(|t| matches!(t.way, Way::Path | Way::Guide));
        for trail in lines.filter(|t| t.within(x, z, PULL)) {
            let (side, height, _) = trail.beside(x, z);
            let away = (side - trail.width / 2.0).max(0.0);
            // The pull fades to nothing, so that leaving a line out makes no step in the ground.
            let fade = (1.0 - away / PULL).max(0.0);
            let share = weigh(away) * fade * fade * if trail.way == Way::Path { 300.0 } else { 1.0 };
            total += share;
            sum += height * share;
            nearest = nearest.min(away);
            if trail.way == Way::Path {
                worn = worn.max(1.0 - smooth((side - trail.width * 0.3) / (trail.width * 0.35)));
            }
        }
        for site in &self.footprints {
            let (away, height) = site.beside(x, z);
            let skirt = if site.apron > 0.0 { site.skirt(x, z) } else { 0.0 };
            let share = weigh((away - skirt).max(BANKS));
            total += share;
            sum += height * share;
            nearest = nearest.min(away);
        }
        let wild = smooth((nearest - 3.0) / 45.0);
        let hills = noise([x * 0.018, 3.0, z * 0.018]) * 13.0 + noise([x * 0.06, 9.0, z * 0.06]) * 3.5;
        let (low, high) = (self.bounds.dig_min, self.bounds.dig_max);
        let inside = (x - low[0]).min(high[0] - x).min(z - low[2]).min(high[2] - z);
        // Spurs and hollows, so that the valley's sides don't follow the straight edge of the world.
        let spurs = noise([x * 0.011, 41.0, z * 0.011]) * 22.0 + noise([x * 0.034, 47.0, z * 0.034]) * 5.0;
        let inside = inside - (spurs + 12.0).max(0.0) * smooth(1.6 - inside / 90.0);
        let wall = (1.0 - inside / WALL_FROM).clamp(0.0, 1.3);
        let rugged = 1.0 + 0.4 * noise([x * 0.022, 21.0, z * 0.022]) + 0.2 * noise([x * 0.08, 5.0, z * 0.08]);
        let hills = hills + mesa(x, z, wild);
        let height = sum / total + wild * hills + wall * wall * WALL_TALL * rugged;
        // The brink of the outer walls rises and dips.
        let brink = 98.0 + noise([x * 0.014, 51.0, z * 0.014]) * 20.0 + noise([x * 0.05, 53.0, z * 0.05]) * 5.0;
        let mut spot = Spot { height: height.clamp(-60.0, brink), wild, worn, stone: 0.0 };
        let stone = outcrop(x, z, wild);
        if stone > 0.0 && wall <= 0.0 {
            spot.height += stone;
            spot.stone = (stone / 0.3).min(1.0);
        }
        for cut in self.trails.iter().filter(|t| t.way == Way::Cut && t.within(x, z, CUT_REACH)) {
            let (side, floor, _) = cut.beside(x, z);
            let out = (side - cut.width / 2.0).max(0.0);
            // Ribs and hollows, so that a long wall is not one flat face.
            let ribs = noise([x * 0.07, 31.0, z * 0.07]) * 1.6 + noise([x * 0.21, 37.0, z * 0.21]) * 0.8;
            // Bays bite into the rim. Nothing juts out, or a bridge would have less far to go.
            let bluffs = (noise([x * 0.028, 43.0, z * 0.028]) * 6.5).min(0.0);
            let side_wall = if cut.tall >= SHEER {
                floor + (out + ribs * smooth(out / 4.0) + bluffs * smooth(out / 12.0)) * cut.tall
            } else {
                // Banks that steepen, so that a stream changes only the ground beside it.
                floor + out * cut.tall * (1.0 + out * 0.5)
            };
            if side_wall < spot.height {
                // Gravel on the bed, and bare ground up the sides.
                spot = Spot { height: side_wall, wild: 0.0, worn: 1.0 - smooth(out - 0.5), stone: 0.0 };
            }
        }
        spot
    }

    /// Whether the valley, and not a site, makes the ground at a place.
    pub(crate) fn owns(&self, x: f32, z: f32) -> bool {
        self.footprints.iter().all(|site| site.outside(x, z) >= 0.0)
    }

    /// The top of the solid rock that the valley itself puts at a place, caves not yet cut.
    pub(crate) fn solid_top(&self, x: f32, z: f32) -> f32 {
        let mut top = f32::MIN;
        if self.owns(x, z) {
            return self.spot(x, z).height;
        }
        for site in self.footprints.iter().filter(|site| site.outside(x, z) < 0.0) {
            top = top.max(site.under);
        }
        for road in self.trails.iter().filter(|t| t.way == Way::Path) {
            let (side, height, _) = road.beside(x, z);
            if side < road.width / 2.0 {
                top = top.max(height);
            }
        }
        top
    }

    /// Every chunk that the walls, floor or roof of a cave or a tunnel may pass through.
    pub(crate) fn cave_chunks(&self) -> Vec<Cell> {
        let size = SIDE as f32 * STEP;
        let reach = size * 0.9 + 1.5; // From a chunk's middle to its corners and a bit.
        let mut out = BTreeSet::new();
        let mut add = |low: Point, high: Point, distance: &dyn Fn(Point) -> f32| {
            let [from, to] = [low, high].map(|p| p.map(|v| (v / size).floor() as i32));
            for x in from[0]..=to[0] {
                for y in from[1]..=to[1] {
                    for z in from[2]..=to[2] {
                        if distance([x, y, z].map(|v| (v as f32 + 0.5) * size)).abs() < reach {
                            out.insert([x, y, z]);
                        }
                    }
                }
            }
        };
        for cave in &self.carves {
            let corner = |side: f32| std::array::from_fn(|i| cave.at[i] + side * (cave.half[i] + 2.0));
            add(corner(-1.0), corner(1.0), &|p| cave.distance(p));
        }
        for tunnel in self.trails.iter().filter(|t| t.way == Way::Tunnel) {
            let pad = tunnel.width + tunnel.tall + 2.0;
            let low = std::array::from_fn(|i| tunnel.from[i].min(tunnel.to[i]) - pad);
            let high = std::array::from_fn(|i| tunnel.from[i].max(tunnel.to[i]) + pad);
            add(low, high, &|p| tunnel.hollow(p));
        }
        out.into_iter().collect()
    }

    /// The floor of the tunnel that opens up the ground at this height, if one does.
    pub(crate) fn tunnel_floor(&self, x: f32, top: f32, z: f32) -> Option<f32> {
        self.trails.iter().filter(|t| t.way == Way::Tunnel).find_map(|tunnel| {
            let (_, floor, _) = tunnel.beside(x, z);
            (tunnel.hollow([x, top - 0.01, z]) < 0.0 && floor < top - 0.05).then_some(floor)
        })
    }
}
