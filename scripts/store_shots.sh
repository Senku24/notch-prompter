#!/bin/zsh
# Captures the app on demo data and composes docs/store/screenshots and docs/images. Brings the app to the front briefly.
# A build with its own identifier takes the pictures, so an installed copy can stay open.
set -eu
cd "$(dirname "$0")/.."
NAME=$(sed -n 's/^ *APP_DISPLAY_NAME: *\([^#]*[^# ]\) *\(#.*\)*$/\1/p' project.yml | tr -d '"')      # follows a rename
ID=dev.notchprompt.releasecheck
xcodebuild -project NotchPrompt.xcodeproj -scheme NotchPrompt -configuration Debug -derivedDataPath build/test -jobs 4 PRODUCT_BUNDLE_IDENTIFIER=$ID build -quiet
T=~/Library/Containers/$ID/Data/tmp; mkdir -p $T
say -o $T/talk.aiff "Thanks for joining. Today I want to show you how the new dashboard works, starting with the part most of you asked about. First, the overview. Every number on this page updates while you watch, so you can keep it open during a launch. Then we'll look at reports, and how to share one with your team in two clicks."
open -n -W "$PWD/build/test/Build/Products/Debug/$NAME.app" --args -demo YES -snapshots store -fakeNotch YES -voiceFile $T/talk.aiff
S=$T/snapshots-store
mkdir -p docs/store/screenshots docs/images
swift scripts/store_shots.swift $S docs/store/screenshots
sips -Z 1440 docs/store/screenshots/1-call.jpg -s format jpeg --out docs/images/reading.jpg >/dev/null
sips -Z 1280 $S/length.png --out docs/images/editor.png >/dev/null
sips -Z 900 $S/settings.png --out docs/images/settings.png >/dev/null
