#!/usr/bin/env python3
"""Backport Lime's UIScene support to the iOS library shipped with Lime 8.2.3."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import hashlib
import os
import shutil
import subprocess
import sys
import tempfile

root = Path(__file__).resolve().parents[1]
target = Path(sys.argv[1]).resolve()
original = root / ".haxelib/lime/8,2,3/ndll/iPhone/liblime.iphoneos-64.a"
expected = "bbb01ce4d7e2374c380340d41e2c96ab10aa67083ae8440d435153547bd76de0"
if hashlib.sha256(original.read_bytes()).hexdigest() != expected:
    raise SystemExit("Unexpected Lime iOS library. Review the UIScene backport for this version.")
if not target.parent.is_dir():
    raise SystemExit(f"Missing generated iOS library directory: {target.parent}")

sdk = subprocess.check_output(["xcrun", "--sdk", "iphoneos", "--show-sdk-path"], text=True).strip()
source = root / "native/ios/sdl"
members = {
    "SDL_uikitappdelegate.m": "b23ebe93b02563d9f59e73c5bb2a64.o",
    "SDL_uikitmodes.m": "057f3ae72faa529f75ba799c5e7550.o",
    "SDL_uikitvideo.m": "a1539bf73370924b2a51314b80910f.o",
    "SDL_uikitwindow.m": "e80fc62b87e92d4eae68fa8925c2bf.o",
}
with tempfile.TemporaryDirectory() as tmp:
    tmp = Path(tmp)

    def compile_source(item):
        name, member = item
        path = source / "src/video/uikit" / name
        subprocess.run([
            "xcrun", "--sdk", "iphoneos", "clang", "-arch", "arm64",
            "-isysroot", sdk, "-miphoneos-version-min=15.0", "-fobjc-arc", "-O2",
            "-I" + str(source / "include"), "-I" + str(source / "src"),
            "-I" + str(path.parent), "-c", str(path), "-o", str(tmp / member),
        ], check=True)

    with ThreadPoolExecutor(max_workers=4) as pool:
        list(pool.map(compile_source, members.items()))
    archive = tmp / "liblime.a"
    shutil.copyfile(original, archive)
    subprocess.run(["xcrun", "ar", "-r", str(archive), *map(str, (tmp / n for n in members.values()))], check=True)
    subprocess.run(["xcrun", "ranlib", str(archive)], check=True)
    shutil.copyfile(archive, target)
print(f"Applied UIScene support to {target}")
