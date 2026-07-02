#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ARCHIVE_PATH="$ROOT_DIR/build/Archive/MacScope.xcarchive"
PACKAGE_DIR="$ROOT_DIR/build/ReleasePackage"
APP_BUNDLE="$ARCHIVE_PATH/Products/Applications/MacScope.app"
ZIP_PATH="$PACKAGE_DIR/MacScope.zip"

DEVELOPMENT_TEAM="${DEVELOPMENT_TEAM:-}"
DEVELOPER_ID_APPLICATION="${DEVELOPER_ID_APPLICATION:-}"
NOTARY_PROFILE="${NOTARY_PROFILE:-}"

if [[ -z "$DEVELOPMENT_TEAM" || -z "$DEVELOPER_ID_APPLICATION" || -z "$NOTARY_PROFILE" ]]; then
  cat >&2 <<EOF
Missing deployment environment.

Required:
  DEVELOPMENT_TEAM="TEAMID12345"
  DEVELOPER_ID_APPLICATION="Developer ID Application: Your Name (TEAMID12345)"
  NOTARY_PROFILE="macscope-notary"

See DEPLOYMENT.md.
EOF
  exit 2
fi

cd "$ROOT_DIR"
rm -rf "$ARCHIVE_PATH" "$PACKAGE_DIR"
mkdir -p "$PACKAGE_DIR"

xcodebuild archive \
  -project MacScope.xcodeproj \
  -scheme MacScope \
  -configuration Release \
  -archivePath "$ARCHIVE_PATH" \
  CODE_SIGN_STYLE=Manual \
  DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" \
  CODE_SIGN_IDENTITY="$DEVELOPER_ID_APPLICATION"

if [[ ! -d "$APP_BUNDLE" ]]; then
  echo "Archived app not found at $APP_BUNDLE" >&2
  exit 1
fi

codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"

ditto -c -k --keepParent "$APP_BUNDLE" "$ZIP_PATH"

xcrun notarytool submit "$ZIP_PATH" \
  --keychain-profile "$NOTARY_PROFILE" \
  --wait

xcrun stapler staple "$APP_BUNDLE"
spctl -a -vv -t execute "$APP_BUNDLE"

echo "Packaged and notarized:"
echo "$APP_BUNDLE"
echo "$ZIP_PATH"

