# MacScope Deployment

MacScope is a native macOS menu bar app. Deployment has three levels:

1. Local debug run for development.
2. Local release validation with ad-hoc signing.
3. Public distribution with Developer ID signing, notarization, and stapling.

The current repository can do the first two. Public distribution requires Apple Developer credentials that are not present in this local keychain yet.

## Current Signing State

Current project settings:
- Bundle ID: `dev.macscope.MacScope`
- Minimum macOS: `14.0`
- Version: `0.1.0`
- Build: `1`
- Menu bar only: `LSUIElement = YES`
- Release signing in the repo: local/ad-hoc unless overridden at build time
- Hardened Runtime: enabled in settings, but macOS disables it for ad-hoc signing

Current local machine state as of 2026-06-25:
- `security find-identity -p codesigning -v` reported `0 valid identities found`.
- This means Developer ID signing, notarization, and public Gatekeeper-ready distribution cannot be completed until a valid signing identity and notary credentials are installed.

## Local Development

Run:

```sh
./script/build_and_run.sh
```

Verify launch:

```sh
./script/build_and_run.sh --verify
```

This builds Debug, launches the menu bar app, and checks that the `MacScope` process exists.

## Local Release Validation

Run:

```sh
./script/release_check.sh
```

This performs a Release build using local signing settings and checks:
- app bundle exists
- app metadata is present
- code signature verifies locally
- entitlements can be inspected
- Gatekeeper assessment result is reported

An ad-hoc build is useful for local verification, but it is not a public distributable.

## Public Direct Distribution

Prerequisites:
- Apple Developer Program membership.
- A valid `Developer ID Application` certificate installed in the login keychain.
- Team ID.
- A notarytool keychain profile, created with `xcrun notarytool store-credentials`.
- A stable bundle identifier.

Create notary credentials once:

```sh
xcrun notarytool store-credentials macscope-notary \
  --apple-id "APPLE_ID@example.com" \
  --team-id "TEAMID12345" \
  --password "APP_SPECIFIC_PASSWORD"
```

Build, sign, zip, notarize, staple, and validate:

```sh
DEVELOPMENT_TEAM="TEAMID12345" \
DEVELOPER_ID_APPLICATION="Developer ID Application: Your Name (TEAMID12345)" \
NOTARY_PROFILE="macscope-notary" \
./script/package_release.sh
```

Outputs are written under `build/ReleasePackage/`.

## Manual Deployment Commands

Archive with Developer ID signing:

```sh
xcodebuild archive \
  -project MacScope.xcodeproj \
  -scheme MacScope \
  -configuration Release \
  -archivePath build/Archive/MacScope.xcarchive \
  CODE_SIGN_STYLE=Manual \
  DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" \
  CODE_SIGN_IDENTITY="$DEVELOPER_ID_APPLICATION"
```

Zip for notarization:

```sh
ditto -c -k --keepParent \
  build/Archive/MacScope.xcarchive/Products/Applications/MacScope.app \
  build/ReleasePackage/MacScope.zip
```

Submit and wait:

```sh
xcrun notarytool submit build/ReleasePackage/MacScope.zip \
  --keychain-profile "$NOTARY_PROFILE" \
  --wait
```

Staple:

```sh
xcrun stapler staple build/Archive/MacScope.xcarchive/Products/Applications/MacScope.app
```

Validate:

```sh
codesign --verify --deep --strict --verbose=2 build/Archive/MacScope.xcarchive/Products/Applications/MacScope.app
spctl -a -vv -t execute build/Archive/MacScope.xcarchive/Products/Applications/MacScope.app
```

## App Store Distribution

Mac App Store distribution is not approved for this project yet.

Before attempting it:
- Validate App Sandbox behavior for all collectors.
- Confirm process visibility, IOKit disk counters, and network interface counters still work with sandbox restrictions.
- Remove or justify any entitlement that is not App Store compatible.
- Add a separate App Store signing/export path.

## Release Checklist

- Build succeeds.
- Tests pass.
- `./script/release_check.sh` succeeds locally.
- Version and build number are updated.
- `AGENTS.md` and `CHANGELOG.md` reflect actual state.
- Metrics are manually compared against Activity Monitor.
- Performance is sampled with Instruments.
- Developer ID certificate is installed.
- Hardened Runtime is active in the signed artifact.
- Notarization succeeds.
- Stapling succeeds.
- Gatekeeper assessment passes.
- App is launched on a clean macOS user account before publishing.

## Known Deployment Limitations

- Current release settings are local/ad-hoc by default.
- No local signing identity is currently installed.
- Notarization cannot be verified without credentials.
- App Sandbox compatibility has not been validated.
- Disk I/O and process details may be constrained by future sandbox decisions.

