"""Turns Meshy's grumpy goblin into game/art/models/goblin_grumpy.glb and its recoloring masks.

    python art/goblin/make_grumpy.py <goblin.glb as Meshy made it>     (needs numpy, pillow and scipy)

The model from Meshy is art/incoming/goblin.glb in commit 44abce1. This scales it to 1.3 m, turns it to
face -Z, gives it the bones that goblin.gd moves, and brings its skin to the same green as goblin.glb.
It prints the average colors that belong in goblin_body.gd.
"""
import io
import json
import struct
import sys

import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.sparse import coo_matrix, diags

from make_masks import GAME, SIZE, load_goblin, tidy, where_on_body

TALL = 1.3
GREEN = np.array([0.206, 0.226, 0.073])  # The average skin of goblin.glb.
# Each bone's parent and where it turns, in metres on the finished goblin.
BONES = {
    "hips": (None, (0, 0.58, 0.02)), "spine": ("hips", (0, 0.68, 0.02)), "chest": ("spine", (0, 0.80, 0.03)),
    "head": ("chest", (0, 1.05, 0.04)), "nose": ("head", (0, 1.175, -0.10)),
}
for _side, _x in (("left", -1), ("right", 1)):
    BONES |= {
        _side + "_ear": ("head", (_x * 0.09, 1.165, 0.03)),
        _side + "_arm": ("chest", (_x * 0.20, 0.94, 0.05)),
        _side + "_forearm": (_side + "_arm", (_x * 0.34, 0.80, 0.04)),
        _side + "_hand": (_side + "_forearm", (_x * 0.405, 0.68, -0.03)),
        _side + "_leg": ("hips", (_x * 0.10, 0.50, 0.02)),
        _side + "_shin": (_side + "_leg", (_x * 0.155, 0.32, 0.02)),
        _side + "_foot": (_side + "_shin", (_x * 0.20, 0.13, 0.03)),
    }
NAMES = list(BONES)


