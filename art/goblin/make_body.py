"""Turns a plain goblin from Meshy into a body the game can use: its model and its recoloring masks.

    python art/goblin/make_body.py <body> <the .glb as Meshy made it>     (needs numpy, pillow and scipy)

<body> is grumpy, scout or tinker. It scales the model to 1.3 m, turns it to face -Z, gives it the bones that
goblin.gd moves, and brings its skin to the same green as goblin.glb. It prints the average colors that belong
in goblin_body.gd. To add a body, measure the model and describe it in BODIES. The grumpy goblin from Meshy is
art/incoming/goblin.glb in commit 44abce1.
"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.sparse import coo_matrix, diags

from make_masks import GAME, SIZE, load_goblin, tidy, where_on_body
from meshy_file import MeshyFile

TALL = 1.3
GREEN = np.array([0.206, 0.226, 0.073])  # The average skin of goblin.glb.
NAMES = ["hips", "spine", "chest", "head", "nose"] + [side + part for side in ("left", "right")
         for part in ("_ear", "_arm", "_forearm", "_hand", "_leg", "_shin", "_foot")]
PARENTS = {"hips": None, "spine": "hips", "chest": "spine", "head": "chest", "nose": "head", "ear": "head", "arm": "chest",
           "forearm": "arm", "hand": "forearm", "leg": "hips", "shin": "leg", "foot": "shin"}


def ramp(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


# --- Which points belong to the arms, and which hang from the head. x is the distance from the middle.

def grumpy_arm(x, y, light):
    return np.where(y > 0.76, ramp(0.16, 0.25, x), (x > 0.27).astype(float)) * (y > 0.45) * (y < 1.03)


def scout_arm(x, y, light):
    return np.where(y > 0.80, ramp(0.085, 0.125, x), (x > np.where(y > 0.62, 0.112, 0.14)).astype(float)) * (y > 0.36) * (y < 1.0)


def tinker_arm(x, y, light):
    sleeve = ramp(0.20, 0.27, x) * (light > 0.42)  # The dark apron lies right against the sleeves.
    return np.where(y > 0.60, sleeve, (x > 0.335).astype(float)) * (y > 0.28) * (y < 1.03)


def upright_head(low, high):
    return lambda y, z: ramp(low, high, y)


def tinker_head(y, z):
    return np.maximum(ramp(1.03, 1.09, y), ramp(0.11, 0.135, -z) * (y > 0.945))  # His chin hangs over his collar.


# --- Which pixels are skin, hair, leather, shirt and trousers.

def parts_of(color):
    r, g, b = color[..., 0], color[..., 1], color[..., 2]
    light = color.max(-1)
    return r, g, b, light, (light - color.min(-1)) / np.maximum(light, 1e-3)  # The last is 0 for grey and 1 for vivid.


def grumpy_pixels(x, y, z, color):
    r, g, b, light, dull = parts_of(color)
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


def scout_pixels(x, y, z, color):
    r, g, b, light, dull = parts_of(color)
    head = y > 1.03
    eyes = head & ((x - 0.038) ** 2 + (y - 1.172) ** 2 < 0.026 ** 2) & (z < -0.01)
    hair = head & ~eyes & (y > 1.10) & (dull < 0.42) & (light < 0.5)
    vivid = (dull > 0.5) & (light > 0.3)
    arm = scout_arm(x, y, light) > 0.5
    waist = (y > 0.685) & (y < 0.75) & vivid  # The rope.
    rope = ~arm & (y > 0.5) & (y < 0.75) & (z < 0) & (dull > 0.42) & (r > g * 1.15)
    skin = (head & ~eyes & ~hair) | (arm & (dull > 0.35)) | (vivid & ~waist & ~rope & ((y > 0.84) | (y < 0.31)))
    rest = ~head & ~skin & ~arm & ~waist & ~rope
    shirt = rest & (y > 0.73) & (x < 0.085) & (z < 0.03) & ((light > 0.44) | ((light > 0.36) & (x < 0.03)))
    trousers = rest & (y > 0.29) & (y < 0.725) & ~shirt
    leather = rest & ~shirt & ~trousers & (light < 0.5)
    return [skin, hair, leather, shirt, trousers]


def tinker_pixels(x, y, z, color):
    r, g, b, light, dull = parts_of(color)
    vivid = (dull > 0.42) & (light > 0.34)
    head = (y > 1.09) | ((y > 0.94) & ((z < -0.12) | vivid))
    eyes = head & (((x - 0.06) / 0.034) ** 2 + ((y - 1.15) / 0.024) ** 2 < 1) & (z < -0.05)
    hair = head & ~eyes & (y > 1.08) & (dull < 0.36)
    cloth = (light > 0.55) & (dull < 0.3)
    skin = (head & ~eyes & ~hair & ~cloth) | ((x > 0.33) & (y < 0.78) & (y > 0.28) & vivid)
    rest = ~head & ~skin
    shirt = (rest | head) & ~hair & ~skin & ~eyes & (y > 0.6) & (light > 0.42) & (dull < 0.35) & ((y < 1.1) | (z > 0.1))
    trousers = rest & (y > 0.225) & (y < 0.50) & (x < 0.32) & ((light > 0.26) & (dull < 0.33))
    leather = rest & ~shirt & ~trousers & (light < 0.45)
    return [skin, hair, leather, shirt, trousers]


# `middle` and `right` say where each bone turns, in metres on the finished goblin. The left is a mirror of the right.
# Pairs are where one bone hands over to the next: heights, or for `ear` and `nose` distances out from the head.
# `split` is how softly the legs part above and below a height.
BODIES = {
    "grumpy": {
        "middle": {"hips": (0.58, 0.02), "spine": (0.68, 0.02), "chest": (0.80, 0.03), "head": (1.05, 0.04), "nose": (1.175, -0.10)},
        "right": {"ear": (0.09, 1.165, 0.03), "arm": (0.20, 0.94, 0.05), "forearm": (0.34, 0.80, 0.04), "hand": (0.405, 0.68, -0.03),
                  "leg": (0.10, 0.50, 0.02), "shin": (0.155, 0.32, 0.02), "foot": (0.20, 0.13, 0.03)},
        "arm": grumpy_arm, "head": upright_head(1.0, 1.07), "leg": (0.40, 0.60), "chest": (0.74, 0.86), "hips": (0.60, 0.72),
        "nose": (0.095, 0.13), "nose_box": (0.04, 1.11, 1.21), "ear": (0.085, 0.125), "ear_low": 1.09,
        "split": (0.40, 0.11, 0.03), "knee": (0.27, 0.37), "ankle": (0.10, 0.17), "pixels": grumpy_pixels,
    },
    "scout": {
        "middle": {"hips": (0.64, 0.035), "spine": (0.74, 0.035), "chest": (0.86, 0.04), "head": (1.06, 0.035), "nose": (1.14, -0.07)},
        "right": {"ear": (0.085, 1.135, 0.025), "arm": (0.112, 0.935, 0.055), "forearm": (0.155, 0.755, 0.065), "hand": (0.192, 0.56, 0.03),
                  "leg": (0.055, 0.60, 0.035), "shin": (0.088, 0.33, 0.05), "foot": (0.092, 0.12, 0.065)},
        "open": 0.27,  # His arms hang closer than the others', and goblin.gd brings all arms in by the same amount.
        "arm": scout_arm, "head": upright_head(1.0, 1.07), "leg": (0.50, 0.68), "chest": (0.80, 0.92), "hips": (0.66, 0.78),
        "nose": (0.078, 0.10), "nose_box": (0.035, 1.02, 1.165), "ear": (0.085, 0.12), "ear_low": 1.07,
        "split": (0.58, 0.05, 0.015), "knee": (0.28, 0.38), "ankle": (0.08, 0.15), "pixels": scout_pixels,
    },
    "tinker": {
        "middle": {"hips": (0.50, 0.05), "spine": (0.62, 0.05), "chest": (0.78, 0.05), "head": (1.05, 0.03), "nose": (1.11, -0.17)},
        "right": {"ear": (0.155, 1.13, 0.0), "arm": (0.27, 0.93, 0.12), "forearm": (0.40, 0.67, 0.07), "hand": (0.465, 0.53, 0.0),
                  "leg": (0.14, 0.42, 0.05), "shin": (0.19, 0.27, 0.07), "foot": (0.215, 0.13, 0.09)},
        "arm": tinker_arm, "head": tinker_head, "leg": (0.36, 0.54), "chest": (0.66, 0.84), "hips": (0.50, 0.66),
        "nose": (0.175, 0.205), "nose_box": (0.055, 0.96, 1.15), "ear": (0.155, 0.19), "ear_low": 1.05,
        "split": (0.36, 0.14, 0.03), "knee": (0.21, 0.31), "ankle": (0.09, 0.16), "pixels": tinker_pixels,
    },
}


def bones(body):
    """Each bone's parent and where it turns."""
    found = {name: (PARENTS[name], (0, *at)) for name, at in body["middle"].items()}
    for side, out in (("left", -1), ("right", 1)):
        for part, (x, y, z) in body["right"].items():
            parent = PARENTS[part]
            found[f"{side}_{part}"] = (parent if parent in found else f"{side}_{parent}", (x * out, y, z))
    return found


