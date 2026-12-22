#!/usr/bin/env python3
"""Add the Icon Composer document to Lime's generated iOS project."""
from pathlib import Path
import shutil
import sys

root = Path(__file__).resolve().parents[1]
ios = Path(sys.argv[1]).resolve()
source = root / "artStuff/matr4ss.icon"
destination = ios / "5Rubles/matr4ss.icon"
if destination.exists():
    shutil.rmtree(destination)
shutil.copytree(source, destination)
project = ios / "5Rubles.xcodeproj/project.pbxproj"
text = project.read_text()
file_id = "A77C00000000000000000001"
build_id = "A77C00000000000000000002"
if file_id not in text:
    markers = {
        "/* Begin PBXFileReference section */": (
            f'\n\t\t{file_id} /* matr4ss.icon */ = {{isa = PBXFileReference; '
            'lastKnownFileType = wrapper.icon; path = "5Rubles/matr4ss.icon"; sourceTree = SOURCE_ROOT; };'
        ),
        "/* Begin PBXBuildFile section */": (
            f'\n\t\t{build_id} /* matr4ss.icon in Resources */ = {{isa = PBXBuildFile; '
            f'fileRef = {file_id} /* matr4ss.icon */; }};'
        ),
    }
    for marker, entry in markers.items():
        if marker not in text:
            raise SystemExit(f"Missing Xcode project section {marker}")
        text = text.replace(marker, marker + entry, 1)
    lines = text.splitlines(keepends=True)
    for i, line in enumerate(lines):
        if "/* Images.xcassets */," in line:
            lines[i] += f"\t\t\t\t{file_id} /* matr4ss.icon */,\n"
        elif "/* Images.xcassets in Resources */," in line:
            lines[i] += f"\t\t\t\t{build_id} /* matr4ss.icon in Resources */,\n"
    text = "".join(lines)
if "ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;" not in text and "ASSETCATALOG_COMPILER_APPICON_NAME = matr4ss;" not in text:
    raise SystemExit("Missing app icon build setting")
text = text.replace("ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;",
                    "ASSETCATALOG_COMPILER_APPICON_NAME = matr4ss;")
project.write_text(text)
