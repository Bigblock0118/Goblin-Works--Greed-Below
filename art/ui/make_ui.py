"""Draws the pictures the menus and the HUD are built from, out of the game's own textures.

    python3 art/ui/make_ui.py            # all of them, into game/art/ui/
    python3 art/ui/make_ui.py button     # only those whose name starts with this

Needs numpy, scipy and Pillow. Each piece is a height map with materials on it, lit by one warm lamp from
the upper left, so wood, iron and brass share the same light and the same shadows. Pictures are twice the
size they are shown at, so they stay sharp at 1440p. game/art/ui.gd says how each one stretches: the part
between the corners repeats, so everything in it has to repeat too.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

HERE = Path(__file__).resolve().parent
GAME = HERE.parent.parent / "game/art"
OUT = GAME / "ui"

OAK = (0.80, 0.53, 0.33)
IRON = (0.40, 0.39, 0.40)
BRASS = (0.52, 0.43, 0.46)
LAMP = 0.50  # How bright the lamp is. Lower makes every piece darker.
_cache = {}


def texture(name, size, kind="albedo", turn=False):
    """A game texture as floats, `size` pixels square. It repeats at its edges."""
    key = (name, size, kind, turn)
    if key not in _cache:
        picture = Image.open(GAME / f"textures/{name}_{kind}.jpg").convert("RGB").resize((size, size), Image.LANCZOS)
        a = np.asarray(picture, np.float32) / 255
        if kind == "albedo":
            a = a ** 2.2
        if turn:
            a = np.rot90(a).copy()
            if kind == "normal":  # The bumps turn with the picture.
                a = np.stack([1 - a[..., 1], a[..., 0], a[..., 2]], -1)
        _cache[key] = a
    return _cache[key]


class Piece:
    def __init__(self, w, h, corner=0, seed=1):
        self.w, self.h, self.c = w, h, corner
        self.y, self.x = np.mgrid[0:h, 0:w].astype(np.float32) + 0.5
        self.color = np.zeros((h, w, 3), np.float32)
        self.height = np.zeros((h, w), np.float32)
        self.bump = np.zeros((h, w, 2), np.float32)
        self.shine = np.zeros((h, w), np.float32)
        self.alpha = np.zeros((h, w), np.float32)
        self.rng = np.random.default_rng(seed)

    def wobble(self, along, period, size, seed):
        """A slow wave for worn edges, which repeats every `period` pixels."""
        rng = np.random.default_rng(seed)
        t = (along - self.c) / period * 2 * np.pi
        return size * sum(rng.uniform(0.3, 1) / k ** 0.6 * np.sin(k * t + rng.uniform(0, 7)) for k in (1, 2, 3, 5, 8)) / 2

    def rect(self, x0, y0, x1, y1, r=3.0, worn=0.0, seed=0):
        """Signed distance to a rounded rectangle: negative inside."""
        x, y = self.x, self.y
        if worn:
            px, py = max(self.w - 2 * self.c, 8), max(self.h - 2 * self.c, 8)
            x = x + self.wobble(self.y, py, worn, seed)
            y = y + self.wobble(self.x, px, worn, seed + 9)
        qx = np.abs(x - (x0 + x1) / 2) - (x1 - x0) / 2 + r
        qy = np.abs(y - (y0 + y1) / 2) - (y1 - y0) / 2 + r
        return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r

    def disc(self, cx, cy, r):
        return np.hypot(self.x - cx, self.y - cy) - r

    def add(self, sdf, name, tint, top, bevel=4.0, scale=256, turn=False, rough=1.0, shine=0.0, shift=(0, 0), dome=False, fill=1.0):
        """Lays a piece of a material on top, `top` pixels thick with rounded edges `bevel` wide."""
        mask = np.clip(0.5 - sdf, 0, 1) * fill
        inside = np.clip(-sdf / bevel, 0, 1)
        lift = top * (np.sqrt(1 - (1 - inside) ** 2) if dome or bevel > 1 else inside)
        ix = ((self.x - self.c + shift[0]).astype(int)) % scale
        iy = ((self.y - self.c + shift[1]).astype(int)) % scale
        color = texture(name, scale, turn=turn)[iy, ix] * np.array(tint, np.float32)
        normal = texture(name, scale, "normal", turn)[iy, ix][..., :2] * 2 - 1
        m = mask[..., None]
        self.color = self.color * (1 - m) + color * m
        self.bump = self.bump * (1 - m) + normal * rough * m
        self.height = self.height * (1 - mask) + (self.height.max() * 0 + self.base(mask) + lift) * mask
        self.shine = self.shine * (1 - mask) + shine * mask
        self.alpha = np.maximum(self.alpha, mask)
        return self

    def base(self, mask):
        return self._level if hasattr(self, "_level") else 0.0

    def level(self, z):
        """How high the next pieces lie."""
        self._level = z
        return self

    def rivet(self, x, y, r=5.0, name="iron_plate", tint=(0.8, 0.74, 0.7), z=None):
        before = getattr(self, "_level", 0.0)
        if z is not None:
            self._level = z
        self.add(self.disc(x, y, r), name, tint, r * 0.75, r, 128, shine=0.7, rough=0.5, dome=True)
        self._level = before

    def groove(self, sdf_line, wide, deep):
        """Cuts a line into what is there."""
        cut = np.clip(1 - np.abs(sdf_line) / wide, 0, 1)
        self.height -= cut * deep
        self.color *= (1 - 0.72 * cut)[..., None]

    def stain(self, amount, seed=3, period=None):
        """Dark, uneven dirt that repeats with the piece."""
        px, py = period or (max(self.w - 2 * self.c, 8), max(self.h - 2 * self.c, 8))
        rng = np.random.default_rng(seed)
        n = np.zeros_like(self.x)
        for _ in range(14):
            kx, ky = rng.integers(-4, 5), rng.integers(-4, 5)
            n += rng.uniform(0.4, 1) * np.sin(2 * np.pi * (kx * (self.x - self.c) / px + ky * (self.y - self.c) / py) + rng.uniform(0, 7))
        self.color *= (1 - amount * (0.5 + 0.5 * np.tanh(n / 2.5)))[..., None]

    def light(self, warmth=1.0, power=1.0, shadow=(2.0, 3.0), soft=3.0, opacity=None):
        h = self.height
        smooth = nd.gaussian_filter(h, 0.7)
        gy, gx = np.gradient(smooth)
        nx = -gx * 0.9 + self.bump[..., 0] * 0.75
        ny = -gy * 0.9 - self.bump[..., 1] * 0.75
        nz = np.ones_like(nx)
        n = np.sqrt(nx ** 2 + ny ** 2 + 1)
        nx, ny, nz = nx / n, ny / n, nz / n
        L = np.array([-0.42, -0.62, 0.66]); L /= np.linalg.norm(L)
        sun = np.clip(nx * L[0] + ny * L[1] + nz * L[2], 0, 1)
        # Shade where something higher stands between here and the lamp.
        dark = np.zeros_like(h)
        for s in range(1, 9):
            dy, dx = s * 1.4, s * 0.95
            dark = np.maximum(dark, np.clip((nd.shift(h, (dy, dx), order=1, mode="nearest") - h - s * 1.0) / 3.0, 0, 1))
        dark = nd.gaussian_filter(dark, 0.9)
        crevice = np.clip((nd.gaussian_filter(h, 5) - h) / 7, 0, 0.75)
        half = L + np.array([0, 0, 1]); half /= np.linalg.norm(half)
        spec = np.clip(nx * half[0] + ny * half[1] + nz * half[2], 0, 1)
        gleam = (spec ** 34) * self.shine * (1 - dark) * 0.55
        warm = np.array([1.0, 0.86, 0.66]) ** warmth
        lit = self.color * ((sun * (1 - 0.85 * dark) * 2.5 * power)[..., None] * warm + np.array([0.30, 0.32, 0.36]) * 0.9)
        lit *= (1 - crevice)[..., None]
        lit += gleam[..., None] * warm * (self.color * 2.2 + 0.10)
        rgb = np.clip(lit, 0, None) * LAMP
        rgb = rgb / (1 + rgb * 0.35)
        rgb = np.clip(rgb, 0, 1) ** (1 / 2.2)
        a = self.alpha if opacity is None else self.alpha * opacity
        # A soft shadow under the whole piece lifts it off the scene behind.
        under = nd.gaussian_filter(nd.shift(self.alpha, (shadow[1], shadow[0]), order=1), soft) * 0.6 if soft else np.zeros_like(a)
        room = np.minimum(np.minimum(self.x, self.w - self.x), np.minimum(self.y, self.h - self.y))
        under = under * np.clip(room / max(soft * 1.5, 1), 0, 1)  # It fades out before the picture ends.
        out = a + under * (1 - a)
        rgb = rgb * (a / np.maximum(out, 1e-4))[..., None]
        return np.dstack([rgb, out])


def save(name, rgba):
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray((np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(OUT / f"{name}.png", optimize=True)
    print(name, rgba.shape[1], rgba.shape[0])


# ------------------------------------------------------------------ The pieces

def button(name, oak, cap, cap_tint, power=1.0, push=0.0):
    """One plank with a metal cap on each end."""
    w, h, c = 64 * 2 + 192, 88, 64
    p = Piece(w, h, c)
    y = push
    p.add(p.rect(10, 7 + y, w - 10, h - 9 + y, 5, 1.2, 41), "oak_beam", oak, 9 - push, 8, 192, shift=(20, 40), rough=0.9)
    p.level(8 - push)
    for x0, x1 in ((4, 32), (w - 32, w - 4)):
        p.add(p.rect(x0, 4 + y, x1, h - 6 + y, 4, 0.5, 51), cap, cap_tint, 4, 3, 256, shine=0.6, rough=1.0, shift=(x0, 0))
        for cy in (20, h - 22):
            p.rivet((x0 + x1) / 2, cy + y, 5, cap, tuple(min(1.3, t * 1.25) for t in cap_tint), z=11 - push)
    save(name, p.light(power=power, soft=3))


def buttons():
    button("button", tuple(v * 0.52 for v in OAK), "iron_plate", IRON)
    button("button_hover", tuple(v * 0.82 for v in OAK), "brass", tuple(v * 1.25 for v in BRASS), 1.12)
    button("button_pressed", tuple(v * 0.42 for v in OAK), "brass", BRASS, 0.85, 2)
    button("button_on", tuple(v * 0.66 for v in OAK), "brass", BRASS, 1.0)
    button("button_disabled", (0.17, 0.15, 0.14), "iron_plate", (0.34, 0.33, 0.33), 0.72)


def tag():
    """A small dark plate behind numbers and prompts: charred oak in an iron band."""
    for name, band, tint in (("tag", "iron_plate", IRON), ("tag_brass", "brass", BRASS)):
        w = h = 28 * 2 + 128
        p = Piece(w, h, 28)
        p.add(p.rect(5, 5, w - 5, h - 6, 7), "oak_beam", (0.20, 0.15, 0.115), 3, 3, 128, rough=0.45)
        ring = np.maximum(p.rect(3, 3, w - 3, h - 4, 7, 0.4, 61), -p.rect(9, 9, w - 9, h - 10, 4, 0.4, 61))
        p.level(3).add(ring, band, tint, 3, 2.5, 128, shine=0.5)
        for x in (13, w - 13):
            for y in (13, h - 14):
                p.rivet(x, y, 4.2, band, tuple(t * 1.2 for t in tint), z=5)
        save(name, p.light(soft=3, opacity=np.where(ring < 0.5, 1.0, 0.93)))


def slot():
    """A tray on the hotbar. The one in use has a brass rim and a brass pointer over it, so color is not all that tells."""
    for name, band, tint, floor in (("slot", "iron_plate", tuple(v * 0.85 for v in IRON), 0.16), ("slot_on", "brass", BRASS, 0.34)):
        w, h, c = 40 * 2 + 96, 40 * 2 + 96, 40
        p = Piece(w, h, c)
        on = name == "slot_on"
        p.add(p.rect(6, 6, w - 6, h - 7, 6), "oak_planks", (floor * 1.25, floor, floor * 0.8), 1, 2, 96, rough=0.5)
        t = 13 if on else 11
        outer, inner = p.rect(3, 3, w - 3, h - 4, 8, 0.5, 71), p.rect(t, t, w - t, h - 1 - t, 4, 0.5, 72)
        p.level(1).add(np.maximum(outer, -inner), band, tint, 8, 5, 96, shine=0.6)
        for x in (t / 2 + 4, w - t / 2 - 4):
            for y in (t / 2 + 4, h - t / 2 - 5):
                p.rivet(x, y, 5, band, tuple(v * 1.2 for v in tint), z=6)
        save(name, p.light(soft=3, opacity=np.where(inner > -1, 1.0, 0.92)))


def row():
    """A line in a list: a shallow tray cut into the board."""
    w = h = 20 * 2 + 128
    for name, v in (("row", 0.13), ("field", 0.07)):
        p = Piece(w, h, 20)
        p.height += 5
        sdf = p.rect(3, 3, w - 3, h - 3, 6, 0.6, 81)
        p.add(sdf, "oak_beam", (v * 1.3, v, v * 0.78), 0, 2, 128, rough=0.5)
        p.height = np.where(sdf < 0, 5 - 5 * np.clip(-sdf / 5, 0, 1), 5)
        save(name, p.light(soft=0))


def paper():
    """Smoke-stained canvas with torn edges for speech and orders. Pale paint reads on it over any scene."""
    w = h = 56 * 2 + 256
    p = Piece(w, h, 56, 8)
    torn = p.rect(8, 8, w - 8, h - 10, 5, 2.6, 91)
    rough = np.random.default_rng(4).normal(0, 1, (256, 256))
    rough = nd.gaussian_filter(rough, 2, mode="wrap") * 9
    torn = torn + rough[(p.y - 56).astype(int) % 256, (p.x - 56).astype(int) % 256] * 1.6
    p.add(torn, "canvas", (0.17, 0.135, 0.105), 3, 3, 256, rough=0.35)
    p.stain(0.22, 5)
    edge = np.clip(1 + torn / 26, 0, 1) ** 2
    p.color *= (1 - 0.55 * edge[..., None] * np.array([0.7, 0.9, 1.0]))
    for x in (26, w - 26):
        p.rivet(x, 26, 6.5, z=3)
    save("paper", p.light(soft=5, shadow=(2, 5), power=0.86))


def controls():
    """Slider, scroll bar and tick pieces."""
    p = Piece(96, 20, 16)
    sdf = p.rect(2, 4, 94, 16, 6)
    p.add(sdf, "iron_plate", (0.22, 0.21, 0.21), 0, 2, 64)
    p.height = np.where(sdf < 0, 4 - 4 * np.clip(-sdf / 4, 0, 1), 4)
    save("track", p.light(soft=0))
    p = Piece(96, 20, 16)
    p.add(p.rect(2, 4, 94, 16, 6), "copper_plate", (0.42, 0.40, 0.38), 7, 6, 64, shine=0.7, rough=0.6)
    save("track_full", p.light(soft=0))
    for name, power, tint in (("knob", 1.0, BRASS), ("knob_hover", 1.35, tuple(v * 1.2 for v in BRASS))):
        p = Piece(48, 48, 0)
        a = np.arctan2(p.y - 23, p.x - 23)
        r = np.hypot(p.x - 23, p.y - 23)
        cog = r - (17.5 + 3.2 * np.clip(np.cos(a * 8) * 2.5, -1, 1))
        p.add(cog, "brass", tint, 7, 4, 96, shine=0.8, rough=0.7)
        p.height -= np.clip((11 - r) / 2, 0, 1) * 3
        p.rivet(23, 23, 5.5, "iron_plate", IRON, z=6)
        save(name, p.light(power=power, soft=2.5))
    for name, tint in (("bar", OAK), ("bar_hover", tuple(v * 1.4 for v in OAK))):
        p = Piece(24, 96, 10)
        p.c = 10
        p.add(p.rect(3, 2, 21, 94, 5), "oak_beam", tint, 7, 6, 76, turn=True)
        save(name, p.light(soft=0))
    # A key on the list of controls.
    w, h = 24 * 2 + 32, 56
    p = Piece(w, h, 24)
    p.add(p.rect(3, 3, w - 3, h - 4, 9), "iron_plate", (0.42, 0.40, 0.39), 7, 6, 128, shine=0.3)
    p.level(7).add(p.rect(9, 7, w - 9, h - 13, 6), "leather", (1.05, 0.95, 0.85), 2, 3, 128, rough=0.5)
    save("key", p.light(soft=2))


def hearts():
    """Full ones are domed red enamel. Lost ones are an empty iron rim with a crack."""
    s = 68
    for full in (True, False):
        p = Piece(s, s, 0)
        t = np.linspace(0, 2 * np.pi, 200)
        pts = [(s / 2 + 1.75 * 16 * np.sin(a) ** 3 * 0.98, s / 2 - 3 - 1.75 * (13 * np.cos(a) - 5 * np.cos(2 * a) - 2 * np.cos(3 * a) - np.cos(4 * a)) * 0.95) for a in t]
        big = Image.new("L", (s * 4, s * 4))
        ImageDraw.Draw(big).polygon([(x * 4, y * 4) for x, y in pts], fill=255)
        m = np.asarray(big) > 127
        d = (nd.distance_transform_edt(~m) - nd.distance_transform_edt(m))[2::4, 2::4] / 4
        d = d.astype(np.float32)
        if full:
            p.add(d + 3, "leather", (2.3, 0.28, 0.6), 11, 13, 64, rough=0.35, shine=0.7)
        else:
            p.add(d + 3, "leather", (0.25, 0.3, 0.5), 0, 2, 64)
            zig = p.x - s / 2 + np.abs((p.y % 16) - 8) * 1.4 - 5
            p.add(np.maximum(d + 4, np.abs(zig) - 1.6), "iron_plate", IRON, 2, 2, 64)
        p.level(1).add(np.maximum(d, -(d + 5)), "iron_plate", IRON, 6, 2.5, 64, shine=0.6)
        save("heart" if full else "heart_lost", p.light(soft=2.5))


def letters(p, words, font, size, cx, cy, spread=0):
    """Signed distance to some words."""
    k = 3
    f = ImageFont.truetype(str(font), size * k)
    big = Image.new("L", (p.w * k, p.h * k))
    d = ImageDraw.Draw(big)
    wide = sum(d.textlength(c, font=f) + spread * k for c in words) - spread * k
    x = cx * k - wide / 2
    rng = np.random.default_rng(12)
    for c in words:  # Each one nailed on by a goblin, so none sits quite straight.
        one = Image.new("L", big.size)
        ImageDraw.Draw(one).text((x, cy * k + rng.uniform(-2.2, 2.2) * k), c, font=f, fill=255, anchor="lm")
        if spread:
            one = one.rotate(rng.uniform(-2.4, 2.4), Image.BICUBIC, center=(x + size * k / 3, cy * k))
        big.paste(255, mask=one)
        x += d.textlength(c, font=f) + spread * k
    m = np.asarray(big) > 127
    s = nd.distance_transform_edt(~m) - nd.distance_transform_edt(m)
    return (s[k // 2::k, k // 2::k] / k).astype(np.float32)


def chain(p, x, y0, y1):
    """Links seen in turn from the front and from the side."""
    for i, y in enumerate(np.arange(y0, y1, 19)):
        if i % 2:
            p.level(6).add(p.rect(x - 3.5, y - 5, x + 3.5, y + 23, 3.5), "iron_plate", IRON, 6, 3.5, 128, shine=0.7)
        else:
            ring = np.abs(p.rect(x - 7, y, x + 7, y + 18, 7)) - 3
            p.level(3).add(ring, "iron_plate", IRON, 6, 3, 128, shine=0.7)


def logo():
    """The sign over the main menu: forged letters on old boards, hung from chains."""
    w, h = 1000, 430
    p = Piece(w, h, 0, 3)
    for x in (120, w - 120):
        chain(p, x, -8, 92)
    boards = [(78, 158, 22, w - 30), (158, 240, 34, w - 14), (240, 318, 16, w - 40)]
    for i, (y0, y1, x0, x1) in enumerate(boards):
        jag = np.random.default_rng(20 + i).normal(0, 1, h)
        jag = nd.gaussian_filter(jag, 1.2)[:, None] * 7
        lean = (p.x - w / 2) * (0.006, -0.004, 0.003)[i]
        sdf = np.maximum(np.maximum(y0 + 2 - p.y + lean, p.y - lean - y1 + 2), np.maximum(x0 - p.x + jag, p.x - x1 + jag))
        sdf = sdf + p.wobble(p.x, w, 1.6, 100 + i)
        p.level(0).add(sdf, "oak_beam", tuple(v * (0.60, 0.68, 0.56)[i] for v in OAK), 12, 9, 520, shift=(i * 170, i * 190), rough=1.25)
    for x in (120, w - 120):
        p.level(11).add(p.rect(x - 24, 84, x + 24, 312, 5, 0.8, 7), "iron_plate", tuple(v * 0.8 for v in IRON), 5, 3, 420, shine=0.5, rough=1.3)
        for y in (104, 142, 200, 256, 294):
            p.rivet(x, y, 8, z=15)
    d = letters(p, "GOBLIN WORKS", HERE / "new_rocker.ttf", 124, w / 2, 198, 2)
    p.level(10).add(d - 7, "iron_plate", (0.20, 0.18, 0.17), 5, 4, 420, shine=0.3)
    p.level(15).add(d, "brass", (0.72, 0.58, 0.58), 10, 6, 420, shine=0.9, rough=1.0)
    p.color *= (1 - 0.45 * np.clip(1 + d / 3, 0, 1) * (d < 0))[..., None]  # Dirt in the edges.
    p.stain(0.35, 6, (w, h))
    # A torn red cloth nailed under it, as on the goblins' banners.
    tear = np.random.default_rng(31).normal(0, 1, w)
    tear = nd.gaussian_filter(tear, 5) * 34 + nd.gaussian_filter(np.random.default_rng(32).normal(0, 1, w), 1.5) * 5
    cloth = np.maximum(np.maximum(296 - p.y, p.y - 394 + tear[None, :]), np.abs(p.x - w / 2) - 236 + np.sin(p.y / 9) * 3)
    p.level(13).add(cloth, "canvas", (0.25, 0.045, 0.036), 4, 3, 420, rough=0.6)
    fold = 4.0 * np.sin(p.x / 27 + np.sin(p.y / 40)) * np.clip((p.y - 300) / 60, 0, 1)
    p.height += fold * (cloth < 0)
    d = letters(p, "GREED BELOW", GAME / "ui/almendra_bold.ttf", 62, w / 2, 340)
    ink = np.clip(0.5 - d, 0, 1)[..., None] * 0.9
    p.color = p.color * (1 - ink) + np.array([0.50, 0.42, 0.29]) * (0.6 + 1.6 * p.color[..., :1]) * ink
    for x in (w / 2 - 214, w / 2 + 214, w / 2):
        p.rivet(x, 308, 7, z=18)
    save("logo", p.light(soft=7, shadow=(4, 9), power=1.05))


def links():
    """A piece of chain that repeats downward, and the pointer over the slot in use."""
    p = Piece(24, 76, 0)
    chain(p, 12, -38, 114)
    save("chain", p.light(soft=0))
    p = Piece(44, 30, 0)
    sdf = np.maximum(np.maximum(4 - p.y, (p.y - 25) * 0.72 + np.abs(p.x - 22) * 0.72), np.abs(p.x - 22) - 18)
    p.add(sdf, "brass", tuple(v * 1.15 for v in BRASS), 7, 5, 96, shine=0.8)
    p.rivet(22, 11, 4, z=6)
    save("pointer", p.light(soft=2))


def cog():
    """The goblins' mark, for headings and the corner of the screen."""
    p = Piece(64, 64, 0)
    a, r = np.arctan2(p.y - 31, p.x - 31), np.hypot(p.x - 31, p.y - 31)
    body = r - (22 + 4.5 * np.clip(np.cos(a * 9) * 2.5, -1, 1))
    hub = np.maximum(7 - r, -99)
    gaps = np.maximum(np.abs(r - 13) - 3.6, 3.0 - np.abs(np.sin(a * 2)) * r)
    p.add(np.maximum(np.maximum(body, hub), -gaps), "brass", BRASS, 6, 3, 96, shine=0.8)
    save("cog", p.light(soft=2.5))


