#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."

swift build -c release

BUILDDIR="$(swift build -c release --show-bin-path)"
APP="build/Davis.app"
BIN="$APP/Contents/MacOS"
RES="$APP/Contents/Resources"

rm -rf "$APP"
mkdir -p "$BIN" "$RES"

cp "$BUILDDIR/DavisApp" "$BIN/Davis"

for bundle in "$BUILDDIR"/Davis_DavisUI.bundle; do
    [ -e "$bundle" ] || continue
    cp -R "$bundle" "$RES/"
done

if [ -d "Support/python" ]; then
    cp -R "Support/python" "$RES/python"
fi

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key>
    <string>com.example.davis</string>
    <key>CFBundleExecutable</key>
    <string>Davis</string>
    <key>CFBundleName</key>
    <string>Davis</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>15.0</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key>
            <string>Davis Project</string>
            <key>CFBundleTypeRole</key>
            <string>Editor</string>
            <key>LSItemContentTypes</key>
            <array>
                <string>com.example.davis.project</string>
            </array>
            <key>LSTypeIsPackage</key>
            <true/>
        </dict>
    </array>
    <key>UTExportedTypeDeclarations</key>
    <array>
        <dict>
            <key>UTTypeIdentifier</key>
            <string>com.example.davis.project</string>
            <key>UTTypeConformsTo</key>
            <array>
                <string>com.apple.package</string>
                <string>public.composite-content</string>
            </array>
            <key>UTTypeTagSpecification</key>
            <dict>
                <key>public.filename-extension</key>
                <array>
                    <string>davis</string>
                </array>
            </dict>
        </dict>
    </array>
</dict>
</plist>
PLIST

if [ -n "${DAVIS_SIGN_ID:-}" ]; then
    codesign --force --deep --sign "$DAVIS_SIGN_ID" "$APP"
else
    codesign --force --deep --sign - "$APP"
fi
codesign --verify --deep --strict "$APP"
echo "bundle OK: $APP"
