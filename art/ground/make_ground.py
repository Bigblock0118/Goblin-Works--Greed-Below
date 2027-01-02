"""Makes the ground textures that come as Poly Haven scans: fallen leaves, pine needles and road mud.

    python3 art/ground/make_ground.py <scratch folder>

It downloads the scans (all CC0, listed in game/art/textures/SOURCES.txt) and writes three files for
each into game/art/textures. Normal maps are kept lossless, because JPEG bends them by several
degrees. Their blue is left out, as the shader never reads it. The blue of each _orm is the height
of the surface, which tells the shader where water stands.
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
    for name, (scan, across) in SCANS.items():
        files = json.loads(fetch("https://api.polyhaven.com/files/" + scan))

        def picture(kind, ending, tag):
            return Image.open(fetch(files[kind]["2k"][ending]["url"], scratch / f"{scan}_2k_{tag}.{ending}"))

        size = (across, across)
        picture("Diffuse", "jpg", "diff").convert("RGB").resize(size, Image.LANCZOS).save(
            OUT / f"{name}_albedo.jpg", quality=93, subsampling=0)
        bumps = np.asarray(picture("nor_gl", "png", "nor").convert("RGB").resize(size, Image.BOX)).copy()
        bumps[..., 2] = 255
        Image.fromarray(bumps).save(OUT / f"{name}_normal.webp", lossless=True, quality=100, method=6)
        packed = np.asarray(picture("arm", "jpg", "arm").convert("RGB").resize(size, Image.BOX)).copy()
        high = np.asarray(picture("Displacement", "png", "disp")).astype(float)
        high = high if high.ndim == 2 else high[..., 0]
        low, top = np.percentile(high, [2, 98])
        high = Image.fromarray((np.clip((high - low) / (top - low), 0, 1) * 255).astype(np.uint8))
        packed[..., 2] = np.asarray(high.resize(size, Image.BOX))
        Image.fromarray(packed).save(OUT / f"{name}_orm.jpg", quality=92, subsampling=0)


main()