HIDE = (0.62, 0.66, 0.74)  # Takes the orange out of the leather, so it reads as old saddle hide.


def stitch(p, box, period=32, long=19, wide=2.3, tint=(0.62, 0.56, 0.47)):
    """Saddle stitches of waxed thread along a box, in step with the part that repeats."""
    x0, y0, x1, y1 = box
    for along, across, a0, a1, lines in ((p.x, p.y, x0, x1, (y0, y1)), (p.y, p.x, y0, y1, (x0, x1))):
        t = (along - p.c) % period - period / 2
        for line in lines:
            sdf = np.hypot(np.maximum(np.abs(t) - long / 2 + wide, 0), across - line - t * 0.05) - wide
            sdf = np.maximum(sdf, np.maximum(a0 + 4 - along, along - a1 + 4))
            hole = np.hypot(np.abs(t) - period / 2, across - line) - 2.4
            hole = np.maximum(hole, np.maximum(a0 - along, along - a1))
            p.color *= (1 - 0.8 * np.clip(1 - hole, 0, 1))[..., None]
            p.height -= 1.5 * np.clip(1 - hole, 0, 1)
            z = getattr(p, "_level", 0.0)
            p.level(z + 1.0).add(sdf, "canvas", tint, 2.2, 2, 64, dome=True, rough=0.3)
            p.level(z)


