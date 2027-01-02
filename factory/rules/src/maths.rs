//! Just enough 3D maths for boxes that turn and move. Every formula does its steps in
//! the same order as Godot's, so results match the engine's to the last digit.
use std::ops::{Add, Mul, Neg, Sub};

#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Vec3 {
    pub x: f32,
    pub y: f32,
    pub z: f32,
}

pub const fn vec3(x: f32, y: f32, z: f32) -> Vec3 {
    Vec3 { x, y, z }
}

impl Vec3 {
    pub const UP: Vec3 = vec3(0.0, 1.0, 0.0);
    pub const RIGHT: Vec3 = vec3(1.0, 0.0, 0.0);
    pub const BACK: Vec3 = vec3(0.0, 0.0, 1.0);
    pub const ONE: Vec3 = vec3(1.0, 1.0, 1.0);

    pub fn dot(self, b: Vec3) -> f32 {
        self.x * b.x + self.y * b.y + self.z * b.z
    }

    pub fn cross(self, b: Vec3) -> Vec3 {
        vec3(self.y * b.z - self.z * b.y, self.z * b.x - self.x * b.z, self.x * b.y - self.y * b.x)
    }

    pub fn length_squared(self) -> f32 {
        self.dot(self)
    }

    pub fn length(self) -> f32 {
        self.length_squared().sqrt()
    }

    pub fn distance_to(self, b: Vec3) -> f32 {
        (b - self).length()
    }

    pub fn normalized(self) -> Vec3 {
        let length = self.length();
        if length == 0.0 { self } else { vec3(self.x / length, self.y / length, self.z / length) }
    }

    pub fn abs(self) -> Vec3 {
        vec3(self.x.abs(), self.y.abs(), self.z.abs())
    }

    pub fn clamp(self, low: Vec3, high: Vec3) -> Vec3 {
        vec3(self.x.clamp(low.x, high.x), self.y.clamp(low.y, high.y), self.z.clamp(low.z, high.z))
    }
}

impl Add for Vec3 {
    type Output = Vec3;
    fn add(self, b: Vec3) -> Vec3 {
        vec3(self.x + b.x, self.y + b.y, self.z + b.z)
    }
}

impl Sub for Vec3 {
    type Output = Vec3;
    fn sub(self, b: Vec3) -> Vec3 {
        vec3(self.x - b.x, self.y - b.y, self.z - b.z)
    }
}

impl Neg for Vec3 {
    type Output = Vec3;
    fn neg(self) -> Vec3 {
        vec3(-self.x, -self.y, -self.z)
    }
}

impl Mul<f32> for Vec3 {
    type Output = Vec3;
    fn mul(self, by: f32) -> Vec3 {
        vec3(self.x * by, self.y * by, self.z * by)
    }
}

/// A turn, stored as rows. The columns are the turned x, y and z directions.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Basis(pub [Vec3; 3]);

impl Basis {
    pub const IDENTITY: Basis = Basis([vec3(1.0, 0.0, 0.0), vec3(0.0, 1.0, 0.0), vec3(0.0, 0.0, 1.0)]);

    pub fn turn(axis: Vec3, angle: f32) -> Basis {
        let square = vec3(axis.x * axis.x, axis.y * axis.y, axis.z * axis.z);
        let (cosine, sine) = (angle.cos(), angle.sin());
        let t = 1.0 - cosine;
        let (xy, zs) = (axis.x * axis.y * t, axis.z * sine);
        let (xz, ys) = (axis.x * axis.z * t, axis.y * sine);
        let (yz, xs) = (axis.y * axis.z * t, axis.x * sine);
        Basis([
            vec3(square.x + cosine * (1.0 - square.x), xy - zs, xz + ys),
            vec3(xy + zs, square.y + cosine * (1.0 - square.y), yz - xs),
            vec3(xz - ys, yz + xs, square.z + cosine * (1.0 - square.z)),
        ])
    }

    pub fn columns(self) -> [Vec3; 3] {
        let [a, b, c] = self.0;
        [vec3(a.x, b.x, c.x), vec3(a.y, b.y, c.y), vec3(a.z, b.z, c.z)]
    }

    fn inverse(self) -> Basis {
        let [a, b, c] = self.0;
        let first = [b.y * c.z - b.z * c.y, b.z * c.x - b.x * c.z, b.x * c.y - b.y * c.x];
        let s = 1.0 / (a.x * first[0] + a.y * first[1] + a.z * first[2]);
        Basis([
            vec3(first[0] * s, (a.z * c.y - a.y * c.z) * s, (a.y * b.z - a.z * b.y) * s),
            vec3(first[1] * s, (a.x * c.z - a.z * c.x) * s, (a.z * b.x - a.x * b.z) * s),
            vec3(first[2] * s, (a.y * c.x - a.x * c.y) * s, (a.x * b.y - a.y * b.x) * s),
        ])
    }
}

