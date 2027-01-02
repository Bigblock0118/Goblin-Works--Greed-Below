"""Makes the sounds of the deep: creatures, and the weapons goblins use on them.

    python game/audio/make_creature_sounds.py [folder]     (needs numpy)

Everything is worked out here from noise, pulses and ringing tones. Nothing is recorded or downloaded.
"""
import sys
import wave
from pathlib import Path

import numpy as np

RATE = 32000
rng = np.random.default_rng(0)


# ---------------------------------------------------------------- Tools

def span(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def noise(seconds):
    return rng.standard_normal(int(seconds * RATE))


def band(x, low, high, soft=0.25):
    """Keeps what lies between two pitches, with soft edges. Each may be a number only."""
    f = np.fft.rfftfreq(len(x) * 2, 1 / RATE)
    f[0] = 1e-3
    keep = 1 / (1 + (low / f) ** (2 / soft)) / (1 + (f / high) ** (2 / soft))
    return np.fft.irfft(np.fft.rfft(x, len(x) * 2) * keep)[:len(x)]


def curve(t, *points):
    """A line through (second, value) points."""
    return np.interp(t, [p[0] for p in points], [p[1] for p in points])


def fall(t, rate, attack=0.002):
    return np.exp(-t * rate) * np.minimum(t / attack, 1)


def put(out, x, at, gain=1.0):
    i = int(at * RATE)
    n = min(len(x), len(out) - i)
    if n > 0:
        out[i:i + n] += x[:n] * gain


def ring(seconds, tones):
    """Struck metal or wood: (pitch, loudness, how fast it dies) for each way that it rings."""
    t = span(seconds)
    return sum(a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * np.exp(-t * d) for f, a, d in tones) * np.minimum(t / 0.0008, 1)


def throat(pitch, rough=0.2, breath=0.1, mouth=((500, 90, 1.0), (1100, 140, 0.6), (2500, 250, 0.3))):
    """A voice: pulses of air at a changing pitch, through a mouth that favors some tones."""
    n = len(pitch)
    wobble = band(rng.standard_normal(n), 8, 60)
    wobble /= np.abs(wobble).max() + 1e-9
    phase = np.cumsum(pitch * (1 + rough * wobble)) / RATE
    saw = 1 - 2 * (phase % 1)
    pulse = np.sign(saw) * np.abs(saw) ** 2.2
    # Every second pulse is weaker in a rough voice, which makes it growl.
    pulse *= 1 - rough * 1.2 * (np.floor(phase) % 2)
    source = pulse + breath * rng.standard_normal(n) * (0.4 + 0.6 * np.abs(saw))
    f = np.fft.rfftfreq(n * 2, 1 / RATE)
    shape = sum(a / (1 + ((f - c) / w) ** 2) for c, w, a in mouth) + 0.04
    return np.fft.irfft(np.fft.rfft(source, n * 2) * shape)[:n]


def cave(x, seconds=0.9, wet=0.28):
    """The echo of a tunnel."""
    x = x * np.minimum(np.arange(len(x))[::-1] / (0.03 * RATE), 1)  # So that it doesn't end in a click.
    tail = noise(seconds) * np.exp(-span(seconds) * 6.5 / seconds)
    tail = band(tail, 120, 3200)
    tail /= np.sqrt((tail ** 2).sum())
    n = len(x) + len(tail)
    echo = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(tail, n), n)
    return np.concatenate([x, np.zeros(len(tail))]) + echo * wet


def rocks(seconds, count, big=1.0, early=2.0):
    """Stones that fall and knock together, most of them at the start."""
    out = np.zeros(int(seconds * RATE))
    for _ in range(count):
        at = seconds * rng.beta(1, early) * 0.9
        size = rng.uniform(0.3, 1.0) * big
        pitch = rng.uniform(260, 900) / size
        stone = ring(0.12, [(pitch, 1, 55), (pitch * 1.63, 0.6, 80), (pitch * 2.41, 0.35, 110)])
        stone += band(noise(0.12), 500, 5000) * fall(span(0.12), 90) * 0.5
        put(out, stone, at, size * rng.uniform(0.2, 1))
    return out


