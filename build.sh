#!/bin/zsh
# Builds build/Jeonsa.app. Needs only the Xcode Command Line Tools, not Xcode.
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release
app=build/Jeonsa.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp .build/release/Jeonsa "$app/Contents/MacOS/Jeonsa"
ditto .build/release/Sparkle.framework "$app/Contents/Frameworks/Sparkle.framework"   # the updater
install_name_tool -add_rpath @executable_path/../Frameworks "$app/Contents/MacOS/Jeonsa"
cp Info.plist "$app/Contents/Info.plist"
cp AppIcon.icns "$app/Contents/Resources/AppIcon.icns"   # made by icon.sh from docs/images/icon.svg

# Signing with a development certificate keeps the microphone and system audio permissions across rebuilds.
# Without one the app is ad-hoc signed, and macOS may ask for the permissions again after each build.
identity=$(security find-identity -v -p codesigning | awk -F'"' '/Apple Development/ {print $2; exit}')
codesign --force --sign "${identity:--}" "$app"
echo "Built $app"
