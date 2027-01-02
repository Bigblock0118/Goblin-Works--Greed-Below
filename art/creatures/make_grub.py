"""Turns Meshy's Rock-Borer Grub into game/art/models/grub.glb: 1.7 m long, belly on the ground, facing -Z.

    python art/creatures/make_grub.py <grub.glb as Meshy made it>     (needs numpy and pillow)

It has no bones, because the game bends it along its path in code.
"""
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "art/goblin"))
from meshy_file import MeshyFile  # noqa: E402

SIZE = np.array([0.55, 0.5, 1.7])
FRONT = -0.3  # Where the jaws end.

model = MeshyFile(sys.argv[1])
at = model.points()
stretch = SIZE / np.ptp(at, 0) * [-1, 1, -1]
at = at * stretch
at -= [(at[:, 0].min() + at[:, 0].max()) / 2, at[:, 1].min(), at[:, 2].min() - FRONT]
model.move(at, stretch)
model.save(ROOT / "game/art/models/grub.glb")
