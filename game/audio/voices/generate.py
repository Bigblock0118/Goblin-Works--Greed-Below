"""Batch-generate Apache-2.0 licensed goblin voice lines as .ogg files using Kokoro-82M."""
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


def ensure_models():
    os.makedirs(MODELS_DIR, exist_ok=True)
    model_path = os.path.join(MODELS_DIR, "kokoro-v1.0.onnx")
    voices_path = os.path.join(MODELS_DIR, "voices-v1.0.bin")
    for url, path in [(MODEL_URL, model_path), (VOICES_URL, voices_path)]:
        if not os.path.exists(path):
            print(f"Downloading {os.path.basename(path)}...")
            urllib.request.urlretrieve(url, path)
    return model_path, voices_path


def shape_goblin(samples: np.ndarray, sr: int, pitch: float, grit: float) -> tuple[np.ndarray, int]:
    """Subtle pitch adjustment and clean normalization so voices stay natural and realistic."""
    if abs(pitch - 1.0) > 0.01:
        n_out = max(1, int(len(samples) / pitch))
        idx = np.linspace(0, len(samples) - 1, n_out)
        samples = np.interp(idx, np.arange(len(samples)), samples).astype(np.float32)
    if grit > 0.0:
        samples = np.tanh(samples * (1.0 + grit * 20.0)).astype(np.float32)
    peak = float(np.max(np.abs(samples))) if len(samples) else 1.0
    if peak > 0.0:
        samples = (samples / peak * 0.88).astype(np.float32)
    return samples, sr


def main():
    model_path, voices_path = ensure_models()
    kokoro = Kokoro(model_path, voices_path)
    with open(os.path.join(HERE, "lines.json"), "r", encoding="utf-8") as f:
        data = json.load(f)
    speakers = data["speakers"]
    for entry in data["lines"]:
        sp = speakers[entry["speaker"]]
        out_path = os.path.join(HERE, f"{entry['id']}.ogg")
        samples, sr = kokoro.create(entry["text"], voice=sp["voice"], speed=sp["speed"], lang="en-us")
        samples, sr = shape_goblin(samples, sr, sp["pitch"], sp["grit"])
        sf.write(out_path, samples, sr, format="OGG", subtype="VORBIS")
        print(f"Generated {entry['id']}.ogg ({len(samples)/sr:.2f}s)")


if __name__ == "__main__":
    main()
