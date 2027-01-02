"""Lays scanned fir twigs and oak leaves out into the sprays that the game's trees are hung with.

    python3 make_sprays.py <folder with the downloads> ../../game/art/textures

The downloads are listed in game/art/textures/SOURCES.txt. Needs numpy and Pillow. The folder holds
fir_twig_diff.png, fir_twig_alpha.png, fir_twig_nor_gl.png, and LeafSet016's files in oak16/.
Each spray becomes <name>_color.png (outline in the alpha) and <name>_normal.png (OpenGL).
"""
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter


def scan(color, cut, normal, boxes):
    """Cuts single twigs or leaves out of a scanned sheet. All of them point up."""
    color, normal = (Image.open(p).convert("RGB") for p in (color, normal))
    cut = Image.open(cut).convert("L").resize(color.size)
    return [(color.crop(b), cut.crop(b), normal.crop(b)) for b in boxes]


class Spray:
    def __init__(self, wide, high, seed):
        self.size = (wide, high)
        self.color = Image.new("RGB", self.size)
        self.cut = Image.new("L", self.size)
        self.normal = Image.new("RGB", self.size, (128, 128, 255))
        self.luck = random.Random(seed)

    def lay(self, piece, root, angle, long, light=1.0, tilt=0.0, shadow=0.45):
        """Lays one piece with its foot at root, pointing along angle (radians, 0 is right, y down)."""
        color, cut, normal = piece
        k = long / color.height
        size = (max(2, round(color.width * k)), max(2, round(long)))
        turn = -math.degrees(angle) - 90.0
        mid = (root[0] + math.cos(angle) * long / 2, root[1] + math.sin(angle) * long / 2)
        color, cut, normal = (i.resize(size, Image.LANCZOS) for i in (color, cut, normal))
        color, cut = (i.rotate(turn, Image.BICUBIC, expand=True) for i in (color, cut))
        normal = normal.rotate(turn, Image.BICUBIC, expand=True, fillcolor=(128, 128, 255))
        # Turning the picture turns the directions in it, too.
        n = np.asarray(normal, np.float32) / 127.5 - 1.0
        c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
        x, y = n[..., 0] * c - n[..., 1] * s, n[..., 0] * s + n[..., 1] * c
        lean = self.luck.uniform(0, math.tau)
        x, y = x + math.cos(lean) * tilt, y + math.sin(lean) * tilt
        n = np.stack([x, y, n[..., 2]], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True) + 1e-6
        normal = Image.fromarray(((n + 1.0) * 127.5).clip(0, 255).astype(np.uint8))
        warm = self.luck.uniform(-0.06, 0.06)
        tint = np.array([light * (1 + warm), light, light * (1 - warm)], np.float32)
        color = Image.fromarray((np.asarray(color, np.float32) * tint).clip(0, 255).astype(np.uint8))
        at = (round(mid[0] - color.width / 2), round(mid[1] - color.height / 2))
        # What lies on top keeps the light from what lies below.
        shade = Image.new("L", self.size)
        shade.paste(cut, (at[0] + 3, at[1] + 5))
        shade = shade.filter(ImageFilter.GaussianBlur(7)).point(lambda v: int(255 - v * shadow))
        self.color = ImageChops.multiply(self.color, Image.merge("RGB", [shade] * 3))
        self.color.paste(color, at, cut)
        self.normal.paste(normal, at, cut)
        over = Image.new("L", self.size)
        over.paste(cut, at)
        self.cut = ImageChops.lighter(self.cut, over)

    def stem(self, points, wide, tone):
        """A tapering twig through the points."""
        draws = [ImageDraw.Draw(i) for i in (self.color, self.cut, self.normal)]
        steps = max(2, int(math.dist(points[0], points[-1]) / 3))
        for i in range(steps):
            f = i / (steps - 1) * (len(points) - 1)
            a, b = points[int(f)], points[min(int(f) + 1, len(points) - 1)]
            x, y = (a[k] + (b[k] - a[k]) * (f - int(f)) for k in (0, 1))
            r = wide * (1 - 0.75 * i / steps) / 2
            for draw, ink in zip(draws, (tone, 255, (128, 150, 235))):
                draw.ellipse((x - r, y - r, x + r, y + r), fill=ink)

    def save(self, folder, name):
        # Spread the color past the outline, so that far-off pixels do not mix in black.
        color, seen = self.color, self.cut.point(lambda v: 255 if v > 100 else 0)
        out = Image.composite(color, Image.new("RGB", self.size), seen)
        for radius in (2, 4, 8, 16, 32, 64, 128, 256):
            c = np.asarray(out.filter(ImageFilter.BoxBlur(radius)), np.float32)
            w = np.asarray(seen.filter(ImageFilter.BoxBlur(radius)), np.float32)[..., None] / 255
            near = Image.fromarray((c / np.maximum(w, 1e-3)).clip(0, 255).astype(np.uint8))
            good = Image.fromarray(((w[..., 0] > 0.02) * 255).astype(np.uint8))
            add = ImageChops.subtract(good, seen)
            out.paste(near, (0, 0), add)
            seen = ImageChops.lighter(seen, good)
        out.putalpha(self.cut)
        out.save(folder / f"{name}_color.png", optimize=True)
        self.normal.save(folder / f"{name}_normal.png", optimize=True)