def satchel():
    """The goblin's bag, opened out: the back of every big menu. Dark hide that leaves text easy to read."""
    w = h = 96 * 2 + 256
    p = Piece(w, h, 96, 2)
    p.add(p.rect(8, 8, w - 8, h - 12, 26, 1.6, 101), "leather", tuple(v * 1.05 for v in HIDE), 12, 11, 256, rough=1.2, shine=0.25)
    well = p.rect(40, 40, w - 40, h - 44, 14, 1.0, 102)
    p.height -= 7 * np.clip(-well / 7, 0, 1)
    inner = np.clip(0.5 - well, 0, 1)[..., None]
    p.color *= 1 - inner * (1 - np.array([0.33, 0.35, 0.38]))
    p.stain(0.10, 15)
    p.level(11.5)
    stitch(p, (27, 27, w - 27, h - 31))
    for fx in (0, 1):
        for fy in (0, 1):
            cx, cy = (p.x if not fx else w - p.x), (p.y if not fy else h - 4 - p.y)
            guard = np.maximum(np.maximum(5 - cx, 5 - cy), (cx + cy - 92) * 0.707)
            guard = np.maximum(guard, np.where((cx < 30) & (cy < 30), np.hypot(30 - cx, 30 - cy) - 25, -99))
            p.level(13).add(guard, "brass", tuple(v * 0.9 for v in BRASS), 4, 3.5, 256, shine=0.7, rough=1.1, shift=(fx * 70, fy * 90))
            p.groove((cx + cy - 76) * 0.707, 1.6, 1.4)
            for a, b in ((22, 22), (60, 17), (17, 60)):
                p.rivet(a if not fx else w - a, b if not fy else h - 4 - b, 4.6, "brass", tuple(v * 1.15 for v in BRASS), z=16)
    save("satchel", p.light(soft=6, shadow=(2, 6)))


