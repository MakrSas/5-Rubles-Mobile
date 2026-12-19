#!/usr/bin/env python3
"""Compare the port's assets with the original 1.5 patch, without executing it."""

import argparse
import io
import json
import zlib
from pathlib import Path
from zipfile import ZipFile


NESTED_ARCHIVES = (
    "bin/plugins/misc/libjson_plugin.dll",
    "bin/plugins/access_output/libaccess_output_livehttps_plugin.dll",
    "bin/plugins/codec/libx256_plugin.dll",
)


def original_assets(archive):
    assets = {}
    with ZipFile(archive) as outer:
        for item in outer.infolist():
            if item.filename.startswith("bin/assets/") and not item.is_dir():
                assets[item.filename.removeprefix("bin/assets/")] = (
                    item.file_size, item.CRC, None
                )
        for member in NESTED_ARCHIVES:
            with ZipFile(io.BytesIO(outer.read(member))) as inner:
                for item in inner.infolist():
                    if not item.filename.startswith("assets/") or item.is_dir():
                        continue
                    name = item.filename.removeprefix("assets/")
                    script = inner.read(item) if name.endswith((".hx", ".lua")) else None
                    assets[name] = (item.file_size, item.CRC, script)
    return assets


def crc32_file(path):
    crc = 0
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            crc = zlib.crc32(chunk, crc)
    return crc


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("--assets", type=Path, default=Path("assets"))
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    original = original_assets(args.archive)
    local = {
        str(path.relative_to(args.assets)): path
        for path in args.assets.rglob("*")
        if path.is_file()
    }
    missing, changed, normalized_scripts = [], [], []
    for name, (size, crc, script) in sorted(original.items()):
        path = local.get(name)
        if path is None:
            missing.append(name)
        elif path.stat().st_size != size or crc32_file(path) != crc:
            changed.append(name)
            if script is not None and script.replace(b"\r\n", b"\n") != path.read_bytes().replace(b"\r\n", b"\n"):
                normalized_scripts.append(name)
    report = {
        "original_count": len(original),
        "identical_count": len(original) - len(missing) - len(changed),
        "missing": missing,
        "changed": changed,
        "changed_scripts_ignoring_line_endings": normalized_scripts,
        "added": sorted(local.keys() - original.keys()),
    }
    result = json.dumps(report, ensure_ascii=False, indent=2) + "\n"
    if args.output:
        args.output.write_text(result, encoding="utf-8")
    else:
        print(result, end="")
    return 1 if missing else 0


if __name__ == "__main__":
    raise SystemExit(main())
