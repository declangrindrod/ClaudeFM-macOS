#!/bin/bash
# Builds ClaudeFM.app into /Applications (or the folder given as the first argument): a menu bar app that plays the Claude FM YouTube live music stream, sound only.
# Click the menu bar icon to play or pause. Right click (or Control click) for more options.
# Needs only Apple's Command Line Tools (xcode-select --install).
set -euo pipefail

VIDEO_ID="tRsQsTMvPNg"
APP_NAME="ClaudeFM"
DEST="${1:-/Applications}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if ! command -v swiftc >/dev/null 2>&1; then
  echo "Swift is not installed. Run:  xcode-select --install  then run this script again."
  exit 1
fi

WORK="$(mktemp -d)"
trap 'rm -rf "${WORK:?}"' EXIT
APP="$WORK/$APP_NAME.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

printf 'let defaultVideoID = "%s"\n' "$VIDEO_ID" > "$WORK/config.swift"

cat > "$WORK/main.swift" <<'SWIFT'
import Cocoa
import WebKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    var statusItem: NSStatusItem!
    var window: NSWindow!
    var webView: WKWebView!
    var isPlaying = false
    var wantsToPlay = false
    var activity: NSObjectProtocol?
    var startCheck: DispatchWorkItem?

    var videoID: String { UserDefaults.standard.string(forKey: "videoID") ?? defaultVideoID }

    // MARK: Launch

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildHiddenMainMenu()
        if offerMoveToApplications() { return }

        let config = WKWebViewConfiguration()
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.add(self, name: "fm")

        webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 480, height: 270), configuration: config)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"

        // The stream plays in a hidden window. It only appears if YouTube will not start by itself.
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 480, height: 270),
                          styleMask: [.titled, .closable],
                          backing: .buffered, defer: false)
        window.title = "Click play to start Claude FM"
        window.backgroundColor = .black
        window.isReleasedWhenClosed = false
        window.contentView = webView
        window.center()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.toolTip = "Claude FM: click to play or pause, right click for options"
        }
        updateIcon()
        loadPlayer()
    }

    // MARK: Move to Applications

    /// Where the app really is. macOS runs apps opened from a download at a hidden,
    /// randomised copy (App Translocation), so ask it for the original location.
    func originalBundleURL() -> URL {
        let url = Bundle.main.bundleURL.resolvingSymlinksInPath()
        guard url.path.contains("/AppTranslocation/"),
              let handle = dlopen("/System/Library/Frameworks/Security.framework/Security", RTLD_LAZY),
              let symbol = dlsym(handle, "SecTranslocateCreateOriginalPathForURL") else { return url }
        typealias Original = @convention(c) (CFURL, UnsafeMutablePointer<Unmanaged<CFError>?>?) -> Unmanaged<CFURL>?
        let original = unsafeBitCast(symbol, to: Original.self)
        if let result = original(url as CFURL, nil)?.takeRetainedValue() { return result as URL }
        return url
    }

    /// If the app is not in /Applications, offer to put it there and reopen it from there.
    /// Returns true when the app is about to quit and reopen.
    func offerMoveToApplications() -> Bool {
        let current = originalBundleURL()
        let applications = URL(fileURLWithPath: "/Applications", isDirectory: true)
        if current.deletingLastPathComponent().standardizedFileURL.path == applications.path { return false }
        if UserDefaults.standard.bool(forKey: "dontAskToMove") { return false }

        let fromDisk = current.path.hasPrefix("/Volumes/")
        let alert = NSAlert()
        alert.messageText = "Move Claude FM to your Applications folder?"
        alert.informativeText = fromDisk
            ? "Claude FM is running from the disk image. Put it in Applications so it is there after you eject the disk."
            : "Claude FM is running from \(current.deletingLastPathComponent().path). Apps belong in Applications, where Spotlight and Launchpad find them."
        alert.addButton(withTitle: "Move to Applications")
        alert.addButton(withTitle: "Not Now")
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = "Don't ask again"
        NSApp.activate(ignoringOtherApps: true)
        let answer = alert.runModal()
        if alert.suppressionButton?.state == .on { UserDefaults.standard.set(true, forKey: "dontAskToMove") }
        guard answer == .alertFirstButtonReturn else { return false }

        let destination = applications.appendingPathComponent(current.lastPathComponent)
        let fm = FileManager.default
        do {
            if fm.fileExists(atPath: destination.path) { try fm.trashItem(at: destination, resultingItemURL: nil) }
            if fromDisk { try fm.copyItem(at: current, to: destination) }   // a disk image is read only
            else { try fm.moveItem(at: current, to: destination) }
        } catch {
            let failed = NSAlert()
            failed.messageText = "Could not move Claude FM"
            failed.informativeText = "Drag Claude FM into Applications in Finder instead.\n\n\(error.localizedDescription)"
            failed.runModal()
            return false
        }

        // Reopen from Applications once this copy has quit, and eject the disk image if it came from one.
        var script = "sleep 1; open \"$0\""
        var args = [destination.path]
        if fromDisk {
            let volume = "/" + current.pathComponents.dropFirst().prefix(2).joined(separator: "/")
            script += "; hdiutil detach \"$1\" >/dev/null 2>&1"
            args.append(volume)
        }
        let relaunch = Process()
        relaunch.executableURL = URL(fileURLWithPath: "/bin/sh")
        relaunch.arguments = ["-c", script] + args
        try? relaunch.run()
        NSApp.terminate(nil)
        return true
    }

    // MARK: Menu bar icon

    @objc func statusClicked() {
        let event = NSApp.currentEvent
        let wantsMenu = event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true
        if wantsMenu {
            statusItem.menu = buildMenu()
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else {
            togglePlay()
        }
    }

    func updateIcon() {
        let name = isPlaying ? "waveform" : "radio"
        let image = NSImage(systemSymbolName: name, accessibilityDescription: isPlaying ? "Claude FM playing" : "Claude FM paused")
        image?.isTemplate = true
        statusItem.button?.image = image
    }

    func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(item(isPlaying || wantsToPlay ? "Pause" : "Play", #selector(togglePlay)))
        menu.addItem(.separator())
        menu.addItem(item("Reconnect Stream", #selector(reconnect)))
        menu.addItem(item("Change Stream…", #selector(changeStream)))
        if #available(macOS 13.0, *) {
            let login = item("Open at Login", #selector(toggleLogin))
            login.state = SMAppService.mainApp.status == .enabled ? .on : .off
            menu.addItem(login)
        }
        menu.addItem(.separator())
        menu.addItem(item("Quit Claude FM", #selector(quit), key: "q"))
        return menu
    }

    func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        i.target = self
        return i
    }

    // MARK: Playback

    func loadPlayer() {
        let html = """
        <!DOCTYPE html><html><head><meta name="viewport" content="width=device-width">
        <meta name="referrer" content="strict-origin-when-cross-origin">
        <style>html,body{margin:0;height:100%;background:#000;overflow:hidden}
        #p,iframe{border:0;width:100%;height:100%;display:block}</style></head>
        <body><div id="p"></div><script>
        var player, ready = false, want = false;
        function post(m){ try { webkit.messageHandlers.fm.postMessage(String(m)); } catch(e) {} }
        var tag = document.createElement('script');
        tag.src = 'https://www.youtube.com/iframe_api';
        document.head.appendChild(tag);
        function onYouTubeIframeAPIReady(){
          player = new YT.Player('p', {
            width: '100%', height: '100%', videoId: '\(videoID)',
            playerVars: { autoplay: 0, rel: 0, playsinline: 1, origin: location.origin },
            events: {
              onReady: function(){ ready = true; post('ready'); if (want) fmPlay(); },
              onStateChange: function(e){ post(e.data); },
              onError: function(e){ post('error ' + e.data); }
            }
          });
        }
        function fmPlay(){
          want = true;
          if (!ready) return;
          try { var d = player.getDuration(); if (d > 0) player.seekTo(d, true); } catch(e) {}
          player.unMute(); player.setVolume(100); player.playVideo();
        }
        function fmPause(){ want = false; if (ready) player.pauseVideo(); }
        </script></body></html>
        """
        // YouTube asks embedding apps to identify themselves with an https origin.
        webView.loadHTMLString(html, baseURL: URL(string: "https://com.claudefm.player"))
    }

    @objc func togglePlay() { isPlaying || wantsToPlay ? pause() : play() }

    func play() {
        wantsToPlay = true
        // Jumps to the live point, so after a pause you hear what is on now.
        webView.evaluateJavaScript("fmPlay()")
        startCheck?.cancel()
        let check = DispatchWorkItem { [weak self] in
            guard let self = self, self.wantsToPlay, !self.isPlaying else { return }
            // YouTube would not start by itself: show the player so one click on it starts the music.
            NSApp.activate(ignoringOtherApps: true)
            self.window.makeKeyAndOrderFront(nil)
        }
        startCheck = check
        DispatchQueue.main.asyncAfter(deadline: .now() + 8, execute: check)
    }

    func pause() {
        wantsToPlay = false
        startCheck?.cancel()
        webView.evaluateJavaScript("fmPause()")
        setPlaying(false)
    }

    func setPlaying(_ playing: Bool) {
        isPlaying = playing
        if playing {
            wantsToPlay = true
            startCheck?.cancel()
            window.orderOut(nil)
            if activity == nil {
                // Stops macOS from napping the app while music plays.
                activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated], reason: "Playing Claude FM")
            }
        } else if let a = activity {
            ProcessInfo.processInfo.endActivity(a)
            activity = nil
        }
        updateIcon()
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? String else { return }
        switch body {
        case "1": setPlaying(true)                                  // playing
        case "2", "0": wantsToPlay = false; setPlaying(false)       // paused or ended
        case "ready": if wantsToPlay { webView.evaluateJavaScript("fmPlay()") }
        default: break                                              // buffering, cued, errors
        }
    }

    @objc func reconnect() {
        let resume = wantsToPlay || isPlaying
        setPlaying(false)
        wantsToPlay = resume
        loadPlayer()
    }

    @objc func quit() { NSApp.terminate(nil) }

    @available(macOS 13.0, *)
    @objc func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Could not change Open at Login"
            alert.informativeText = "Add Claude FM in System Settings, General, Login Items instead."
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }

    // If the stream is restarted under a new link, paste the new one here.
    @objc func changeStream() {
        let alert = NSAlert()
        alert.messageText = "Change stream"
        alert.informativeText = "Paste the YouTube link of the live stream."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 360, height: 24))
        field.stringValue = "https://www.youtube.com/watch?v=\(videoID)"
        alert.accessoryView = field
        alert.addButton(withTitle: "Use This Stream")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn,
              let id = Self.extractID(field.stringValue) else { return }
        UserDefaults.standard.set(id, forKey: "videoID")
        reconnect()
    }

    static func extractID(_ text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = "(?:v=|youtu\\.be/|/live/|/embed/)([A-Za-z0-9_-]{11})"
        if let r = try? NSRegularExpression(pattern: pattern),
           let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)),
           let range = Range(m.range(at: 1), in: t) {
            return String(t[range])
        }
        return t.range(of: "^[A-Za-z0-9_-]{11}$", options: .regularExpression) != nil ? t : nil
    }

    // MARK: Links

    // Links that would leave the stream open in your browser instead.
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if action.targetFrame?.isMainFrame == true && action.navigationType == .linkActivated {
            if let url = action.request.url { NSWorkspace.shared.open(url) }
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = action.request.url { NSWorkspace.shared.open(url) }
        return nil
    }

    // Keyboard shortcuts for the Change Stream box (not shown, as there is no Dock icon).
    private func buildHiddenMainMenu() {
        let main = NSMenu()
        let editItem = NSMenuItem()
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        main.addItem(editItem)
        let winItem = NSMenuItem()
        let win = NSMenu(title: "Window")
        win.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        winItem.submenu = win
        main.addItem(winItem)
        NSApp.mainMenu = main
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
SWIFT

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>$APP_NAME</string>
  <key>CFBundleDisplayName</key><string>Claude FM</string>
  <key>CFBundleExecutable</key><string>$APP_NAME</string>
  <key>CFBundleIdentifier</key><string>com.claudefm.player</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>2.0</string>
  <key>CFBundleVersion</key><string>2</string>
  <key>LSMinimumSystemVersion</key><string>12.0</string>
  <key>LSUIElement</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>CFBundleIconFile</key><string>AppIcon</string>
</dict></plist>
PLIST

# App icon, made from art/AppIcon.png.
if [ -f "$HERE/art/AppIcon.png" ]; then
  ICONSET="$WORK/AppIcon.iconset"
  mkdir -p "$ICONSET"
  for SIZE in 16 32 128 256 512; do
    sips -z $SIZE $SIZE "$HERE/art/AppIcon.png" --out "$ICONSET/icon_${SIZE}x${SIZE}.png" >/dev/null
    DOUBLE=$((SIZE * 2))
    sips -z $DOUBLE $DOUBLE "$HERE/art/AppIcon.png" --out "$ICONSET/icon_${SIZE}x${SIZE}@2x.png" >/dev/null
  done
  iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
fi

echo "Compiling…"
# Built for Apple silicon Macs.
swiftc -O -target arm64-apple-macos12.0 "$WORK/main.swift" "$WORK/config.swift" \
  -o "$APP/Contents/MacOS/$APP_NAME" -framework Cocoa -framework WebKit -framework ServiceManagement
codesign --force --sign - "$APP" >/dev/null 2>&1 || true

# On GitHub (CI is set), only build: do not touch running copies or open the app.
if [ -z "${CI:-}" ]; then
  pkill -x "$APP_NAME" 2>/dev/null || true
  sleep 1
fi

mkdir -p "$DEST"
rm -rf "${DEST:?}/${APP_NAME:?}.app"
cp -R "$APP" "$DEST/"
echo "Done: $DEST/$APP_NAME.app"
if [ -z "${CI:-}" ]; then
  echo "Look for the radio icon in your menu bar. Click it to play or pause; right click for options."
  open "$DEST/$APP_NAME.app"
fi