def pockets():
    """Where one thing is kept. Pointed at, its rim lifts. Chosen, it gets a brass rim as well as light."""
    for name, floor, rim, band in (("pocket", 0.20, 0.50, None), ("pocket_hover", 0.30, 0.95, None), ("pocket_on", 0.34, 0.8, BRASS), ("pocket_empty", 0.15, 0.27, None)):
        w, h, c = 40 * 2 + 96, 40 * 2 + 96, 40
        p = Piece(w, h, c, 6)
        p.add(p.rect(4, 4, w - 4, h - 6, 15, 0.8, 111), "leather", tuple(v * rim for v in HIDE), 7, 7, 96, rough=1.0, shine=0.2)
        edge = 17
        well = p.rect(edge, edge, w - edge, h - edge - 2, 9, 0.6, 112)
        p.height = np.where(well < 0, p.height - 8 * np.clip(-well / 6, 0, 1), p.height)
        inner = np.clip(0.5 - well, 0, 1)[..., None]
        p.color *= 1 - inner * (1 - np.array([1.0, 1.02, 1.06]) * floor / rim * 1.15)
        if band:
            ring = np.maximum(p.rect(3, 3, w - 3, h - 5, 15, 0.5, 113), -p.rect(14, 14, w - 14, h - 16, 9, 0.5, 114))
            p.level(6).add(ring, "brass", tuple(v * 1.1 for v in band), 5, 4, 96, shine=0.8)
        else:
            p.level(6)
            stitch(p, (11, 11, w - 11, h - 13), 16, 9, 1.35, tuple(v * (0.16 + rim * 0.5) for v in (0.62, 0.56, 0.47)))
        save(name, p.light(soft=2, opacity=np.where(well > 0, 1.0, 0.94)))


