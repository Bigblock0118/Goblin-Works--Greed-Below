"""Builds the sounds of each place from full-quality field recordings.

    python3 tools/audio/places.py [folder of recordings] [--preview folder]

Writes looping stereo beds and one-off sounds to game/audio/places. The mix of each place is in
game/audio/places/places.json, which the game reads too. The recordings are by Joseph Sardin,
BigSoundBank.com (CC0), downloaded by hand: the site asks that scripts do not fetch them.
--preview writes what each place sounds like in the game, without the game.
"""
import json
import pathlib
import subprocess
import sys
import wave

import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "game" / "audio" / "places"
SR = 48000

# bed: (recording, start, seconds, loudness in dBFS RMS, cut below Hz, cut above Hz)
BEDS = {
    "brook": ("brook", 5, 61, -24, 40, None),
    "wind": ("wind", 8, 53, -24, 30, None),
    "forest": ("forest", 2, 47, -24, 60, None),
    "stream": ("forest_stream", 2, 70, -24, 50, None),
    "leaves": ("wind_trees", 32, 67, -24, 35, None),
    "grass": ("wind_grass", 22, 59, -24, 45, None),
    "pond": ("pond", 68, 73, -24, 60, None),
    "frogs": ("frogs", 5, 43, -24, 80, None),
    "cave": ("cave1", 3, 57, -24, 35, None),
    "cave_far": ("cave2", 9, 49, -24, 35, None),
    "deep": ("wind", 40, 39, -24, 22, 140),
    "crickets": ("cricket", 1, 31, -24, 300, None),
}


def read(folder, name, channels):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(folder / (name + ".wav")), "-ac", str(channels),
                          "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(float).reshape(-1, channels)


def band(x, low=0, high=None):
    spec = np.fft.rfft(x, axis=0)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    gain = np.ones_like(f)
    if low:
        gain *= 1 / (1 + (low / np.maximum(f, 1e-3)) ** 6)
    if high:
        gain *= 1 / (1 + (f / high) ** 4)
    return np.fft.irfft(spec * gain[:, None], len(x), axis=0)


def db(value):
    return 10 ** (value / 20)


def loop(x, fade=3.0):
    n = int(fade * SR)
    t = np.linspace(0, np.pi / 2, n)[:, None]
    out = x[:-n].copy()
    out[:n] = out[:n] * np.sin(t) + x[-n:] * np.cos(t)
    return out


def ceiling(x, top=0.9):
    knee = top * 0.7
    loud = np.abs(x) > knee
    x[loud] = np.sign(x[loud]) * (knee + (top - knee) * np.tanh((np.abs(x[loud]) - knee) / (top - knee)))
    return x


def bed(folder, source, start, seconds, loud, low, high):
    stereo = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=channels", "-of", "csv=p=0",
                             str(folder / (source + ".wav"))], capture_output=True, text=True).stdout.strip() == "2"
    x = read(folder, source, 2 if stereo else 1)
    long = int((seconds + 3) * SR)
    piece = x[int(start * SR):][:long]
    if not stereo:
        # Two far-apart stretches of a mono recording, one to each ear, give it width.
        other = np.roll(x, -int(len(x) * 0.47), axis=0)[int(start * SR):][:long]
        n = min(len(piece), len(other))
        piece = np.hstack([piece[:n], other[:n]])
    piece = loop(band(piece, low, high))
    return ceiling(piece * (db(loud) / np.sqrt((piece ** 2).mean())))