def weigh(body, at, p, faces, light):
    """How much each bone moves each point: first by where it is on the body, then softened over the surface."""
    x, y, z = p.T
    out = np.abs(x)

    def along(start, end):
        start, end = np.array(at[start][1]), np.array(at[end][1])
        return (p - end) @ ((end - start) / np.linalg.norm(end - start))

    w = {name: np.zeros(len(p)) for name in NAMES}
    arm = body["arm"](out, y, light)
    head = body["head"](y, z) * (1 - arm)
    leg = (1 - ramp(*body["leg"], y)) * (1 - arm)
    trunk = (1 - arm) * (1 - head) * (1 - leg)
    w["chest"] += trunk * ramp(*body["chest"], y)
    w["hips"] += trunk * (1 - ramp(*body["hips"], y))
    w["spine"] += trunk - w["chest"] - w["hips"]
    wide, low, high = body["nose_box"]
    nose = ramp(*body["nose"], -z) * (out < wide) * (y > low) * (y < high)
    ear = ramp(*body["ear"], out) * (y > body["ear_low"])
    w["nose"] += head * nose
    w["head"] += head * (1 - nose) * (1 - ear)
    # An apron hangs between the legs, so its middle follows both.
    fork, above, below = body["split"]
    soft = np.where(y > fork, above, below)
    for side, way in (("left", -1), ("right", 1)):
        here = x * way > 0
        w[side + "_ear"] += head * ear * here
        fore = ramp(-0.045, 0.045, along(side + "_arm", side + "_forearm"))
        hand = ramp(-0.03, 0.03, along(side + "_forearm", side + "_hand"))
        w[side + "_arm"] += arm * here * (1 - fore)
        w[side + "_forearm"] += arm * here * fore * (1 - hand)
        w[side + "_hand"] += arm * here * fore * hand
        mine = leg * ramp(-soft, soft, x * way)
        shin, foot = 1 - ramp(*body["knee"], y), 1 - ramp(*body["ankle"], y)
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