impl Mul<Vec3> for Basis {
    type Output = Vec3;
    fn mul(self, v: Vec3) -> Vec3 {
        vec3(self.0[0].dot(v), self.0[1].dot(v), self.0[2].dot(v))
    }
}

impl Mul for Basis {
    type Output = Basis;
    fn mul(self, b: Basis) -> Basis {
        let [x, y, z] = b.columns();
        Basis(self.0.map(|row| vec3(x.dot(row), y.dot(row), z.dot(row))))
    }
}

/// Where something is and which way it is turned.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Pose {
    pub basis: Basis,
    pub origin: Vec3,
}

impl Pose {
    pub const IDENTITY: Pose = Pose { basis: Basis::IDENTITY, origin: vec3(0.0, 0.0, 0.0) };

    pub fn at(origin: Vec3) -> Pose {
        Pose { basis: Basis::IDENTITY, origin }
    }

    pub fn inverse(self) -> Pose {
        let basis = self.basis.inverse();
        Pose { basis, origin: basis * -self.origin }
    }
}

impl Mul<Vec3> for Pose {
    type Output = Vec3;
    fn mul(self, v: Vec3) -> Vec3 {
        self.basis * v + self.origin
    }
}

impl Mul for Pose {
    type Output = Pose;
    fn mul(self, b: Pose) -> Pose {
        Pose { origin: self * b.origin, basis: self.basis * b.basis }
    }
}

/// Do two turned boxes overlap? Touching does not count.
pub fn overlap(a: &Pose, a_half: Vec3, b: &Pose, b_half: Vec3) -> bool {
    const SLACK: f32 = 0.02;
    let (ah, bh) = (a_half - Vec3::ONE * SLACK, b_half - Vec3::ONE * SLACK);
    let between = b.origin - a.origin;
    let (ax, bx) = (a.basis.columns(), b.basis.columns());
    let radius = |axis: Vec3, sides: &[Vec3; 3], half: Vec3| {
        f64::from(axis.dot(sides[0])).abs() * f64::from(half.x)
            + f64::from(axis.dot(sides[1])).abs() * f64::from(half.y)
            + f64::from(axis.dot(sides[2])).abs() * f64::from(half.z)
    };
    let apart =
        |axis: Vec3| f64::from(between.dot(axis)).abs() >= radius(axis, &ax, ah) + radius(axis, &bx, bh);
    if ax.into_iter().chain(bx).any(apart) {
        return false;
    }
    !ax.into_iter().any(|side| {
        bx.into_iter().any(|other| {
            let cross = side.cross(other);
            f64::from(cross.length_squared()) > 0.000001 && apart(cross.normalized())
        })
    })
}

/// Does the line from `from` to `to` touch a box of this half size around the origin?
pub fn segment_hits(from: Vec3, to: Vec3, half: Vec3) -> bool {
    segment_enters(from, to, half).is_some()
}

/// How far along that line, from 0 to 1, it first touches the box.
pub fn segment_enters(from: Vec3, to: Vec3, half: Vec3) -> Option<f32> {
    let (mut enter, mut leave) = (0.0f32, 1.0f32);
    for (from, to, half) in [(from.x, to.x, half.x), (from.y, to.y, half.y), (from.z, to.z, half.z)] {
        let low = -half;
        let high = low + half * 2.0;
        let (near, far) = if from < to { (low, high) } else { (high, low) };
        let before = |a: f32, b: f32| if from < to { a < b } else { a > b };
        if before(far, from) || before(to, near) {
            return None;
        }
        let length = to - from;
        enter = enter.max(if before(from, near) { (near - from) / length } else { 0.0 });
        leave = leave.min(if before(far, to) { (far - from) / length } else { 1.0 });
        if leave < enter {
            return None;
        }
    }
    Some(enter)
}

/// An upright box used to rule out collisions quickly.
#[derive(Clone, Copy, Debug)]
pub struct Bounds {
    pub low: Vec3,
    pub high: Vec3,
}

impl Bounds {
    pub fn around(centre: Vec3, reach: Vec3) -> Bounds {
        Bounds { low: centre - reach, high: centre + reach }
    }

    /// True unless there is a clear gap between the two, so it never rules out a real hit.
    pub fn near(&self, b: &Bounds) -> bool {
        const MARGIN: f32 = 0.1;
        self.low.x <= b.high.x + MARGIN
            && b.low.x <= self.high.x + MARGIN
            && self.low.y <= b.high.y + MARGIN
            && b.low.y <= self.high.y + MARGIN
            && self.low.z <= b.high.z + MARGIN
            && b.low.z <= self.high.z + MARGIN
    }
}
