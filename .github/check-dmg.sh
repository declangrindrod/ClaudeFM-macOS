#!/bin/bash
# Opens ClaudeFM.dmg in Finder on the build Mac under different conditions and screenshots each.
set -u
mkdir -p check
sw_vers | tee check/macos.txt

shot() {  # shot name how
  if [ "$2" = "open" ]; then open ClaudeFM.dmg; else hdiutil attach ClaudeFM.dmg >/dev/null; open "/Volumes/Claude FM"; fi
  sleep 10
  screencapture -x "check/$1.png" || echo "screenshot failed: $1"
  osascript -e 'tell application "Finder" to close every window' || true
  hdiutil detach "/Volumes/Claude FM" -force >/dev/null 2>&1 || true
  sleep 3
}

shot 1-attached attach

# As if downloaded in a browser: quarantined, then double clicked.
xattr -w com.apple.quarantine "0083;$(printf %x "$(date +%s)");Safari;" ClaudeFM.dmg
shot 2-downloaded-double-clicked open

# With the Finder path bar and status bar switched on.
defaults write com.apple.finder ShowPathbar -bool true
defaults write com.apple.finder ShowStatusBar -bool true
killall Finder; sleep 5
shot 3-finder-bars-on open

# Dark mode.
osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to true' || echo "dark mode failed"
sleep 3
shot 4-dark-mode open
