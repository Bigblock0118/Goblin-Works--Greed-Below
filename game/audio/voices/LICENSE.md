# Goblinworks Voice Line Licensing & Attribution

All generated `.ogg` voice lines in `game/audio/voices/` are produced locally using **Kokoro-82M** (`kokoro-onnx` / `hexgrad/Kokoro-82M`) and shaped with Python/NumPy/SoundFile.

- **Model:** `kokoro-v1.0.onnx` & `voices-v1.0.bin` (Kokoro-82M)
- **License:** **Apache License 2.0**
- **Rights:** Full commercial and non-commercial rights to use, modify, pitch-shift, bundle, and distribute the generated audio files with *Goblinworks: Greed Below* with zero royalties.
- **Generator Script:** [generate.py](generate.py) (reads [lines.json](lines.json))
