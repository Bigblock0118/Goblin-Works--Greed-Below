use super::*;
use std::collections::HashMap;

const TURN: [Point; 3] = [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]];

/// A floor at 0 m and a 12 m cliff at the back.
fn quarry() -> Land {
    let block =
        |at, half, kind| Block { at, half, kind, rough: 1.0, round: 0.0, wander: 0.0, brow: 0.0, lean: 0.0 };
    let blocks = vec![
        block([0.0, -10.0, 0.0], [36.0, 10.0, 36.0], GRASS),
        block([0.0, 2.0, -24.0], [36.0, 10.0, 14.0], ROCK),
    ];
    Land::new(Arc::new(Map::new(blocks, &[[0.0; 3]])))
}

fn carve(land: &mut Land, x: i32, y: i32, z: i32, radius: i32) -> Done {
    land.apply(Tool::Carve { at: [x, y, z], radius })
}

/// Edges of the whole map that only one triangle uses, apart from those at the map's own border.
fn open_edges(land: &Land) -> usize {
    let mut edges: HashMap<[[i32; 3]; 2], i32> = HashMap::new();
    for chunk in land.map().site_chunks(0) {
        let made = land.surface(chunk);
        let key = |i: i32| made.points[i as usize].map(|v| (v * 4096.0).round() as i32);
        for t in made.triangles.chunks(3) {
            for (a, b) in [(t[0], t[1]), (t[1], t[2]), (t[2], t[0])] {
                let (a, b) = (key(a), key(b));
                if a != b {
                    *edges.entry([a, b]).or_insert(0) += 1;
                    *edges.entry([b, a]).or_insert(0) -= 1;
                }
            }
        }
    }
    let rim = |p: &[i32; 3]| [0, 2].iter().any(|&i| p[i].abs() > (31.4 * 4096.0) as i32);
    edges.iter().filter(|(edge, count)| **count != 0 && !edge.iter().any(rim)).count()
}

#[test]
fn the_surface_has_no_gaps_even_where_eight_chunks_meet() {
    let mut land = quarry();
    assert_eq!(open_edges(&land), 0);
    let done = carve(&mut land, 0, -200, 0, 2500);
    assert_eq!(done.chunks.len(), 8);
    carve(&mut land, 8000, 8000, -16000, 3000);
    land.apply(Tool::Grade { from: [-10000, 0, 8000], to: [-10000, 12000, -16000], width: 3000 });
    assert_eq!(open_edges(&land), 0);
}

#[test]
fn the_same_digs_give_the_same_land_and_survive_saving() {
    let (mut a, mut b) = (quarry(), quarry());
    for land in [&mut a, &mut b] {
        carve(land, 1234, -567, 890, 1500);
        land.apply(Tool::Fill { at: [1500, 200, 700], radius: 800 });
        land.apply(Tool::Flatten { at: [-9000, 100, 3000], radius: 3000 });
    }
    assert_eq!(a.checksum(), b.checksum());
    let mut c = quarry();
    assert!(c.restore(&a.save()).is_some());
    assert_eq!(a.checksum(), c.checksum());
    assert!(c.restore(&[1, 2, 3]).is_none());
    assert_eq!(a.checksum(), c.checksum());
}

#[test]
fn a_flat_pad_is_flat() {
    let mut land = quarry();
    land.apply(Tool::Flatten { at: [5000, 200, 5000], radius: 3000 });
    for x in -5..=5 {
        for z in -5..=5 {
            let from = [5.0 + x as f32 * 0.4, 1.5, 5.0 + z as f32 * 0.4];
            let down = land.ground_below(from, 4.0).unwrap();
            assert!((1.5 - down - 0.2).abs() < 0.02, "{from:?} {down}");
        }
    }
}