def thump(seconds, pitch, drop=0.5, dies=9):
    t = span(seconds)
    return np.sin(2 * np.pi * np.cumsum(pitch * (drop + (1 - drop) * np.exp(-t * 18))) / RATE) * fall(t, dies, 0.003)


def clicks(seconds, rate, pitch, spread=0.3):
    """Hard little taps, at a rate that may change."""
    t = span(seconds)
    speed = np.broadcast_to(rate, t.shape)
    beat = np.floor(np.cumsum(speed) / RATE)
    out = np.zeros(len(t))
    for i in np.flatnonzero(np.diff(beat, prepend=-1)):
        p = pitch * rng.uniform(1 - spread, 1 + spread)
        tap = ring(0.035, [(p, 1, 160), (p * 1.71, 0.7, 210), (p * 2.9, 0.4, 260)])
        put(out, tap, i / RATE + rng.uniform(0, 0.006), rng.uniform(0.5, 1))
    return out


def drive(x, much):
    return np.tanh(x / (np.abs(x).max() + 1e-9) * much)


# ---------------------------------------------------------------- The deep

def deep_rumble():
    t = span(2.4)
    body = band(noise(2.4), 28, 130) * curve(t, (0, 0), (0.5, 1), (1.2, 0.7), (2.4, 0))
    groan = throat(curve(t, (0, 46), (0.9, 62), (2.4, 38)), 0.5, 0.3, ((110, 40, 1), (260, 60, 0.5))) * curve(t, (0.1, 0), (0.8, 1), (2.3, 0))
    out = body / np.abs(body).max() + groan / np.abs(groan).max() * 0.55
    put(out, rocks(1.7, 34, 0.7, 1.3), 0.6, 0.16)
    return cave(out)


def rock_burst():
    t = span(1.7)
    out = thump(1.7, 95, 0.4, 5) * 1.1
    out += band(noise(1.7), 90, 2600) * fall(t, 9) * 0.75
    out += rocks(1.7, 60, 1.2, 3.0) * 0.34
    out += band(noise(1.7), 900, 6000) * curve(t, (0, 0.1), (0.25, 0.12), (1.7, 0))
    return cave(out)


def slam():
    t = span(1.1)
    out = thump(1.1, 78, 0.5, 7) * 1.2 + band(noise(1.1), 120, 1800) * fall(t, 20) * 0.7
    out += rocks(1.1, 26, 1.0, 2.6) * 0.25
    return cave(out)


# ---------------------------------------------------------------- Creatures

def grub_chitter():
    t = span(0.95)
    taps = clicks(0.95, curve(t, (0, 16), (0.95, 46)), 1750) * curve(t, (0, 0.5), (0.8, 1), (0.95, 0.6))
    wet = throat(curve(t, (0, 88), (0.75, 150), (0.95, 120)), 0.45, 0.35, ((380, 70, 1), (900, 120, 0.7), (1900, 200, 0.3)))
    wet *= curve(t, (0, 0), (0.3, 0.6), (0.8, 1), (0.95, 0))
    return cave(taps * 0.55 + wet / np.abs(wet).max() * 0.8, 0.6, 0.2)


def grub_gnaw():
    out = np.zeros(int(1.5 * RATE))
    for i in range(6):
        t = span(0.24)
        bite = band(noise(0.24), 260, 2400) * np.abs(np.sin(2 * np.pi * (31 + i * 3) * t)) ** 3 * np.sin(np.pi * t / 0.24) ** 0.7
        put(out, bite, 0.03 + i * 0.235, rng.uniform(0.7, 1))
        put(out, ring(0.1, [(330, 1, 45), (720, 0.5, 60), (1490, 0.3, 90)]), 0.2 + i * 0.235, 0.7)
    return cave(out, 0.5, 0.16)


