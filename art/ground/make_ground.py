"""Makes ground textures from Poly Haven scans: fallen leaves, pine needles and road mud, and the
height of the ground that was there before them.

    python3 art/ground/make_ground.py <scratch folder>

It downloads the scans (all CC0, listed in game/art/textures/SOURCES.txt) and writes three files for
each into game/art/textures. Normal maps are kept lossless, because JPEG bends them by several
degrees. Their blue is left out, as the shader never reads it. The blue of each _orm is the height
of the surface, which tells the shader where water stands and which ground lies on top of another.
Ground that is also used on parts keeps a metal blue in its _orm, and has its height in a _ground.
"""
import json
import sys
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image

SCANS = {  # name: (scan, pixels across)
    "leaf_litter": ("mud_forest", 2048),
    "needle_litter": ("forrest_ground_03", 2048),
    "road_mud": ("brown_mud_03", 1024),
}
HEIGHTS = {  # name: scan
    "turf": "forrest_ground_01",
    "gravel": "rocky_trail",
    "earth": "brown_mud_dry",
    "ore_ground": "red_mud_stones",
}
OUT = Path(__file__).resolve().parents[2] / "game/art/textures"


def fetch(url, to=None):
    if to is not None and to.exists():
        return to
    asked = urllib.request.Request(url, headers={"User-Agent": "texture-fetch/1.0"})
    data = urllib.request.urlopen(asked, timeout=120).read()
    if to is None:
        return data
    to.write_bytes(data)
    return to


def main():
    scratch = Path(sys.argv[1])
    scratch.mkdir(parents=True, exist_ok=True)

    def picture(scan, kind, ending, tag):
        to = scratch / f"{scan}_2k_{tag}.{ending}"
        if not to.exists():
            files = json.loads(fetch("https://api.polyhaven.com/files/" + scan))
            fetch(files[kind]["2k"][ending]["url"], to)
        return Image.open(to)

    def pack(scan, across, to):
        """Shade, roughness and height in one picture."""
        size = (across, across)
        packed = np.asarray(picture(scan, "arm", "jpg", "arm").convert("RGB").resize(size, Image.BOX)).copy()
        high = np.asarray(picture(scan, "Displacement", "png", "disp")).astype(float)
        high = high if high.ndim == 2 else high[..., 0]
        low, top = np.percentile(high, [2, 98])
        high = Image.fromarray((np.clip((high - low) / (top - low), 0, 1) * 255).astype(np.uint8))
        packed[..., 2] = np.asarray(high.resize(size, Image.BOX))
        Image.fromarray(packed).save(OUT / to, quality=92, subsampling=0)

    for name, (scan, across) in SCANS.items():
        size = (across, across)
        picture(scan, "Diffuse", "jpg", "diff").convert("RGB").resize(size, Image.LANCZOS).save(
            OUT / f"{name}_albedo.jpg", quality=93, subsampling=0)
        bumps = np.asarray(picture(scan, "nor_gl", "png", "nor").convert("RGB").resize(size, Image.BOX)).copy()
        bumps[..., 2] = 255
        Image.fromarray(bumps).save(OUT / f"{name}_normal.webp", lossless=True, quality=100, method=6)
        pack(scan, across, f"{name}_orm.jpg")
    for name, scan in HEIGHTS.items():
        pack(scan, 1024, f"{name}_ground.jpg")


main()
