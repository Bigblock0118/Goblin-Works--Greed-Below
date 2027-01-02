"""Turns clips from the 100STYLE motion capture dataset into the goblins' walks.

The 100STYLE Dataset - Ian Mason, https://www.ianxmason.com/100style/ (CC BY 4.0).
Put the dataset's STYLE_FW.bvh and STYLE_ID.bvh files and Frame_Cuts.csv in one folder and run
    python3 art/animation/make_walks.py FOLDER
Each style becomes one step cycle and one stretch of standing, written as directions and turns
from the rest pose in the goblin's own axes, so that they fit every body.
"""

import csv
import json
import sys
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

STYLES = {"Neutral": "plain", "Old": "old", "Heavyset": "heavy", "Rushed": "rushed"}
OUT = Path(__file__).resolve().parents[2] / "game/art/walks.json"
WALK_FRAMES = 40
IDLE_SECONDS, IDLE_RATE = 12.0, 10.0
ARM_SWING = 1.7
TURNS = {"hips": "Hips", "spine": "Chest2", "chest": "Chest4", "head": "Head"}
LIMBS = {}
for side, name in (("left", "Left"), ("right", "Right")):
    LIMBS[side + "_arm"] = (name + "Shoulder", name + "Elbow")
    LIMBS[side + "_forearm"] = (name + "Elbow", name + "Wrist")
    LIMBS[side + "_hand"] = (name + "Wrist", name + "Wrist_end")
    LIMBS[side + "_leg"] = (name + "Hip", name + "Knee")
    LIMBS[side + "_shin"] = (name + "Knee", name + "Ankle")
    LIMBS[side + "_foot"] = (name + "Ankle", name + "Toe")
HALF_TURN = Rotation.from_euler("y", np.pi)  # Captured facing +z; a goblin faces -z.


def read(path: Path, first: int, last: int):
    """World positions and turns of every joint, for the frames kept."""
    text = path.read_text().split("MOTION")
    names, parents, offsets, columns, stack, column = [], [], [], [], [], 0
    for line in text[0].split("\n"):
        word = line.split()
        if not word:
            continue
        if word[0] in ("ROOT", "JOINT", "End"):
            names.append(word[1] if word[0] != "End" else names[stack[-1]] + "_end")
            parents.append(stack[-1] if stack else -1)
            offsets.append(np.zeros(3))
            columns.append(None)
            stack.append(len(names) - 1)
        elif word[0] == "OFFSET":
            offsets[stack[-1]] = np.array(word[1:], float)
        elif word[0] == "CHANNELS":
            order = "".join(w[0] for w in word[2:] if w.endswith("rotation"))
            columns[stack[-1]] = (column, int(word[1]), order)
            column += int(word[1])
        elif word[0] == "}":
            stack.pop()
    rows = text[1].split("\n")[3:]
    data = np.array([r.split() for r in rows[first:last] if r.strip()], float)
    at, turn = {}, {}
    for i, name in enumerate(names):
        local, offset = Rotation.identity(len(data)), np.tile(offsets[i], (len(data), 1))
        if columns[i]:
            start, count, order = columns[i]
            local = Rotation.from_euler(order, data[:, start + count - 3:start + count], degrees=True)
            if count == 6:
                offset = data[:, start:start + 3]
        if parents[i] < 0:
            at[name], turn[name] = offset, local
        else:
            up = names[parents[i]]
            at[name], turn[name] = at[up] + turn[up].apply(offset), turn[up] * local
    leg = np.linalg.norm(offsets[names.index("LeftKnee")]) + np.linalg.norm(offsets[names.index("LeftAnkle")])
    return at, turn, leg


def smooth(values: np.ndarray, width: int) -> np.ndarray:
    pad = np.pad(values, ((width, width), (0, 0)), mode="edge")
    kernel = np.ones(2 * width + 1) / (2 * width + 1)
    return np.stack([np.convolve(pad[:, i], kernel, "valid") for i in range(values.shape[1])], 1)


def posed(at, turn, facing: Rotation):
    """Directions and turns with the way it faces taken out, in the goblin's axes."""
    undo = HALF_TURN * facing.inv()
    limbs = {bone: undo.apply(at[b] - at[a]) for bone, (a, b) in LIMBS.items()}
    limbs = {bone: v / np.linalg.norm(v, axis=1)[:, None] for bone, v in limbs.items()}
    turns = {bone: (undo * turn[name] * HALF_TURN.inv()).as_quat() for bone, name in TURNS.items()}
    return limbs, turns


def yaw_of(ways: np.ndarray) -> Rotation:
    return Rotation.from_euler("y", np.arctan2(ways[:, 0], ways[:, 2])[:, None])


