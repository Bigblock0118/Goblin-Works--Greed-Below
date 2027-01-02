"""Turns Meshy's Silk-Stalker and Ironback Delver into game/art/models/stalker.glb and delver.glb.

    python art/creatures/make_beasts.py <folder with stalker.glb and delver.glb as Meshy made them>     (needs numpy and pillow)

They face -Z with their feet on the ground, and get bones for game/creatures/legs_view.gd to move.
Every bone points the same way as the model at rest. A leg is hip, knee and foot, and the foot holds no skin.
"""
import heapq
import io
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "art/goblin"))
from meshy_file import MeshyFile  # noqa: E402

# Lengths along the skin from a stalker's foot to its knee and its hip, in metres of the model as Meshy made it.
STALKER_LEGS = {  # name: (foot x, foot z, knee, hip)
    "feel": (0.10, 0.55, 0.52, 0.72), "fore": (0.65, 0.92, 0.95, 1.18), "mid": (0.91, 0.04, 0.95, 1.2), "hind": (0.83, -0.5, 1.08, 1.36),
}
DELVER_LEGS = {  # name: (hip, foot)
    "fore": ((0.34, -0.14, 0.18), (0.36, -0.55, 0.38)), "hind": ((0.33, -0.18, -0.58), (0.42, -0.55, -0.55)),
}


def smooth(value, low, high):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


class Skin:
    """Distances along the surface."""

    def __init__(self, points, faces):
        self.points, self.same = np.unique(points.round(4), axis=0, return_inverse=True)
        self.same = self.same.ravel()
        self.near = [set() for _ in self.points]
        for a, b, c in self.same[faces]:
            self.near[a] |= {b, c}
            self.near[b] |= {a, c}
            self.near[c] |= {a, b}

    def walk(self, starts):
        far = np.full(len(self.points), 9.0)
        heap = [(0.0, int(s)) for s in starts]
        far[starts] = 0
        while heap:
            d, i = heapq.heappop(heap)
            if d > far[i]:
                continue
            for j in self.near[i]:
                e = d + float(np.linalg.norm(self.points[i] - self.points[j]))
                if e < far[j]:
                    far[j] = e
                    heapq.heappush(heap, (e, j))
        # Loose crumbs of the model go with whatever is next to them.
        for i in np.flatnonzero(far == 9.0):
            away = np.linalg.norm(self.points - self.points[i], axis=1) + (far == 9.0) * 9
            far[i] = far[away.argmin()] + away.min()
        return far


def stalker(p, skin):
    bones, weights = [("body", "", (0, 0, 0.1)), ("belly", "body", (0, 0.08, -0.2))], []
    q = skin.points
    legs = np.zeros(len(q))
    for name, (x, z, knee, hip) in STALKER_LEGS.items():
        for side, sign in (("l", 1), ("r", -1)):
            foot = np.argmin(np.hypot(q[:, 0] - sign * x, q[:, 2] - z) + (q[:, 1] + 0.64) * 2)
            far = skin.walk([foot])
            ring = lambda at: q[np.abs(far - at) < 0.06].mean(0)  # noqa: E731
            leg = f"{name}_{side}"
            bones += [(leg + "_hip", "body", ring(hip)), (leg + "_knee", leg + "_hip", ring(knee)), (leg + "_foot", leg + "_knee", q[foot])]
            low, up = 1 - smooth(far, knee - 0.06, knee + 0.06), 1 - smooth(far, hip - 0.07, hip + 0.07)
            weights += [up * (1 - low), low, np.zeros(len(q))]
            legs = np.maximum(legs, up)
    belly = smooth(-q[:, 2], 0.14, 0.3) * (1 - legs)
    return bones, [np.maximum(0, 1 - legs - belly), belly] + weights


def delver(p, skin):
    bones, weights = [("body", "", (0, 0, -0.2)), ("head", "body", (0, 0, 0.3))], []
    q = skin.points
    legs = np.zeros(len(q))
    for name, (hip, foot) in DELVER_LEGS.items():
        for side, sign in (("l", 1), ("r", -1)):
            soles = np.flatnonzero((q[:, 1] < -0.44) & (q[:, 0] * sign > 0.08) & ((q[:, 2] > -0.1) == (foot[2] > 0)))
            far = skin.walk(soles)
            paw = q[soles].mean(0)
            hip_at = (hip[0] * sign + (paw[0] - foot[0] * sign) * 0.6, hip[1], hip[2])
            leg = f"{name}_{side}"
            bones += [(leg + "_hip", "body", hip_at), (leg + "_foot", leg + "_hip", (paw[0], -0.56, paw[2]))]
            hold = (1 - smooth(far, 0.1, 0.42)) * (1 - smooth(q[:, 1], -0.25, 0.05))
            weights += [hold, np.zeros(len(q))]
            legs = np.maximum(legs, hold)
    head = smooth(q[:, 2], 0.28, 0.5) * (1 - legs)
    return bones, [np.maximum(0, 1 - legs - head), head] + weights


def make(source, name, scale, build):
    model = MeshyFile(source)
    for image in model.doc["images"]:
        picture = Image.open(io.BytesIO(model.blobs[image["bufferView"]])).convert("RGB")
        if picture.width > 2048:
            model.set_image(image, picture.resize((2048, 2048), Image.LANCZOS))
    points = model.points()
    skin = Skin(points, model.faces())
    bones, weights = build(points, skin)
    weights = np.stack(weights, 1)[skin.same]
    stretch = np.array([-scale, scale, -scale])
    low = points[:, 1].min()
    place = lambda at: (np.asarray(at, float) - [0, low, 0]) * stretch  # noqa: E731
    model.move(place(points), stretch)

    order = np.argsort(-weights, axis=1)[:, :4]
    held = np.take_along_axis(weights, order, 1).astype(np.float32)
    held /= held.sum(1, keepdims=True)
    names = [bone[0] for bone in bones]
    at = [place(bone[2]) for bone in bones]
    binds = np.tile(np.eye(4, dtype=np.float32), (len(bones), 1, 1))
    binds[:, 3, :3] = -np.array(at)
    doc, part = model.doc, model.part["attributes"]
    part["JOINTS_0"], part["WEIGHTS_0"] = model.add(order.astype(np.uint8), 5121, "VEC4"), model.add(held, 5126, "VEC4")
    nodes = [{"name": name, "children": [1, 2]}, {"name": "skin", "mesh": 0, "skin": 0}]
    for i, (bone, parent, _) in enumerate(bones):
        base = at[names.index(parent)] if parent else np.zeros(3)
        children = [j + 2 for j, other in enumerate(bones) if other[1] == bone]
        nodes.append({"name": bone, "translation": (at[i] - base).round(5).tolist()} | ({"children": children} if children else {}))
    doc["nodes"], doc["scenes"], doc["scene"] = nodes, [{"nodes": [0]}], 0
    doc["skins"] = [{"joints": [i + 2 for i in range(len(bones))], "inverseBindMatrices": model.add(binds, 5126, "MAT4"), "skeleton": 2}]
    model.save(ROOT / f"game/art/models/{name}.glb")
    print(name, "is", np.ptp(place(points), axis=0).round(2), "m")


folder = Path(sys.argv[1])
make(folder / "stalker.glb", "stalker", 0.82, stalker)
make(folder / "delver.glb", "delver", 0.98, delver)
