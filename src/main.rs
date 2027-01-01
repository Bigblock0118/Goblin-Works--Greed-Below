mod quarry;

use bevy::prelude::*;
use quarry::{Quarry, RISE};

#[derive(Resource)]
struct Yard(Quarry);

#[derive(Component)]
struct Deck;

#[derive(Component)]
struct Cable;

#[derive(Component)]
struct Load(u32);

#[derive(Component)]
struct Orbit(f32);

#[derive(Component)]
struct Readout;

#[derive(Resource, Default)]
struct Riding(bool);

fn main() {
    App::new()
        .init_resource::<Riding>()
        .insert_resource(Yard(Quarry::new()))
        .insert_resource(ClearColor(Color::srgb(0.16, 0.21, 0.23)))
        .add_plugins(DefaultPlugins.set(WindowPlugin {
            primary_window: Some(Window {
                title: "Goblin Works · Quarry".into(),
                ..default()
            }),
            ..default()
        }))
        .add_systems(Startup, setup)
        .add_systems(FixedUpdate, advance)
        .add_systems(Update, (controls, (display, suspend_cables)).chain())
        .run();
}

fn setup(
    mut commands: Commands,
    mut meshes: ResMut<Assets<Mesh>>,
    mut materials: ResMut<Assets<StandardMaterial>>,
) {
    let cube = meshes.add(Cuboid::default());
    let mut block = |size: Vec3, position: Vec3, rgb: u32| {
        let color = Color::srgb_u8((rgb >> 16) as u8, (rgb >> 8) as u8, rgb as u8);
        commands
            .spawn((
                Mesh3d(cube.clone()),
                MeshMaterial3d(materials.add(color)),
                Transform::from_translation(position).with_scale(size),
            ))
            .id()
    };
    // Terraces cut into the quarry face. The receiving furnace sits on the rim.
    block(Vec3::new(30., 1., 22.), Vec3::new(0., -0.5, 0.), 0x534b40);
    for tier in 0..4 {
        let height = 3.0 * (tier + 1) as f32;
        let width = 12.0 - 2.0 * tier as f32;
        block(
            Vec3::new(width, height, 10.),
            Vec3::new(-14. + width / 2., height / 2., -4.),
            0x62594b + tier * 0x060503,
        );
    }
    block(Vec3::new(7., 0.3, 3.), Vec3::new(-4.8, RISE, -1.), 0x966441);
    block(
        Vec3::new(2., 2., 2.),
        Vec3::new(-6.8, RISE + 1.1, -1.),
        0x453a34,
    );
    block(
        Vec3::new(1., 0.6, 0.1),
        Vec3::new(-6.8, RISE + 0.7, 0.05),
        0xf59d42,
    );
    for i in 0..7 {
        let x = 3.8 + (i % 3) as f32;
        block(
            Vec3::new(1.2, 1.4, 1.1),
            Vec3::new(x, 0.4, -2. + i as f32 * 0.5),
            0x99715a,
        );
    }
    for x in [-1.65, 1.65] {
        block(
            Vec3::new(0.3, 13.5, 0.3),
            Vec3::new(x, 6.75, -1.5),
            0x705238,
        );
    }
    block(
        Vec3::new(3.7, 0.4, 0.45),
        Vec3::new(0., 13.5, -1.5),
        0x996944,
    );
    // A crosshead carries the twin suspension cables over the deck.
    for x in [-1.25, 1.25] {
        block(
            Vec3::new(0.22, 0.30, 2.4),
            Vec3::new(x, 13.52, -0.5),
            0x765338,
        );
        for y in [0.4, 4.5, 8.5, 12.8] {
            block(
                Vec3::new(0.42, 0.18, 0.42),
                Vec3::new(x.signum() * 1.65, y, -1.5),
                0x41464a,
            );
        }
    }
    let cables = [-1.25, 1.25].map(|x| {
        block(
            Vec3::new(0.065, 1., 0.065),
            Vec3::new(x, 0., 0.45),
            0xc4a77b,
        )
    });
    block(
        Vec3::new(0.72, 2.5, 0.72),
        Vec3::new(-7.1, RISE + 3., -1.35),
        0x544e49,
    );
    for x in [-5.6, -3.2] {
        block(
            Vec3::new(0.32, RISE, 0.32),
            Vec3::new(x, RISE / 2., 0.35),
            0x765338,
        );
    }
    let deck = block(Vec3::new(3., 0.3, 3.), Vec3::ZERO, 0xb88749);
    let crates: Vec<_> = (0..4)
        .map(|i| {
            let at = Vec3::new((i % 2) as f32 - 0.5, 0.7, (i / 2) as f32 - 0.5);
            block(Vec3::splat(0.85), at, 0x8c6151)
        })
        .collect();
    for cable in cables {
        commands.entity(cable).insert((Cable, Visibility::Hidden));
    }
    commands.entity(deck).insert((Deck, Visibility::Hidden));
    for (i, entity) in crates.into_iter().enumerate() {
        commands
            .entity(entity)
            .insert((Load(i as u32), Visibility::Hidden));
    }
    commands.spawn((
        DirectionalLight {
            illuminance: 15000.,
            shadows_enabled: true,
            ..default()
        },
        Transform::from_xyz(10., 20., 12.).looking_at(Vec3::ZERO, Vec3::Y),
    ));
    commands
        .spawn((
            Node {
                position_type: PositionType::Absolute,
                left: Val::Px(22.),
                bottom: Val::Px(20.),
                padding: UiRect::all(Val::Px(14.)),
                ..default()
            },
            BackgroundColor(Color::srgba(0.05, 0.07, 0.075, 0.95)),
        ))
        .with_children(|panel| {
            panel.spawn((
                Readout,
                Text::new(""),
                TextFont {
                    font_size: 18.,
                    ..default()
                },
                TextColor(Color::srgb(0.97, 0.89, 0.71)),
            ));
        });
    commands.spawn((Camera3d::default(), Transform::default(), Orbit(0.6)));
}

