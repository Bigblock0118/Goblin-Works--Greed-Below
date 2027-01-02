"""Batch-generate Apache-2.0 licensed goblin voice lines as .ogg files using Kokoro-82M.

Applies a pure-NumPy Goblin Vocal Tract DSP pipeline:
  1. WSOLA time-stretch + linear resampling to raise F0 and formants upward
     (smaller goblin skull/throat) while keeping snappy energetic tempo.
  2. FFT vocal-tract EQ (high-pass human chest boom, scoop boxy low-mids,
     boost nasal/snout formant, gently roll off harsh hiss).
  3. Subtle midband rasp/grit, silence trim, and peak normalization.
"""
import json
import os
import urllib.request
import numpy as np
import soundfile as sf
from kokoro_onnx import Kokoro

HERE = os.path.dirname(os.path.abspath(__file__))
MODELS_DIR = os.path.abspath(os.path.join(HERE, "..", "..", "..", "..", "tools", "kokoro-models"))
MODEL_URL = "https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/kokoro-v1.0.onnx"
VOICES_URL = "https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/voices-v1.0.bin"


def ensure_models() -> tuple[str, str]:
    os.makedirs(MODELS_DIR, exist_ok=True)
    model_path = os.path.join(MODELS_DIR, "kokoro-v1.0.onnx")
    voices_path = os.path.join(MODELS_DIR, "voices-v1.0.bin")
    for url, path in [(MODEL_URL, model_path), (VOICES_URL, voices_path)]:
        if not os.path.exists(path):
            print(f"Downloading {os.path.basename(path)}...")
            urllib.request.urlretrieve(url, path)
    return model_path, voices_path


def wsola_stretch(samples: np.ndarray, sr: int, stretch: float) -> np.ndarray:
    """Waveform Similarity Overlap-Add time stretch without metallic phase smear."""
    if abs(stretch - 1.0) < 0.01 or len(samples) < int(sr * 0.05):
        return samples.astype(np.float32)
    win_len = int(sr * 0.024)  # 24 ms Hann window
    if win_len % 2 == 1:
        win_len += 1
    hop_syn = int(sr * 0.009)  # 9 ms synthesis hop
    tol = int(sr * 0.007)      # +-7 ms search window for pitch-period lock
    hop_ana = hop_syn / stretch
    window = np.hanning(win_len).astype(np.float32)

    out_len = int(np.ceil(len(samples) * stretch)) + win_len
    out = np.zeros(out_len, dtype=np.float32)
    norm = np.zeros(out_len, dtype=np.float32)

    # First frame copied verbatim.
    first = samples[:win_len]
    if len(first) < win_len:
        first = np.pad(first, (0, win_len - len(first)))
    out[:win_len] += first * window
    norm[:win_len] += window * window

    prev_src = 0
    syn_pos = hop_syn
    k = 1
    max_start = len(samples) - win_len
    while syn_pos + win_len < out_len and max_start > 0:
        ideal = int(round(k * hop_ana))
        if ideal >= max_start:
            break
        # Reference tail from the previous analysis frame continuing smoothly.
        ref_start = prev_src + hop_syn
        ref_end = min(ref_start + win_len, len(samples))
        ref_len = ref_end - ref_start
        best_src = ideal
        if ref_len > win_len // 2:
            ref = samples[ref_start:ref_start + ref_len]
            lo = max(0, ideal - tol)
            hi = min(max_start, ideal + tol)
            if hi > lo:
                ref_norm = float(np.linalg.norm(ref)) + 1e-8
                # Search best normalized cross-correlation in [lo, hi].
                best_score = -1e9
                step = 2 if (hi - lo) > 200 else 1
                for cand in range(lo, hi + 1, step):
                    seg = samples[cand:cand + ref_len]
                    score = float(np.dot(ref, seg)) / (ref_norm * (float(np.linalg.norm(seg)) + 1e-8))
                    if score > best_score:
                        best_score = score
                        best_src = cand
        frame = samples[best_src:best_src + win_len]
        out[syn_pos:syn_pos + win_len] += frame * window
        norm[syn_pos:syn_pos + win_len] += window * window
        prev_src = best_src
        syn_pos += hop_syn
        k += 1

    valid = norm > 1e-5
    out[valid] /= norm[valid]
    end_idx = min(out_len, syn_pos + win_len)
    return out[:end_idx].astype(np.float32)


