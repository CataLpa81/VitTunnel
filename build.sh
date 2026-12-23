#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

APP="VitTunnel.app"
rm -rf "$APP" TunnelManager.app AppIcon.iconset
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" AppIcon.iconset
cp Info.plist "$APP/Contents/Info.plist"

swift make_icon.swift AppIcon.iconset
iconutil -c icns AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf AppIcon.iconset

swiftc -O -parse-as-library \
  -framework AppKit \
  -framework SwiftUI \
  Localization.swift ControlServer.swift TunnelManager.swift TunnelApp.swift \
  -o "$APP/Contents/MacOS/VitTunnel"

codesign --force --sign - "$APP"
rm -rf "/Applications/$APP"
cp -R "$APP" "/Applications/$APP"
echo "Built and installed /Applications/$APP"
