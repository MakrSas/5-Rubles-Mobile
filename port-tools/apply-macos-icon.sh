#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
root="$PWD"
app="${1:?Pass the path to the macOS app bundle}"
app="$(cd "$(dirname "$app")" && pwd)/$(basename "$app")"
unset DYLD_LIBRARY_PATH DYLD_FALLBACK_LIBRARY_PATH
temp="$(mktemp -d)"
trap 'rm -rf "$temp"' EXIT
/usr/bin/xcrun actool "$root/artStuff/matr4ss.icon" --compile "$temp" \
    --platform macosx --minimum-deployment-target 13.0 --app-icon matr4ss \
    --output-partial-info-plist "$temp/icon.plist"
test -f "$temp/Assets.car"
test -f "$temp/matr4ss.icns"
cp "$temp/Assets.car" "$temp/matr4ss.icns" "$app/Contents/Resources/"
/usr/bin/python3 - "$app/Contents/Info.plist" "$temp/icon.plist" <<'PY'
import plistlib
import sys
from pathlib import Path
target, icon = map(Path, sys.argv[1:])
with target.open("rb") as f:
    info = plistlib.load(f)
with icon.open("rb") as f:
    info.update(plistlib.load(f))
with target.open("wb") as f:
    plistlib.dump(info, f)
PY
codesign --force --deep --sign - "$app"
