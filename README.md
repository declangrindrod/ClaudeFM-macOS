# ClaudeFM-macOS

A small menu bar app for the Mac that plays the Claude FM YouTube live music stream, sound only. There is no window and no Dock icon, just a radio icon at the top of the screen.

## Using it

* Click the radio icon to play. It turns into a sound wave while music plays. Click again to pause.
* Pressing play after a pause jumps to what is on the stream now.
* Right click (or Control click) the icon for more options:
  * **Reconnect Stream** if it stalls
  * **Change Stream…** if the stream's YouTube link ever changes (the app remembers the new one)
  * **Open at Login** to start it with your Mac (macOS 13 or later)
  * **Quit Claude FM**

If YouTube will not start the stream by itself, a small player window appears after about 8 seconds. One click on its play button starts the music and the window hides itself again.

## Installing it

Download `ClaudeFM.dmg` from the **Latest** release of this repository, open it and drag **ClaudeFM** into **Applications**. It runs on Apple silicon Macs.

The app is not notarised by Apple, so the first time you open it macOS will block it. Go to **System Settings**, **Privacy & Security**, scroll down and click **Open Anyway** next to the message about ClaudeFM. This is only needed once.

GitHub builds the DMG on a Mac each time `main` changes (see `.github/workflows/dmg.yml`). The icon and the DMG background are drawn by `art/make-art.py`, and the window layout is in `dmg-settings.py`.

## Building it yourself

You need macOS 12 or later and Apple's Command Line Tools (`xcode-select --install`). Then, from a copy of this repository:

```bash
bash build.sh
```

The script puts `ClaudeFM.app` in the `Applications` folder inside your home folder and opens it. The default stream is set by `VIDEO_ID` at the top of `build.sh`.
