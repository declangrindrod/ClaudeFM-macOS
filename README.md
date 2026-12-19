<p align="center">
  <img src="art/banner.png" alt="StreamFM: 24/7 music streams, in your menu bar" width="100%">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-12%2B-1f1c1a?style=flat-square&logo=apple&logoColor=white" alt="macOS 12 or later">
  <img src="https://img.shields.io/badge/Apple%20silicon-native-c96442?style=flat-square" alt="Apple silicon">
  <img src="https://img.shields.io/badge/Swift-AppKit%20%2B%20WebKit-f05138?style=flat-square&logo=swift&logoColor=white" alt="Swift, AppKit and WebKit">
  <img src="https://img.shields.io/badge/size-~50%20KB-f4ece0?style=flat-square" alt="About 50 KB">
  <a href="LICENSE"><img src="https://img.shields.io/badge/licence-MIT-f4ece0?style=flat-square" alt="MIT licence"></a>
</p>

<p align="center">
  <b>A tiny menu bar app for the Mac that plays 24/7 music streams, sound only.</b><br>
  No window, no Dock icon, no video. One click to play, one click to pause.<br>
  No more scrambling to find which browser window is playing your music.<br>
  <sub>Made for the Claude FM live stream, which plays out of the box, but it can play any 24/7 music stream on YouTube.</sub>
</p>

<p align="center">
  <a href="https://github.com/declangrindrod/StreamFM-macOS/releases/latest/download/StreamFM.dmg"><b>⬇&nbsp;&nbsp;Download StreamFM.dmg</b></a>
</p>

<p align="center">
  <a href="https://ko-fi.com/declangrindrod"><img src="https://img.shields.io/badge/Support%20me%20on-Ko--fi-ff5e5b?style=for-the-badge&logo=ko-fi&logoColor=white" alt="Support me on Ko-fi"></a>
</p>

---

## Features

<table>
  <tr><td>📻 <b>Lives in your menu bar</b></td><td>A small radio icon at the top of your screen. No Dock icon, no windows to manage.</td></tr>
  <tr><td>▶️ <b>One click play and pause</b></td><td>Click the icon to start. It turns into a sound wave while music plays. Click again to pause.</td></tr>
  <tr><td>🔴 <b>Always live</b></td><td>Press play after a pause and it jumps to what is on the stream now, not where you left off.</td></tr>
  <tr><td>🎧 <b>Sound only</b></td><td>The video never shows, so it costs you nothing on screen.</td></tr>
  <tr><td>🔁 <b>Reconnect</b></td><td>If the stream stalls, reconnect from the menu without quitting.</td></tr>
  <tr><td>📡 <b>Stations</b></td><td>Claude FM plus other well known 24/7 music streams in a Stations menu, kept up to date from this repository.</td></tr>
  <tr><td>🎲 <b>Surprise me</b></td><td>Picks a random station for you.</td></tr>
  <tr><td>🔗 <b>Any 24/7 stream</b></td><td>Paste in any YouTube live music stream and the app plays that instead, and remembers it.</td></tr>
  <tr><td>⬆️ <b>Updates itself</b></td><td>Checks for a new version once a day, and installs it with one click.</td></tr>
  <tr><td>📂 <b>Moves itself into Applications</b></td><td>Opened from the disk image or anywhere else, it offers to put itself in your Applications folder.</td></tr>
  <tr><td>🚀 <b>Open at login</b></td><td>Optional, so the radio is there every time you start your Mac (macOS 13 or later).</td></tr>
</table>

## Install

<p align="center">
  <img src="art/installer.png" alt="The StreamFM installer window: drag StreamFM into Applications" width="600">
</p>

