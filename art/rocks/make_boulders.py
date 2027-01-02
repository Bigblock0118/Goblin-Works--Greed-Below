"""Makes game/art/boulders.glb from a scan of six rocks.

Get Rock Moss Set 01 (1K glTF) from https://polyhaven.com/a/rock_moss_set_01, then run
`python3 art/rocks/make_boulders.py <folder with rock_moss_set_01.gltf>`.

Each boulder stands on y = 0, centered, and a little sunk. `SIZES` are their widths in meters.
The same rocks with few triangles, 1 m wide, are `stone_0` and on: loose stones to strew in numbers.
Needs numpy and fast-simplification.
"""
import json
import pathlib
import struct
import sys

import fast_simplification
import numpy as np

SIZES = [5.0, 4.2, 3.4, 2.7, 2.1, 1.6]
SUNK = 0.08
STONES = [0, 2, 3, 4]  # Which rocks also become loose stones.
STONE_FACES = 260
OUT = pathlib.Path(__file__).resolve().parents[2] / "game/art/boulders.glb"
TYPES = {5126: np.float32, 5125: np.uint32, 5123: np.uint16}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}


def main() -> None:
    folder = pathlib.Path(sys.argv[1])
    scan = json.loads((folder / "rock_moss_set_01.gltf").read_text())
    data = (folder / scan["buffers"][0]["uri"]).read_bytes()

    def read(index: int) -> np.ndarray:
        a = scan["accessors"][index]
        v = scan["bufferViews"][a["bufferView"]]
        kind = TYPES[a["componentType"]]
        wide = WIDE[a["type"]]
        step = v.get("byteStride", 0)
        assert step in (0, wide * np.dtype(kind).itemsize)
        start = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(data, kind, a["count"] * wide, start).reshape(-1, wide)

    out = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": []}],
           "nodes": [], "meshes": [], "accessors": [], "bufferViews": []}
    blob = bytearray()

    def write(values: np.ndarray, kind: int, name: str, target: int) -> int:
        out["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": values.nbytes, "target": target})
        blob.extend(values.tobytes())
        accessor = {"bufferView": len(out["bufferViews"]) - 1, "componentType": kind, "count": len(values), "type": name}
        if name == "VEC3":
            accessor["min"] = values.min(0).tolist()
            accessor["max"] = values.max(0).tolist()
        out["accessors"].append(accessor)
        return len(out["accessors"]) - 1

    def add(name: str, at: np.ndarray, normals: np.ndarray, uv: np.ndarray, faces: np.ndarray) -> None:
        i = len(out["meshes"])
        out["meshes"].append({"name": name, "primitives": [{
            "attributes": {
                "POSITION": write(at, 5126, "VEC3", 34962),
                "NORMAL": write(normals.astype(np.float32), 5126, "VEC3", 34962),
                "TEXCOORD_0": write(uv.astype(np.float32), 5126, "VEC2", 34962),
            },
            "indices": write(faces.reshape(-1, 1).astype(np.uint32), 5125, "SCALAR", 34963)}]})
        out["nodes"].append({"name": name, "mesh": i})
        out["scenes"][0]["nodes"].append(i)
        print(name, np.round(at.max(0) - at.min(0), 2), len(faces) // 3)

    def placed(at: np.ndarray, wide: float, sunk: float) -> np.ndarray:
        low, high = at.min(0), at.max(0)
        middle = (low + high) / 2
        middle[1] = low[1] + (high[1] - low[1]) * sunk
        return ((at - middle) * wide / max(high[0] - low[0], high[2] - low[2])).astype(np.float32)

    rocks = sorted((n for n in scan["nodes"] if "mesh" in n), key=lambda n: n["name"])
    for i, rock in enumerate(rocks[:len(SIZES)]):
        part = scan["meshes"][rock["mesh"]]["primitives"][0]
        at = read(part["attributes"]["POSITION"])
        add(f"boulder_{i}", placed(at, SIZES[i], SUNK), read(part["attributes"]["NORMAL"]), read(part["attributes"]["TEXCOORD_0"]), read(part["indices"]).ravel())
    for k, i in enumerate(STONES):
        part = scan["meshes"][rocks[i]["mesh"]]["primitives"][0]
        at = read(part["attributes"]["POSITION"]).astype(np.float32)
        # Join the corners that the scan splits along its texture seams, or the stone would tear there.
        whole, same = np.unique(np.round(at, 4), axis=0, return_inverse=True)
        faces = same.ravel()[read(part["indices"]).ravel().astype(np.int64)].reshape(-1, 3)
        faces = faces[(faces[:, 0] != faces[:, 1]) & (faces[:, 1] != faces[:, 2]) & (faces[:, 0] != faces[:, 2])]
        few, few_faces = fast_simplification.simplify(whole.astype(np.float32), faces.astype(np.int64), 1.0 - STONE_FACES / len(faces))
        few = placed(few, 1.0, 0.2)
        flat = np.cross(few[few_faces[:, 1]] - few[few_faces[:, 0]], few[few_faces[:, 2]] - few[few_faces[:, 0]])
        normals = np.zeros_like(few)
        for corner in range(3):
            np.add.at(normals, few_faces[:, corner], flat)
        normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-9)
        add(f"stone_{k}", few, normals, few[:, [0, 2]], few_faces.ravel())
    out["buffers"] = [{"byteLength": len(blob)}]
    text = json.dumps(out, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    OUT.write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)) + struct.pack("<II", len(text), 0x4E4F534A)
                    + text + struct.pack("<II", len(blob), 0x004E4942) + blob)


main()
