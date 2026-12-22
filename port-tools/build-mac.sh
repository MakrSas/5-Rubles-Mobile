#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
export HAXELIB_PATH="$PWD/.haxelib"
unset DYLD_LIBRARY_PATH DYLD_FALLBACK_LIBRARY_PATH
build_start=$(mktemp)
trap 'rm -f "$build_start"' EXIT
haxelib run lime build mac
# Lime copies the external assets into the application bundle.
test -x export/dev/macos/bin/5Rubles.app/Contents/MacOS/5Rubles
test export/dev/macos/bin/5Rubles.app/Contents/MacOS/5Rubles -nt "$build_start" || {
    echo "The macOS executable was not rebuilt." >&2
    exit 1
}
./port-tools/apply-macos-icon.sh export/dev/macos/bin/5Rubles.app
