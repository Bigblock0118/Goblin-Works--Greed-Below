"""Makes game/art/plants.glb and its two cut-out textures from scans of a fern and a dock.

Get Fern 02 and Weed Plant 02 (1K glTF, and the 1K PNG of their Alpha) from https://polyhaven.com,
each into a folder of its own name with the alpha as `alpha.png`. Then run
`python3 art/plants/make_plants.py <folder that holds both>`.

Vertex colors tell the shader how far a point bends (red) and how dark it lies (blue).
"""
import json
import pathlib
import struct
import sys

import numpy as np
from PIL import Image

ART = pathlib.Path(__file__).resolve().parents[2] / "game/art"
# What each plant is made from, and how much it grows.
PLANTS = {"fern_0": ("fern_02", "fern_02_b", 0.95), "fern_1": ("fern_02", "fern_02_a", 1.0),
          "dock": ("weed_plant_02", "weed_plant_02_a_LOD0", 1.5)}
TYPES = {5126: np.float32, 5125: np.uint32, 5123: np.uint16}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}


def main() -> None:
    folder = pathlib.Path(sys.argv[1])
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

    for name, (source, part_name, grow) in PLANTS.items():
        scan = json.loads((folder / source / f"{source}.gltf").read_text())
        data = (folder / source / scan["buffers"][0]["uri"]).read_bytes()

        def read(index: int) -> np.ndarray:
            a = scan["accessors"][index]
            v = scan["bufferViews"][a["bufferView"]]
            kind = TYPES[a["componentType"]]
            wide = WIDE[a["type"]]
            assert v.get("byteStride", 0) in (0, wide * np.dtype(kind).itemsize)
            return np.frombuffer(data, kind, a["count"] * wide, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, wide)

        node = next(n for n in scan["nodes"] if n["name"] == part_name)
        part = scan["meshes"][node["mesh"]]["primitives"][0]
        at = (read(part["attributes"]["POSITION"]) * grow).astype(np.float32)
        out_by = np.linalg.norm(at, axis=1)
        bend = np.clip(out_by / out_by.max(), 0, 1)
        deep = np.clip(1.0 - out_by / (out_by.max() * 0.55), 0, 1)
        color = np.stack([bend, np.full_like(bend, 0.5), deep], 1).astype(np.float32)
        i = len(out["meshes"])
        out["meshes"].append({"name": name, "primitives": [{
            "attributes": {
                "POSITION": write(at, 5126, "VEC3", 34962),
                "NORMAL": write(read(part["attributes"]["NORMAL"]).astype(np.float32), 5126, "VEC3", 34962),
                "TEXCOORD_0": write(read(part["attributes"]["TEXCOORD_0"]).astype(np.float32), 5126, "VEC2", 34962),
                "COLOR_0": write(color, 5126, "VEC3", 34962),
            },
            "indices": write(read(part["indices"]).astype(np.uint32), 5125, "SCALAR", 34963)}]})
        out["nodes"].append({"name": name, "mesh": i})
        out["scenes"][0]["nodes"].append(i)
        print(name, np.round(at.max(0) - at.min(0), 2), len(at))
    out["buffers"] = [{"byteLength": len(blob)}]
    text = json.dumps(out, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    (ART / "plants.glb").write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)) + struct.pack("<II", len(text), 0x4E4F534A)
                                     + text + struct.pack("<II", len(blob), 0x004E4942) + blob)
    for source, name in (("fern_02", "fern"), ("weed_plant_02", "dock")):
        color = Image.open(folder / source / f"textures/{source}_diff_1k.jpg").convert("RGB")
        color.putalpha(Image.open(folder / source / "alpha.png").convert("L").resize(color.size))
        color.save(ART / f"textures/{name}_albedo.png", optimize=True)
        Image.open(folder / source / f"textures/{source}_nor_gl_1k.jpg").save(ART / f"textures/{name}_normal.jpg", quality=90)


main()
