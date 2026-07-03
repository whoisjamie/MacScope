#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ARCHIVE_PATH="$ROOT_DIR/build/Archive/MacScope.xcarchive"
APP_BUNDLE="$ARCHIVE_PATH/Products/Applications/MacScope.app"
DMG_DIR="$ROOT_DIR/build/DmgSource"
OUTPUT_DIR="$ROOT_DIR/build"

VERSION="$(plutil -extract CFBundleShortVersionString raw -o - "$ROOT_DIR/build/ReleaseDerivedData/Build/Products/Release/MacScope.app/Contents/Info.plist" 2>/dev/null || echo "0.1.0")"

cd "$ROOT_DIR"

echo "== Building Release archive =="
xcodebuild archive \
  -project MacScope.xcodeproj \
  -scheme MacScope \
  -configuration Release \
  -archivePath "$ARCHIVE_PATH" \
  CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO

if [[ ! -d "$APP_BUNDLE" ]]; then
  echo "Archive failed: app bundle not found." >&2
  exit 1
fi

echo "== Creating DMG =="
rm -rf "$DMG_DIR"
mkdir -p "$DMG_DIR"
cp -R "$APP_BUNDLE" "$DMG_DIR/"
ln -s /Applications "$DMG_DIR/Applications"

DMG_PATH="$OUTPUT_DIR/MacScope-$VERSION.dmg"
hdiutil create \
  -volname "MacScope" \
  -srcfolder "$DMG_DIR" \
  -ov -format UDZO \
  "$DMG_PATH"

rm -rf "$DMG_DIR"

echo ""
echo "== DMG created =="
echo "$DMG_PATH"
echo ""
echo "To distribute to a friend:"
echo "  1. Share the DMG file"
echo "  2. Your friend must right-click → Open the app on first launch"
echo "     (or use: xattr -dr com.apple.quarantine /Applications/MacScope.app)"
echo ""
echo "To install yourself:"
echo "  Open the DMG and drag MacScope.app to Applications"
