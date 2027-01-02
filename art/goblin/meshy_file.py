"""Opens a .glb from Meshy, moves its points and saves it with its textures as JPEG, which is a fifth of the size."""
import io
import json
import struct

import numpy as np
from PIL import Image


class MeshyFile:
    def __init__(self, path):
        data = open(path, "rb").read()
        length = struct.unpack("<I", data[12:16])[0]
        self.doc, binary = json.loads(data[20:20 + length]), data[28 + length:]
        self.blobs = [binary[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]] for v in self.doc["bufferViews"]]
        self.part = self.doc["meshes"][0]["primitives"][0]
        for image in self.doc["images"]:
            if image["mimeType"] != "image/jpeg":
                self.set_image(image, Image.open(io.BytesIO(self.blobs[image["bufferView"]])).convert("RGB"))

    def set_image(self, image, picture):
        file = io.BytesIO()
        picture.save(file, "JPEG", quality=92)
        self.blobs[image["bufferView"]], image["mimeType"] = file.getvalue(), "image/jpeg"

    def color_image(self):
        texture = self.doc["materials"][self.part["material"]]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
        return self.doc["images"][self.doc["textures"][texture]["source"]]

    def read(self, accessor, kind, wide):
        return np.frombuffer(self.blobs[self.doc["accessors"][accessor]["bufferView"]], kind).reshape(-1, wide).copy()

    def points(self):
        return self.read(self.part["attributes"]["POSITION"], np.float32, 3)

    def faces(self):
        return self.read(self.part["indices"], np.uint32, 3)

    def move(self, points, stretch):
        """Puts the points at `points`. `stretch` is how each axis was scaled, so the light still falls right."""
        names = self.part["attributes"]
        spot = self.doc["accessors"][names["POSITION"]]
        spot["min"], spot["max"] = points.min(0).tolist(), points.max(0).tolist()
        self.blobs[spot["bufferView"]] = points.astype(np.float32).tobytes()
        for name, wide, by in (("NORMAL", 3, 1 / np.array(stretch)), ("TANGENT", 4, np.array(stretch))):
            values = self.read(names[name], np.float32, wide)
            values[:, :3] *= by
            values[:, :3] /= np.maximum(np.linalg.norm(values[:, :3], axis=1, keepdims=True), 1e-9)
            self.blobs[self.doc["accessors"][names[name]]["bufferView"]] = values.astype(np.float32).tobytes()

    def add(self, values, component, kind):
        self.blobs.append(values.tobytes())
        self.doc["bufferViews"].append({"buffer": 0})
        self.doc["accessors"].append({"bufferView": len(self.blobs) - 1, "componentType": component, "count": len(values), "type": kind})
        return len(self.doc["accessors"]) - 1

    def save(self, path):
        body = b""
        for view, blob in zip(self.doc["bufferViews"], self.blobs):
            view["byteOffset"], view["byteLength"] = len(body), len(blob)
            body += blob + b"\0" * (-len(blob) % 4)
        self.doc["buffers"] = [{"byteLength": len(body)}]
        head = json.dumps(self.doc, separators=(",", ":")).encode()
        head += b" " * (-len(head) % 4)
        path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(head) + len(body)) + struct.pack("<I4s", len(head), b"JSON") + head
                         + struct.pack("<I4s", len(body), b"BIN\0") + body)
