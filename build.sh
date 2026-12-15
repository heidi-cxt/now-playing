#!/bin/bash
# Builds lyrics.app without Xcode, using only the Command Line Tools.
#
# Xcode's ibtool/actool are not part of the Command Line Tools, so the compiled
# storyboard and asset catalog are reused from a previous Xcode build (PREBUILT).
# Swift sources are recompiled from source every time. If you edit
# Base.lproj/Main.storyboard or Assets.xcassets you need real Xcode to recompile
# those two, then point PREBUILT at that build.
set -euo pipefail

PREBUILT="${PREBUILT:-$HOME/Desktop/player.app}"
DEST="${DEST:-/Applications/lyrics.app}"
TARGET="arm64-apple-macos14.0"

cd "$(dirname "$0")"
SDK="$(xcrun --show-sdk-path)"

for res in "Contents/Resources/Base.lproj/Main.storyboardc" "Contents/Resources/Assets.car"; do
  [ -e "$PREBUILT/$res" ] || { echo "missing $res in $PREBUILT" >&2; exit 1; }
done

STAGE="$(mktemp -d)/lyrics.app"
mkdir -p "$STAGE/Contents/MacOS" "$STAGE/Contents/Resources"

echo "compiling swift sources..."
swiftc -O -sdk "$SDK" -target "$TARGET" -o "$STAGE/Contents/MacOS/lyrics" lyrics/*.swift

cp -R "$PREBUILT/Contents/Resources/Base.lproj" "$STAGE/Contents/Resources/"
cp "$PREBUILT/Contents/Resources/Assets.car"    "$STAGE/Contents/Resources/"
printf 'APPL????' > "$STAGE/Contents/PkgInfo"

# Project Info.plist + the bundle keys Xcode injects via GENERATE_INFOPLIST_FILE.
cp lyrics/Info.plist "$STAGE/Contents/Info.plist"
P="$STAGE/Contents/Info.plist"
add() { plutil -insert "$1" "$2" "$3" "$P"; }
add CFBundleExecutable   -string lyrics
add CFBundleIdentifier   -string heidi.lyrics
add CFBundleName         -string lyrics
add CFBundleDisplayName  -string lyrics
add CFBundlePackageType  -string APPL
add CFBundleInfoDictionaryVersion -string 6.0
add CFBundleShortVersionString    -string 1.0
add CFBundleVersion      -string 1
add CFBundleDevelopmentRegion -string en
add CFBundleIconName     -string AppIcon
add LSMinimumSystemVersion -string 14.0
add NSMainStoryboardFile -string Main
add NSPrincipalClass     -string NSApplication
add NSHighResolutionCapable -bool YES

# Ad-hoc signature: there is no Developer ID in the keychain. Good enough to run
# locally, but macOS may re-ask for Automation access after each rebuild because
# the ad-hoc signing identity changes.
xattr -cr "$STAGE"
codesign --force --deep --sign - --entitlements lyrics/lyrics.entitlements \
         --options runtime --timestamp=none "$STAGE"
codesign --verify --deep --strict "$STAGE"

pkill -f "$(basename "$DEST")/Contents/MacOS/lyrics" 2>/dev/null || true
rm -rf "$DEST"
mkdir -p "$(dirname "$DEST")"
cp -R "$STAGE" "$DEST"
rm -rf "$(dirname "$STAGE")"
echo "built $DEST"
