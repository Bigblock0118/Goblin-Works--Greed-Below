import json, sys, os, urllib.request
raw, out, ids = sys.argv[1], sys.argv[2], sys.argv[3:]
def get(url, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    req = urllib.request.Request(url, headers={"User-Agent": "goblinworks-assets/1.0"})
    with urllib.request.urlopen(req, timeout=60) as r, open(path, "wb") as f:
        f.write(r.read())
for i in ids:
    d = json.load(open(f"{raw}/{i}.json"))["gltf"]["1k"]["gltf"]
    base = f"{out}/{i}"
    get(d["url"], f"{base}/{i}.gltf")
    for rel, meta in d["include"].items():
        dest = os.path.realpath(f"{base}/{rel}")
        assert dest.startswith(os.path.realpath(base) + os.sep)
        get(meta["url"], dest)
    g = json.load(open(f"{base}/{i}.gltf"))
    for n in g["nodes"]:
        if "mesh" in n:
            m = g["meshes"][n["mesh"]]
            tris = sum(g["accessors"][p["indices"]]["count"] for p in m["primitives"]) // 3
            lo = g["accessors"][m["primitives"][0]["attributes"]["POSITION"]]
            print(i, n.get("name"), tris, [round(b - a, 2) for a, b in zip(lo["min"], lo["max"])], [round(x, 2) for x in n.get("translation", [0,0,0])], [mm["name"] for mm in [g["materials"][p["material"]] for p in m["primitives"]]])