def ramp(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def along(p, start, end):
    """How far along from one joint to the next each point is, in metres."""
    start, end = np.array(BONES[start][1]), np.array(BONES[end][1])
    way = (end - start) / np.linalg.norm(end - start)
    return (p - end) @ way


def weigh(p, faces):
    """How much each bone moves each point: first by where it is on the body, then softened over the surface."""
    x, y, z = p.T
    w = {name: np.zeros(len(p)) for name in NAMES}
    arm = np.where(y > 0.76, ramp(0.16, 0.25, np.abs(x)), (np.abs(x) > 0.27).astype(float)) * (y > 0.45) * (y < 1.03)
    head = ramp(1.0, 1.07, y)
    leg = (1 - ramp(0.40, 0.60, y)) * (1 - arm)
    trunk = (1 - arm) * (1 - head) * (1 - leg)
    w["chest"] += trunk * ramp(0.74, 0.86, y)
    w["hips"] += trunk * (1 - ramp(0.60, 0.72, y))
    w["spine"] += trunk - w["chest"] - w["hips"]
    nose = ramp(0.095, 0.13, -z) * (np.abs(x) < 0.04) * (y > 1.11) * (y < 1.21)
    ear = ramp(0.085, 0.125, np.abs(x)) * (y > 1.09)
    w["nose"] += head * nose
    w["head"] += head * (1 - nose) * (1 - ear)
    # The apron hangs between the legs, so its middle follows both.
    wide = np.where(y > 0.40, 0.11, 0.03)
    for side, out in (("left", -1), ("right", 1)):
        here = x * out > 0
        w[side + "_ear"] += head * ear * here
        fore = ramp(-0.045, 0.045, along(p, side + "_arm", side + "_forearm"))
        hand = ramp(-0.03, 0.03, along(p, side + "_forearm", side + "_hand"))
        w[side + "_arm"] += arm * here * (1 - fore)
        w[side + "_forearm"] += arm * here * fore * (1 - hand)
        w[side + "_hand"] += arm * here * fore * hand
        mine = leg * ramp(-wide, wide, x * out)
        shin, foot = 1 - ramp(0.27, 0.37, y), 1 - ramp(0.10, 0.17, y)
        w[side + "_leg"] += mine * (1 - shin)
        w[side + "_shin"] += mine * shin * (1 - foot)
        w[side + "_foot"] += mine * shin * foot
    table = np.stack([w[name] for name in NAMES], -1)
    # Points that sit on a seam in the texture are stored twice. Soften them as one.
    same = np.unique(p.round(5), axis=0, return_inverse=True)[1].ravel()
    count = same.max() + 1
    joined = np.zeros((count, len(NAMES)))
    np.add.at(joined, same, table)
    joined /= np.bincount(same)[:, None]
    f = same[faces]
    a, b = np.r_[f[:, 0], f[:, 1], f[:, 2]], np.r_[f[:, 1], f[:, 2], f[:, 0]]
    near = coo_matrix((np.ones(2 * len(a)), (np.r_[a, b], np.r_[b, a])), shape=(count, count)).tocsr()
    near.data[:] = 1
    near = diags(1 / np.maximum(np.asarray(near.sum(1)).ravel(), 1)) @ near
    for _ in range(4):
        joined = 0.5 * joined + 0.5 * (near @ joined)
    table = joined[same]
    top = np.argsort(-table, 1)[:, :4]
    best = np.take_along_axis(table, top, 1)
    return top.astype(np.uint8), (best / best.sum(1, keepdims=True)).astype(np.float32)


def sort_pixels(places, color):
    """Which pixels are skin, hair, leather, shirt and trousers: by where they are, then by color."""
    side, y, z = places[..., 0], places[..., 1], places[..., 2]
    x = np.abs(side)
    r, g, b = color[..., 0], color[..., 1], color[..., 2]
    light = color.max(-1)
    dull = (light - color.min(-1)) / np.maximum(light, 1e-3)
    head = (y > 1.055) | ((y > 1.0) & (g > r * 0.97) & (dull > 0.2))
    eyes = (x > 0.022) & (x < 0.062) & (np.abs(y - 1.197) < 0.011) & (z < -0.05)
    hair = head & (x < 0.1) & (light < 0.42) & (((y > 1.235) & (z > -0.085)) | ((y > 1.2) & (z > 0.02)))
    down = (x - 0.34) * 0.476 - (y - 0.80) * 0.879  # How far past the elbow, along the arm.
    hand = (x > 0.28) & (y > 0.45) & (y < 0.83) & ((down > 0.085) | ((down > 0.0) & (dull > 0.26)))
    throat = (x < 0.085) & (y > 0.92) & (z < 0.02) & (dull > 0.25) & (light > 0.33) & (g > r * 0.84)
    skin = (head & ~eyes & ~hair) | hand | throat
    rest = ~head & ~skin
    arm = (x > 0.235) & (y > 0.6)
    cloth = (light > 0.42) & (dull < 0.36)
    shirt = rest & (y > 0.72) & (cloth | arm)
    trousers = rest & (y > 0.205) & (y < 0.52) & ~((r > g * 1.22) & (dull > 0.3))
    leather = rest & ~shirt & ~trousers & (r > g * 1.12) & (light < 0.55)
    return [skin, hair, leather, shirt, trousers]


def to_linear(color):
    return np.where(color <= 0.04045, color / 12.92, ((color + 0.055) / 1.055) ** 2.4)


def to_srgb(color):
    return np.where(color <= 0.0031308, color * 12.92, 1.055 * np.maximum(color, 1e-9) ** (1 / 2.4) - 0.055)


def main(source, out=GAME / "art/models/goblin_grumpy.glb"):
    data = open(source, "rb").read()
    length = struct.unpack("<I", data[12:16])[0]
    doc, binary = json.loads(data[20:20 + length]), data[28 + length:]
    blobs = [binary[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]] for v in doc["bufferViews"]]
    attributes = doc["meshes"][0]["primitives"][0]["attributes"]

    def turned(name, wide, scale=1.0):
        view = doc["accessors"][attributes[name]]["bufferView"]
        values = np.frombuffer(blobs[view], np.float32).reshape(-1, wide).copy()
        values[:, :3] *= np.array([-scale, scale, -scale])
        return view, values

    view, p = turned("POSITION", 3)
    scale = TALL / np.ptp(p[:, 1])
    p = p * scale
    p[:, 1] -= p[:, 1].min()
    p[:, 0] -= (p[:, 0].min() + p[:, 0].max()) / 2
    blobs[view] = p.astype(np.float32).tobytes()
    spot = doc["accessors"][attributes["POSITION"]]
    spot["min"], spot["max"] = p.min(0).tolist(), p.max(0).tolist()
    for name, wide in (("NORMAL", 3), ("TANGENT", 4)):
        view, values = turned(name, wide)
        blobs[view] = values.tobytes()

    faces = np.frombuffer(blobs[doc["accessors"][doc["meshes"][0]["primitives"][0]["indices"]]["bufferView"]], np.uint32).reshape(-1, 3)
    joints, weights = weigh(p, faces)
    binds = np.tile(np.eye(4, dtype=np.float32), (len(NAMES), 1, 1))
    for i, name in enumerate(NAMES):
        binds[i, 3, :3] = -np.array(BONES[name][1])  # Columns first, so the last row holds the move.

    def add(values, component, kind):
        blobs.append(values.tobytes())
        doc["bufferViews"].append({"buffer": 0})
        doc["accessors"].append({"bufferView": len(blobs) - 1, "componentType": component, "count": len(values), "type": kind})
        return len(doc["accessors"]) - 1

    attributes["JOINTS_0"], attributes["WEIGHTS_0"] = add(joints, 5121, "VEC4"), add(weights, 5126, "VEC4")
    nodes = [{"name": "goblin", "children": [1, 2]}, {"name": "body", "mesh": 0, "skin": 0}]
    for name in NAMES:
        parent, at = BONES[name]
        base = BONES[parent][1] if parent else (0, 0, 0)
        node = {"name": name, "translation": [round(a - b, 5) for a, b in zip(at, base)]}
        children = [NAMES.index(n) + 2 for n in NAMES if BONES[n][0] == name]
        nodes.append(node | ({"children": children} if children else {}))
    doc["nodes"], doc["scenes"] = nodes, [{"nodes": [0]}]
    doc["skins"] = [{"joints": [i + 2 for i in range(len(NAMES))], "inverseBindMatrices": add(binds, 5126, "MAT4"), "skeleton": 2}]

    def write():
        body = b""
        for view, blob in zip(doc["bufferViews"], blobs):
            view["byteOffset"], view["byteLength"] = len(body), len(blob)
            body += blob + b"\0" * (-len(blob) % 4)
        doc["buffers"] = [{"byteLength": len(body)}]
        head = json.dumps(doc, separators=(",", ":")).encode()
        head += b" " * (-len(head) % 4)
        out.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(head) + len(body)) + struct.pack("<I4s", len(head), b"JSON") + head
                        + struct.pack("<I4s", len(body), b"BIN\0") + body)

    write()
    at, uv, faces, image = load_goblin(out)
    places, used = where_on_body(at, uv, faces)
    color = np.asarray(image.resize((SIZE, SIZE), Image.LANCZOS), np.float32) / 255
    parts = sort_pixels(places, np.stack([ndimage.gaussian_filter(color[..., i], 1.5) for i in range(3)], -1))
    masks = [tidy(part & used, used) for part in parts]
    # Repaint the grey-green skin. Keep the folds, and some of the pink in the ears and nose.
    painted = to_linear(np.asarray(image, np.float32) / 255)
    amount = np.asarray(Image.fromarray(masks[0].astype(np.float32)).resize(image.size, Image.BILINEAR))[..., None]
    average = to_linear(color)[parts[0] & used].mean(0)
    light = painted @ [0.2126, 0.7152, 0.0722] / (average @ [0.2126, 0.7152, 0.0722])
    green = GREEN * (0.55 * light[..., None] + 0.45 * painted / average)
    painted = np.clip(to_srgb(painted * (1 - amount) + green * amount), 0, 1)
    texture = doc["materials"][0]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
    file = io.BytesIO()
    Image.fromarray((painted * 255).round().astype(np.uint8)).save(file, "JPEG", quality=92)
    blobs[doc["images"][doc["textures"][texture]["source"]]["bufferView"]] = file.getvalue()
    write()

    color = to_linear(np.asarray(load_goblin(out)[3].resize((SIZE, SIZE), Image.LANCZOS), np.float32) / 255)
    for name, part in zip(["skin", "hair", "leather", "shirt", "trousers"], parts):
        part = part & used
        print(f"{name}: {part.sum() / used.sum():.0%} of the texture, average linear color {color[part].mean(0).round(3)}")
    for name, three in (("a", masks[:3]), ("b", masks[3:] + [np.zeros((SIZE, SIZE))])):
        Image.fromarray((np.stack(three, -1) * 255).round().astype(np.uint8)).save(GAME / f"art/textures/goblin_grumpy_mask_{name}.png", optimize=True)


if __name__ == "__main__":
    main(sys.argv[1])
