#!/bin/zsh
# Builds NotchPrompt for download outside the App Store: dist/<Name>-<version>.dmg and .zip, plus SHA-256 sums.
#
#   scripts/release.sh                                   ad-hoc signed; other Macs will show a Gatekeeper warning
#   SIGN_IDENTITY="Developer ID Application: … (TEAMID)" NOTARY_PROFILE=notchprompt scripts/release.sh
#                                                        signed, notarized and stapled
#   In CI, NOTARY_KEY (path to the .p8), NOTARY_KEY_ID and NOTARY_ISSUER replace NOTARY_PROFILE.
#   SKIP_TESTS=1 skips the unit tests.
set -euo pipefail
cd "$(dirname "$0")/.."

ID="${SIGN_IDENTITY:--}"
NOTARY=()
[ -n "${NOTARY_PROFILE:-}" ] && NOTARY=(--keychain-profile "$NOTARY_PROFILE")
[ -n "${NOTARY_KEY:-}" ] && NOTARY=(--key "$NOTARY_KEY" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER")
if [ "$ID" != "-" ] && [ ${#NOTARY} -eq 0 ]; then echo "✗ A Developer ID build also needs NOTARY_PROFILE, or macOS will still block it."; exit 1; fi

xcodegen generate >/dev/null
rm -rf build/release dist && mkdir -p dist build

if [ -z "${SKIP_TESTS:-}" ]; then
  echo "▸ Test"
  xcodebuild -project NotchPrompt.xcodeproj -scheme NotchPrompt -derivedDataPath build/test -jobs 4 -parallel-testing-enabled NO test -quiet
fi

echo "▸ Build"
xcodebuild -project NotchPrompt.xcodeproj -scheme NotchPrompt -configuration Release -derivedDataPath build/release -jobs 4 \
  CODE_SIGN_IDENTITY="-" CODE_SIGNING_ALLOWED=YES ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO -quiet build
APP=$(print -r -- build/release/Build/Products/Release/*.app)
NAME=$(basename "$APP" .app)
plist() { /usr/libexec/PlistBuddy -c "Print $1" "$APP/Contents/Info.plist"; }
VERSION=$(plist CFBundleShortVersionString)
FILE="${NAME// /-}-$VERSION"

echo "▸ Sign ($([ "$ID" = "-" ] && echo ad-hoc || echo "$ID"))"
STAMP=(); [ "$ID" != "-" ] && STAMP=(--timestamp)
codesign --force --options runtime $STAMP --entitlements Sources/NotchPrompt/NotchPrompt.entitlements --sign "$ID" "$APP"
codesign --verify --deep --strict "$APP"

echo "▸ Check permissions"
# Exactly these, nothing more: no network, no camera, no screen recording, no debugging.
WANT="com.apple.security.app-sandbox com.apple.security.device.audio-input com.apple.security.files.user-selected.read-only"
HAVE=$(codesign -d --entitlements - --xml "$APP" 2>/dev/null | plutil -convert json -o - - | python3 -c 'import json,sys; print(*sorted(k for k, v in json.load(sys.stdin).items() if v is not False))')
[ "$HAVE" = "$WANT" ] || { echo "✗ entitlements differ:\n  $HAVE"; exit 1; }
[ -f "$APP/Contents/Resources/PrivacyInfo.xcprivacy" ] || { echo "✗ privacy manifest missing"; exit 1; }
[ "$(lipo -archs "$APP/Contents/MacOS/$NAME" | tr ' ' '\n' | sort | xargs)" = "arm64 x86_64" ] || { echo "✗ not universal"; exit 1; }

notarize() { # path to a zip or dmg
  xcrun notarytool submit "$1" $NOTARY --wait --timeout 30m | tee build/notary.log
  grep -q "status: Accepted" build/notary.log || { echo "✗ Apple did not accept it. Details: xcrun notarytool log <id> …"; exit 1; }
}

if [ "$ID" != "-" ]; then
  echo "▸ Notarize the app"
  ditto -c -k --keepParent "$APP" build/notarize.zip
  notarize build/notarize.zip
  xcrun stapler staple -q "$APP"          # so the app opens offline, whichever download it came from
fi

echo "▸ Package"
ditto -c -k --keepParent "$APP" "dist/$FILE.zip"
STAGE=$(mktemp -d); trap 'rm -rf "$STAGE"' EXIT; ditto "$APP" "$STAGE/$NAME.app"; ln -s /Applications "$STAGE/Applications"
cp docs/INSTALL.txt "$STAGE/Read Me.txt"
hdiutil create -quiet -volname "$NAME $VERSION" -srcfolder "$STAGE" -ov -format UDZO "dist/$FILE.dmg"
if [ "$ID" != "-" ]; then
  codesign --sign "$ID" --timestamp "dist/$FILE.dmg"
  notarize "dist/$FILE.dmg"
  xcrun stapler staple -q "dist/$FILE.dmg"
  spctl --assess --type open --context context:primary-signature "dist/$FILE.dmg"     # each on its own line, so a refusal stops the script
  spctl --assess --type execute "$APP"
  echo "  Gatekeeper accepts it ✓"
fi

(cd dist && shasum -a 256 *.zip *.dmg > SHA256SUMS)
echo "✓ $NAME $VERSION (build $(plist CFBundleVersion)) → dist/"; cat dist/SHA256SUMS
[ "$ID" != "-" ] || echo "⚠ Ad-hoc signed, not notarized. First launch needs the steps in docs/INSTALL.txt."
