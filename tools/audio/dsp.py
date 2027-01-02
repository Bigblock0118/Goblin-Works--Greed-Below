"""Small helpers for cutting, layering and levelling recordings. Needs numpy and ffmpeg."""
import pathlib
import subprocess
import time
import wave

import numpy as np

SR = 32000
CACHE = pathlib.Path(__file__).parent / "cache"


def source(ref: str) -> np.ndarray:
    """A freesound preview, named "folder/id_user", as mono samples."""
    CACHE.mkdir(exist_ok=True)
    path = CACHE / (ref.split("/")[1].split("_")[0] + ".mp3")
    if not path.exists():
        url = "https://cdn.freesound.org/previews/%s-hq.mp3" % ref
        for attempt in range(4):
            if subprocess.run(["curl", "-sfL", "-m", "90", "-o", str(path), url]).returncode == 0:
                break
            time.sleep(10 * (attempt + 1))
        else:
            raise SystemExit("could not fetch " + url)
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(float)


def cut(x, start, long, fade_in=0.004, fade_out=0.05):
    out = x[int(start * SR):int((start + long) * SR)].copy()
    a, b = min(len(out), int(fade_in * SR)), min(len(out), int(fade_out * SR))
    out[:a] *= np.linspace(0, 1, a)
    out[len(out) - b:] *= np.linspace(1, 0, b)
    return out


def speed(x, rate):
    """Below 1 is slower, deeper and heavier."""
    return np.interp(np.arange(0, len(x) - 1, rate), np.arange(len(x)), x)


def band(x, low=0, high=None):
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    gain = np.ones_like(f)
    if low:
        gain *= 1 / (1 + (low / np.maximum(f, 1e-3)) ** 4)
    if high:
        gain *= 1 / (1 + (f / high) ** 4)
    return np.fft.irfft(spec * gain, len(x))


def norm(x, peak=0.8):
    return x * (peak / max(1e-9, np.abs(x).max()))


def level(x, rms_db, ceiling=0.89):
    """Set loudness, then soften any peaks that would pass the ceiling."""
    x = x * (10 ** (rms_db / 20) / max(1e-9, np.sqrt((x ** 2).mean())))
    knee = ceiling * 0.7
    loud = np.abs(x) > knee
    x[loud] = np.sign(x[loud]) * (knee + (ceiling - knee) * np.tanh((np.abs(x[loud]) - knee) / (ceiling - knee)))
    return x


def mix(long, *layers):
    """Layers are (seconds, samples, gain)."""
    out = np.zeros(int(long * SR))
    for at, x, gain in layers:
        i = int(at * SR)
        n = min(len(x), len(out) - i)
        out[i:i + n] += x[:n] * gain
    return out


def loop(x, fade=0.5):
    """Folds the tail into the head so the end runs into the start."""
    n = int(fade * SR)
    t = np.linspace(0, np.pi / 2, n)
    out = x[:-n].copy()
    out[:n] = out[:n] * np.sin(t) + x[-n:] * np.cos(t)
    return out


def echo(x, tail=1.2, wet=0.3, seed=7):
    """A stone room: decaying noise as the room's response."""
    rng = np.random.default_rng(seed)
    n = int(tail * SR)
    room = rng.standard_normal(n) * np.exp(-np.arange(n) / (n / 5))
    room[:int(0.03 * SR)] = 0
    room = band(room, 150, 3500)
    size = len(x) + n
    far = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(room, size), size)
    far *= np.abs(x).max() / max(1e-9, np.abs(far).max())
    return np.pad(x, (0, n)) + far * wet


def write(path, x):
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
