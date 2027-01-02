"""Brings the four goblins' heads to one face style, between a lined, short-nosed face and a wide cartoon one.

    python art/goblin/one_face.py        (needs numpy, pillow and scipy, and git)

The shared rules: eyes of one size and color, a hooked nose of much the same length, green skin of one shade with
the same pores and the same warm flush on nose and ears, and folds of middling depth. Each goblin keeps its own
head shape, hair, build and expression. It always starts from the models as they were in BEFORE, so it can be
run again after a number here changes.
"""
import io
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.sparse import coo_matrix, diags
from scipy.sparse.csgraph import dijkstra

from make_masks import GAME, SIZE, load_goblin, tidy, where_on_body
from meshy_file import MeshyFile

BEFORE = "423b638"
ROOT = GAME.parent
SKIN = np.array([0.206, 0.226, 0.073])  # The average skin of every head, linear.
FLUSH = np.array([1.3, 0.9, 0.88])    # How nose tips and inner ears differ from the rest of the skin.
IRIS = np.array([0.46, 0.30, 0.04])     # Amber, linear.

# eyes: where they are (the right one; the left mirrors it about `middle`), how far they reach, and how much to size them.
# nose: its tip and root (z, y), and how much of its length to keep. hook: for a nose with a broad end, the bend (z, y) of the curve it should narrow along, and how thick
# it is half way and at the tip. round: how much to round it off. lip: the height of the mouth and how far forward it is.
# folds: how much to deepen or soften the painted creases.
HEADS = {
    "goblin": {"middle": 0.008, "eyes": (0.073, 1.176, 0.040, 0.72), "iris": 0.017, "wide": 0.075, "lip": (1.07, 0.15), "nose": ((-0.26, 0.946), (-0.10, 1.14), 0.52), 
               "hook": ((-0.172, 1.128), 0.032, 0.008), "round": 4,
               "folds": 0.6, "grin": True},
    "goblin_grumpy": {"middle": 0.0, "eyes": (0.045, 1.19, 0.018, 1.3), "iris": 0.0065, "lip": (1.115, 0.115), "nose": ((-0.154, 1.118), (-0.098, 1.20), 1.1),
                      "folds": 0.75, "smirk": True},
    "goblin_scout": {"middle": 0.0, "eyes": (0.035, 1.168, 0.027, 0.9), "iris": 0.012, "lip": (1.085, 0.09), "nose": ((-0.125, 1.03), (-0.062, 1.17), 0.86),
                     "folds": 1.45},
    "goblin_tinker": {"middle": 0.0, "eyes": (0.056, 1.153, 0.027, 1.0), "iris": 0.012, "lip": (1.045, 0.185), "nose": ((-0.28, 0.975), (-0.12, 1.155), 0.66),
                      "folds": 1.2},
}