def tabs():
    """Leather tongues along the top of the bag. The open page's is lit, stands taller and is held by brass."""
    for name, tint, power in (("tab", 0.36, 0.9), ("tab_hover", 0.62, 1.05), ("tab_on", 0.92, 1.1)):
        w, h, c = 48 * 2 + 96, 96, 48
        p = Piece(w, h, c, 7)
        top = 4 if name == "tab_on" else 12
        p.add(p.rect(5, top, w - 5, h + 40, 20, 0.8, 121), "leather", tuple(v * tint for v in HIDE), 9, 8, 96, rough=1.1, shine=0.25)
        p.level(8)
        stitch(p, (17, top + 12, w - 17, h + 60), 16, 9, 1.5)
        if name == "tab_on":
            for x in (34, w - 34):
                p.rivet(x, top + 27, 6.5, "brass", tuple(v * 1.2 for v in BRASS), z=9)
        save(name, p.light(power=power, soft=3))


def sheet():
    """The page that says more about the thing chosen: waxed canvas sewn onto the hide."""
    w = h = 56 * 2 + 256
    p = Piece(w, h, 56, 9)
    edge = p.rect(8, 8, w - 8, h - 10, 8, 1.8, 131)
    p.add(edge, "canvas", (0.150, 0.128, 0.108), 5, 4, 256, rough=0.55)
    p.stain(0.07, 12)
    p.color *= (1 - 0.45 * np.clip(1 + edge / 40, 0, 1) ** 2)[..., None]
    p.level(4)
    stitch(p, (22, 22, w - 22, h - 24), 32, 18, 1.9, (0.42, 0.33, 0.24))
    save("sheet", p.light(soft=4, shadow=(2, 4), power=0.92))


