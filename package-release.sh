#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"

if [[ $# -ne 2 || "$1" != "Developer ID Application: "* || -z "$2" ]]; then
    echo 'Usage: ./package-release.sh "Developer ID Application: NAME (TEAMID)" NOTARY_KEYCHAIN_PROFILE' >&2
    exit 2
fi

identity="$1"
profile="$2"
installed=$(security find-identity -v -p codesigning | awk -F '"' -v name="$identity" '$2 == name { print $2 }')
if [[ -z "$installed" ]]; then
    echo "The requested Developer ID Application signing identity is missing from the keychain." >&2
    exit 1
fi

./build.sh
if [[ "$(lipo -archs build/Jeonsa.app/Contents/MacOS/Jeonsa)" != arm64 ]]; then
    echo "Build on Apple silicon to package Jeonsa for arm64." >&2
    exit 1
fi

staging=$(mktemp -d "$PWD/build/.release.XXXXXX")
trap 'rm -rf "$staging"' EXIT
app="$staging/Jeonsa.app"
ditto build/Jeonsa.app "$app"
codesign --force --sign "$identity" --options runtime --timestamp --entitlements release-entitlements.plist "$app"

submission="$staging/for-notarization.zip"
ditto -c -k --keepParent "$app" "$submission"
result="$staging/notary.json"
if ! xcrun notarytool submit "$submission" --keychain-profile "$profile" --wait --output-format json > "$result" ||
    [[ "$(plutil -extract status raw -o - "$result")" != Accepted ]]; then
    cat "$result" >&2
    exit 1
fi
xcrun stapler staple "$app"

archive=Jeonsa-macOS-arm64.zip
ditto -c -k --norsrc --noextattr --noqtn --noacl --keepParent "$app" "$staging/$archive"   # no ._ files: plain unzip would break the seal
unzip -q "$staging/$archive" -d "$staging/verify"   # check what a plain unzip gives users
packaged="$staging/verify/Jeonsa.app"
codesign --verify --strict "$packaged"
xcrun stapler validate "$packaged"
spctl --assess --type execute "$packaged"
mv "$staging/$archive" "build/$archive"
echo "Packaged build/$archive"