fn controls(
    keys: Res<ButtonInput<KeyCode>>,
    mut yard: ResMut<Yard>,
    mut riding: ResMut<Riding>,
    mut camera: Single<(&mut Transform, &mut Orbit)>,
    time: Res<Time>,
) {
    if keys.just_pressed(KeyCode::KeyR) {
        yard.0 = Quarry::new();
        riding.0 = false;
    }
    if keys.just_pressed(KeyCode::KeyB) {
        yard.0.built = true;
    }
    if keys.just_pressed(KeyCode::KeyP) {
        yard.0.start_contract();
    }
    if !yard.0.automatic && keys.just_pressed(KeyCode::KeyE) {
        yard.0.mine();
    }
    if !yard.0.automatic && keys.just_pressed(KeyCode::Space) {
        yard.0.operate();
    }
    if yard.0.built && keys.just_pressed(KeyCode::Tab) {
        riding.0 = !riding.0;
    }
    let (transform, angle) = &mut *camera;
    let turn = keys.pressed(KeyCode::ArrowRight) as i32 - keys.pressed(KeyCode::ArrowLeft) as i32;
    angle.0 += turn as f32 * time.delta_secs();
    if riding.0 {
        let eye = Vec3::new(0., yard.0.height + 1.95, 0.8);
        let gaze = Vec3::new(-angle.0.cos(), -0.15, -angle.0.sin());
        **transform = Transform::from_translation(eye).looking_to(gaze, Vec3::Y);
        return;
    }
    let focus = Vec3::new(-2., 6., 0.);
    **transform = Transform::from_translation(
        focus + Vec3::new(angle.0.sin() * 26., 10., angle.0.cos() * 26.),
    )
    .looking_at(focus, Vec3::Y);
}

fn advance(mut yard: ResMut<Yard>, time: Res<Time<Fixed>>) {
    yard.0.tick(time.delta_secs());
}

fn display(
    yard: Res<Yard>,
    mut deck: Single<(&mut Transform, &mut Visibility), With<Deck>>,
    mut loads: Query<(&Load, &mut Transform, &mut Visibility), Without<Deck>>,
    mut readout: Single<&mut Text, With<Readout>>,
) {
    let q = &yard.0;
    deck.0.translation.y = q.height + 0.15;
    *deck.1 = if q.built {
        Visibility::Visible
    } else {
        Visibility::Hidden
    };
    for (load, mut transform, mut visibility) in &mut loads {
        transform.translation.y = q.height + 0.725;
        *visibility = if load.0 < q.cargo {
            Visibility::Visible
        } else {
            Visibility::Hidden
        };
    }
    let action = if q.automatic && q.elapsed < 300. {
        "Powered run in progress"
    } else if q.ingots >= 20 {
        "Contract filled! R to restart"
    } else if !q.built {
        "B to fit the freight deck"
    } else if !q.idle() {
        "Winch moving"
    } else if q.height == RISE {
        "Space to lower"
    } else {
        "E  Mine and load    Space  Raise    P  Start fresh powered run"
    };
    let label = format!(
        "QUARRY   /   Freight contract     {} / 20 ingots\n{action}\nOre seam  {}     Deck  {} / 4     Charcoal  {}\nHopper  {}     Rim ore  {}     Crushed  {}     Run  {:.0}s\n← →  Turn     Tab  Ride / overview     R  Reset",
        q.ingots, q.ore, q.cargo, q.charcoal, q.hopper, q.raw, q.crushed, q.elapsed
    );
    if readout.0 != label {
        readout.0 = label;
    }
}

fn suspend_cables(
    yard: Res<Yard>,
    mut cables: Query<(&mut Transform, &mut Visibility), With<Cable>>,
) {
    let deck = yard.0.height + 0.3;
    let crosshead = 13.52;
    for (mut transform, mut visibility) in &mut cables {
        transform.scale.y = crosshead - deck;
        transform.translation.y = (crosshead + deck) * 0.5;
        *visibility = if yard.0.built {
            Visibility::Visible
        } else {
            Visibility::Hidden
        };
    }
}
