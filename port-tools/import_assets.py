#!/usr/bin/env python3
"""Import the game ZIP, including the three ZIPs disguised as DLLs."""
import argparse
import io
import shutil
import zipfile
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[1]
HIDDEN = (
    "bin/plugins/access_output/libaccess_output_livehttps_plugin.dll",
    "bin/plugins/codec/libx256_plugin.dll",
    "bin/plugins/misc/libjson_plugin.dll",
)

def extract(archive, prefix):
    count = 0
    for item in archive.infolist():
        path = PurePosixPath(item.filename)
        if item.is_dir() or not item.filename.startswith(prefix):
            continue
        if ".." in path.parts or path.is_absolute():
            raise ValueError(f"Unsafe archive path: {path}")
        relative = PurePosixPath(item.filename[len(prefix):])
        if ".." in relative.parts or relative.is_absolute():
            raise ValueError(f"Unsafe archive path: {relative}")
        dest = ROOT / "assets" / Path(*relative.parts)
        if not dest.resolve().is_relative_to((ROOT / "assets").resolve()):
            raise ValueError(f"Unsafe destination: {dest}")
        dest.parent.mkdir(parents=True, exist_ok=True)
        with archive.open(item) as src, dest.open("wb") as dst:
            shutil.copyfileobj(src, dst)
        count += 1
    return count

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("archive", type=Path)
    args = parser.parse_args()
    with zipfile.ZipFile(args.archive) as outer:
        print("Game assets:", extract(outer, "bin/assets/"))
        for name in HIDDEN:
            # Nested archives are small enough to read in memory.
            with zipfile.ZipFile(io.BytesIO(outer.read(name))) as inner:
                print(name, extract(inner, "assets/"))

if __name__ == "__main__":
    main()
