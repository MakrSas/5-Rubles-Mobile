#!/usr/bin/env python3
"""Build seekable Freeplay peak tables from the original instrumental files.

Each table uses the game's 256 PCM frames per point and stores channel
minimum/maximum pairs. Requires ffmpeg and ffprobe on PATH.
"""
import array
import hashlib
import json
import pathlib
import struct
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets"
OUT = ASSETS / "data" / "freeplay-waveforms"
HEADER = struct.Struct("<4s6I32s")
POINT = struct.Struct("<hh")
SAMPLES_PER_POINT = 256


def build(source, destination):
    info = json.loads(subprocess.check_output([
        "ffprobe", "-v", "error", "-select_streams", "a:0",
        "-show_entries", "stream=sample_rate,channels", "-of", "json", str(source)
    ]))["streams"][0]
    rate, channels = int(info["sample_rate"]), int(info["channels"])
    digest = hashlib.sha256(source.read_bytes()).digest()
    process = subprocess.Popen([
        "ffmpeg", "-v", "error", "-i", str(source), "-map", "0:a:0",
        "-f", "s16le", "-acodec", "pcm_s16le", "-"
    ], stdout=subprocess.PIPE)
    payload = bytearray()
    while block := process.stdout.read(SAMPLES_PER_POINT * channels * 2):
        if len(block) % (channels * 2):
            raise ValueError(f"Incomplete PCM frame in {source}")
        samples = array.array("h", block)
        if sys.byteorder != "little":
            samples.byteswap()
        for channel in range(channels):
            values = samples[channel::channels]
            payload.extend(POINT.pack(min(values), max(values)))
    process.stdout.close()
    if process.wait():
        raise RuntimeError(f"ffmpeg failed for {source}")
    count = len(payload) // (channels * POINT.size)
    destination.write_bytes(HEADER.pack(
        b"RFW1", rate, channels, 16, SAMPLES_PER_POINT, count,
        source.stat().st_size, digest
    ) + payload)
    print(f"{source.parent.name}: {count} points")


def main():
    mixes = json.loads((ASSETS / "data/freeplay-mixes.json").read_text())
    OUT.mkdir(parents=True, exist_ok=True)
    for base, data in mixes.items():
        names = [base] + [mix["r_song"] for mix in data.get("mixes", [])]
        for name in names:
            key = name.lower().replace(" ", "-")
            source = ASSETS / "songs" / key / "Inst.ogg"
            build(source, OUT / (key + ".bin"))


if __name__ == "__main__":
    main()
