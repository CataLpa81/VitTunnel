#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

VERSION="${1:-$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)}"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
APP="VitTunnel.app"
DIST="dist"
STAGE="$(mktemp -d /tmp/vittunnel-release.XXXXXX)"
trap 'rm -rf "$STAGE"' EXIT

echo "Building VitTunnel v${VERSION} (Universal: arm64 + x86_64, sign: ${SIGN_IDENTITY})..."

rm -rf "$DIST"
mkdir -p "$DIST" "$STAGE/$APP/Contents/MacOS" "$STAGE/$APP/Contents/Resources/bin" "$STAGE/AppIcon.iconset"

cp Info.plist "$STAGE/$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$STAGE/$APP/Contents/Info.plist"

# Generate icon
swift make_icon.swift "$STAGE/AppIcon.iconset"
iconutil -c icns "$STAGE/AppIcon.iconset" -o "$STAGE/$APP/Contents/Resources/AppIcon.icns"

# Compile Universal GUI App (arm64 + x86_64)
APP_SOURCES=(Localization.swift ControlServer.swift TunnelManager.swift TunnelApp.swift)
swiftc -O -parse-as-library -target arm64-apple-macos14.0 \
  -framework AppKit -framework SwiftUI \
  "${APP_SOURCES[@]}" -o "$STAGE/VitTunnel-arm64"
swiftc -O -parse-as-library -target x86_64-apple-macos14.0 \
  -framework AppKit -framework SwiftUI \
  "${APP_SOURCES[@]}" -o "$STAGE/VitTunnel-x86_64"
lipo -create "$STAGE/VitTunnel-arm64" "$STAGE/VitTunnel-x86_64" \
  -output "$STAGE/$APP/Contents/MacOS/VitTunnel"

# Compile Universal Bundled CLI (arm64 + x86_64)
swiftc -O -target arm64-apple-macos14.0 CLI/main.swift -o "$STAGE/vittunnel-arm64"
swiftc -O -target x86_64-apple-macos14.0 CLI/main.swift -o "$STAGE/vittunnel-x86_64"
lipo -create "$STAGE/vittunnel-arm64" "$STAGE/vittunnel-x86_64" \
  -output "$STAGE/$APP/Contents/Resources/bin/vittunnel"

# Codesign (defaults to ad-hoc '-'; pass SIGN_IDENTITY="Developer ID Application: ..." if available)
if [ "$SIGN_IDENTITY" = "-" ]; then
  codesign --force --sign - "$STAGE/$APP/Contents/Resources/bin/vittunnel"
  codesign --force --sign - "$STAGE/$APP"
else
  codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$STAGE/$APP/Contents/Resources/bin/vittunnel"
  codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$STAGE/$APP"
fi

codesign --verify --deep --strict "$STAGE/$APP"

# Verify Universal architectures
lipo -info "$STAGE/$APP/Contents/MacOS/VitTunnel"
lipo -info "$STAGE/$APP/Contents/Resources/bin/vittunnel"

# Create ZIP archive
ZIP_NAME="VitTunnel-v${VERSION}-universal.zip"
ditto -c -k --sequesterRsrc --keepParent "$STAGE/$APP" "$DIST/$ZIP_NAME"

# Create drag-and-drop DMG
DMG_NAME="VitTunnel-v${VERSION}-universal.dmg"
mkdir -p "$STAGE/dmg-root"
cp -R "$STAGE/$APP" "$STAGE/dmg-root/$APP"
ln -s /Applications "$STAGE/dmg-root/Applications"
hdiutil create -volname "VitTunnel v${VERSION}" \
  -srcfolder "$STAGE/dmg-root" \
  -ov -format UDZO \
  "$DIST/$DMG_NAME" >/dev/null

# Generate checksums
(cd "$DIST" && shasum -a 256 "$DMG_NAME" "$ZIP_NAME" > SHA256SUMS.txt)

echo "Release artifacts ready in $DIST/:"
ls -lh "$DIST"
cat "$DIST/SHA256SUMS.txt"
