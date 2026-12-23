#!/bin/zsh
# Captures the app on demo data and composes docs/store/screenshots and docs/images. Brings the app to the front briefly.
set -eu
cd "$(dirname "$0")/.."
NAME=$(sed -n 's/^ *APP_DISPLAY_NAME: *\([^#]*[^# ]\) *\(#.*\)*$/\1/p' project.yml | tr -d '"')      # follows a rename
xcodebuild -project NotchPrompt.xcodeproj -scheme NotchPrompt -configuration Debug -derivedDataPath build/test -jobs 4 build -quiet
T=~/Library/Containers/dev.notchprompt.NotchPrompt/Data/tmp; mkdir -p $T
B="build/test/Build/Products/Debug/$NAME.app/Contents/MacOS/$NAME"
say -o $T/talk.aiff "Thanks for joining. Today I want to show you how the new dashboard works, starting with the part most of you asked about. First, the overview. Every number on this page updates while you watch, so you can keep it open during a launch. Then we'll look at reports, and how to share one with your team in two clicks."
P=()
for part in overlay windows voice; do "$B" -demo YES -snapshots $part -fakeNotch YES -voiceFile $T/talk.aiff >build/$part.log 2>&1 & P+=$!; done
wait $P
mkdir -p docs/store/screenshots docs/images
swift scripts/store_shots.swift $T docs/store/screenshots
sips -Z 1440 docs/store/screenshots/1-reading.jpg -s format jpeg --out docs/images/reading.jpg >/dev/null
sips -Z 1280 $T/snapshots-windows/editor.png --out docs/images/editor.png >/dev/null
sips -Z 900 $T/snapshots-windows/settings-1.png --out docs/images/settings.png >/dev/null
