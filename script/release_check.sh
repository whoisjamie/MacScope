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
plutil -p "$APP_BUNDLE/Contents/Info.plist" | grep -E 'CFBundleIdentifier|CFBundleShortVersionString|CFBundleVersion|LSUIElement|LSMinimumSystemVersion|LSApplicationCategoryType'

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
echo "== Running tests =="
xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration "$CONFIGURATION" \
  -derivedDataPath "$DERIVED_DATA_PATH" \
  test | grep -E "passed|failed|TEST SUCCEEDED|TEST FAILED"

echo
echo "== Validating collectors =="
SUPPORT_DIR="$HOME/Library/Application Support/MacScope"
METRICS_FILE="$SUPPORT_DIR/MetricSamples.json"
ALERTS_FILE="$SUPPORT_DIR/AlertEvents.json"

echo "Metrics storage: $METRICS_FILE"
if [[ -f "$METRICS_FILE" ]]; then
  echo "  MetricSamples exists: $(stat -f '%z' "$METRICS_FILE") bytes"
  if grep -q '"cpuUsage"' "$METRICS_FILE" 2>/dev/null; then
    echo "  CPU metric samples: present"
  fi
  if grep -q '"memoryUsage"' "$METRICS_FILE" 2>/dev/null; then
    echo "  Memory metric samples: present"
  fi
else
  echo "  No MetricSamples.json yet (expected on first run)"
fi

if [[ -f "$ALERTS_FILE" ]]; then
  echo "  AlertEvents exists: $(stat -f '%z' "$ALERTS_FILE") bytes"
else
  echo "  No AlertEvents.json yet (expected on first run)"
fi

echo
echo "== Release check completed for $APP_BUNDLE"

