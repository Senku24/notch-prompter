#!/bin/zsh
# Automated slice of the acceptance checks. Needs an UNLOCKED desktop session.
# Usage: scripts/verify.sh   (from repo root)
set -e
cd "$(dirname "$0")/.."
T=$(mktemp -d)
swiftc -O scripts/front.swift -o $T/front
swiftc -O scripts/panel_windows.swift -o $T/wins
xcodebuild -project NotchPrompt.xcodeproj -scheme NotchPrompt -configuration Debug -derivedDataPath build build -quiet
C=~/Library/Containers/dev.notchprompt.NotchPrompt/Data/Library/Application\ Support/NotchPrompt
mkdir -p "$C"; [ -s "$C/script.txt" ] || echo "Hello everyone. This is a quick test script to check the prompter placement, focus behaviour and capture exclusion on this display." > "$C/script.txt"
pkill -x NotchPrompt || true
open -a TextEdit; sleep 1.5
BEFORE=$($T/front)
open build/Build/Products/Debug/NotchPrompt.app --args -autoStart YES; sleep 3
AFTER=$($T/front)
echo "frontmost before: $BEFORE | after: $AFTER  => $([ "$BEFORE" = "$AFTER" ] && echo 'focus kept' || echo 'FOCUS STOLEN')"
echo "panel windows (sharing 0 = excluded from capture, layer 25 = above menu bar):"; $T/wins
