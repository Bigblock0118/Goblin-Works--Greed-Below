"""Record the goblin voice lines in lines.json with ElevenLabs, as .ogg files.

Each speaker is a goblin voice designed in ElevenLabs ("voice_id" in
lines.json). "say" is the line as performed, with [tags] that direct the acting.
"text" is what the subtitle shows.

Needs Python 3.10 or newer, ffmpeg on PATH, and an ElevenLabs API key in the
ELEVENLABS_API_KEY environment variable. Never put the key in a file here.
The voices belong to the account that designed them, so use that account's key.

Usage:
    python generate.py                  # every line (spends credits)
    python generate.py qm_intro bark_jam
"""
import json
import os
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
API = "https://api.elevenlabs.io/v1/text-to-speech/{voice_id}?output_format=mp3_44100_128"
# Trim silence at both ends, then bring every line to the same loudness.
TRIM = "silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.04"
FILTERS = f"{TRIM},areverse,{TRIM},areverse,loudnorm=I=-16:TP=-1.5:LRA=11"


def speak(voice_id: str, model: str, text: str) -> bytes:
    headers = {"Content-Type": "application/json"}
    key = os.environ.get("ELEVENLABS_API_KEY")
    if key:  # Without it, a proxy that adds the key itself can still be used.
        headers["xi-api-key"] = key
    body = json.dumps({"text": text, "model_id": model}).encode()
    request = urllib.request.Request(API.format(voice_id=voice_id), body, headers)
    try:
        with urllib.request.urlopen(request, timeout=180) as response:
            return response.read()
    except urllib.error.HTTPError as error:
        sys.exit(f"ElevenLabs refused ({error.code}): {error.read()[:400].decode(errors='replace')}")


def main() -> None:
    with open(os.path.join(HERE, "lines.json"), "r", encoding="utf-8") as f:
        data = json.load(f)
    wanted = set(sys.argv[1:])
    unknown = wanted - {entry["id"] for entry in data["lines"]}
    if unknown:
        sys.exit(f"Not in lines.json: {', '.join(sorted(unknown))}")
    for entry in data["lines"]:
        if wanted and entry["id"] not in wanted:
            continue
        voice_id = data["speakers"][entry["speaker"]]["voice_id"]
        audio = speak(voice_id, data["model"], entry.get("say", entry["text"]))
        out_path = os.path.join(HERE, f"{entry['id']}.ogg")
        with tempfile.TemporaryDirectory() as folder:
            source = os.path.join(folder, "line.mp3")
            with open(source, "wb") as f:
                f.write(audio)
            subprocess.run(
                ["ffmpeg", "-y", "-loglevel", "error", "-i", source, "-af", FILTERS,
                 "-ar", "44100", "-ac", "1", "-c:a", "libvorbis", "-q:a", "5", out_path],
                check=True,
            )
        print(f"Recorded {entry['id']}.ogg", flush=True)


if __name__ == "__main__":
    main()