#[test]
fn hanging_rock_falls_apart_and_counts_as_spoil() {
    let mut land = quarry();
    land.apply(Tool::Fill { at: [0, 5000, 5000], radius: 1000 });
    assert!(land.distance([0.0, 5.0, 5.0]) > 0.0, "it floated");
    // A pillar with its foot dug away.
    for y in 0..5 {
        land.apply(Tool::Fill { at: [10000, y * 800, 5000], radius: 700 });
    }
    assert!(land.distance([10.0, 3.2, 5.0]) < 0.0);
    let done = carve(&mut land, 10000, 300, 5000, 1300);
    assert!(done.crumbs >= 15, "{done:?}");
    assert!(land.distance([10.0, 3.2, 5.0]) > 0.0);
    // Digging a tunnel leaves the cliff above it alone.
    assert_eq!(carve(&mut land, 0, 1500, -16000, 2000).crumbs, 0);
}

#[test]
fn the_edges_and_the_bottom_stay() {
    let mut land = quarry();
    for y in -18..0 {
        carve(&mut land, 27500, y * 1000, 0, 2000);
        carve(&mut land, 0, y * 1000, 0, 2000);
    }
    assert!(land.distance([0.0, -15.5, 0.0]) < 0.0);
    assert!(land.distance([28.0, -5.0, 0.0]) < 0.0);
}

#[test]
fn boxes_hit_land_only_when_they_cut_into_it() {
    let mut land = quarry();
    land.apply(Tool::Flatten { at: [5000, 0, 5000], radius: 4000 });
    assert!(!land.touches([5.0, 0.12, 5.0], TURN, [1.5, 0.1, 1.5]));
    assert!(land.touches([5.0, 0.05, 5.0], TURN, [1.5, 0.1, 1.5]));
    // A thin lump in the middle of a long beam is still found.
    land.apply(Tool::Fill { at: [5000, 300, 5000], radius: 700 });
    assert!(land.touches([5.0, 0.9, 5.0], TURN, [5.9, 0.1, 0.1]));
    assert!(!land.touches([5.0, 1.5, 5.0], TURN, [5.9, 0.1, 0.1]));
}

#[test]
fn tools_survive_the_network_and_nonsense_is_refused() {
    let carve = Tool::Carve { at: [1, -2, 3], radius: 1500 };
    let grade = Tool::Grade { from: [1, 2, 3], to: [-4000, 5, 6], width: 3000 };
    for tool in [carve, grade] {
        assert_eq!(Tool::read(&tool.write()), Some(tool));
    }
    assert_eq!(Tool::read(&[]), None);
    assert_eq!(Tool::read(&[0, 1]), None);
    assert_eq!(Tool::read(&[9; 15]), None);
    assert_eq!(Tool::read(&Tool::Carve { at: [0; 3], radius: 60000 }.write()), None);
}

#[test]
fn untouched_ground_never_sticks_out_of_the_map() {
    let land = quarry();
    for i in 0..4000 {
        let (x, z) = ((i % 80) as f32 * 0.65 - 26.0, (i / 80) as f32 * 0.7 - 8.0);
        assert!(land.distance([x, 0.005, z]) >= 0.0 || z < -9.9, "{x} {z}");
        assert!(land.distance([x, -0.12, z.max(-5.0)]) < 0.0, "{x} {z}");
        assert!(land.distance([x, z.abs() * 0.4 + 0.1, -9.95]) >= 0.0, "{x}");
    }
    assert!(land.distance([0.0, -5.0, 0.0]) < -0.9);
    assert!(land.distance([0.0, 0.0, -25.0]) < -0.9, "a crack inside the cliff");
}

#[test]
fn lines_stop_at_rock() {
    let land = quarry();
    assert!(land.crosses([0.0, 1.0, 0.0], [0.0, 6.0, -20.0]));
    assert!(!land.crosses([0.0, 1.0, 6.0], [0.0, 13.0, -11.0]));
}

