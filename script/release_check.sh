#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT="$ROOT_DIR/MacScope.xcodeproj"
SCHEME="MacScope"
CONFIGURATION="Release"
DERIVED_DATA_PATH="$ROOT_DIR/build/ReleaseDerivedData"
APP_BUNDLE="$DERIVED_DATA_PATH/Build/Products/$CONFIGURATION/MacScope.app"

cd "$ROOT_DIR"

xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration "$CONFIGURATION" \
  -derivedDataPath "$DERIVED_DATA_PATH" \
  build

if [[ ! -d "$APP_BUNDLE" ]]; then
  echo "Release app bundle not found at $APP_BUNDLE" >&2
  exit 1
fi

echo "== App metadata =="
plutil -p "$APP_BUNDLE/Contents/Info.plist" | rg 'CFBundleIdentifier|CFBundleShortVersionString|CFBundleVersion|LSUIElement|LSMinimumSystemVersion|LSApplicationCategoryType'

echo
echo "== Code signature =="
codesign -dvvv --entitlements :- "$APP_BUNDLE" 2>&1 || true

echo
echo "== Strict signature verification =="
codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"

echo
echo "== Gatekeeper assessment =="
if spctl -a -vv -t execute "$APP_BUNDLE"; then
  echo "Gatekeeper assessment passed."
else
  echo "Gatekeeper assessment did not pass. This is expected for local ad-hoc builds and must pass for notarized distribution builds." >&2
fi

echo
echo "Release check completed for $APP_BUNDLE"

