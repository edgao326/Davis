#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."

VERSION="${DAVIS_VERSION:-2.0.0}"
BUILD="${DAVIS_BUILD:-1}"
APP="build/Davis.app"
DMG="build/Davis-${VERSION}.dmg"
STAGING="build/dmg-staging"

echo "Building and bundling Davis ${VERSION} (build ${BUILD})..."
DAVIS_VERSION="$VERSION" DAVIS_BUILD="$BUILD" Scripts/bundle.sh

if [ -n "${DAVIS_SIGN_ID:-}" ]; then
    echo "Signing $APP with Developer ID: $DAVIS_SIGN_ID (hardened runtime)..."
    codesign --force --deep --options runtime --timestamp --sign "$DAVIS_SIGN_ID" "$APP"
    SIGN_STATUS="Developer ID signed ($DAVIS_SIGN_ID)"
else
    echo "Signing $APP ad hoc (DAVIS_SIGN_ID not set)..."
    codesign --force --deep --sign - "$APP"
    SIGN_STATUS="ad-hoc signed only (not Developer ID signed)"
fi

echo "Verifying code signature..."
codesign --verify --deep --strict "$APP"

rm -rf "$STAGING" "$DMG"
mkdir -p "$STAGING"
cp -R "$APP" "$STAGING/"
ln -s /Applications "$STAGING/Applications"

echo "Creating $DMG..."
hdiutil create -volname "Davis ${VERSION}" -srcfolder "$STAGING" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$STAGING"

if [ -n "${DAVIS_NOTARY_PROFILE:-}" ] && [ -n "${DAVIS_SIGN_ID:-}" ]; then
    echo "Submitting $DMG for notarization (profile: $DAVIS_NOTARY_PROFILE)..."
    xcrun notarytool submit "$DMG" --keychain-profile "$DAVIS_NOTARY_PROFILE" --wait
    echo "Stapling notarization ticket..."
    xcrun stapler staple "$DMG"
    NOTARY_STATUS="notarized and stapled"
else
    NOTARY_STATUS="not notarized (set DAVIS_SIGN_ID and DAVIS_NOTARY_PROFILE to notarize)"
fi

echo ""
echo "Release image ready: $DMG"
echo "Signing:      $SIGN_STATUS"
echo "Notarization: $NOTARY_STATUS"