def grub_squeal():
    t = span(0.55)
    cry = throat(curve(t, (0, 340), (0.08, 720), (0.3, 560), (0.55, 260)), 0.28, 0.25, ((900, 180, 1), (2100, 260, 0.8), (3600, 400, 0.4)))
    return cave(drive(cry * curve(t, (0, 0), (0.03, 1), (0.3, 0.7), (0.55, 0)), 1.6), 0.6, 0.22)


def stalker_hiss():
    t = span(1.15)
    air = band(noise(1.15), 2100, 8200) + band(noise(1.15), 3600, 5200) * 1.3
    air *= curve(t, (0, 0), (0.25, 0.35), (0.85, 1), (1.15, 0)) * (1 + 0.45 * np.sin(2 * np.pi * np.cumsum(curve(t, (0, 21), (1.15, 38))) / RATE))
    legs = clicks(1.15, curve(t, (0, 9), (0.5, 24), (1.15, 30)), 2900, 0.35) * curve(t, (0, 1), (1.15, 0.4))
    return cave(air / np.abs(air).max() * 0.8 + legs * 0.3, 0.8, 0.25)


def stalker_shriek():
    t = span(0.8)
    high = curve(t, (0, 900), (0.1, 1500), (0.45, 1250), (0.8, 620)) * (1 + 0.07 * np.sin(2 * np.pi * 27 * t))
    cry = throat(high, 0.16, 0.35, ((1800, 300, 1), (3300, 380, 0.9), (5600, 600, 0.5)))
    cry += throat(high * 1.19, 0.2, 0.3, ((2600, 320, 1), (4700, 500, 0.6))) * 0.5
    return cave(drive(cry * curve(t, (0, 0), (0.03, 1), (0.5, 0.75), (0.8, 0)), 1.8), 0.9, 0.3)


def stalker_silk():
    out = np.zeros(int(1.3 * RATE))
    for i in range(4):
        t = span(0.3)
        pull = band(noise(0.3), 700, 5200) * np.sin(np.pi * t / 0.3) ** 2
        pull *= 1 + 0.9 * np.sin(2 * np.pi * np.cumsum(curve(t, (0, 70), (0.3, 190))) / RATE)
        put(out, pull, 0.02 + i * 0.27, 0.7)
        put(out, ring(0.07, [(520, 1, 70), (1230, 0.4, 90)]), 0.27 + i * 0.27, 0.5)
    return cave(out, 0.5, 0.16)


def delver_snort():
    t = span(1.2)
    out = np.zeros(len(t))
    for at, long in ((0.0, 0.34), (0.42, 0.4)):
        s = span(long)
        puff = band(noise(long), 180, 1900) * np.sin(np.pi * s / long) ** 0.6
        low = throat(curve(s, (0, 62), (long, 48)), 0.5, 0.4, ((240, 60, 1), (620, 110, 0.6))) * np.sin(np.pi * s / long)
        put(out, puff / np.abs(puff).max() * 0.55 + low / np.abs(low).max() * 0.7, at)
    scrape = band(noise(0.36), 500, 4200) * np.sin(np.pi * span(0.36) / 0.36) ** 2
    put(out, scrape, 0.16, 0.16)
    put(out, scrape, 0.66, 0.2)
    return cave(out)


def delver_roar():
    t = span(1.5)
    pitch = curve(t, (0, 58), (0.25, 104), (0.8, 92), (1.5, 50))
    cry = throat(pitch, 0.55, 0.35, ((310, 80, 1), (760, 130, 0.9), (1700, 260, 0.45)))
    cry += throat(pitch * 0.5, 0.4, 0.2, ((160, 60, 1), (420, 90, 0.6))) * 0.8
    out = drive(cry * curve(t, (0, 0), (0.12, 1), (0.9, 0.8), (1.5, 0)), 2.2)
    for i in range(7):  # Heavy feet under it.
        put(out, thump(0.2, 88, 0.5, 20), 0.25 + i * 0.17, 0.6)
    return cave(out, 1.1, 0.3)


