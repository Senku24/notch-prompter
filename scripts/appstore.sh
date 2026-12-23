#!/bin/zsh
# Archives the app for the Mac App Store and exports a signed .pkg, or uploads it to App Store Connect.
#
#   TEAM_ID=XXXXXXXXXX scripts/appstore.sh            → build/appstore/*.pkg
#   TEAM_ID=XXXXXXXXXX scripts/appstore.sh --upload   → App Store Connect (create the app record there first)
#
# Uses the Apple account signed in to Xcode. With -allowProvisioningUpdates, Xcode creates the bundle ID, the profile and
# the App Store certificates in that account when they don't exist yet.
# Every upload needs a higher CURRENT_PROJECT_VERSION in project.yml.
set -euo pipefail
cd "$(dirname "$0")/.."
: ${TEAM_ID:?Set TEAM_ID to your 10-character Apple team ID}
DEST=export; [ "${1:-}" = "--upload" ] && DEST=upload
OUT=build/appstore; rm -rf $OUT; mkdir -p $OUT

xcodegen generate >/dev/null
echo "▸ Archive"
xcodebuild -project NotchPrompt.xcodeproj -scheme NotchPrompt -configuration Release -destination "generic/platform=macOS" \
  -archivePath $OUT/App.xcarchive -derivedDataPath build/release -jobs 4 -allowProvisioningUpdates \
  DEVELOPMENT_TEAM="$TEAM_ID" CODE_SIGN_STYLE=Automatic CODE_SIGN_IDENTITY="Apple Development" archive -quiet

cat > $OUT/ExportOptions.plist <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>method</key><string>app-store-connect</string>
<key>destination</key><string>$DEST</string>
<key>teamID</key><string>$TEAM_ID</string>
<key>signingStyle</key><string>automatic</string>
</dict></plist>
P
echo "▸ $DEST"
xcodebuild -exportArchive -archivePath $OUT/App.xcarchive -exportOptionsPlist $OUT/ExportOptions.plist -exportPath $OUT -allowProvisioningUpdates
ls $OUT
