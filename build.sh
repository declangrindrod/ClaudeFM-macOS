#!/bin/bash
# Builds StreamFM.app into /Applications (or the folder given as the first argument): a menu bar app that plays 24/7 YouTube music streams, sound only. Claude FM is the default station.
# Click the menu bar icon to play or pause. Right click (or Control click) for more options.
# Needs only Apple's Command Line Tools (xcode-select --install).
set -euo pipefail

APP_VERSION="2.2.1"
VIDEO_ID="tRsQsTMvPNg"
APP_NAME="StreamFM"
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

let repo = "declangrindrod/StreamFM-macOS"
let stationsURL = URL(string: "https://raw.githubusercontent.com/\(repo)/main/stations.json")!
let latestReleaseURL = URL(string: "https://api.github.com/repos/\(repo)/releases/latest")!
let releasesPage = URL(string: "https://github.com/\(repo)/releases/latest")!

struct Station: Codable {
    let key: String
    let name: String
    let id: String
    let mood: String?
}

struct StationList: Codable {
    let stations: [Station]
}

struct Update {
    let version: String
    let dmg: URL
}

final class AppDelegate: NSObject, NSApplicationDelegate, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    var statusItem: NSStatusItem!
    var window: NSWindow!
    var webView: WKWebView!
    var isPlaying = false
    var wantsToPlay = false
    var activity: NSObjectProtocol?
    var startCheck: DispatchWorkItem?
    var stations: [Station] = []
    var lastStationsFetch: Date?
    var availableUpdate: Update?
    var isUpdating = false
    var dailyTimer: Timer?

    // MARK: Stations

    /// The chosen station, by its key in stations.json, or "custom" for a pasted link.
    var stationKey: String {
        get { UserDefaults.standard.string(forKey: "stationKey") ?? "claude-fm" }
        set { UserDefaults.standard.set(newValue, forKey: "stationKey") }
    }
    var currentStation: Station? { stations.first { $0.key == stationKey } }
    var stationName: String { stationKey == "custom" ? "Custom stream" : (currentStation?.name ?? "StreamFM") }
    var videoID: String {
        if stationKey == "custom" { return UserDefaults.standard.string(forKey: "videoID") ?? defaultVideoID }
        return currentStation?.id ?? defaultVideoID
    }

    /// The last list fetched from GitHub, or the one built into the app.
    func loadStations() {
        let decoder = JSONDecoder()
        if let data = UserDefaults.standard.data(forKey: "stationsJSON"),
           let list = try? decoder.decode(StationList.self, from: data), !list.stations.isEmpty {
            stations = list.stations
        } else if let url = Bundle.main.url(forResource: "stations", withExtension: "json"),
                  let data = try? Data(contentsOf: url),
                  let list = try? decoder.decode(StationList.self, from: data) {
            stations = list.stations
        }
        // Someone who pasted their own link before stations existed keeps it.
        if UserDefaults.standard.string(forKey: "stationKey") == nil,
           let old = UserDefaults.standard.string(forKey: "videoID"), old != defaultVideoID {
            stationKey = "custom"
        }
    }

    /// Fetches the latest station list from GitHub, at most every six hours. Live streams
    /// sometimes restart under a new link; the list on GitHub follows them.
    func refreshStations(force: Bool = false) {
        if !force, let last = lastStationsFetch, Date().timeIntervalSince(last) < 6 * 3600 { return }
        lastStationsFetch = Date()
        var request = URLRequest(url: stationsURL)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        URLSession.shared.dataTask(with: request) { data, response, _ in
            guard let data = data, (response as? HTTPURLResponse)?.statusCode == 200,
                  let list = try? JSONDecoder().decode(StationList.self, from: data),
                  !list.stations.isEmpty else { return }
            DispatchQueue.main.async {
                let before = self.videoID
                self.stations = list.stations
                UserDefaults.standard.set(data, forKey: "stationsJSON")
                if self.videoID != before { self.reconnect() }   // the station moved to a new link
                self.updateTooltip()
            }
        }.resume()
    }

    @objc func chooseStation(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }
        switchTo(key)
    }

    @objc func surpriseMe() {
        let others = stations.filter { $0.key != stationKey }
        if let pick = others.randomElement() ?? stations.randomElement() { switchTo(pick.key) }
    }

    /// Changes station and starts playing it.
    func switchTo(_ key: String) {
        stationKey = key
        setPlaying(false)
        wantsToPlay = true
        loadPlayer()
        scheduleStartCheck()
        updateTooltip()
    }

    func updateTooltip() {
        statusItem?.button?.toolTip = "StreamFM: \(stationName). Click to play or pause, right click for options"
    }

    /// YouTube could not play the station: it may have ended or moved.
    func stationFailed(_ message: String) {
        guard wantsToPlay else { return }
        startCheck?.cancel()
        wantsToPlay = false
        setPlaying(false)
        let code = message.replacingOccurrences(of: "error ", with: "")
        let alert = NSAlert()
        alert.messageText = "\(stationName) isn't playing right now"
        alert.informativeText = ["100": "YouTube says this stream no longer exists. It may have ended or moved to a new link.",
                                 "101": "This stream can't be played outside YouTube.",
                                 "150": "This stream can't be played outside YouTube."][code]
            ?? "YouTube could not play this stream (error \(code))."
        alert.addButton(withTitle: "Surprise Me")
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn { surpriseMe() }
        refreshStations(force: true)
    }

    // MARK: Updates

    var appVersion: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0" }

    static func isNewer(_ a: String, than b: String) -> Bool {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }, y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) {
            let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
            if p != q { return p > q }
        }
        return false
    }

    @objc func checkForUpdatesFromMenu() { checkForUpdates(userInitiated: true) }

    @objc func installUpdateFromMenu() { if let u = availableUpdate { installUpdate(u) } }

    /// Runs the automatic update check if the last one was a week or more ago.
    func weeklyUpdateCheck() {
        let defaults = UserDefaults.standard
        let last = defaults.object(forKey: "lastUpdateCheck") as? Date ?? .distantPast
        guard Date().timeIntervalSince(last) >= 7 * 24 * 3600 else { return }
        defaults.set(Date(), forKey: "lastUpdateCheck")
        checkForUpdates(userInitiated: false)
    }

    /// Asks GitHub for the latest release and offers it if it is newer than this copy.
    func checkForUpdates(userInitiated: Bool) {
        var request = URLRequest(url: latestReleaseURL)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let mine = appVersion
        URLSession.shared.dataTask(with: request) { data, response, _ in
            var reached = false
            var found: Update?
            if let data = data, (response as? HTTPURLResponse)?.statusCode == 200,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let tag = json["tag_name"] as? String {
                reached = true
                let version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
                let assets = json["assets"] as? [[String: Any]] ?? []
                if Self.isNewer(version, than: mine),
                   let link = assets.first(where: { ($0["name"] as? String)?.hasSuffix(".dmg") == true })?["browser_download_url"] as? String,
                   let dmg = URL(string: link) {
                    found = Update(version: version, dmg: dmg)
                }
            }
            DispatchQueue.main.async {
                self.availableUpdate = found
                if let update = found {
                    let skipped = UserDefaults.standard.string(forKey: "skippedVersion") == update.version
                    if userInitiated || !skipped { self.offerUpdate(update) }
                } else if userInitiated {
                    let alert = NSAlert()
                    alert.messageText = reached ? "You're up to date" : "Couldn't check for updates"
                    alert.informativeText = reached
                        ? "StreamFM \(mine) is the latest version."
                        : "GitHub could not be reached. Check your internet connection and try again."
                    NSApp.activate(ignoringOtherApps: true)
                    alert.runModal()
                }
            }
        }.resume()
    }

    func offerUpdate(_ update: Update) {
        let alert = NSAlert()
        alert.messageText = "StreamFM \(update.version) is available"
        alert.informativeText = "You have version \(appVersion). Install the new version now? StreamFM will close and reopen in a few seconds."
        alert.addButton(withTitle: "Install Update")
        alert.addButton(withTitle: "Later")
        alert.addButton(withTitle: "Skip This Version")
        NSApp.activate(ignoringOtherApps: true)
        switch alert.runModal() {
        case .alertFirstButtonReturn: installUpdate(update)
        case .alertThirdButtonReturn: UserDefaults.standard.set(update.version, forKey: "skippedVersion")
        default: break
        }
    }

    /// Downloads the new DMG, unpacks the app from it while this copy keeps running,
    /// then swaps the two once this copy has quit and opens the new one.
    func installUpdate(_ update: Update) {
        guard !isUpdating else { return }
        isUpdating = true
        URLSession.shared.downloadTask(with: update.dmg) { file, response, _ in
            let fm = FileManager.default
            let dmg = fm.temporaryDirectory.appendingPathComponent("StreamFM-\(update.version).dmg")
            guard let file = file, (response as? HTTPURLResponse)?.statusCode == 200 else {
                DispatchQueue.main.async { self.updateFailed("The download did not finish.") }
                return
            }
            try? fm.removeItem(at: dmg)
            do { try fm.moveItem(at: file, to: dmg) } catch {
                DispatchQueue.main.async { self.updateFailed(error.localizedDescription) }
                return
            }

            let stage = fm.temporaryDirectory.appendingPathComponent("StreamFM-update-\(UUID().uuidString)")
            try? fm.createDirectory(at: stage, withIntermediateDirectories: true)
            let unpack = Process()
            unpack.executableURL = URL(fileURLWithPath: "/bin/sh")
            unpack.arguments = ["-c", """
                set -e
                MNT="$(mktemp -d)"
                hdiutil attach -nobrowse -readonly -mountpoint "$MNT" "$0" >/dev/null
                ditto "$MNT/StreamFM.app" "$1/StreamFM.app"
                hdiutil detach "$MNT" >/dev/null 2>&1 || hdiutil detach -force "$MNT" >/dev/null 2>&1 || true
                rm -f "$0"
                """, dmg.path, stage.path]
            try? unpack.run()
            unpack.waitUntilExit()
            let newApp = stage.appendingPathComponent("StreamFM.app/Contents/MacOS/StreamFM")
            guard unpack.terminationStatus == 0, fm.fileExists(atPath: newApp.path) else {
                DispatchQueue.main.async { self.updateFailed("The new version could not be unpacked.") }
                return
            }

            DispatchQueue.main.async {
                let current = self.originalBundleURL()
                let inPlace = !current.path.hasPrefix("/Volumes/") && !current.path.contains("/AppTranslocation/")
                let destination = inPlace ? current.path : "/Applications/StreamFM.app"
                let swap = Process()
                swap.executableURL = URL(fileURLWithPath: "/bin/sh")
                swap.arguments = ["-c", """
                    while kill -0 "$2" 2>/dev/null; do sleep 0.2; done
                    case "$1" in *.app) ;; *) exit 1 ;; esac
                    rm -rf "$1"
                    mv "$0/StreamFM.app" "$1"
                    case "$0" in */StreamFM-update-*) rm -rf "$0" ;; esac
                    open "$1"
                    """, stage.path, destination, String(ProcessInfo.processInfo.processIdentifier)]
                do { try swap.run() } catch {
                    self.updateFailed(error.localizedDescription)
                    return
                }
                NSApp.terminate(nil)
            }
        }.resume()
    }

    func updateFailed(_ reason: String) {
        isUpdating = false
        let alert = NSAlert()
        alert.messageText = "Couldn't install the update"
        alert.informativeText = "\(reason) You can download the new version from GitHub instead."
        alert.addButton(withTitle: "Open Download Page")
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn { NSWorkspace.shared.open(releasesPage) }
    }

    // MARK: Launch

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildHiddenMainMenu()
        if offerMoveToApplications() { return }
        migrateFromClaudeFM()
        loadStations()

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
        window.title = "Click play to start StreamFM"
        window.backgroundColor = .black
        window.isReleasedWhenClosed = false
        window.contentView = webView
        window.center()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        updateIcon()
        updateTooltip()
        loadPlayer()
        refreshStations()

        // Look for a new version once a week: shortly after launch if a week has passed, and
        // otherwise when the daily timer finds the week is up. Check for Updates… works at any time.
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { self.weeklyUpdateCheck() }
        dailyTimer = Timer.scheduledTimer(withTimeInterval: 24 * 3600, repeats: true) { _ in
            self.weeklyUpdateCheck()
            self.refreshStations()
        }
    }

    // MARK: Coming from Claude FM

    /// This app used to be called ClaudeFM. On the first launch, copy its settings across
    /// and offer to put the old app in the Bin so there are not two players in the menu bar.
    func migrateFromClaudeFM() {
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: "checkedForClaudeFM") { return }
        defaults.set(true, forKey: "checkedForClaudeFM")

        if let old = UserDefaults(suiteName: "com.claudefm.player") {
            for key in ["stationKey", "videoID", "stationsJSON", "dontAskToMove"] where defaults.object(forKey: key) == nil {
                if let value = old.object(forKey: key) { defaults.set(value, forKey: key) }
            }
        }

        let fm = FileManager.default
        let oldApps = ["/Applications/ClaudeFM.app", NSHomeDirectory() + "/Applications/ClaudeFM.app"]
            .filter { fm.fileExists(atPath: $0) }
        guard !oldApps.isEmpty else { return }

        let alert = NSAlert()
        alert.messageText = "Claude FM is now StreamFM"
        alert.informativeText = "Your station and settings have come across. Move the old ClaudeFM app to the Bin?"
        alert.addButton(withTitle: "Move to Bin")
        alert.addButton(withTitle: "Keep It")
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        for app in NSRunningApplication.runningApplications(withBundleIdentifier: "com.claudefm.player") { app.terminate() }
        for path in oldApps { try? fm.trashItem(at: URL(fileURLWithPath: path), resultingItemURL: nil) }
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
        alert.messageText = "Move StreamFM to your Applications folder?"
        alert.informativeText = fromDisk
            ? "StreamFM is running from the disk image. Put it in Applications so it is there after you eject the disk."
            : "StreamFM is running from \(current.deletingLastPathComponent().path). Apps belong in Applications, where Spotlight and Launchpad find them."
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
            failed.messageText = "Could not move StreamFM"
            failed.informativeText = "Drag StreamFM into Applications in Finder instead.\n\n\(error.localizedDescription)"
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
        let image = NSImage(systemSymbolName: name, accessibilityDescription: isPlaying ? "StreamFM playing" : "StreamFM paused")
        image?.isTemplate = true
        statusItem.button?.image = image
    }

    func buildMenu() -> NSMenu {
        refreshStations()
        let menu = NSMenu()
        let now = NSMenuItem(title: (isPlaying ? "Playing: " : "Station: ") + stationName, action: nil, keyEquivalent: "")
        now.isEnabled = false
        menu.addItem(now)
        menu.addItem(item(isPlaying || wantsToPlay ? "Pause" : "Play", #selector(togglePlay)))
        menu.addItem(.separator())

        let stationsMenu = NSMenu()
        for station in stations {
            let entry = item(station.name, #selector(chooseStation(_:)))
            entry.representedObject = station.key
            entry.state = station.key == stationKey ? .on : .off
            entry.toolTip = station.mood
            stationsMenu.addItem(entry)
        }
        stationsMenu.addItem(.separator())
        stationsMenu.addItem(item("Surprise Me", #selector(surpriseMe)))
        let custom = item("Custom Stream…", #selector(changeStream))
        custom.state = stationKey == "custom" ? .on : .off
        stationsMenu.addItem(custom)
        let stationsItem = NSMenuItem(title: "Stations", action: nil, keyEquivalent: "")
        stationsItem.submenu = stationsMenu
        menu.addItem(stationsItem)

        menu.addItem(item("Reconnect Stream", #selector(reconnect)))
        if #available(macOS 13.0, *) {
            let login = item("Open at Login", #selector(toggleLogin))
            login.state = SMAppService.mainApp.status == .enabled ? .on : .off
            menu.addItem(login)
        }
        menu.addItem(.separator())
        if isUpdating {
            let busy = NSMenuItem(title: "Installing Update…", action: nil, keyEquivalent: "")
            busy.isEnabled = false
            menu.addItem(busy)
        } else if let update = availableUpdate {
            menu.addItem(item("Install Update \(update.version)…", #selector(installUpdateFromMenu)))
        } else {
            menu.addItem(item("Check for Updates…", #selector(checkForUpdatesFromMenu)))
        }
        let version = NSMenuItem(title: "Version \(appVersion)", action: nil, keyEquivalent: "")
        version.isEnabled = false
        menu.addItem(version)
        menu.addItem(item("Quit StreamFM", #selector(quit), key: "q"))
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
        webView.loadHTMLString(html, baseURL: URL(string: "https://com.streamfm.player"))
    }

    @objc func togglePlay() { isPlaying || wantsToPlay ? pause() : play() }

    func play() {
        wantsToPlay = true
        // Jumps to the live point, so after a pause you hear what is on now.
        webView.evaluateJavaScript("fmPlay()")
        scheduleStartCheck()
    }

    func scheduleStartCheck() {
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
                activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated], reason: "Playing StreamFM")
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
        default: if body.hasPrefix("error") { stationFailed(body) }  // buffering and cued need nothing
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
            alert.informativeText = "Add StreamFM in System Settings, General, Login Items instead."
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }

    // Any YouTube stream: paste its link here.
    @objc func changeStream() {
        let alert = NSAlert()
        alert.messageText = "Play a custom stream"
        alert.informativeText = "Paste the YouTube link of any 24/7 live music stream."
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
        switchTo("custom")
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
  <key>CFBundleDisplayName</key><string>StreamFM</string>
  <key>CFBundleExecutable</key><string>$APP_NAME</string>
  <key>CFBundleIdentifier</key><string>com.streamfm.player</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$APP_VERSION</string>
  <key>CFBundleVersion</key><string>$APP_VERSION</string>
  <key>LSMinimumSystemVersion</key><string>12.0</string>
  <key>LSUIElement</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>CFBundleIconFile</key><string>AppIcon</string>
</dict></plist>
PLIST

# Built in list of stations, used until the app fetches the latest list from GitHub.
if [ -f "$HERE/stations.json" ]; then cp "$HERE/stations.json" "$APP/Contents/Resources/stations.json"; fi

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