def chip():
    """One ingredient. Short of it, the chip is torn red cloth, and its text says so too."""
    for name, tint in (("chip", (0.115, 0.095, 0.078)), ("chip_short", (0.20, 0.055, 0.042))):
        w = h = 20 * 2 + 64
        p = Piece(w, h, 20, 10)
        p.add(p.rect(3, 3, w - 3, h - 5, 9, 0.9, 141), "canvas", tint, 3, 3, 64, rough=0.45)
        save(name, p.light(soft=2))


def glow():
    """Lamplight on the bottom of a pocket, so dark goods stand clear of it."""
    y, x = np.mgrid[0:128, 0:128].astype(np.float32) + 0.5
    r = np.hypot(x - 64, (y - 66) * 1.08) / 62
    a = np.clip(1 - r, 0, 1) ** 1.6 * 0.42
    save("glow", np.dstack([np.full_like(a, 0.93), np.full_like(a, 0.70), np.full_like(a, 0.42), a]))


def lock():
    """On parts whose kit is not unlocked yet."""
    p = Piece(44, 52, 0)
    p.add(np.abs(p.rect(12, 5, 32, 40, 10)) - 2.6, "iron_plate", tuple(v * 1.3 for v in IRON), 5, 3, 64, shine=0.7)
    p.level(5).add(p.rect(6, 22, 38, 47, 5), "brass", BRASS, 6, 4, 96, shine=0.8)
    hole = np.minimum(p.disc(22, 32, 3.6), p.rect(20.6, 32, 23.4, 41, 1))
    p.groove(np.maximum(hole, 0), 1.5, 3)
    save("lock", p.light(soft=2))


