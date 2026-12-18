#!/bin/bash
# Opens a DMG in Finder on the build Mac and takes a screenshot of the window.
# Usage: check-dmg.sh file.dmg "Volume Name" out.png
set -u
DMG="$1"; VOL="$2"; OUT="$3"
hdiutil attach "$DMG" >/dev/null
open "/Volumes/$VOL"
sleep 8
screencapture -x "$OUT" || echo "screenshot failed for $DMG"
osascript -e 'tell application "Finder" to close every window' || true
hdiutil detach "/Volumes/$VOL" >/dev/null || true
sleep 2
