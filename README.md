<p align="center">
  <img src="art/banner.png" alt="Claude FM: music for thinking and building, in your menu bar" width="100%">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-12%2B-1f1c1a?style=flat-square&logo=apple&logoColor=white" alt="macOS 12 or later">
  <img src="https://img.shields.io/badge/Apple%20silicon-native-c96442?style=flat-square" alt="Apple silicon">
  <img src="https://img.shields.io/badge/Swift-AppKit%20%2B%20WebKit-f05138?style=flat-square&logo=swift&logoColor=white" alt="Swift, AppKit and WebKit">
  <img src="https://img.shields.io/badge/size-~50%20KB-f4ece0?style=flat-square" alt="About 50 KB">
  <a href="LICENSE"><img src="https://img.shields.io/badge/licence-MIT-f4ece0?style=flat-square" alt="MIT licence"></a>
</p>

<p align="center">
  <b>A tiny menu bar app for the Mac that plays the Claude FM live music stream.</b><br>
  No window, no Dock icon, no video. One click to play, one click to pause.<br>
  <sub>Made for Claude FM, but it can play any 24/7 music stream on YouTube.</sub>
</p>

<p align="center">
  <a href="https://github.com/declangrindrod/ClaudeFM-macOS/releases/latest/download/ClaudeFM.dmg"><b>⬇&nbsp;&nbsp;Download ClaudeFM.dmg</b></a>
</p>

<p align="center">
  <a href="https://ko-fi.com/declangrindrod"><img src="https://img.shields.io/badge/Support%20me%20on-Ko--fi-ff5e5b?style=for-the-badge&logo=ko-fi&logoColor=white" alt="Support me on Ko-fi"></a>
</p>

---

## Features

| | |
|---|---|
| 📻 **Lives in your menu bar** | A small radio icon at the top of your screen. No Dock icon, no windows to manage. |
| ▶️ **One click play and pause** | Click the icon to start. It turns into a sound wave while music plays. Click again to pause. |
| 🔴 **Always live** | Press play after a pause and it jumps to what is on the stream now, not where you left off. |
| 🎧 **Sound only** | The video never shows, so it costs you nothing on screen. |
| 🔁 **Reconnect** | If the stream stalls, reconnect from the menu without quitting. |
| 🔗 **Any 24/7 stream** | Made for Claude FM, but paste in any YouTube live music stream and the app plays that instead, and remembers it. |
| 📂 **Moves itself into Applications** | Opened from the disk image or anywhere else, it offers to put itself in your Applications folder. |
| 🚀 **Open at login** | Optional, so the radio is there every time you start your Mac (macOS 13 or later). |

## Install

<p align="center">
  <img src="art/installer.png" alt="The Claude FM installer window: drag Claude FM into Applications" width="600">
</p>

1. Download **[ClaudeFM.dmg](https://github.com/declangrindrod/ClaudeFM-macOS/releases/latest/download/ClaudeFM.dmg)** from the latest release.
2. Open it and drag **ClaudeFM** onto **Applications**.
3. Open ClaudeFM from Applications. The radio icon appears in your menu bar.

If you open Claude FM straight from the disk image, or from anywhere outside Applications, it offers to move itself into Applications, reopens from there and ejects the disk image for you.

> [!NOTE]
> The app is not notarised by Apple, so macOS blocks it the first time you open it. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to the ClaudeFM message. You only need to do this once.

## Play any 24/7 stream

Claude FM is made for the Claude FM stream and plays it out of the box, but it works with any 24/7 music stream on YouTube: lofi radio, jazz, ambient, classical or anything else that streams around the clock.

1. Right click the menu bar icon and choose **Change Stream…**
2. Paste the stream's YouTube link. Links like `youtube.com/watch?v=…`, `youtu.be/…` and `youtube.com/live/…` all work, as does the 11 character video ID on its own.
3. Click **Use This Stream**. The app switches straight away and remembers your choice, even after a restart.

To go back to Claude FM, paste its link the same way: `https://www.youtube.com/watch?v=tRsQsTMvPNg`

> [!TIP]
> A few streams block playback outside YouTube itself. If one won't start, the small player window appears so you can see YouTube's message. Try another stream, or switch back to Claude FM.

## Using it

| Action | How |
|---|---|
| Play or pause | Click the menu bar icon |
| More options | Right click (or Control click) the icon |
| Reconnect the stream | Right click → **Reconnect Stream** |
| Play a different 24/7 stream | Right click → **Change Stream…** |
| Start with your Mac | Right click → **Open at Login** |
| Quit | Right click → **Quit Claude FM**, or ⌘Q |

If YouTube ever refuses to start the stream by itself, a small player window appears after about 8 seconds. One click on its play button starts the music, and the window hides itself again.

## How it works

Claude FM is a single Swift file with no dependencies. It puts an `NSStatusItem` in the menu bar and plays the stream through YouTube's official embedded player, inside a `WKWebView` that stays in a hidden window. Clicks on the icon call the player's play and pause functions, and the player reports its state back so the icon always matches what you hear. While music plays, the app asks macOS not to put it to sleep (App Nap).

```
build.sh                    builds ClaudeFM.app (the whole app is inside this script)
dmg-settings.py             layout of the installer window
art/make-art.py             draws the app icon and the installer background
art/                        icon, installer background, banner and screenshot
.github/workflows/dmg.yml   builds the DMG on a Mac and publishes it to the latest release
```

## Building it yourself

You need an Apple silicon Mac with macOS 12 or later and Apple's Command Line Tools (`xcode-select --install`). From a copy of this repository:

```bash
bash build.sh
```

The app is built into your Applications folder and opens straight away. To build it somewhere else, pass a folder, for example `bash build.sh ~/Desktop`. The default stream is set by `VIDEO_ID` at the top of `build.sh`.

Every push to `main` makes GitHub build a fresh `ClaudeFM.dmg` on a Mac and attach it to the latest release.

## Support

If Claude FM keeps you company while you work, you can buy me a coffee on Ko-fi. Thank you!

<p align="center">
  <a href="https://ko-fi.com/declangrindrod"><img src="https://ko-fi.com/img/githubbutton_sm.svg" alt="Buy me a coffee on Ko-fi"></a>
</p>

> [!WARNING]
> **Built with Claude.** This app was coded by prompting Claude, Anthropic's AI assistant. It is a personal project, provided as is with no warranty of any kind under the [MIT licence](LICENSE). You install and use it at your own risk.

---

<p align="center">
  <sub>An unofficial player. Claude FM and its music belong to their owners, and the stream is played through YouTube's own embedded player.</sub>
</p>