def delver_grunt():
    t = span(0.5)
    cry = throat(curve(t, (0, 120), (0.12, 96), (0.5, 55)), 0.5, 0.3, ((340, 80, 1), (820, 140, 0.7), (1800, 260, 0.3)))
    return cave(drive(cry * curve(t, (0, 0), (0.03, 1), (0.25, 0.6), (0.5, 0)), 1.9), 0.7, 0.22)


# ---------------------------------------------------------------- Blows and weapons

def thwack():
    t = span(0.28)
    out = band(noise(0.28), 300, 3800) * fall(t, 42) + thump(0.28, 165, 0.45, 22)
    out += ring(0.28, [(640, 0.35, 48), (1180, 0.25, 60)])
    return cave(out, 0.4, 0.12)


def plate_clank():
    out = ring(0.6, [(840, 0.8, 16), (1330, 0.7, 20), (2210, 0.6, 26), (3470, 0.4, 34), (5120, 0.25, 50)])
    out += band(noise(0.6), 1500, 9000) * fall(span(0.6), 130) * 0.5 + thump(0.6, 150, 0.6, 26) * 0.5
    return cave(out, 0.6, 0.2)


PAN = [(412, 1.0, 4.2), (417, 0.7, 4.0), (1068, 0.8, 5.5), (1079, 0.5, 5.2), (1985, 0.6, 8), (2930, 0.45, 11), (4180, 0.3, 16), (5630, 0.2, 24)]


def skillet_clang():
    out = ring(1.1, PAN) + band(noise(1.1), 900, 9000) * fall(span(1.1), 90) * 0.8
    return cave(out, 0.7, 0.18)


def lid_gong():
    t = span(2.2)
    low = [(f * 0.56, a, d * 0.38) for f, a, d in PAN]
    swell = ring(2.2, [(236, 0.9, 1.3), (239, 0.8, 1.3), (618, 0.6, 1.8), (623, 0.5, 1.8), (1147, 0.5, 2.6)]) * np.minimum(t / 0.06, 1)
    return cave(ring(2.2, low) + swell * 0.8 + band(noise(2.2), 700, 7000) * fall(t, 80) * 0.5, 1.0, 0.25)


def boot_spring():
    t = span(0.95)
    spring = np.zeros(len(t))
    for k, (f, a) in enumerate(((150, 1.0), (305, 0.6), (471, 0.4), (980, 0.2))):
        bend = f * (1 + 0.55 * np.exp(-t * 7) + 0.16 * np.sin(2 * np.pi * 17 * t) * np.exp(-t * 3.2))
        spring += a * np.sin(2 * np.pi * np.cumsum(bend) / RATE + k) * np.exp(-t * (4 + k))
    out = spring * 0.7
    put(out, ring(0.2, [(900, 1, 50), (2400, 0.6, 70)]) + band(noise(0.2), 400, 5000) * fall(span(0.2), 60), 0.0, 0.7)
    air = band(noise(0.3), 500, 3000) * np.sin(np.pi * span(0.3) / 0.3) ** 2
    put(out, air, 0.02, 0.5)
    return cave(out, 0.5, 0.14)


def kettle_scream():
    t = span(0.75)
    steam = band(noise(0.75), 1300, 9500) * curve(t, (0, 0), (0.03, 1), (0.45, 0.7), (0.75, 0))
    note = curve(t, (0, 1700), (0.09, 2480), (0.5, 2560), (0.75, 1900)) * (1 + 0.006 * np.sin(2 * np.pi * 31 * t))
    phase = 2 * np.pi * np.cumsum(note) / RATE
    whistle = (np.sin(phase) + 0.35 * np.sin(phase * 2.01) + 0.15 * np.sin(phase * 3.02)) * curve(t, (0, 0), (0.08, 1), (0.5, 0.8), (0.75, 0))
    return cave(steam / np.abs(steam).max() * 0.9 + whistle * 0.28, 0.5, 0.16)


