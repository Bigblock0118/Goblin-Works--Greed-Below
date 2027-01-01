use super::*;
use std::collections::HashMap;

const TURN: [Point; 3] = [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]];

fn quarry() -> Land {
    Land::new(Map::Quarry)
}

fn carve(land: &mut Land, x: i32, y: i32, z: i32, radius: i32) -> Done {
    land.apply(Tool::Carve { at: [x, y, z], radius })
}

/// Edges of the whole map that only one triangle uses, apart from those at the map's own border.
fn open_edges(land: &Land) -> usize {
    let [from, to] = land.map.chunks();
    let mut edges: HashMap<[[i32; 3]; 2], i32> = HashMap::new();
    for x in from[0]..to[0] {
        for y in from[1]..to[1] {
            for z in from[2]..to[2] {
                let made = land.surface([x, y, z], 0);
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
    b.load([0, -1, 0]); // What is loaded makes no difference.
    for land in [&mut a, &mut b] {
        carve(land, 1234, -567, 890, 1500);
        land.apply(Tool::Fill { at: [1500, 200, 700], radius: 800 });
        land.apply(Tool::Flatten { at: [-9000, 100, 3000], radius: 3000 });
    }
    assert_eq!(a.hash(), b.hash());
    let mut c = quarry();
    assert!(c.restore(&a.save()));
    assert_eq!(a.hash(), c.hash());
    assert!(!c.restore(&[1, 2, 3]));
    assert_eq!(a.hash(), c.hash());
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
        carve(&mut land, 31500, y * 1000, 0, 2000);
        carve(&mut land, 0, y * 1000, 0, 2000);
    }
    assert!(land.distance([0.0, -15.5, 0.0]) < 0.0);
    assert!(land.distance([31.7, -5.0, 0.0]) < 0.0);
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
    let grade = Tool::Grade { from: [1, 2, 3], to: [-4, 5, 6], width: 3000 };
    for tool in [carve, grade] {
        assert_eq!(Tool::read(&tool.write()), Some(tool));
    }
    assert_eq!(Tool::read(&[]), None);
    assert_eq!(Tool::read(&[0, 1]), None);
    assert_eq!(Tool::read(&[9; 15]), None);
    assert_eq!(Tool::read(&Tool::Carve { at: [0; 3], radius: 60000 }.write()), None);
}
