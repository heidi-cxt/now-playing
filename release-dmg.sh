#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "xcodebuild not found. Install full Xcode from the App Store, then run:"
  echo "sudo xcode-select -switch /Applications/Xcode.app/Contents/Developer"
  exit 1
fi

if ! xcodebuild -version 2>/dev/null | grep -q "Xcode"; then
  echo "Full Xcode is not active. Run:"
  echo "sudo xcode-select -switch /Applications/Xcode.app/Contents/Developer"
  exit 1
fi

APP_NAME="lyrics"
TEAM_ID="${TEAM_ID:-YOUR_TEAM_ID}"
DEVELOPER_NAME="${DEVELOPER_NAME:-YOUR_NAME}"
APPLE_ID="${APPLE_ID:-you@example.com}"
APP_PASSWORD="${APP_PASSWORD:-APP_SPECIFIC_PASSWORD}"
BUNDLE_ID="${BUNDLE_ID:-heidi.lyrics}"
ARCHIVE_PATH="$PROJECT_DIR/build/${APP_NAME}.xcarchive"
EXPORT_PATH="$PROJECT_DIR/build/export"
DMG_PATH="$PROJECT_DIR/build/${APP_NAME}.dmg"
IDENTITY="Developer ID Application: ${DEVELOPER_NAME} (${TEAM_ID})"

if [[ "$TEAM_ID" == "YOUR_TEAM_ID" || "$DEVELOPER_NAME" == "YOUR_NAME" || "$APPLE_ID" == "you@example.com" || "$APP_PASSWORD" == "APP_SPECIFIC_PASSWORD" ]]; then
  echo "Update the placeholders in this script before running it."
  echo "Set TEAM_ID, DEVELOPER_NAME, APPLE_ID, and APP_PASSWORD in your shell, or edit the script."
  exit 1
fi

mkdir -p "$PROJECT_DIR/build"

xcodebuild -project "$PROJECT_DIR/lyrics.xcodeproj" \
  -scheme "$APP_NAME" \
  -configuration Release \
  -archivePath "$ARCHIVE_PATH" \
  -destination 'generic/platform=macOS' \
  clean archive \
  DEVELOPMENT_TEAM="$TEAM_ID" \
  CODE_SIGN_IDENTITY="$IDENTITY" \
  PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID"

xcodebuild -exportArchive \
  -archivePath "$ARCHIVE_PATH" \
  -exportOptionsPlist "$PROJECT_DIR/exportOptions.plist" \
  -exportPath "$EXPORT_PATH"

APP_BUNDLE="$EXPORT_PATH/${APP_NAME}.app"

if [[ ! -d "$APP_BUNDLE" ]]; then
  echo "Exported app not found at $APP_BUNDLE"
  exit 1
fi

codesign --force --deep --options runtime --timestamp \
  --sign "$IDENTITY" "$APP_BUNDLE"

spctl --assess --type execute --verbose "$APP_BUNDLE"

xcrun notarytool submit "$APP_BUNDLE" \
  --apple-id "$APPLE_ID" \
  --team-id "$TEAM_ID" \
  --password "$APP_PASSWORD" \
  --wait

xcrun stapler staple "$APP_BUNDLE"

rm -f "$DMG_PATH"
hdiutil create -volname "$APP_NAME" -srcfolder "$APP_BUNDLE" -ov -format UDZO "$DMG_PATH"

echo "DMG created at: $DMG_PATH"