def jar_splat():
    out = np.zeros(int(0.9 * RATE))
    for _ in range(14):  # Broken clay.
        f = rng.uniform(1700, 5200)
        put(out, ring(0.12, [(f, 1, 50), (f * 1.53, 0.5, 70)]), rng.beta(1, 5) * 0.4, rng.uniform(0.1, 0.35))
    wet = band(noise(0.4), 180, 1500) * fall(span(0.4), 13, 0.01)
    put(out, wet, 0.01, 1.3)
    for _ in range(11):  # Blobs.
        s = span(0.07)
        f = rng.uniform(240, 620)
        put(out, np.sin(2 * np.pi * np.cumsum(f * (1 + 9 * s)) / RATE) * np.sin(np.pi * s / 0.07), 0.08 + rng.beta(1, 2) * 0.6, rng.uniform(0.15, 0.4))
    return cave(out, 0.4, 0.12)


def keg_blast():
    t = span(2.6)
    out = drive(thump(2.6, 120, 0.25, 2.6) * 1.5 + band(noise(2.6), 30, 900) * fall(t, 4.2, 0.004) * 1.1, 2.5)
    out += band(noise(2.6), 500, 8000) * fall(t, 16, 0.001) * 0.6
    out += rocks(2.6, 80, 1.1, 1.8) * 0.16
    return cave(out, 1.8, 0.45)


def throw_whoosh():
    t = span(0.34)
    out = band(noise(0.34), 350, 2600) * np.sin(np.pi * t / 0.34) ** 3
    return out


def oak_crack():
    out = np.zeros(int(1.0 * RATE))
    for i, at in enumerate((0.0, 0.05, 0.13, 0.2, 0.31, 0.47)):
        snap = band(noise(0.1), 700, 9000) * fall(span(0.1), 75, 0.0006) + ring(0.1, [(rng.uniform(380, 900), 0.9, 48), (rng.uniform(1200, 2300), 0.5, 70)])
        put(out, snap, at, 1.0 - i * 0.12)
    put(out, thump(0.5, 110, 0.5, 11), 0.02, 0.9)
    s = span(0.5)
    creak = throat(curve(s, (0, 70), (0.5, 128)), 0.7, 0.3, ((620, 90, 1), (1350, 150, 0.7))) * np.sin(np.pi * s / 0.5)
    put(out, creak / np.abs(creak).max(), 0.4, 0.3)
    return cave(out, 0.6, 0.18)


SOUNDS = {  # How loud each is at its loudest.
    deep_rumble: 0.8, rock_burst: 0.9, slam: 0.9, grub_chitter: 0.7, grub_gnaw: 0.7, grub_squeal: 0.6,
    stalker_hiss: 0.65, stalker_shriek: 0.55, stalker_silk: 0.6, delver_snort: 0.75, delver_roar: 0.9, delver_grunt: 0.75,
    thwack: 0.8, plate_clank: 0.65, skillet_clang: 0.75, lid_gong: 0.8, boot_spring: 0.75, kettle_scream: 0.6,
    jar_splat: 0.75, keg_blast: 0.95, throw_whoosh: 0.5, oak_crack: 0.8,
}


def main(folder):
    global rng
    for i, (make, loud) in enumerate(SOUNDS.items()):
        rng = np.random.default_rng(i + 1)
        x = band(make(), 25, 15000)
        x *= loud / np.abs(x).max()
        last = np.flatnonzero(np.abs(x) > 0.002)[-1] + 1
        x = x[:last]
        fade = min(len(x), int(0.02 * RATE))
        x[-fade:] *= np.linspace(1, 0, fade)
        with wave.open(str(folder / f"{make.__name__}.wav"), "wb") as file:
            file.setparams((1, 2, RATE, 0, "NONE", ""))
            file.writeframes((x * 32767).round().astype("<i2").tobytes())
        print(f"{make.__name__:16} {len(x) / RATE:.2f} s")


if __name__ == "__main__":
    main(Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).parent)
