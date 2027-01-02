"""Makes the dark, gritty sounds of footsteps, digging, building, machines, carts and cues.

    python3 tools/audio/foley_sounds.py [name ...]

Most are made with ElevenLabs (about 40 credits per second asked for; takes are kept in
tools/audio/cache and never paid for twice). The dawn and dusk bell and the wing flutter are cut
from recordings by Joseph Sardin, BigSoundBank.com (CC0), expected in tools/audio/cache/field.
"""
import json
import os
import subprocess
import sys

import numpy as np

import creature_sounds as eleven
from places import OUT, ROOT, SR, band, ceiling, db, loop, read, write_ogg, write_wav

AUDIO = OUT.parent
CACHE = eleven.CACHE
STYLE = (". Dark gritty medieval fantasy sound, rough, dirty, heavy and worn, rust and grit, "
         "realistic film foley, not clean, no music, no speech")
# The player goblin's voice, from game/audio/voices/lines.json.
VOICE = "KeDetlKyqxgygAlQbvHt"

# Single takes laid side by side, each in its own slot: (takes, slot seconds, asked seconds, peak dB, prompt)
SETS = {
    "footsteps_stone": (6, 0.45, 0.6, -4, "One single heavy hobnailed boot step crunching on loose gravel and stone in a mine"),
    "footsteps_grass": (6, 0.45, 0.6, -7, "One single heavy boot step on damp mud, dead leaves and rough grass"),
    "footsteps_wood": (6, 0.45, 0.6, -4, "One single heavy boot step on an old rotten creaking wooden plank"),
    "digging": (3, 0.95, 1.0, -3, "One iron shovel scoop biting into packed rocky dirt, stones scraping and tumbling"),
}
# name: (asked seconds, loop, peak dB, loudness dB RMS or None, prompt)
SOUNDS = {
    "placing_part": (0.7, False, -4, None, "One heavy oak beam thudding into place with a single iron mallet blow"),
    "wood_creaking": (1.2, False, -6, None, "Old heavy timber groaning and splintering under strain"),
    "blocked_machine": (2.0, False, -3, None, "A crude iron and wood machine jamming: a hard clunk, grinding rusty gears, strain"),
    "waterwheel": (12, True, -2, -19, "A big old wooden waterwheel turning slowly, groaning axle, sloshing water, knocking paddles"),
    "crusher": (10, True, -2, -19, "A crude goblin rock crusher pounding stone in a rhythm, iron jaws, grinding rubble, rattling chains"),
    "cart_rolling": (8, True, -3, -20, "A rusty iron mine cart rolling on old rails, rumbling, clacking joints, squealing axle"),
    "wagon_rolling": (8, True, -6, -21, "A heavy wooden wagon with iron rimmed wheels grinding over a rocky dirt road, creaking"),
    "axe_chop_1": (0.8, False, -4, None, "One single hard axe blow biting deep into a thick living tree trunk, dry wood thock, chips flying"),
    "axe_chop_2": (0.8, False, -4, None, "One single heavy iron axe chop into a solid oak trunk, dull woody impact and cracking fibres"),
    "axe_chop_3": (0.8, False, -4, None, "One single sharp hatchet strike splitting into a pine log, splintering wood"),
    "tree_fall": (4.0, False, -3, None, "A large tree creaking, splintering, falling and crashing heavily to the forest floor, branches snapping"),
    "cue_craft": (2.0, False, -6, None, "One heavy blacksmith hammer blow on an old iron anvil in a stone forge, dark ringing tail"),
    "cue_milestone": (3.5, False, -6, None, "Three slow heavy hammer blows on a great anvil in a deep stone hall, each ringing darker"),
    "cry": (2.0, False, -6, None, "A mountain hawk screeching far off over a rocky gorge, one harsh raspy cry"),
}

# Weather, for places/: name: (asked seconds, loop, peak dB, loudness dB RMS or None, prompt)
WEATHER = {
    "rain": (20, True, -3, -24, "Steady heavy rain on mud, grass and puddles in an open valley, low wind, no thunder, even and unbroken"),
    "rain_roof": (15, True, -3, -24, "Steady rain drumming on an old wooden shingle roof, heard from under it, drips from the eaves, even and unbroken"),
    "thunder_0": (8, False, -5, None, "One far off roll of thunder behind mountains, deep and long, dying away"),
    "thunder_1": (8, False, -5, None, "Distant thunder rumbling slowly from one side of a valley to the other, very low"),
    "thunder_2": (8, False, -4, None, "A dull crack of thunder a few miles away, then a long rolling echo off cliffs"),
}


def fetch(name, take, text, seconds, looping):
    CACHE.mkdir(exist_ok=True)
    path = CACHE / ("%s_%d.mp3" % (name, take))
    if not path.exists():
        command = ["curl", "-sf", "-m", "180", "-o", str(path), "-X", "POST",
                   "https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128",
                   "-H", "Content-Type: application/json",
                   "-d", json.dumps({"text": text + STYLE, "duration_seconds": seconds, "loop": looping,
                                     "prompt_influence": 0.5})]
        if os.environ.get("ELEVENLABS_API_KEY"):
            command += ["-H", "xi-api-key: " + os.environ["ELEVENLABS_API_KEY"]]
        subprocess.run(command, check=True)
    return path