def goblin_eq(samples: np.ndarray, sr: int, nasal_hz: float) -> np.ndarray:
    """FFT vocal-tract EQ: cut chest boom, dip boxy mids, lift nasal snout formant."""
    n = len(samples)
    if n == 0:
        return samples
    freqs = np.fft.rfftfreq(n, d=1.0 / sr)
    spec = np.fft.rfft(samples)

    # Smooth high-pass below 185 Hz (removes deep adult chest resonance).
    hp = np.clip((freqs - 110.0) / 110.0, 0.0, 1.0)
    hp = hp * hp * (3.0 - 2.0 * hp)
    hp = np.where(freqs < 110.0, 0.08, hp)

    # -3.5 dB dip around 400 Hz (clears boxy human warmth).
    box_db = -3.5 * np.exp(-0.5 * ((np.log2(np.maximum(freqs, 20.0) / 400.0)) / 0.45) ** 2)

    # +4.5 dB nasal/snout formant presence bell centered at nasal_hz (Q ~ 1.6).
    nasal_db = 4.5 * np.exp(-0.5 * ((np.log2(np.maximum(freqs, 20.0) / max(nasal_hz, 800.0))) / 0.42) ** 2)

    # Gentle high-cut roll-off above 7600 Hz (avoids fizzy digital hiss).
    lp = np.clip((9800.0 - freqs) / 2200.0, 0.0, 1.0)
    lp = lp * lp * (3.0 - 2.0 * lp)
    lp = np.where(freqs > 9800.0, 0.05, lp)

    gain = hp * lp * (10.0 ** ((box_db + nasal_db) / 20.0))
    out = np.fft.irfft(spec * gain, n=n).astype(np.float32)
    return out


def midband_rasp(samples: np.ndarray, sr: int, grit: float) -> np.ndarray:
    """Apply mild asymmetric raspy drive strictly in the 300-3200 Hz band."""
    if grit <= 0.0 or len(samples) == 0:
        return samples
    n = len(samples)
    freqs = np.fft.rfftfreq(n, d=1.0 / sr)
    spec = np.fft.rfft(samples)
    lo = np.clip((freqs - 240.0) / 120.0, 0.0, 1.0)
    hi = np.clip((3600.0 - freqs) / 600.0, 0.0, 1.0)
    band = lo * hi
    mid = np.fft.irfft(spec * band, n=n).astype(np.float32)
    peak = float(np.max(np.abs(mid)))
    if peak < 1e-6:
        return samples
    mid_n = mid / peak
    # Slight asymmetry adds goblin vocal-fold fry/rasp without turning into radio fuzz.
    driven = np.tanh((mid_n + 0.06 * mid_n * mid_n) * (1.0 + grit * 4.5))
    driven = (driven / max(float(np.max(np.abs(driven))), 1e-6)) * peak
    blend = float(np.clip(grit * 0.45, 0.0, 0.5))
    return ((samples - mid * blend) + driven * blend).astype(np.float32)


def trim_silence(samples: np.ndarray, sr: int, threshold: float = 0.004, pad_ms: float = 40.0) -> np.ndarray:
    active = np.where(np.abs(samples) >= threshold)[0]
    if len(active) == 0:
        return samples
    pad = int(sr * pad_ms / 1000.0)
    start = max(0, int(active[0]) - pad)
    end = min(len(samples), int(active[-1]) + pad)
    return samples[start:end]


def shape_goblin(samples: np.ndarray, sr: int, semitones: float, tempo: float, nasal_hz: float, grit: float) -> tuple[np.ndarray, int]:
    """Transform clean Kokoro speech into a snappy, expressive fantasy goblin voice."""
    samples = np.asarray(samples, dtype=np.float32)
    if samples.ndim > 1:
        samples = samples.mean(axis=1)
    pitch_ratio = 2.0 ** (semitones / 12.0)
    stretch = pitch_ratio / max(tempo, 0.5)
    stretched = wsola_stretch(samples, sr, stretch)
    if abs(pitch_ratio - 1.0) > 0.005:
        n_out = max(1, int(len(stretched) / pitch_ratio))
        idx = np.linspace(0, len(stretched) - 1, n_out)
        samples = np.interp(idx, np.arange(len(stretched)), stretched).astype(np.float32)
    else:
        samples = stretched
    samples = goblin_eq(samples, sr, nasal_hz)
    samples = midband_rasp(samples, sr, grit)
    samples = trim_silence(samples, sr)
    peak = float(np.max(np.abs(samples))) if len(samples) else 1.0
    if peak > 0.0:
        samples = (samples / peak * 0.88).astype(np.float32)
    return samples, sr


def main() -> None:
    model_path, voices_path = ensure_models()
    kokoro = Kokoro(model_path, voices_path)
    with open(os.path.join(HERE, "lines.json"), "r", encoding="utf-8") as f:
        data = json.load(f)
    speakers = data["speakers"]
    for entry in data["lines"]:
        sp = speakers[entry["speaker"]]
        voice = sp["voice"]
        lang = "en-gb" if voice.startswith("b") else "en-us"
        out_path = os.path.join(HERE, f"{entry['id']}.ogg")
        samples, sr = kokoro.create(entry["text"], voice=voice, speed=float(sp["speed"]), lang=lang)
        samples, sr = shape_goblin(
            samples,
            sr,
            semitones=float(sp.get("semitones", 0.0)),
            tempo=float(sp.get("tempo", 1.0)),
            nasal_hz=float(sp.get("nasal_hz", 1800.0)),
            grit=float(sp.get("grit", 0.0)),
        )
        sf.write(out_path, samples, sr, format="OGG", subtype="VORBIS")
        print(f"Generated {entry['id']}.ogg ({len(samples)/sr:.2f}s, {voice}, {lang})")


if __name__ == "__main__":
    main()
