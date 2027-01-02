# Draws game/art/textures/water.png, which water.gdshader moves over every stream and pool. It
# repeats in both directions. Red and green are the slope of small waves, blue is a lace of foam.
# Run: python3 art/water/make_water.py   (needs numpy and Pillow)
from pathlib import Path

import numpy as np
from PIL import Image

SIZE = 512
OUT = Path(__file__).parents[2] / "game/art/textures/water.png"
luck = np.random.default_rng(7)
y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE

height = np.zeros((SIZE, SIZE))
for _ in range(220):
    far = 3.0 * (14.0 ** luck.random())
    way = luck.random() * np.pi * 2
    kx, ky = np.round(np.cos(way) * far), np.round(np.sin(way) * far * 0.8)
    if kx == 0 and ky == 0:
        continue
    height += np.sin(2 * np.pi * (kx * x + ky * y) + luck.random() * 6.3) / np.hypot(kx, ky) ** 1.25
slope_x = np.roll(height, -1, 1) - np.roll(height, 1, 1)
slope_y = np.roll(height, -1, 0) - np.roll(height, 1, 0)
most = np.percentile(np.hypot(slope_x, slope_y), 99)


def cells(count, seed):
    """Nearest and second nearest of scattered points. Their difference draws bubble walls."""
    points = np.random.default_rng(seed).random((count, 2))
    near = np.full((SIZE, SIZE), 9.0)
    after = near.copy()
    for px, py in points:
        dx = np.abs(x - px)
        dy = np.abs(y - py)
        far = np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy))
        after = np.where(far < near, near, np.minimum(after, far))
        near = np.minimum(near, far)
    return (after - near) * np.sqrt(count)


# Bend the walls, so that no line of foam is straight.
bend_x = sum(np.sin(2 * np.pi * (a * x + b * y) + c) / w for a, b, c, w in [(1, 2, 0.3, 30), (-3, 2, 2.0, 60), (5, 4, 4.1, 110), (-7, 9, 1.0, 190)])
bend_y = sum(np.sin(2 * np.pi * (a * x + b * y) + c) / w for a, b, c, w in [(2, -1, 1.3, 30), (2, 4, 5.0, 60), (-5, 4, 0.4, 110), (9, 7, 3.0, 190)])
x, y = (x + bend_x) % 1.0, (y + bend_y) % 1.0
lace = np.exp(-cells(90, 1) * 7.0) * 0.6 + np.exp(-cells(420, 2) * 6.0) * 0.4
lace *= 0.55 + 0.45 * (height - height.min()) / np.ptp(height)
lace /= np.percentile(lace, 99.5)
out = np.stack([slope_x / most * 0.5 + 0.5, slope_y / most * 0.5 + 0.5, lace], 2)
Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).save(OUT, optimize=True)