def load(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(float)[:, None]


def rough(x, wrap=False):
    """The same dirt on everything, so that it all sounds of one world: weight, drive, less shine."""
    y = band(x, 30, 9000)
    y = y + band(y, 45, 200) * 0.5
    y /= np.abs(y).max()
    y = 0.55 * y + 0.45 * (np.tanh(2.6 * y + 0.3) - np.tanh(0.3))
    return band(y, 30) if wrap else y


def start_at_hit(x):
    loud = np.flatnonzero(np.abs(x[:, 0]) > np.abs(x).max() * 0.08)
    return x[max(0, loud[0] - int(0.008 * SR)):]


def fit(x, peak, seconds=None, fade=0.08):
    x = x[:int(seconds * SR)].copy() if seconds else x.copy()
    n = min(len(x), int(fade * SR))
    x[:int(0.003 * SR)] *= np.linspace(0, 1, int(0.003 * SR))[:, None]
    x[len(x) - n:] *= np.linspace(1, 0, n)[:, None]
    return x * (db(peak) / np.abs(x).max())


def grunt():
    path = CACHE / "goblin_grunts_0.mp3"
    if not path.exists():
        CACHE.mkdir(exist_ok=True)
        command = ["curl", "-sf", "-m", "180", "-o", str(path), "-X", "POST",
                   "https://api.elevenlabs.io/v1/text-to-speech/%s?output_format=mp3_44100_128" % VOICE,
                   "-H", "Content-Type: application/json",
                   "-d", json.dumps({"text": "[grunts in pain] Oof!", "model_id": "eleven_v4"})]
        if os.environ.get("ELEVENLABS_API_KEY"):
            command += ["-H", "xi-api-key: " + os.environ["ELEVENLABS_API_KEY"]]
        subprocess.run(command, check=True)
    return fit(start_at_hit(load(path)), -3, 1.2)


def build(names):
    want = lambda n: not names or n in names
    for name, (takes, slot, seconds, peak, text) in SETS.items():
        if want(name):
            parts = []
            for i in range(takes):
                x = fit(rough(start_at_hit(load(fetch(name, i, text, seconds, False)))), peak, slot)
                parts.append(np.pad(x, ((0, int(slot * SR) - len(x)), (0, 0))))
            write_wav(AUDIO / (name + ".wav"), np.vstack(parts))
    for name, (seconds, looping, peak, loud, text) in SOUNDS.items():
        if not want(name):
            continue
        x = load(fetch(name, 0, text, seconds, looping))
        if looping:
            x = rough(x, True)
            x = ceiling(x * (db(loud) / np.sqrt((x ** 2).mean())), db(peak))
        else:
            x = fit(rough(start_at_hit(x)), peak, fade=0.2)
        if name == "cry":
            write_ogg(OUT / "cry.ogg", x)
        else:
            write_wav(AUDIO / (name + ".wav"), x)
    for name, (seconds, looping, peak, loud, text) in WEATHER.items():
        if not want(name):
            continue
        x = load(fetch(name, 0, text, seconds, looping))
        if looping:
            # The same rain from another moment in the other ear gives it width.
            x = band(np.hstack([x, np.roll(x, len(x) * 47 // 100, axis=0)]), 40, 4200)
            x = ceiling(x * (db(loud) / np.sqrt((x ** 2).mean())), db(peak))
        else:
            x = fit(band(x, 25, 4000), peak, fade=1.5)
        write_ogg(OUT / (name + ".ogg"), x)
    if want("goblin_grunts"):
        write_wav(AUDIO / "goblin_grunts.wav", grunt())
    field = CACHE / "field"
    # Two strokes for daybreak; one slower, lower stroke as the light goes. The recording strikes every 2 s.
    for name, start, seconds, rate in [("cue_dawn", 8.0, 6.0, 0.94), ("cue_dusk", 10.0, 6.5, 0.76)]:
        if want(name):
            x = read(field, "bell", 1)[int(start * SR):int((start + seconds * rate) * SR)]
            x = np.interp(np.arange(0, len(x) - 1, rate), np.arange(len(x)), x[:, 0])[:, None]
            write_wav(AUDIO / (name + ".wav"), fit(rough(start_at_hit(x)), -9, fade=2.0))
    if want("flutter"):
        x = read(field, "pigeon", 1)
        write_ogg(OUT / "flutter.ogg", fit(rough(start_at_hit(x)), -6, 1.4, 0.3))
    for name in list(SETS) + list(SOUNDS) + ["goblin_grunts", "cue_dawn", "cue_dusk", "flutter"]:
        if want(name):
            path = OUT / (name + ".ogg") if name in ("cry", "flutter") else AUDIO / (name + ".wav")
            x = load(path)
            print("%-16s %.2f s  rms %.1f  peak %.1f" % (name, len(x) / SR, 20 * np.log10(np.sqrt((x ** 2).mean())),
                                                       20 * np.log10(np.abs(x).max())))


if __name__ == "__main__":
    build(sys.argv[1:])