def tab_pictures():
    """For the two tabs that have no model of their own in the game to show."""
    p = Piece(64, 64, 0)
    p.add(p.rect(13, 9, 55, 55, 3), "canvas", (0.62, 0.55, 0.44), 5, 3, 64)
    for y in (48, 51):
        p.groove(np.maximum(np.abs(p.y - y) - 0.2, 14 - p.x), 1.0, 1.0)
    p.level(5).add(p.rect(9, 7, 53, 46, 4), "leather", (0.95, 0.42, 0.34), 6, 4, 96, rough=1.1, shine=0.3)
    p.level(10).add(p.rect(9, 7, 18, 56, 4), "leather", (0.70, 0.32, 0.26), 4, 4, 96)
    p.level(12).add(np.maximum(np.abs(p.disc(35, 27, 8)) - 2.2, -99), "brass", BRASS, 3, 2, 96, shine=0.8)
    save("book", p.light(soft=2))
    p = Piece(64, 64, 0)
    for x, y in ((32, 17), (16, 42), (32, 42), (48, 42)):
        p.level(0).add(p.rect(x - 8, y - 10, x + 8, y + 9, 4), "iron_plate", (0.55, 0.52, 0.5), 8, 4, 96, shine=0.4)
        p.level(7).add(p.rect(x - 5.5, y - 8, x + 5.5, y + 4, 3), "canvas", (0.66, 0.56, 0.42), 2, 2, 64, rough=0.3)
    save("keys", p.light(soft=2))


ALL = {"satchel": satchel, "pocket": pockets, "tab": tabs, "sheet": sheet, "chip": chip, "glow": glow, "lock": lock, "book": tab_pictures,
       "button": buttons, "tag": tag, "slot": slot, "row": row, "paper": paper, "controls": controls, "heart": hearts, "logo": logo, "links": links, "cog": cog}
if __name__ == "__main__":
    for title, make in ALL.items():
        if len(sys.argv) < 2 or title.startswith(sys.argv[1]):
            make()
