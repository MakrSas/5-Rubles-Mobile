#!/usr/bin/env python3
"""Create an isolated Haxelib view using vendored and installed libraries."""
import argparse
import os
import subprocess
from pathlib import Path

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument("--haxelib", type=Path, help="Existing global Haxelib directory")
args = parser.parse_args()
global_lib = args.haxelib or Path(os.environ.get("HAXELIB_PATH", ""))
if not str(global_lib) or global_lib == Path("."):
    env = dict(os.environ)
    env.pop("HAXELIB_PATH", None)
    global_lib = Path(subprocess.check_output(
        ["haxelib", "config"], cwd=Path.home(), env=env, text=True
    ).strip())
global_lib = global_lib.resolve()
local = root / ".haxelib"
local.mkdir(exist_ok=True)
vendored = {
    "openfl": ("9,3,4", root / "vendor/releases/openfl-9.3.4"),
    "flixel-ui": ("2,6,1", root / "vendor/releases/flixel-ui-2.6.1"),
    "flxanimate": ("git", root / "vendor/redar-flxanimate/flxanimate-dev"),
    "extension-haptics": ("git", root / "vendor/extension-haptics"),
}
required = ["lime", "flixel", "flixel-addons", "hxcpp", "hxvlc",
            "linc_luajit", "hxdiscord_rpc"]
for name in required:
    src = global_lib / name
    if not (src / ".current").is_file():
        raise SystemExit(f"Missing installed library: {src}")
    dest = local / name
    if not dest.exists() and not dest.is_symlink():
        dest.symlink_to(src, target_is_directory=True)
for name, (version, src) in vendored.items():
    if not src.is_dir():
        raise SystemExit(f"Missing vendored library: {src}")
    dest = local / name
    if dest.is_symlink():
        raise SystemExit(f"Expected local directory, found symlink: {dest}")
    dest.mkdir(exist_ok=True)
    link = dest / version
    if not link.exists() and not link.is_symlink():
        link.symlink_to(src, target_is_directory=True)
    (dest / ".current").write_text(version.replace(",", "."))
print("Local Haxelib view ready:", local)
