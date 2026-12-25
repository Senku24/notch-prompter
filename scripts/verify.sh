#!/bin/zsh
# Checks the running app on this Mac: focus, placement, shortcuts and voice following, on throwaway demo data.
# Needs an unlocked desktop session. Usage: scripts/verify.sh
set -eu
cd "$(dirname "$0")/.."
OUT=build/verify; mkdir -p $OUT
NAME=$(sed -n 's/^ *APP_DISPLAY_NAME: *\([^#]*[^# ]\) *\(#.*\)*$/\1/p' project.yml | tr -d '"')      # follows a rename
free() { if pgrep -xq "$NAME"; then echo "✗ Quit $NAME first, so it doesn't get in the way."; exit 1; fi }
free
xcodebuild -project NotchPrompt.xcodeproj -scheme NotchPrompt -configuration Debug -derivedDataPath build/test -jobs 4 build -quiet
swiftc scripts/front.swift -o $OUT/front & swiftc scripts/panel_windows.swift -o $OUT/wins & wait
APP="$PWD/build/test/Build/Products/Debug/$NAME.app"; BIN="$APP/Contents/MacOS/$NAME"

free
BEFORE=$($OUT/front)
open -g "$APP" --args -demo YES -autoStart YES; sleep 3
AFTER=$($OUT/front)
PID=$(pgrep -f "^$BIN")        # only ever this build, never a copy someone is working in
echo "Focus: $BEFORE → $AFTER  $([ "$BEFORE" = "$AFTER" ] && echo 'kept ✓' || echo 'CHANGED ✗')"
echo "Panel (layer 25 = above the menu bar, sharing 0 = asks to be left out of captures):"; $OUT/wins "$NAME"
echo "CPU while reading: $(ps -o %cpu= -p $PID)%"
kill $PID; sleep 0.5

TMP=~/Library/Containers/dev.notchprompt.NotchPrompt/Data/tmp; mkdir -p $TMP
say -o $TMP/talk.aiff "Thanks for joining. Today I want to show you how the new dashboard works, starting with the part most of you asked about. Sorry, my dog is barking, one second. First, the overview. Every number on this page updates while you watch, so you can keep it open during a launch. Then we'll look at reports, and how to share one with your team in two clicks."
echo "Voice following, with a side remark in the middle (it should wait there, then reach the end):"
"$BIN" -demo YES -snapshots voice -voiceFile $TMP/talk.aiff 2>/dev/null | awk '/^[0-9]+ /{printf "%s ", $NF; next} /:/{if (!n++) print ""; print}'