/// Two flat sites, one 20 m above the other, with a road and a tunnel between them.
fn valley() -> Land {
    let site = |x: f32, y: f32| Block {
        at: [x, y - 10.0, 0.0],
        half: [20.0, 10.0, 20.0],
        kind: GRASS,
        rough: 0.5,
        round: 0.2,
        wander: 0.0, brow: 0.0, lean: 0.0,
        brow: 0.0,
        lean: 0.0,
    };
    let land = |x: f32, y: f32| Footprint {
        from: [x - 20.0, -20.0],
        to: [x + 20.0, 20.0],
        edges: [y; 4],
        under: y - 15.0,
        rise: [0.0; 4],
        lap: 2.0,
        sink: 0.0,
        apron: 0.0,
    };
    let line = |from, to, width, tall, way| Trail { from, to, width, tall, way };
    let valley = Valley {
        bounds: ValleyBounds {
            min: [-256.0, -96.0, -256.0],
            max: [256.0, 128.0, 256.0],
            dig_min: [-192.0, -88.0, -192.0],
            dig_max: [192.0, 120.0, 192.0],
        },
        carves: Vec::new(),
        trails: vec![
            line([18.0, 0.0, 0.0], [102.0, 20.0, 0.0], 5.0, 0.0, Way::Path),
            line([-40.0, 0.0, 60.0], [60.0, -40.0, 60.0], 5.0, 4.0, Way::Tunnel),
        ],
        footprints: vec![land(0.0, 0.0), land(120.0, 20.0)],
    };
    Land::new(Arc::new(Map::new_valley(vec![site(0.0, 0.0), site(120.0, 20.0)], &[[0.0; 3]], valley)))
}

#[test]
fn a_road_joins_two_sites_without_a_gap_or_a_step() {
    let land = valley();
    let mut before = 0.0;
    for i in 0..=480 {
        let x = i as f32 * 0.25;
        let down = land.ground_below([x, 30.0, 0.0], 60.0).expect("there is ground all the way");
        let height = 30.0 - down;
        assert!((height - before).abs() < 0.35, "a step of {} at {x}", height - before);
        before = height;
    }
    assert!((before - 20.0).abs() < 0.2);
    assert!(land.distance([0.0, -60.0, 0.0]) < -0.9, "solid below a site");
    assert!(land.distance([60.0, -60.0, 0.0]) < -0.9, "solid below the road");
}

#[test]
fn a_tunnel_is_open_all_the_way_and_has_a_roof() {
    let land = valley();
    for i in 0..=70 {
        // Its mouth is in rolling ground, so start where it is well under.
        let x = -10.0 + i as f32;
        let floor = -0.4 * (x + 40.0);
        assert!(land.distance([x, floor + 1.5, 60.0]) > 0.5, "blocked at {x}");
        assert!(land.distance([x, floor - 0.5, 60.0]) < 0.0, "no floor at {x}");
    }
    assert!(land.distance([40.0, -32.0 + 6.0, 60.0]) < 0.0, "no roof");
}

#[test]
fn the_valley_has_walls_and_its_top_is_known() {
    let land = valley();
    for z in [-150.0, -60.0, 0.0, 35.0, 150.0] {
        for x in [-150.0, -60.0, 0.0, 50.0, 120.0, 150.0] {
            let found = 126.0 - land.ground_below([x, 126.0, z], 200.0).unwrap();
            assert!((land.map().top(x, z) - found).abs() < 0.6, "{x} {z}: {found}");
        }
        assert!(land.map().top(-190.0, z) > land.map().top(-140.0, z) + 40.0);
    }
}

#[test]
fn land_made_ahead_is_the_same_land() {
    let (ahead, now) = (valley(), valley());
    let chunks: Vec<Cell> = (0..6).map(|i| [i, 0, 1]).collect();
    ahead.make_ahead(&chunks);
    let start = std::time::Instant::now();
    while !chunks.iter().all(|&chunk| ahead.is_ready(chunk)) {
        assert!(start.elapsed().as_secs() < 30, "the land never came");
        std::thread::yield_now();
    }
    for chunk in chunks {
        assert_eq!(ahead.surface(chunk).points, now.surface(chunk).points);
    }
}

#[test]
fn a_gauge_measures_what_the_land_does() {
    let mut land = valley();
    carve(&mut land, 3, 0, 3, 3);
    let gauge = land.gauge();
    for i in 0..4000 {
        let at =
            [(i % 20) as f32 * 1.3 - 9.0, (i / 20 % 10) as f32 * 0.7 - 4.0, (i / 200) as f32 * 1.1 - 9.0];
        assert_eq!(gauge.distance(at), land.distance(at));
    }
}