def walk(path: Path, cut) -> dict:
    at, turn, leg = read(path, *cut)
    hips = at["Hips"]
    # Where it is heading, from where it has got to over a second or so.
    ground = smooth(hips[:, [0, 2]], 20)
    speed = np.gradient(ground, axis=0) * 60.0
    way = smooth(speed, 30)
    facing = yaw_of(np.stack([way[:, 0], np.zeros(len(way)), way[:, 1]], 1))
    ahead = facing.inv().apply(at["LeftAnkle"] - hips)[:, 2]
    ahead = smooth(ahead[:, None], 3)[:, 0]
    # A step begins where the left foot is furthest in front.
    starts = [i for i in range(20, len(ahead) - 20) if ahead[i] == ahead[i - 20:i + 21].max() and ahead[i] > 0.1 * leg]
    pace = np.linalg.norm(speed, axis=1)
    usual = np.median(pace[pace > 0.3 * np.percentile(pace, 90)])
    limbs, turns = posed(at, turn, facing)
    best, score = None, np.inf
    long = np.median([b - a for a, b in zip(starts, starts[1:]) if 30 < b - a < 150])
    for a, b in zip(starts, starts[1:]):
        if not 30 < b - a < 150:
            continue
        heading = np.unwrap(np.arctan2(way[a:b, 0], way[a:b, 1]))
        join = sum(np.linalg.norm(v[a] - v[b]) for v in limbs.values())
        miss = join + 3.0 * np.ptp(heading) + 3.0 * abs(pace[a:b].mean() / usual - 1.0) + 2.0 * abs((b - a) / long - 1.0)
        if miss < score:
            best, score = (a, b), miss
    a, b = best
    picks = np.linspace(a, b, WALK_FRAMES + 1)
    index = np.arange(len(hips))

    def cycle(values: np.ndarray) -> np.ndarray:
        out = np.stack([np.interp(picks, index, values[:, i]) for i in range(values.shape[1])], 1)
        # Spread what is left of the join over the whole step.
        out -= (out[-1] - out[0]) * np.linspace(-0.5, 0.5, WALK_FRAMES + 1)[:, None]
        out = out[:-1]
        return out / np.linalg.norm(out, axis=1)[:, None]

    def quats(values: np.ndarray) -> np.ndarray:
        values = values.copy()
        for i in range(a + 1, b + 1):
            if values[i] @ values[i - 1] < 0:
                values[i:] *= -1
        return cycle(values)

    # A little more swing in the arms than a person's, so that it reads on a short, round goblin.
    for bone in limbs:
        if "arm" in bone or "hand" in bone:
            mean = limbs[bone][a:b].mean(0)
            wider = mean + (limbs[bone] - mean) * ARM_SWING
            limbs[bone] = wider / np.linalg.norm(wider, axis=1)[:, None]
    bob = np.interp(picks, index, hips[:, 1])[:-1]
    sway = np.interp(picks, index, (facing.inv().apply(hips - np.pad(ground, ((0, 0), (0, 0)))[:, [0, 0, 1]] * [1, 0, 1]))[:, 0])[:-1]
    stride = np.linalg.norm(ground[b] - ground[a])
    print(f"  {path.stem}: frames {a}-{b}, stride {stride / leg:.2f} legs in {(b - a) / 60:.2f} s, join {score:.2f}")
    return {
        "stride": round(float(stride / leg), 4),
        "bob": [round(float(v), 4) for v in (bob - bob.mean()) / leg],
        "sway": [round(float(v), 4) for v in (sway - sway.mean()) / leg * -1.0],
        "limbs": {bone: np.round(cycle(v), 3).tolist() for bone, v in limbs.items()},
        "turns": {bone: np.round(quats(v), 4).tolist() for bone, v in turns.items()},
    }


def idle(path: Path, cut) -> dict:
    at, turn, leg = read(path, *cut)
    forward = turn["Hips"].apply([0.0, 0.0, 1.0])
    facing = yaw_of(np.tile(forward.mean(0), (len(forward), 1)))
    limbs, turns = posed(at, turn, facing)
    length = min(int(IDLE_SECONDS * 60), len(forward) - 60)
    # The stretch that ends nearest to how it began.
    starts = range(0, len(forward) - length, 30)
    a = min(starts, key=lambda s: sum(np.linalg.norm(v[s] - v[s + length]) for v in limbs.values()))
    count = int(length / 60 * IDLE_RATE)
    picks = a + np.arange(count) * 60.0 / IDLE_RATE
    index = np.arange(len(forward))
    fade = int(IDLE_RATE)  # The last second turns into the first.

    def loop(values: np.ndarray, signed: bool) -> np.ndarray:
        values = values.copy()
        if signed:
            for i in range(a + 1, a + length + 1):
                if values[i] @ values[i - 1] < 0:
                    values[i:] *= -1
        out = np.stack([np.interp(picks, index, values[:, i]) for i in range(values.shape[1])], 1)
        mix = np.linspace(0, 1, fade)[:, None]
        out[-fade:] = out[-fade:] * (1 - mix) + out[0] * mix
        return out / np.linalg.norm(out, axis=1)[:, None]

    height = np.interp(picks, index, at["Hips"][:, 1])
    return {
        "rate": IDLE_RATE,
        "bob": [round(float(v), 4) for v in (height - height.mean()) / leg],
        "limbs": {bone: np.round(loop(v, False), 3).tolist() for bone, v in limbs.items()},
        "turns": {bone: np.round(loop(v, True), 4).tolist() for bone, v in turns.items()},
    }


def main(folder: Path) -> None:
    cuts = {row["STYLE_NAME"]: row for row in csv.DictReader(open(folder / "Frame_Cuts.csv"))}
    out = {}
    for style, name in STYLES.items():
        row = cuts[style]
        cut = lambda kind: (int(row[kind + "_START"]), int(row[kind + "_STOP"]))
        out[name] = {"walk": walk(folder / f"{style}_FW.bvh", cut("FW")), "idle": idle(folder / f"{style}_ID.bvh", cut("ID"))}
    OUT.write_text(json.dumps(out, separators=(",", ":")) + "\n")
    print(OUT, OUT.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
