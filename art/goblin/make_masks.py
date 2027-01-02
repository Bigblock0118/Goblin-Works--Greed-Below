"""Works out which pixels of the goblin's texture are skin, hair, shirt, trousers and leather.

Run it again if goblin.glb gets new UVs or a repainted texture:
    python art/goblin/make_masks.py        (needs numpy, pillow and scipy)

It writes game/art/textures/goblin_mask_a.png (red skin, green hair, blue leather) and
goblin_mask_b.png (red shirt, green trousers), which goblin.gdshader recolors by.
"""
import io
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

GAME = Path(__file__).resolve().parents[2] / "game"
SIZE = 1024
TYPES = {5126: np.float32, 5125: np.uint32, 5123: np.uint16}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def load_goblin(path=GAME / "art/models/goblin.glb"):
    data = path.read_bytes()
    length = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20:20 + length])
    binary = data[28 + length:]

    def read(index):
        accessor = doc["accessors"][index]
        view = doc["bufferViews"][accessor["bufferView"]]
        start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        kind, wide = TYPES[accessor["componentType"]], WIDE[accessor["type"]]
        assert view.get("byteStride", 0) in (0, np.dtype(kind).itemsize * wide), "interleaved data"
        return np.frombuffer(binary, kind, accessor["count"] * wide, start).reshape(-1, wide)

    primitive = doc["meshes"][0]["primitives"][0]
    texture = doc["materials"][primitive["material"]]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
    view = doc["bufferViews"][doc["images"][doc["textures"][texture]["source"]]["bufferView"]]
    start = view.get("byteOffset", 0)
    image = Image.open(io.BytesIO(binary[start:start + view["byteLength"]])).convert("RGB")
    names = primitive["attributes"]
    return read(names["POSITION"]), read(names["TEXCOORD_0"]), read(primitive["indices"]).reshape(-1, 3), image


def where_on_body(at, uv, faces):
    """The position on the goblin of every texture pixel, and which pixels are used."""
    places = np.zeros((SIZE, SIZE, 3), np.float32)
    used = np.zeros((SIZE, SIZE), bool)
    for face in faces:
        a, b, c = uv[face] * SIZE - 0.5
        low = np.floor(np.minimum(np.minimum(a, b), c)).astype(int)
        high = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 1
        low, high = np.clip(low, 0, SIZE), np.clip(high, 0, SIZE)
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-9 or (high <= low).any():
            continue
        x, y = np.meshgrid(np.arange(low[0], high[0]), np.arange(low[1], high[1]))
        v = ((x - a[0]) * (c[1] - a[1]) - (y - a[1]) * (c[0] - a[0])) / area
        w = ((b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0])) / area
        inside = (v >= -0.02) & (w >= -0.02) & (v + w <= 1.02)
        spot = at[face[0]] + v[..., None] * (at[face[1]] - at[face[0]]) + w[..., None] * (at[face[2]] - at[face[0]])
        places[y[inside], x[inside]] = spot[inside]
        used[y[inside], x[inside]] = True
    return places, used


def sort_pixels(places, color):
    """Splits the pixels by where they are on the body, then by color."""
    side, y, z = places[..., 0], places[..., 1], places[..., 2]
    x = np.abs(side)
    r, g, b = color[..., 0], color[..., 1], color[..., 2]
    light = color.max(-1)
    dull = (light - color.min(-1)) / np.maximum(light, 1e-3)  # 0 is grey, 1 is vivid
    green = (g > r * 1.02) & (dull > 0.28)
    cloth = (dull < 0.24) & (light > 0.42)

    nose = (z < -0.1) & (x < 0.08) & (y > 0.9)  # It hangs in front of the collar.
    head = (y > 1.02) | nose
    eyes = head & ((x - 0.07) ** 2 + (y - 1.175) ** 2 < 0.036 ** 2) & (z < -0.02) & ~green
    mouth = head & (y > 1.02) & (y < 1.1) & (z > -0.15) & (z < 0.0) & (x < 0.11) & ~green & ((dull < 0.45) | (r > g * 1.5))
    hair = head & (y > 1.06) & (z > -0.01) & (x < 0.15) & (light < 0.6) & (dull < 0.33) & ~green
    forearm = (x > 0.285) & (y > 0.33) & (y < 0.79) & ~cloth
    shin = (y > 0.243) & (y < 0.272) & (x > 0.14) & (x < 0.26)
    skin = (head & ~eyes & ~mouth & ~hair) | forearm | shin | (~head & green & (y > 0.15))
    rest = ~head & ~skin
    shirt = rest & cloth & (y > 0.62)
    trousers = rest & (y > 0.24) & (y < 0.55) & (x < 0.3) & (dull < 0.36) & (light > 0.2)
    leather = rest & ~shirt & ~trousers & (light < 0.52) & ((dull > 0.3) | (y < 0.26)) & (r >= g)
    return [skin, hair, leather, shirt, trousers]


def tidy(part, used):
    """Drops specks, softens the edge and carries the mask past the edge of each piece of the texture."""
    part = ndimage.median_filter(part.astype(np.float32), 7)
    weight = ndimage.gaussian_filter(used.astype(np.float32), 1.2)
    part = ndimage.gaussian_filter(part * used, 1.2) / np.maximum(weight, 1e-3)
    nearest = ndimage.distance_transform_edt(~used, return_distances=False, return_indices=True)
    return np.clip(part, 0, 1)[tuple(nearest)]


def main():
    at, uv, faces, image = load_goblin()
    places, used = where_on_body(at, uv, faces)
    color = np.asarray(image.resize((SIZE, SIZE), Image.LANCZOS), np.float32) / 255
    smooth = np.stack([ndimage.gaussian_filter(color[..., i], 1.5) for i in range(3)], -1)
    parts = sort_pixels(places, smooth)
    linear = np.where(color <= 0.04045, color / 12.92, ((color + 0.055) / 1.055) ** 2.4)
    for name, part in zip(["skin", "hair", "leather", "shirt", "trousers"], parts):
        part = part & used
        print(f"{name}: {part.sum() / used.sum():.0%} of the texture, average linear color {linear[part].mean(0).round(3)}")
    masks = [tidy(part, used) for part in parts] + [np.zeros((SIZE, SIZE))]
    for name, three in (("a", masks[:3]), ("b", masks[3:])):
        Image.fromarray((np.stack(three, -1) * 255).round().astype(np.uint8)).save(GAME / f"art/textures/goblin_mask_{name}.png", optimize=True)


if __name__ == "__main__":
    main()