def open_arms(body, at, p, joints, weights):
    """Swings the arms out from the shoulders, points and bones alike."""
    turn = body.get("open", 0.0)
    for side, way in (("left", -1), ("right", 1)):
        chain = [side + part for part in ("_arm", "_forearm", "_hand")]
        amount = (weights * np.isin(joints, [NAMES.index(bone) for bone in chain])).sum(1, keepdims=True)
        pivot = np.array(at[chain[0]][1])
        c, s = np.cos(turn * way), np.sin(turn * way)
        spin = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
        p += amount * ((p - pivot) @ spin.T + pivot - p)
        for bone in chain[1:]:
            at[bone] = (at[bone][0], tuple((np.array(at[bone][1]) - pivot) @ spin.T + pivot))


def to_linear(color):
    return np.where(color <= 0.04045, color / 12.92, ((color + 0.055) / 1.055) ** 2.4)


def to_srgb(color):
    return np.where(color <= 0.0031308, color * 12.92, 1.055 * np.maximum(color, 1e-9) ** (1 / 2.4) - 0.055)


def main(name, source):
    body, out = BODIES[name], GAME / f"art/models/goblin_{name}.glb"
    at, model = bones(body), MeshyFile(source)
    p = model.points()
    scale = TALL / np.ptp(p[:, 1])
    p *= [-scale, scale, -scale]
    p -= [(p[:, 0].min() + p[:, 0].max()) / 2, p[:, 1].min(), 0]
    model.move(p, [-scale, scale, -scale])
    model.save(out)

    places_at, uv, faces, image = load_goblin(out)
    places, used = where_on_body(places_at, uv, faces)
    color = np.asarray(image.resize((SIZE, SIZE), Image.LANCZOS), np.float32) / 255
    smooth = np.stack([ndimage.gaussian_filter(color[..., i], 1.5) for i in range(3)], -1)
    spot = np.clip((uv * SIZE).astype(int), 0, SIZE - 1)
    joints, weights = weigh(body, at, p, faces, smooth.max(-1)[spot[:, 1], spot[:, 0]])
    open_arms(body, at, p, joints, weights)
    model.move(p, [1, 1, 1])

    binds = np.tile(np.eye(4, dtype=np.float32), (len(NAMES), 1, 1))
    for i, bone in enumerate(NAMES):
        binds[i, 3, :3] = -np.array(at[bone][1])  # Columns first, so the last row holds the move.
    names, doc = model.part["attributes"], model.doc
    names["JOINTS_0"], names["WEIGHTS_0"] = model.add(joints, 5121, "VEC4"), model.add(weights, 5126, "VEC4")
    nodes = [{"name": "goblin", "children": [1, 2]}, {"name": "body", "mesh": 0, "skin": 0}]
    for bone in NAMES:
        parent, here = at[bone]
        base = at[parent][1] if parent else (0, 0, 0)
        children = [NAMES.index(n) + 2 for n in NAMES if at[n][0] == bone]
        nodes.append({"name": bone, "translation": [round(a - b, 5) for a, b in zip(here, base)]} | ({"children": children} if children else {}))
    doc["nodes"], doc["scenes"], doc["scene"] = nodes, [{"nodes": [0]}], 0
    doc["skins"] = [{"joints": [i + 2 for i in range(len(NAMES))], "inverseBindMatrices": model.add(binds, 5126, "MAT4"), "skeleton": 2}]

    parts = [part & used for part in body["pixels"](np.abs(places[..., 0]), places[..., 1], places[..., 2], smooth)]
    masks = [tidy(part, used) for part in parts]
    # Repaint the skin. Keep the folds, and some of the pink in the ears and nose.
    painted = to_linear(np.asarray(image, np.float32) / 255)
    amount = np.asarray(Image.fromarray(masks[0].astype(np.float32)).resize(image.size, Image.BILINEAR))[..., None]
    average = to_linear(color)[parts[0]].mean(0)
    light = painted @ [0.2126, 0.7152, 0.0722] / (average @ [0.2126, 0.7152, 0.0722])
    green = GREEN * (0.55 * light[..., None] + 0.45 * painted / average)
    painted = np.clip(to_srgb(painted * (1 - amount) + green * amount), 0, 1)
    model.set_image(model.color_image(), Image.fromarray((painted * 255).round().astype(np.uint8)))
    model.save(out)

    color = to_linear(np.asarray(load_goblin(out)[3].resize((SIZE, SIZE), Image.LANCZOS), np.float32) / 255)
    for part_name, part in zip(["skin", "hair", "leather", "shirt", "trousers"], parts):
        print(f"{part_name}: {part.sum() / used.sum():.0%} of the texture, average linear color {color[part].mean(0).round(3)}")
    for letter, three in (("a", masks[:3]), ("b", masks[3:] + [np.zeros((SIZE, SIZE))])):
        Image.fromarray((np.stack(three, -1) * 255).round().astype(np.uint8)).save(GAME / f"art/textures/goblin_{name}_mask_{letter}.png", optimize=True)


if __name__ == "__main__":
    main(*sys.argv[1:3])
