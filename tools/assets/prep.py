"""Cuts one prop out of a Poly Haven glTF, darkens it to match the game and slims it with gltfpack."""
import json, sys, os, shutil, subprocess
from PIL import Image, ImageEnhance
src, work, out, gltfpack = sys.argv[1:5]
PROPS = {  # name: (asset, nodes, triangles wanted)
    "barrel": ("wooden_barrels_01", ["wooden_barrels_01_barrel01"], 1500),
    "barrel_2": ("wooden_barrels_01", ["wooden_barrels_01_barrel02"], 1500),
    "crate": ("wooden_crate_02", ["wooden_crate_02_crate", "wooden_crate_02_lid"], 1500),
    "bucket": ("wooden_bucket_01", ["wooden_bucket_01", "wooden_bucket_01_handle"], 1200),
    "lantern": ("wooden_lantern_01", ["wooden_lantern_01", "wooden_lantern_01_door", "wooden_lantern_01_handle"], 1500),
}
os.makedirs(out, exist_ok=True)
for name, (asset, keep, want) in PROPS.items():
    g = json.load(open(f"{src}/{asset}/{asset}.gltf"))
    idx = [i for i, n in enumerate(g["nodes"]) if n.get("name") in keep]
    # A single prop stands at the middle; the parts of one keep their places against each other.
    first = g["nodes"][idx[0]].get("translation", [0, 0, 0])[:]
    for i in idx:
        t = g["nodes"][i].get("translation", [0, 0, 0])
        g["nodes"][i]["translation"] = [t[0] - first[0], t[1], t[2] - first[2]]
    g["scenes"] = [{"nodes": idx}]
    g["scene"] = 0
    used = {p["material"] for i in idx for p in g["meshes"][g["nodes"][i]["mesh"]]["primitives"]}
    tris = sum(g["accessors"][p["indices"]]["count"] for i in idx for p in g["meshes"][g["nodes"][i]["mesh"]]["primitives"]) // 3
    d = f"{work}/{name}"
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(f"{src}/{asset}", d)
    for f in os.listdir(f"{d}/textures"):
        p = f"{d}/textures/{f}"
        im = Image.open(p).convert("RGB").resize((512, 512), Image.LANCZOS)
        if "_diff_" in f:  # muted and darker, like the world around it
            im = ImageEnhance.Brightness(ImageEnhance.Color(im).enhance(0.72)).enhance(0.72)
        im.save(p, quality=88)
    # gltfpack drops what no scene node uses, so the other parts of the set fall away.
    keep_meshes = [g["nodes"][i]["mesh"] for i in idx]
    nodes = [g["nodes"][i] for i in idx]
    for j, n in enumerate(nodes):
        n["mesh"] = j
    g["meshes"] = [g["meshes"][m] for m in keep_meshes]
    g["nodes"] = nodes
    g["scenes"] = [{"nodes": list(range(len(nodes)))}]
    json.dump(g, open(f"{d}/cut.gltf", "w"))
    subprocess.run([gltfpack, "-i", f"{d}/cut.gltf", "-o", f"{out}/{name}.glb", "-noq", "-si", f"{want / tris:.3f}", "-sa", "-v"], check=True,
                   stdout=subprocess.DEVNULL)
    print(name, tris, "->", want, os.path.getsize(f"{out}/{name}.glb"))