def pine(sheet):
    """One bough, seen from above: the stem runs from the left edge to the tip at the right."""
    s = Spray(1024, 512, 11)
    r = s.luck
    full, sparse, single = [sheet[3], sheet[4]], [sheet[0], sheet[2]], sheet[1]
    s.stem([(0, 256), (500, 250), (960, 258)], 15, (58, 46, 36))
    sides = []
    for i in range(15):
        t = 0.05 + i / 15 * 0.86
        sides.append((t, -1 if i % 2 else 1))
        if i > 1:
            sides.append((t + 0.025, 1 if i % 2 else -1))
    for t, side in sides:  # From the trunk outward, so that the young tips lie on top.
        root = (t * 960, 254)
        reach = (232 if t > 0.14 else 150) * (1 - t) ** 0.62 + 26
        angle = side * r.uniform(0.80, 1.05) * (1 - 0.35 * t)
        end = (root[0] + math.cos(angle) * reach, root[1] + math.sin(angle) * reach)
        s.stem([root, end], 7, (62, 50, 38))
        light = 0.70 + 0.42 * t
        for f in (0.1, 0.42, 0.7):
            long = reach * (0.62 if f < 0.6 else 0.5) + 26
            at = (root[0] + (end[0] - root[0]) * f, root[1] + (end[1] - root[1]) * f)
            s.lay(r.choice(full if f < 0.5 else full + sparse), at, angle + r.uniform(-0.3, 0.3), long, (light + f * 0.28) * r.uniform(0.88, 1.12), 0.18)
    for x, a in ((800, 0.25), (800, -0.28), (850, 0.0)):
        s.lay(r.choice(full), (x, 256), a, 168, 1.18, 0.15)
    return s


def oak(sheet):
    """A spray of leaves about a metre across, on twigs that fork from the middle."""
    s = Spray(1024, 1024, 23)
    r = s.luck
    spots = []
    for i in range(9):
        a = i / 9 * math.tau + r.uniform(-0.25, 0.25)
        long = r.uniform(250, 400)
        bend = a + r.uniform(-0.5, 0.5)
        mid = (512 + math.cos(a) * long * 0.5, 512 + math.sin(a) * long * 0.5)
        end = (mid[0] + math.cos(bend) * long * 0.5, mid[1] + math.sin(bend) * long * 0.5)
        s.stem([(512, 512), mid, end], 11, (66, 54, 40))
        for f in (0.25, 0.42, 0.56, 0.7, 0.82, 0.92, 1.0, 1.0):
            a0, b0, g = ((512, 512), mid, f * 2) if f < 0.5 else (mid, end, f * 2 - 1)
            at = (a0[0] + (b0[0] - a0[0]) * g, a0[1] + (b0[1] - a0[1]) * g)
            spots.append((r.random() + f * 0.6, f, at, bend))
    for depth, f, at, bend in sorted(spots):
        for _ in range(2):
            turn = bend + r.choice((-1, 1)) * r.uniform(0.1, 1.25)
            s.lay(r.choice(sheet), at, turn, r.uniform(84, 128), (0.55 + 0.33 * min(depth, 1.5)) * r.uniform(0.85, 1.12), 0.42, 0.55)
    return s


def main():
    src, out = Path(sys.argv[1]), Path(sys.argv[2])
    fir = scan(src / "fir_twig_diff.png", src / "fir_twig_alpha.png", src / "fir_twig_nor_gl.png",
               [(385, 85, 885, 650), (1085, 190, 1218, 470), (1330, 85, 1932, 765), (620, 815, 1300, 1600), (1300, 905, 1965, 1712)])
    leaf = src / "oak16" / "LeafSet016_2K-JPG"
    k = 2048 / 395
    leaves = [tuple(round(v * k) for v in b) for b in
              ((14, 10, 108, 181), (130, 14, 236, 169), (257, 20, 372, 169), (10, 218, 128, 374), (148, 222, 250, 371), (268, 220, 365, 374))]
    oaks = scan(f"{leaf}_Color.jpg", f"{leaf}_Opacity.jpg", f"{leaf}_NormalGL.jpg", leaves)
    pine(fir).save(out, "pine_spray")
    oak(oaks).save(out, "oak_spray")


main()