def ramp(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def to_linear(color):
    return np.where(color <= 0.04045, color / 12.92, ((color + 0.055) / 1.055) ** 2.4)


def to_srgb(color):
    return np.where(color <= 0.0031308, color * 12.92, 1.055 * np.maximum(color, 1e-9) ** (1 / 2.4) - 0.055)


def welded(points, faces):
    """One number for each place on the surface: seams in the texture store a point twice."""
    return np.unique(points.round(5), axis=0, return_inverse=True)[1].ravel(), faces


def along_skin(points, faces, start):
    """How far each point is from `start`, walking over the surface."""
    same, _ = welded(points, faces)
    places = np.zeros((same.max() + 1, 3))
    places[same] = points
    f = same[faces]
    a, b = np.r_[f[:, 0], f[:, 1], f[:, 2]], np.r_[f[:, 1], f[:, 2], f[:, 0]]
    pairs = np.unique(np.sort(np.stack([a, b], 1), 1), axis=0)
    pairs = pairs[pairs[:, 0] != pairs[:, 1]]
    length = np.linalg.norm(places[pairs[:, 0]] - places[pairs[:, 1]], axis=1)
    graph = coo_matrix((length, (pairs[:, 0], pairs[:, 1])), shape=(len(places),) * 2).tocsr()
    return dijkstra(graph, directed=False, indices=int(same[start]))[same]


def smooth(points, faces, share, times):
    """Rounds off the part of the surface that `share` marks, without shrinking it much (Taubin)."""
    same, _ = welded(points, faces)
    count = same.max() + 1
    places = np.zeros((count, 3))
    places[same] = points
    part = np.zeros(count)
    np.maximum.at(part, same, share)
    f = same[faces]
    a, b = np.r_[f[:, 0], f[:, 1], f[:, 2], f[:, 1], f[:, 2], f[:, 0]], np.r_[f[:, 1], f[:, 2], f[:, 0], f[:, 0], f[:, 1], f[:, 2]]
    near = coo_matrix((np.ones(len(a)), (a, b)), shape=(count, count)).tocsr()
    near.data[:] = 1
    near = diags(1 / np.maximum(np.asarray(near.sum(1)).ravel(), 1)) @ near
    for i in range(times * 2):
        places += (0.55 if i % 2 == 0 else -0.57) * part[:, None] * (near @ places - places)
    return places[same]


def reshape(head, p, faces):
    """The new points, and how much of each point is nose, ear and eye."""
    x, y, z = (p - [head["middle"], 0, 0]).T
    new = p.copy()

    tip_zy, root_zy, keep = head["nose"]
    near_middle = np.where(np.abs(x) < 0.05, np.hypot(z - tip_zy[0], y - tip_zy[1]), np.inf)
    tip = int(np.argmin(near_middle))
    root = np.array([head["middle"], root_zy[1], root_zy[0]])
    reach = np.linalg.norm(p[tip] - root) * 1.12
    walked = along_skin(p, faces, tip)
    wide = head.get("wide", 0.05)  # How far from the middle the whole of the nose is.
    nose = (1 - ramp(0.6 * reach, 1.15 * reach, walked)) * (1 - ramp(wide, wide + 0.025, np.abs(x)))
    nose *= ramp(0.0, 0.03, -(z - root_zy[0]) + np.maximum(0, root_zy[1] - y - 0.03))
    lip_y, lip_front = head["lip"]
    nose *= np.maximum(ramp(lip_front, lip_front + 0.02, -z), ramp(lip_y + 0.015, lip_y + 0.045, y))  # Not the lips under it.
    new += (root + (new - root) * keep - new) * nose[:, None]
    if head.get("hook"):  # Draw the nose in around a curve that narrows to a point.
        (bz, by), thick, thin = head["hook"]
        end = root + (p[tip] - root) * keep
        t = np.linspace(0, 1, 80)[:, None]
        curve = (1 - t) ** 2 * root + 2 * t * (1 - t) * np.array([head["middle"], by, bz]) + t ** 2 * end
        far = np.linalg.norm(new[:, None] - curve[None], axis=2)
        nearest = far.argmin(1)
        along, out = nearest / 79, new - curve[nearest]
        most = thick + (thin - thick) * ramp(0.4, 1.0, along)
        drawn = curve[nearest] + out * np.minimum(1, most / np.maximum(far.min(1), 1e-6))[:, None]
        new += (drawn - new) * (nose * ramp(0.15, 0.5, along))[:, None]
    if head.get("round"):
        new = smooth(new, faces, nose, head["round"])

    ex, ey, size, grow = head["eyes"]
    eye = np.zeros(len(p))
    for side in (-1, 1):
        flat = np.hypot(x - ex * side, y - ey)
        front = z[(flat < max(size * 0.6, 0.016)) & (z < 0) & (nose < 0.2)]
        centre = np.array([head["middle"] + ex * side, ey, np.percentile(front, 20) + size * 0.5])
        far = np.linalg.norm(new - centre, axis=1)
        here = (1 - ramp(size * 1.0, size * 1.9, far)) * (1 - nose)
        new += ((new - centre) * (grow - 1)) * here[:, None]
        eye = np.maximum(eye, (1 - ramp(size * 0.75, size * 0.95, flat)) * (np.abs(z - centre[2]) < size * 1.6))

    if head.get("grin"):  # A narrower, less gaping grin.
        here = (1 - ramp(0.6, 1.25, np.sqrt((x / 0.125) ** 2 + ((y - 1.065) / 0.062) ** 2))) * (z < -0.05) * (1 - nose)
        new[:, 1] += (1.068 - y) * 0.45 * here
        new[:, 0] -= x * 0.18 * here
    if head.get("smirk"):  # The corners of the mouth, up out of the scowl.
        for side in (-1, 1):
            far = np.hypot(x - 0.043 * side, y - 1.112)
            new[:, 1] += 0.009 * (1 - ramp(0.006, 0.032, far)) * (z < -0.06)

    ear = ramp(0.11, 0.17, np.abs(x)) * ramp(1.03, 1.07, y)
    along = np.clip(((z - tip_zy[0]) / (root_zy[0] - tip_zy[0])), 0, 1)
    return new, np.stack([nose, ear, eye], 1), nose * (1 - ramp(0.1, 0.75, along))


def face_normals(p, faces, same):
    n = np.cross(p[faces[:, 1]] - p[faces[:, 0]], p[faces[:, 2]] - p[faces[:, 0]])
    total = np.zeros((same.max() + 1, 3))
    for k in range(3):
        np.add.at(total, same[faces[:, k]], n)
    return (total / np.maximum(np.linalg.norm(total, axis=1, keepdims=True), 1e-12))[same]


def move(model, before, after, faces):
    """Puts the points at `after` and turns each normal as far as its surface turned."""
    names = model.part["attributes"]
    spot = model.doc["accessors"][names["POSITION"]]
    spot["min"], spot["max"] = after.min(0).tolist(), after.max(0).tolist()
    model.blobs[spot["bufferView"]] = after.astype(np.float32).tobytes()
    same, _ = welded(before, faces)
    turned = model.read(names["NORMAL"], np.float32, 3) + face_normals(after, faces, same) - face_normals(before, faces, same)
    turned /= np.maximum(np.linalg.norm(turned, axis=1, keepdims=True), 1e-9)
    model.blobs[model.doc["accessors"][names["NORMAL"]]["bufferView"]] = turned.astype(np.float32).tobytes()


def noise(at, size, seed):
    """Smooth noise in space, so that it runs on across the seams of the texture."""
    field = np.random.default_rng(seed).random((64, 64, 64)).astype(np.float32)
    return ndimage.map_coordinates(field, (at / size).reshape(-1, 3).T, order=1, mode="wrap").reshape(at.shape[:2])


def blur(values, used, by):
    """Blurs over the used pixels only."""
    weight = ndimage.gaussian_filter(used.astype(np.float32), by)
    return ndimage.gaussian_filter(values * used, by) / np.maximum(weight, 1e-4)


def repaint(head, model, name, places, parts, used):
    """One skin: the same green, the same pores, the same warm nose and ears, amber eyes."""
    picture = Image.open(io.BytesIO(model.blobs[model.color_image()["bufferView"]])).convert("RGB")
    color = np.asarray(picture.resize((SIZE, SIZE), Image.LANCZOS), np.float32) / 255
    linear = to_linear(color)
    old = to_linear(np.asarray(picture.resize((SIZE, SIZE), Image.LANCZOS), np.float32) / 255)
    mask_a = np.asarray(Image.open(GAME / f"art/textures/{name}_mask_a.png").convert("RGB"), np.float32) / 255
    nose, ear, eye, tip = (parts[..., i] for i in range(4))

    hi, lo = color.max(-1), color.min(-1)
    sat = (hi - lo) / np.maximum(hi, 1e-3)
    lips = (color[..., 0] > color[..., 1] * 1.08) & (color[..., 0] < color[..., 2] * 1.6)
    teeth = (lo > 0.45) & (sat < 0.4) & (places[..., 1] > 1.03) & (places[..., 1] < 1.11) & (np.abs(places[..., 0]) < 0.11) & (nose < 0.15)
    flesh = np.maximum(ramp(0.2, 0.7, nose), ear * (sat > 0.18) * (hi > 0.25))  # Noses and ears were painted tan.
    skin = np.maximum(mask_a[..., 0], flesh) * used * (1 - eye) * ~teeth
    skin = np.clip(skin, 0, 1)

    light = linear @ [0.2126, 0.7152, 0.0722]
    solid = skin > 0.6
    # Even out the broad patches of light and dark, keep the creases, and deepen or soften them.
    broad = blur(light, solid, 14)
    # Where tan paint was, start from the same brightness as the green around it.
    for area in (solid & (flesh > 0.5), solid & (flesh <= 0.5)):
        if area.any():
            light = np.where(area, light * light[solid].mean() / light[area].mean(), light)
            broad = np.where(area, broad * light[solid].mean() / max(broad[area].mean(), 1e-4), broad)
    mean = light[solid].mean()
    creases = np.clip(light / np.maximum(broad, 1e-4), 0.25, 2.2) ** head["folds"]
    shade = creases * (np.maximum(broad, 1e-4) / mean) ** 0.45
    shade = shade + (1 - shade) * 0.7 * nose  # Noses are smooth: the old paint had stripes along them.
    body_places = places.astype(np.float32) + 2.0
    pores = (noise(body_places, 0.0022, 1) - 0.5) * 0.22 + (noise(body_places, 0.012, 2) - 0.5) * 0.22
    shade = shade * (1 + pores)

    green = SKIN * shade[..., None]
    warm = np.clip(ramp(0.0, 0.8, tip) * 0.85 + ear * ramp(0.28, 0.5, sat) * 0.3, 0, 1)
    warm = np.maximum(warm, (color[..., 0] > color[..., 1]) * 0.12 * mask_a[..., 0] * (1 - flesh))
    green = green * (1 + (FLUSH - 1) * warm[..., None])
    green = np.where(lips[..., None] & ((places[..., 1:2] > 1.0) & (places[..., 1:2] < 1.115)) & (ear[..., None] < 0.1) & (nose[..., None] < 0.15) & (places[..., 2:3] < -0.06), green * [1.25, 0.72, 0.8], green)
    linear = linear * (1 - skin[..., None]) + green * skin[..., None]
    linear[solid] *= np.clip(SKIN / np.maximum(linear[solid].mean(0), 1e-4), 0.85, 1.18)

    # Eyes: one iris color, and whites that don't glare.
    ex, ey = head["eyes"][:2]
    across = np.minimum(np.hypot(places[..., 0] - head["middle"] - ex, places[..., 1] - ey),
                        np.hypot(places[..., 0] - head["middle"] + ex, places[..., 1] - ey))
    iris = (eye > 0.5) & used & (across < head["iris"]) & (hi > 0.22) & (lo < 0.5)
    old_light = old @ [0.2126, 0.7152, 0.0722]
    if iris.any():
        linear[iris] = IRIS * (old_light[iris] / max(old_light[iris].mean(), 1e-4))[:, None]
    white = (eye > 0.5) & used & (lo > 0.5) & (sat < 0.3)
    linear[white] = np.minimum(linear[white], [0.55, 0.50, 0.38])

    out = np.clip(to_srgb(linear), 0, 1)
    nearest = ndimage.distance_transform_edt(~used, return_distances=False, return_indices=True)
    out = out[tuple(nearest)]
    change = Image.fromarray((out * 255).round().astype(np.uint8)).resize(picture.size, Image.LANCZOS)
    model.set_image(model.color_image(), change)

    mask_a[..., 0] = np.maximum(mask_a[..., 0], tidy((flesh > 0.5) & used, used) * (flesh > 0.25))
    mask_a[..., 1:] *= (1 - ramp(0.25, 0.75, flesh))[..., None]
    Image.fromarray((np.clip(mask_a, 0, 1) * 255).round().astype(np.uint8)).save(GAME / f"art/textures/{name}_mask_a.png", optimize=True)
    full = (np.maximum(mask_a[..., 0], 0) > 0.8) & used
    print(name, "skin_paint", linear[full].mean(0).round(3))


def original(path):
    """A file as it was before this script first changed it."""
    spot = path.relative_to(ROOT).as_posix()
    return subprocess.run(["git", "show", f"{BEFORE}:{spot}"], cwd=ROOT, check=True, capture_output=True).stdout


def main():
    for name, head in HEADS.items():
        path = GAME / f"art/models/{name}.glb"
        mask = GAME / f"art/textures/{name}_mask_a.png"
        mask.write_bytes(original(mask))
        with tempfile.TemporaryDirectory() as folder:
            copy = Path(folder) / path.name
            copy.write_bytes(original(path))
            model = MeshyFile(copy)
        before, uv, faces, image = load_goblin_bytes(original(path))
        before = before.astype(np.float64)
        after, parts, tip = reshape(head, before, faces)
        move(model, before, after, faces)
        # Paint by where things were, so the numbers above mean the same for paint and shape.
        places, used = where_on_body(before, uv, faces)
        shares, _ = where_on_body(np.column_stack([parts[:, 0], parts[:, 1], parts[:, 2]]), uv, faces)
        tips, _ = where_on_body(np.column_stack([tip, tip, tip]), uv, faces)
        repaint(head, model, name, places, np.dstack([shares, tips[..., 0]]), used)
        model.save(path)


def load_goblin_bytes(data):
    with tempfile.TemporaryDirectory() as folder:
        copy = Path(folder) / "goblin.glb"
        copy.write_bytes(data)
        return load_goblin(copy)


if __name__ == "__main__":
    main()
