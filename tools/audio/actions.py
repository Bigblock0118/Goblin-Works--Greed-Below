"""Builds footsteps, digging, building and machine sounds from full-quality field recordings.

    python3 tools/audio/actions.py [folder of recordings]

Recordings: Joseph Sardin, BigSoundBank.com (CC0), downloaded by hand (see places.py).
"""
import pathlib
import sys

import numpy as np

from places import OUT, ROOT, SR, band, ceiling, db, events, loop, read, shape, write_wav

AUDIO = OUT.parent
# Where each footstep starts in its file. game_sounds.gd has the same numbers.
STEPS, STEP_GAP, STEP_LEN = 6, 0.45, 0.4


def speed(x, rate):
    """Below 1 is slower, deeper and heavier."""
    at = np.arange(0, len(x) - 1, rate)
    return np.interp(at, np.arange(len(x)), x[:, 0])[:, None]


def cut(x, start, long):
    return x[int(start * SR):int((start + long) * SR)]


def place(long, *layers):
    """Layers are (seconds, samples, gain)."""
    out = np.zeros((int(long * SR), 1))
    for at, x, gain in layers:
        i = int(at * SR)
        n = min(len(x), len(out) - i)
        out[i:i + n] += x[:n] * gain
    return out


def strongest(x, count, shortest=0.04, longest=9.0, **how):
    """The loudest separate hits of a recording, in the order they happen, starting on the hit."""
    found = [e for e in events(x, **how) if shortest * SR <= e[1] - e[0] <= longest * SR]
    found = sorted(found, key=lambda e: -np.abs(x[e[0]:e[1]]).max())[:count]
    out = []
    for a, b in sorted(found):
        piece = x[a:b]
        first = np.flatnonzero(np.abs(piece[:, 0]) > np.abs(piece).max() * 0.15)[0]
        out.append(x[max(0, a + first - int(0.012 * SR)):b])
    return out


