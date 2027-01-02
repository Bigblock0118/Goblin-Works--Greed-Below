"""Makes the creature and weapon sounds with ElevenLabs text-to-sound-effects.

    python3 tools/audio/creature_sounds.py [name ...]

Costs credits (about 40 per second asked for). Takes are kept in tools/audio/cache, so a
finished sound is never paid for twice. The key is read from ELEVENLABS_API_KEY if set.
"""
import json
import os
import pathlib
import subprocess
import sys
import wave

import numpy as np

HERE = pathlib.Path(__file__).parent
CACHE = HERE / "cache"
OUT = HERE.parent.parent / "game" / "audio"
RATE = 44100
TAKES = 2
STYLE = ". Realistic film foley for a fantasy world, physical and heavy, close dry recording, no music, no speech"

# name: (seconds, loudest sample in dBFS, what to ask for)
SOUNDS = {
    "deep_rumble": (3.5, -3, "A deep underground rumble, rock shifting far below a cave floor, pebbles trickling"),
    "rock_burst": (2.0, -1, "Solid rock bursting open from below, stones and dirt flying and clattering down"),
    "slam": (1.2, -1, "A huge heavy body slamming into rock and timber, one deep impact with falling grit"),
    "grub_chitter": (1.2, -3, "A large insect grub creature chittering in warning, wet mandibles clicking"),
    "grub_gnaw": (1.5, -6, "A large creature gnawing and grinding its jaws on wood and iron, crunching"),
    "grub_squeal": (1.0, -2, "A large grub creature squealing in pain, one short wet shriek"),
    "stalker_hiss": (1.3, -3, "A giant cave spider hissing before it strikes, dry rattling breath"),
    "stalker_shriek": (1.2, -2, "A giant cave spider shrieking in pain, sharp inhuman screech"),
    "stalker_silk": (1.5, -6, "Thick sticky silk being pulled and wound tight around metal, creaking strands"),
    "delver_snort": (1.1, -3, "A huge armored burrowing beast snorting angrily, deep wet nostrils"),
    "delver_roar": (2.5, -1, "A huge cave beast roaring as it charges, deep chest resonance, wet breath"),
    "delver_grunt": (1.0, -3, "A huge beast grunting in pain, one deep short grunt"),
    "thwack": (0.6, -2, "A heavy iron tool hitting thick hide, one solid meaty thwack"),
    "plate_clank": (0.9, -3, "A pickaxe glancing off thick armor plate, one hard dull clank with a short ring"),
    "skillet_clang": (1.5, -2, "A cast iron skillet striking a hard skull, one loud ringing clang"),
    "lid_gong": (1.8, -3, "Heavy jaws biting down on a large iron pot lid, one deep gong ring"),
    "boot_spring": (1.0, -3, "A big coiled iron spring releasing and launching a heavy boot, mechanical twang and thud"),
    "kettle_scream": (0.5, -6, "One short sharp puff of hot steam whistling from an iron kettle"),
    "jar_splat": (1.0, -3, "A clay jar of thick sticky goo smashing and splattering on stone"),
    "keg_blast": (2.5, -1, "A wooden black powder keg exploding in a stone quarry, splintering wood, falling debris, echo"),
    "throw_whoosh": (0.6, -8, "A heavy object thrown hard through the air, one short whoosh"),
    "oak_crack": (1.5, -2, "A thick oak timber cracking and splitting under heavy strain, then giving way"),
}


def generate(text, seconds, path):
    command = ["curl", "-sf", "-m", "120", "-o", str(path), "-X", "POST",
               "https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128",
               "-H", "Content-Type: application/json",
               "-d", json.dumps({"text": text + STYLE, "duration_seconds": seconds, "prompt_influence": 0.5})]
    key = os.environ.get("ELEVENLABS_API_KEY")
    if key:
        command += ["-H", "xi-api-key: " + key]
    subprocess.run(command, check=True)


def load(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(float)


def trim(x):
    """Drops the silence before and after, so the sound lands when the game asks for it."""
    loud = np.flatnonzero(np.abs(x) > np.abs(x).max() * 0.02)
    x = x[max(0, loud[0] - int(0.004 * RATE)):loud[-1] + 1].copy()
    a, b = min(len(x), int(0.003 * RATE)), min(len(x), int(0.06 * RATE))
    x[:a] *= np.linspace(0, 1, a)
    x[len(x) - b:] *= np.linspace(1, 0, b)
    return x


def loudness(x, peak):
    """Sets the loudest sample, then lifts clips that are nearly all spikes so they still carry."""
    ceiling = 10 ** (peak / 20)
    x = x * (ceiling / np.abs(x).max())
    for _ in range(12):
        if 20 * np.log10(np.sqrt((x ** 2).mean())) >= -22:
            break
        x = ceiling * np.tanh(x * 1.25 / ceiling) / np.tanh(1.25)
    return x


def body(x):
    """Share of the clip that is audibly there. The take with the most of it wins."""
    block = RATE // 50
    loud = np.sqrt((x[:len(x) // block * block].reshape(-1, block) ** 2).mean(1))
    return float((loud > loud.max() * 0.1).sum()) * block / RATE


def main(names):
    CACHE.mkdir(exist_ok=True)
    for name in names or SOUNDS:
        seconds, peak, text = SOUNDS[name]
        takes = []
        for n in range(TAKES):
            path = CACHE / ("%s_%d.mp3" % (name, n))
            if not path.exists():
                generate(text, seconds, path)
            takes.append(trim(load(path)))
        x = max(takes, key=body)
        x = loudness(x, peak)
        with wave.open(str(OUT / (name + ".wav")), "wb") as file:
            file.setparams((1, 2, RATE, 0, "NONE", ""))
            file.writeframes((x * 32767).round().astype("<i2").tobytes())
        rms = 20 * np.log10(np.sqrt((x ** 2).mean()))
        print("%-16s %.2f s  rms %.1f  takes %s" % (name, len(x) / RATE, rms, [round(body(t), 2) for t in takes]))


if __name__ == "__main__":
    main(sys.argv[1:])
