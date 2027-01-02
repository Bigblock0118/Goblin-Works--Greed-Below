"""Cuts the sounds of wading from the field recordings: six steps, and one splash.

    python3 tools/audio/water_steps.py <folder of recordings>

The recordings are by Joseph Sardin, BigSoundBank.com (CC0): "brook", "drops" and "mill", as
places.py names them. Writes footsteps_water.wav (takes laid out like the other footsteps) and
splash.wav to game/audio.
"""
import pathlib
import sys

import numpy as np

from places import OUT, SR, band, db, read, write_wav

AUDIO = OUT.parent
SLOT = 0.45


def bend(x, rate):
    """Plays it at another speed, which also makes it deeper or lighter."""
    return np.interp(np.arange(0, len(x) - 1, rate), np.arange(len(x)), x)


def swell(n, rise, fall):
    t = np.arange(n) / SR
    return (1 - np.exp(-t / rise)) * np.exp(-t / fall)


def splash(luck, brook, drops, loud_drops, seconds, deep, fall):
    n = int(seconds * SR)
    out = np.zeros(n)
    # The push of the leg: running water, slowed down, that swells and dies.
    for rate, gain, low, high in [(0.55 * deep, 1.0, 90, 1500), (1.0 * deep, 0.7, 400, 6000)]:
        at = luck.integers(SR, len(brook) - SR * 4)
        piece = bend(brook[at:at + int(n * rate) + SR // 10], rate)[:n]
        out += band(piece[:, None], low, high)[:, 0] / 0.08 * swell(n, 0.018, fall) * gain
    # Drops that fall back.
    for _ in range(int(seconds * 22)):
        hit = loud_drops[luck.integers(len(loud_drops))]
        piece = bend(drops[hit:hit + int(0.12 * SR)], luck.uniform(0.8, 1.9))
        at = int(min(luck.exponential(fall * 1.1) + 0.03, seconds - 0.14) * SR)
        piece = piece[:n - at]
        out[at:at + len(piece)] += piece / max(np.abs(piece).max(), 1e-6) * luck.uniform(0.15, 0.7) * np.exp(-at / SR / (fall * 2.2))
    end = int(0.05 * SR)
    out[-end:] *= np.linspace(1, 0, end)
    return out


def main(folder):
    luck = np.random.default_rng(4)
    brook = read(folder, "brook", 1)[:, 0]
    drops = read(folder, "drops", 1)[:, 0]
    step = int(0.02 * SR)
    loud = np.abs(drops[:len(drops) // step * step]).reshape(-1, step).max(1)
    hits = [i * step for i in range(3, len(loud) - 8) if loud[i] > loud.max() * 0.25 and loud[i] >= loud[i - 3:i + 4].max()]
    takes = []
    for _ in range(6):
        x = splash(luck, brook, drops, hits, 0.42, luck.uniform(0.85, 1.15), 0.085)
        x *= db(-9) / np.abs(x).max()
        takes.append(np.pad(x, (0, int(SLOT * SR) - len(x))))
    write_wav(AUDIO / "footsteps_water.wav", np.concatenate(takes)[:, None])
    x = splash(luck, brook, drops, hits, 1.3, 0.75, 0.24)
    write_wav(AUDIO / "splash.wav", (x * db(-5) / np.abs(x).max())[:, None])
    print(len(hits), "drops to choose from")


if __name__ == "__main__":
    main(pathlib.Path(sys.argv[1]))