def events(x, above=15, under=32):
    """Where the separate calls or impacts of a recording start and end, in samples."""
    h = SR // 100
    e = 20 * np.log10(np.sqrt((x[:len(x) // h * h, 0].reshape(-1, h) ** 2).mean(1)) + 1e-7)
    gate = max(np.percentile(e, 20) + above, e.max() - under)
    found, i = [], 0
    while i < len(e):
        if e[i] > gate:
            j = i
            while j < len(e) - 1 and e[j:j + 20].max() > gate - 6:
                j += 1
            if j - i >= 8:
                found.append((max(0, i - 2) * h, (j + 12) * h))
            i = j + 1
        else:
            i += 1
    return found


def shape(x, peak, fade_out=0.08):
    x = x.copy()
    a, b = int(0.005 * SR), min(len(x), int(fade_out * SR))
    x[:a] *= np.linspace(0, 1, a)[:, None]
    x[len(x) - b:] *= np.linspace(1, 0, b)[:, None]
    return x * (db(peak) / np.abs(x).max())


def echo(x, tail, wet, dull, seed=5):
    """Decaying noise after the first slap stands in for rock walls."""
    rng = np.random.default_rng(seed)
    n = int(tail * SR)
    room = rng.standard_normal((n, 1)) * np.exp(-np.arange(n) / (n / 5.5))[:, None]
    room[:int(0.06 * SR)] = 0
    room = band(room, 180, dull)
    size = len(x) + n
    far = np.fft.irfft(np.fft.rfft(x, size, axis=0) * np.fft.rfft(room, size, axis=0), size, axis=0)
    far *= np.abs(x).max() / np.abs(far).max()
    out = np.vstack([x, np.zeros((n, 1))]) + far * wet
    return shape(out, 20 * np.log10(np.abs(out).max()), 0.3)


def shots(folder):
    out = {}
    robin, owl, crow = read(folder, "robin", 1), read(folder, "owl", 1), read(folder, "crow", 1)
    for i, (a, b) in enumerate(events(robin)):
        out["robin_%d" % i] = shape(robin[a:b], -6)
    calls = events(owl)
    out["owl_0"] = echo(shape(band(owl[calls[0][0]:calls[0][1]], 150, 3000), -6), 1.4, 0.2, 2500)
    out["owl_1"] = echo(shape(band(owl[calls[-1][0]:calls[-1][1]], 150, 3000), -6), 1.4, 0.2, 2500)
    caw = shape(crow, -6)
    gap = np.zeros((int(0.18 * SR), 1))
    out["crow_0"] = echo(caw, 1.2, 0.18, 4000)
    out["crow_1"] = echo(np.vstack([caw, gap, shape(crow, -8)]), 1.2, 0.18, 4000)
    out["crow_far"] = echo(shape(band(crow, 300, 2600), -9), 2.2, 0.5, 2000)
    drops = read(folder, "drops", 1)
    for i, (a, b) in enumerate(events(drops)[:8]):
        out["drop_%d" % i] = echo(shape(drops[a:b + SR // 5], -6), 2.4, 0.55, 4500, i)
    stones = read(folder, "rockfall", 1)
    for i, (a, b) in enumerate([e for e in events(stones) if e[1] - e[0] > SR // 4][:6]):
        raw = stones[a:b + SR // 5]
        out["rocks_near_%d" % i] = echo(shape(raw, -6), 1.6, 0.25, 4000, i)
        out["rocks_far_%d" % i] = echo(shape(band(raw, 40, 1200), -8), 3.5, 0.9, 1400, i)
    chirps = read(folder, "cricket", 1)
    for i, at in enumerate([3.0, 11.0, 23.0]):
        out["cricket_%d" % i] = shape(chirps[int(at * SR):int((at + 1.6) * SR)], -9, 0.25)
    fire = read(folder, "fire", 1)[int(12 * SR):int(27 * SR)]
    loop_ = loop(band(fire, 35), 2.0)
    out["fire"] = ceiling(loop_ * (db(-20) / np.sqrt((loop_ ** 2).mean())))
    return out


def write_wav(path, x):
    with wave.open(str(path), "wb") as f:
        f.setnchannels(x.shape[1])
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes((np.clip(x, -1, 1) * 32767).round().astype("<i2").tobytes())


def write_ogg(path, x):
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(x.shape[1]), "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "5", str(path)], input=x.astype("<f4").tobytes(), check=True)


def preview(beds, singles, folder, seconds=45):
    mixes = json.loads((OUT / "places.json").read_text())
    folder.mkdir(parents=True, exist_ok=True)
    for place, spec in mixes.items():
        for night in (False, True):
            now = "night" if night else "day"
            rng = np.random.default_rng(11)
            out = np.zeros((seconds * SR, 2))
            for name, gain, when in spec["beds"]:
                if when in ("any", now):
                    x = beds[name]
                    out += np.resize(x, (seconds * SR, 2)) * db(gain)
            for group in spec["shots"]:
                if group["when"] not in ("any", now):
                    continue
                at = rng.uniform(0.5, group["every"][0])
                while at < seconds - 1:
                    x = singles[group["names"][rng.integers(len(group["names"]))]]
                    side = rng.uniform(0.15, 0.85) * np.pi / 2
                    i = int(at * SR)
                    n = min(len(x), len(out) - i)
                    out[i:i + n] += x[:n] * np.array([np.cos(side), np.sin(side)]) * db(group["db"] - rng.uniform(0, 5))
                    at += rng.uniform(*group["every"])
            fade = np.minimum(1, np.minimum(np.arange(len(out)), len(out) - np.arange(len(out))) / SR)[:, None]
            if night and not any(w == "night" for _, _, w in spec["beds"]) and place == "cave":
                continue
            # The game plays ambience about 3 dB under the files; the preview is left at file level.
            write_wav(folder / ("%s-%s.wav" % (place, now)), ceiling(out * fade))


def main(argv):
    preview_to = None
    if "--preview" in argv:
        i = argv.index("--preview")
        preview_to = pathlib.Path(argv[i + 1])
        del argv[i:i + 2]
    folder = pathlib.Path(argv[0] if argv else ROOT / "tools" / "audio" / "cache" / "field")
    beds = {name: bed(folder, *spec) for name, spec in BEDS.items()}
    singles = shots(folder)
    for name, x in beds.items():
        write_ogg(OUT / (name + ".ogg"), x)
        print("%-10s %.0f s  rms %.1f  peak %.1f" % (name, len(x) / SR, 20 * np.log10(np.sqrt((x ** 2).mean())),
                                                20 * np.log10(np.abs(x).max())))
    for name, x in singles.items():
        if name == "fire":
            # The furnace is one of the game's named sounds, which are all WAV.
            write_wav(OUT.parent / "furnace.wav", x)
        else:
            write_ogg(OUT / (name + ".ogg"), x)
    print(len(singles), "one-off sounds:", " ".join(singles))
    if preview_to:
        preview(beds, singles, preview_to)


if __name__ == "__main__":
    main(sys.argv[1:])
