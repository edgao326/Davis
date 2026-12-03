#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."

VERSION="${DAVIS_VERSION:-2.0.0}"
BUILD="${DAVIS_BUILD:-1}"

swift build -c release

BUILDDIR="$(swift build -c release --show-bin-path)"
APP="build/Davis.app"
BIN="$APP/Contents/MacOS"
RES="$APP/Contents/Resources"

rm -rf "$APP"
mkdir -p "$BIN" "$RES"

cp "$BUILDDIR/DavisApp" "$BIN/Davis"
cp LICENSE "$RES/LICENSE"

for bundle in "$BUILDDIR"/Davis_DavisUI.bundle; do
    [ -e "$bundle" ] || continue
    cp -R "$bundle" "$RES/"
done

if [ -d "Support/python" ]; then
    cp -R "Support/python" "$RES/python"
fi

if [ -f "Support/AppIcon.icns" ]; then
    cp "Support/AppIcon.icns" "$RES/AppIcon.icns"
fi

sed -e "s/__VERSION__/$VERSION/g" -e "s/__BUILD__/$BUILD/g" \
    Support/Info.plist.template > "$APP/Contents/Info.plist"

xattr -cr "$APP"
codesign --force --deep --sign - "$APP" 2>/dev/null || true

echo "Bundled $APP"