def footfalls(x, count, apart=0.4):
    """Single steps, even where a walk runs them together: the biggest hits, well apart."""
    h = SR // 100
    e = np.abs(x[:len(x) // h * h, 0]).reshape(-1, h).max(1)
    picked = []
    for i in np.argsort(-e):
        if all(abs(i - j) * 0.01 >= apart for j in picked):
            picked.append(i)
        if len(picked) == count:
            break
    out = []
    for i in sorted(picked):
        first = i
        while first > 0 and i - first < 12 and e[first - 1] > e[i] * 0.12:
            first -= 1
        out.append(x[max(0, first * h - h):first * h + int(STEP_LEN * SR)])
    return out


def footsteps(x, peak, low):
    steps = footfalls(x, STEPS)
    assert len(steps) == STEPS, "found %d steps" % len(steps)
    return place(STEPS * STEP_GAP, *[(0.01 + i * STEP_GAP, shape(band(s, low), peak, 0.12), 1.0)
                                     for i, s in enumerate(steps)])


def looped(x, rms, fade):
    out = loop(x, fade)
    return ceiling(out * (db(rms) / np.sqrt((out ** 2).mean())))


def build(folder):
    made = {}
    load = lambda name: read(folder, name, 1)
    made["footsteps_stone"] = footsteps(load("gravel"), -5, 60)
    made["footsteps_grass"] = footsteps(load("shortgrass"), -8, 70)
    made["footsteps_wood"] = footsteps(load("wood"), -5, 45)

    # Three scoops: the blade biting, then stones and earth coming loose.
    bites = footfalls(load("dig"), 3, 2.0)
    loose = strongest(load("rockfall"), 3, shortest=0.25)
    made["digging"] = place(2.85, *[(i * 0.95, shape(band(place(0.85,
        (0.0, shape(bites[i], -3), 1.0),
        (0.07, shape(loose[i][:int(0.7 * SR)], -12, 0.3), 1.0)), 40), -3, 0.2), 1.0) for i in range(3)])
    # The bite is one sharp spike; bringing it down lets the scrape and rubble be heard.
    made["digging"] = ceiling(made["digging"] * 2.6, 0.75)

    blows = footfalls(load("hammer"), 2, 1.0)
    knock = lambda b, rate: shape(speed(b[:int(0.3 * SR)], rate), -4, 0.1)
    made["placing_part"] = place(0.6, (0.0, knock(blows[0], 0.72), 1.0), (0.17, knock(blows[1], 0.9), 0.55))

    door = load("door")
    creaks = strongest(door, 3, shortest=0.6)
    made["wood_creaking"] = shape(band(speed(creaks[0], 0.72), 50), -6, 0.3)

    # A jam: something heavy stops dead, the timber strains against it, and it knocks again.
    iron = strongest(load("anvil"), 1)[0]
    clunk = shape(band(speed(iron[:int(0.35 * SR)], 0.38), 40, 1800), -3, 0.35)
    made["blocked_machine"] = shape(place(1.7, (0.0, clunk, 1.0), (0.2, shape(speed(creaks[1], 0.8), -9, 0.3), 1.0),
                                          (1.05, clunk, 0.6)), -3, 0.25)

    made["waterwheel"] = looped(band(cut(load("mill"), 40, 19), 40), -19, 2.0)

    # Loads of limestone landing under the jaws, twice a second and a bit, over stone grinding.
    loads = strongest(load("barrow"), 6, shortest=0.08)
    thud = [shape(band(speed(s[:int(0.6 * SR)], 0.68), 35, 5000), -3, 0.25) for s in loads]
    grind = band(speed(cut(load("rockfall"), 16.4, 11), 0.45), 40, 900)
    grind = np.resize(grind, (int(11 * SR), 1))
    grind *= db(-27) / np.sqrt((grind ** 2).mean())
    beats = [(0.1 + i * 0.8, thud[i % len(thud)], 1.0 if i % 2 == 0 else 0.65) for i in range(13)]
    made["crusher"] = looped(grind + place(11.0, *beats), -19, 0.6)
    # An iron-wheeled cart on rails: a wooden rumble, two clacks at each rail joint, a dry axle.
    mill = band(cut(load("mill"), 60, 7), 30, 450)
    mill *= db(-22) / np.sqrt((mill ** 2).mean())
    ring = strongest(load("anvil"), 2)
    clack = lambda i: shape(band(speed(ring[i][:int(0.12 * SR)], 0.55), 90, 2500), -9, 0.08)
    joints = [(0.2 + i * 0.75 + j * 0.16, clack(j), 1.0 if j == 0 else 0.7) for i in range(8) for j in (0, 1)]
    squeak = shape(band(speed(creaks[2], 1.6), 900, 4000), -24, 0.2)
    made["cart_rolling"] = looped(mill + place(7.0, *joints, (1.1, squeak, 1.0), (4.4, squeak, 0.7))[:len(mill)], -20, 0.75)

    # A wagon on the road: wheels grinding over gravel, and the bed creaking as it sways.
    crunch = footfalls(load("gravel"), 6)
    rng = np.random.default_rng(3)
    grit = [(i * 0.13 + rng.uniform(0, 0.05), shape(band(speed(crunch[rng.integers(6)], 0.8), 60, 5000), -12, 0.15),
             rng.uniform(0.4, 1.0)) for i in range(52)]
    groan = shape(band(speed(creaks[0], 0.9), 80, 3000), -15, 0.25)
    low = band(cut(load("mill"), 90, 7), 25, 180)
    low *= db(-25) / np.sqrt((low ** 2).mean())
    made["wagon_rolling"] = looped(low + place(7.0, *grit, (0.9, groan, 1.0), (3.6, groan, 0.7), (5.4, groan, 0.5)), -21, 0.75)

    # The brief cues are struck on the anvil: once for something made, three rising for a milestone.
    strike = shape(iron[:int(1.2 * SR)], -6, 0.5)
    made["cue_craft"] = strike
    made["cue_milestone"] = shape(place(2.2, (0.0, strike, 0.8), (0.24, shape(speed(strike, 1.189), -6, 0.5), 0.85),
                                        (0.48, shape(speed(strike, 1.498), -6, 0.5), 1.0)), -6, 0.5)
    return made


def main(argv):
    folder = pathlib.Path(argv[0] if argv else ROOT / "tools" / "audio" / "cache" / "field")
    for name, x in build(folder).items():
        write_wav(AUDIO / (name + ".wav"), x)
        print("%-16s %.2f s  rms %.1f  peak %.1f" % (name, len(x) / SR, 20 * np.log10(np.sqrt((x ** 2).mean())),
                                                   20 * np.log10(np.abs(x).max())))


if __name__ == "__main__":
    main(sys.argv[1:])
