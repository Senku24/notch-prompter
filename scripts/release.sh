#!/bin/zsh
# Builds a distributable NotchPrompt: dist/NotchPrompt-<version>.zip and .dmg (+ SHA-256 sums).
#
#   scripts/release.sh                       # ad-hoc signed (runs locally; Gatekeeper will warn elsewhere)
#   SIGN_IDENTITY="Developer ID Application: Name (TEAMID)" scripts/release.sh
#   SIGN_IDENTITY=... NOTARY_PROFILE=my-profile scripts/release.sh   # also notarize + staple
#       (create the profile once: xcrun notarytool store-credentials my-profile)
set -euo pipefail
cd "$(dirname "$0")/.."

ID="${SIGN_IDENTITY:--}"
xcodegen generate >/dev/null
rm -rf build/release dist && mkdir -p dist

echo "▸ Test"
xcodebuild -project NotchPrompt.xcodeproj -scheme NotchPrompt -derivedDataPath build/test test -quiet

echo "▸ Build (Release)"
xcodebuild -project NotchPrompt.xcodeproj -scheme NotchPrompt -configuration Release \
  -derivedDataPath build/release CODE_SIGN_IDENTITY="-" CODE_SIGNING_ALLOWED=YES \
  ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO -quiet build
APP="build/release/Build/Products/Release/NotchPrompt.app"
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Contents/Info.plist")
BUILD=$(/usr/libexec/PlistBuddy -c "Print CFBundleVersion" "$APP/Contents/Info.plist")

echo "▸ Sign ($([ "$ID" = "-" ] && echo ad-hoc || echo "$ID"))"
SIGN_ARGS=(--force --options runtime --entitlements Sources/NotchPrompt/NotchPrompt.entitlements --sign "$ID")
[ "$ID" != "-" ] && SIGN_ARGS+=(--timestamp)
codesign "${SIGN_ARGS[@]}" "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"

echo "▸ Policy checks"
ENT=$(codesign -d --entitlements - --xml "$APP" 2>/dev/null | plutil -p - 2>/dev/null || true)
echo "$ENT" | grep -q 'app-sandbox' || { echo "✗ sandbox entitlement missing"; exit 1; }
echo "$ENT" | grep -Eq 'network|screen-capture|camera|microphone|get-task-allow' && { echo "✗ unexpected entitlement"; echo "$ENT"; exit 1; }
echo "  sandboxed, no network/capture/debug entitlements ✓"

NAME="NotchPrompt-$VERSION"
echo "▸ Package"
ditto -c -k --keepParent "$APP" "dist/$NAME.zip"
STAGE=$(mktemp -d); cp -R "$APP" "$STAGE/"; ln -s /Applications "$STAGE/Applications"
cp docs/INSTALL.txt "$STAGE/READ ME FIRST.txt"
hdiutil create -quiet -volname "NotchPrompt $VERSION" -srcfolder "$STAGE" -ov -format UDZO "dist/$NAME.dmg"
[ "$ID" != "-" ] && codesign --force --sign "$ID" --timestamp "dist/$NAME.dmg"

if [ -n "${NOTARY_PROFILE:-}" ] && [ "$ID" != "-" ]; then
  echo "▸ Notarize"
  xcrun notarytool submit "dist/$NAME.dmg" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "dist/$NAME.dmg"
  xcrun stapler validate "dist/$NAME.dmg"
fi

(cd dist && shasum -a 256 *.zip *.dmg > SHA256SUMS)
echo "✓ $NAME (build $BUILD) → dist/"; cat dist/SHA256SUMS
[ "$ID" = "-" ] && echo "⚠ ad-hoc signed: not notarized (beta). Users will need the first-launch steps in INSTALL.txt."
exit 0