1. Download **[StreamFM.dmg](https://github.com/declangrindrod/StreamFM-macOS/releases/latest/download/StreamFM.dmg)** from the latest release.
2. Open it and drag **StreamFM** onto **Applications**.
3. Open StreamFM from Applications. The radio icon appears in your menu bar.

If you open StreamFM straight from the disk image, or from anywhere outside Applications, it offers to move itself into Applications, reopens from there and ejects the disk image for you.

Coming from the old ClaudeFM app? Install StreamFM once from the download above. The first time it opens, it brings your station and settings across and offers to move ClaudeFM to the Bin.

> [!NOTE]
> The app is not notarised by Apple, so macOS blocks it the first time you open it. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to the StreamFM message. You only need to do this once.

## Stations

StreamFM plays the Claude FM stream out of the box. Right click the menu bar icon and open **Stations** for more:

| Station | Music |
|---|---|
| **Claude FM** | Music for thinking and building |
| **Lofi Girl** | Lofi hip hop beats to relax and study to |
| **Chillhop Radio** | Jazzy and lofi hip hop beats |

* **Surprise Me** picks a random station other than the one playing.
* **Custom Stream…** plays any 24/7 music stream on YouTube. Paste its link (`youtube.com/watch?v=…`, `youtu.be/…` and `youtube.com/live/…` all work, as does the 11 character video ID on its own), and the app remembers it, even after a restart.

Live streams sometimes restart under a new YouTube link. The station list lives in [`stations.json`](stations.json) in this repository, and the app fetches it every few hours, so when a station moves, updating that file moves everyone's app with it, no new version needed. If a station can't play, Claude FM tells you and offers to surprise you with another one.

## Updates

StreamFM checks GitHub for a new version shortly after it opens and once a day after that. When one is out, it asks whether to install it: click **Install Update** and it downloads the new version, swaps itself out in Applications and reopens a few seconds later. You can also choose **Check for Updates…** in its menu at any time, and see which version you have just below it.

## Using it

| Action | How |
|---|---|
| Play or pause | Click the menu bar icon |
| More options | Right click (or Control click) the icon |
| Reconnect the stream | Right click → **Reconnect Stream** |
| Change station | Right click → **Stations** |
| Random station | Right click → **Stations** → **Surprise Me** |
| Play any YouTube stream | Right click → **Stations** → **Custom Stream…** |
| Update | Right click → **Check for Updates…** |
| Start with your Mac | Right click → **Open at Login** |
| Quit | Right click → **Quit StreamFM**, or ⌘Q |

If YouTube ever refuses to start the stream by itself, a small player window appears after about 8 seconds. One click on its play button starts the music, and the window hides itself again.

### A note on ads

StreamFM plays streams through YouTube's own player and does not block or skip ads. Some stations may run ads now and then, depending on the channel. Since the video is hidden, you would likely hear an ad without seeing a Skip button, so it may simply play to the end before the music carries on. An ad at the very start could occasionally bring up the small player window described above. Clicking the menu bar icon should still pause anything that is playing.

## How it works

StreamFM is a single Swift file with no dependencies. It puts an `NSStatusItem` in the menu bar and plays the stream through YouTube's official embedded player, inside a `WKWebView` that stays in a hidden window. Clicks on the icon call the player's play and pause functions, and the player reports its state back so the icon always matches what you hear. While music plays, the app asks macOS not to put it to sleep (App Nap). The station list comes from `stations.json` on GitHub, and updates come from this repository's releases.

```
build.sh                    builds StreamFM.app (the whole app is inside this script)
stations.json               the station list the app fetches
dmg-settings.py             layout of the installer window
art/make-art.py             draws the app icon and the installer background
art/                        icon, installer background, banner and screenshot
.github/workflows/dmg.yml   builds the DMG on a Mac and publishes a release for each version
```

## Building it yourself

You need an Apple silicon Mac with macOS 12 or later and Apple's Command Line Tools (`xcode-select --install`). From a copy of this repository:

```bash
bash build.sh
```

The app is built into your Applications folder and opens straight away. To build it somewhere else, pass a folder, for example `bash build.sh ~/Desktop`. The version number is `APP_VERSION` at the top of `build.sh`.

Every push to `main` that changes the app makes GitHub build `StreamFM.dmg` on a Mac and attach it to the release for that version. Raising `APP_VERSION` makes a new release, which everyone's app then offers to install.

## Support

If StreamFM keeps you company while you work, you can buy me a coffee on Ko-fi. Thank you!

<p align="center">
  <a href="https://ko-fi.com/declangrindrod"><img src="https://ko-fi.com/img/githubbutton_sm.svg" alt="Buy me a coffee on Ko-fi"></a>
</p>

> [!WARNING]
> **Built with Claude.** This app was coded by prompting Claude, Anthropic's AI assistant. It is a personal project, provided as is with no warranty of any kind under the [MIT licence](LICENSE). You install and use it at your own risk.

---

<p align="center">
  <sub>An unofficial player. The streams and their music belong to their owners, and the stream is played through YouTube's own embedded player.</sub>
</p>
