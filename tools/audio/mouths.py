#!/usr/bin/env python3
"""Measures how loud each voice line is, thirty times a second, for the goblins' jaws to follow.

Writes game/audio/voices/mouths.json: for each line, one digit from 0 (shut) to 9 a step.
Run it again after a line is recorded or changed. Needs ffmpeg.
"""
import array
import json
import pathlib
import subprocess

RATE = 16000
STEPS = 30
voices = pathlib.Path(__file__).resolve().parents[2] / "game" / "audio" / "voices"
found = {}
for path in sorted(voices.glob("*.ogg")):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"],
                         check=True, capture_output=True).stdout
    samples = array.array("f", raw)
    size = RATE // STEPS
    loud = [(sum(s * s for s in samples[i:i + size]) / size) ** 0.5 for i in range(0, len(samples), size)]
    top = sorted(loud)[int(len(loud) * 0.95)] or 1.0
    # Quiet breaths leave the mouth shut.
    found[path.stem] = "".join(str(round(9 * min(1.0, max(0.0, v / top - 0.08) / 0.92) ** 0.8)) for v in loud)
(voices / "mouths.json").write_text(json.dumps(found, indent="\t") + "\n")
print(len(found), "lines")
