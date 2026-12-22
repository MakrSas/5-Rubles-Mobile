#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
root="$PWD"
export HAXELIB_PATH="$root/.haxelib"
# Homebrew's dylibs can break ImageIO in Xcode's ibtoold/ictool.
unset DYLD_LIBRARY_PATH DYLD_FALLBACK_LIBRARY_PATH
mode="${BUILD_MODE:-dev}"
case "$mode" in
    dev) set -- ;;
    release) set -- -DRELEASE_BUILD ;;
    *) echo "BUILD_MODE must be dev or release" >&2; exit 1 ;;
esac

haxelib run lime update ios "$@"
plist="$root/export/$mode/ios/5Rubles/5Rubles-Info.plist"
if ! /usr/libexec/PlistBuddy -c "Print :UISupportedInterfaceOrientations" "$plist" | grep -qw UIInterfaceOrientationPortrait; then
    /usr/libexec/PlistBuddy -c "Add :UISupportedInterfaceOrientations:2 string UIInterfaceOrientationPortrait" "$plist"
fi
/usr/libexec/PlistBuddy -c "Set :UIFileSharingEnabled true" "$plist" 2>/dev/null || /usr/libexec/PlistBuddy -c "Add :UIFileSharingEnabled bool true" "$plist"
/usr/libexec/PlistBuddy -c "Set :LSSupportsOpeningDocumentsInPlace true" "$plist" 2>/dev/null || /usr/libexec/PlistBuddy -c "Add :LSSupportsOpeningDocumentsInPlace bool true" "$plist"
python3 port-tools/configure-ios-icon.py "$root/export/$mode/ios"
python3 port-tools/patch-ios-lime.py "$root/export/$mode/ios/5Rubles/lib/arm64/liblime.a"
project="$root/export/$mode/ios/5Rubles.xcodeproj"
haxe_dir="$root/export/$mode/ios/5Rubles/haxe"
ln -sfn "$root/sourceShaders" "$haxe_dir/sourceShaders"
derived="$root/export/ios-derived-$mode"
xcodebuild -project "$project" -scheme 5Rubles -configuration Release \
    -destination 'generic/platform=iOS' -derivedDataPath "$derived" \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= \
    CODE_SIGN_ENTITLEMENTS= build

app="$derived/Build/Products/Release-iphoneos/5Rubles.app"
test -x "$app/5Rubles"
output="$root/../Release/${IPA_NAME:-5 Rubles iPhone $mode V-Slice haptics unsigned.ipa}"
python3 port-tools/package-ios-unsigned.py "$app" "$output"
