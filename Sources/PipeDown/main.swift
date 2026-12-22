import AppKit
import AVFAudio
import ServiceManagement
import Sparkle

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let muter = InputMuter()
    private lazy var watcher = PressWatcher { [weak self] in self?.toggle() }
    private let hud = HUD()
    private let bannerBlocker = BannerBlocker()
    private let sounds = MuteSounds()
    private let alertSilencer = AlertSilencer()
    /// Local builds have no update key, so they do not check for updates.
    private let updater: SPUStandardUpdaterController? = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") == nil
        ? nil
        : SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
    private var statusItem: NSStatusItem?
    private var timer: Timer?
    private var signals: [DispatchSourceSignal] = []
    private var micUsers: [String] = []

    private var iconHidden: Bool {
        get { UserDefaults.standard.bool(forKey: "hideMenuBarIcon") }
        set { UserDefaults.standard.set(newValue, forKey: "hideMenuBarIcon"); updateIcon() }
    }

    private var hidesBanner: Bool {
        get { UserDefaults.standard.object(forKey: "hideBanner") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "hideBanner") }
    }

    /// Off by default, because it silences all macOS alert sounds during calls.
    private var usesOwnSounds: Bool {
        get { UserDefaults.standard.bool(forKey: "ownSounds") }
        set { UserDefaults.standard.set(newValue, forKey: "ownSounds") }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Undo what a crash left behind.
        muter.refresh()
        alertSilencer.stop()
        updateIcon()
        if hidesBanner { BannerBlocker.requestPermission() }

        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
        timer?.tolerance = 0.3
        tick()

        for number in [SIGTERM, SIGINT] {
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
            source.setEventHandler { NSApp.terminate(nil) }
            source.resume()
            signals.append(source)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        alertSilencer.stop()
        bannerBlocker.stop()
        watcher.stop()
        if muter.isMuted { muter.set(false) }
    }

    /// Opening the app again brings a hidden menu bar icon back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        iconHidden = false
        return false
    }

    // MARK: Muting

    @objc private func toggle() {
        let mute = !muter.isMuted
        let ok = muter.set(mute)
        log.notice("Set muted=\(mute) ok=\(ok)")
        showState(ok: ok)
        if ok, usesOwnSounds { sounds.play(muted: mute) }
    }

    private func showState(ok: Bool) {
        updateIcon()
        let muted = muter.isMuted
        if !ok {
            let name = InputDevice.current()?.name ?? "the microphone"
            hud.show("Can’t \(muted ? "mute" : "unmute") \(name)", symbol: "exclamationmark.triangle.fill", color: .systemYellow)
        } else if muted {
            hud.show("Muted", symbol: "mic.slash.fill", color: .systemRed)
        } else {
            hud.show("Unmuted", symbol: "mic.fill", color: .systemGreen)
        }
    }

    /// Watches for presses only while an app uses the mic. At other times a press means play/pause.
    private func tick() {
        muter.refresh()
        let users = MicUsage.otherApps()
        let started = micUsers.isEmpty && !users.isEmpty
        micUsers = users
        if users.isEmpty {
            alertSilencer.stop()
            bannerBlocker.stop()
            watcher.stop()
            return
        }
        watcher.start()
        if hidesBanner { bannerBlocker.start() } else { bannerBlocker.stop() }
        if usesOwnSounds { alertSilencer.start() } else { alertSilencer.stop() }
        if started, muter.isMuted { showState(ok: true) } // A new call began while muted.
    }

    // MARK: Menu bar

    private func updateIcon() {
        if iconHidden {
            if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
            statusItem = nil
            return
        }
        if statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            item.menu = NSMenu()
            item.menu?.delegate = self
            statusItem = item
        }
        let muted = muter.isMuted
        statusItem?.button?.image = NSImage(
            systemSymbolName: muted ? "mic.slash.fill" : "mic.fill",
            accessibilityDescription: muted ? "Microphone muted" : "Microphone on"
        )
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let status = watcher.isRunning ? "Ready for the AirPods button" : "Waiting for an app to use the mic"
        menu.addItem(withTitle: status, action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        add(menu, muter.isMuted ? "Unmute" : "Mute", #selector(toggle))
        menu.addItem(.separator())
        let banner = add(menu, "Hide macOS Mic Banner", #selector(toggleBanner))
        banner.state = hidesBanner && BannerBlocker.isAllowed ? .on : .off
        banner.toolTip = "Opens the microphone during calls, so macOS does not show “Cannot Control Mic with AirPods”. No audio is kept."
        let ownSounds = add(menu, "Use PipeDown Sounds", #selector(toggleSounds))
        ownSounds.state = usesOwnSounds ? .on : .off
        ownSounds.toolTip = "Plays its own mute sounds instead of the macOS “failed” chime. Other alert sounds are silent during calls."
        add(menu, "Open at Login", #selector(toggleLogin)).state = SMAppService.mainApp.status == .enabled ? .on : .off
        add(menu, "Hide Menu Bar Icon", #selector(hideIcon)).toolTip = "Open PipeDown again to bring it back."
        menu.addItem(.separator())
        if let updater {
            let item = menu.addItem(withTitle: "Check for Updates…", action: #selector(SPUStandardUpdaterController.checkForUpdates(_:)), keyEquivalent: "")
            item.target = updater
        }
        add(menu, "Quit PipeDown", #selector(quit))
    }

    @discardableResult
    private func add(_ menu: NSMenu, _ title: String, _ action: Selector) -> NSMenuItem {
        let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func toggleBanner() {
        if hidesBanner, BannerBlocker.isAllowed {
            hidesBanner = false
        } else {
            hidesBanner = true
            BannerBlocker.requestPermission()
            if AVAudioApplication.shared.recordPermission == .denied {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")!)
            }
        }
        tick()
    }

    @objc private func toggleSounds() {
        usesOwnSounds.toggle()
        if usesOwnSounds { sounds.play(muted: muter.isMuted) }
        tick()
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            log.error("Open at Login failed: \(error.localizedDescription, privacy: .public)")
            hud.show("Couldn’t change Open at Login", symbol: "exclamationmark.triangle.fill", color: .systemYellow)
        }
    }

    @objc private func hideIcon() {
        iconHidden = true
        hud.show("Open PipeDown again to show the icon", symbol: "menubar.rectangle", color: .labelColor)
    }

    @objc private func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
