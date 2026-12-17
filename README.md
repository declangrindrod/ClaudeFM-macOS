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

## Building it

You need macOS 12 or later and Apple's Command Line Tools. If Swift is missing, install them first:

```bash
xcode-select --install
```

Then, in Terminal, from a copy of this repository:

```bash
bash build.sh
```

The script compiles the app, puts `ClaudeFM.app` in the `Applications` folder inside your home folder, closes any copy already running and opens the new one. To put it somewhere else, pass the folder: `bash build.sh /Applications`.

The default stream is set by `VIDEO_ID` at the top of `build.sh`.
