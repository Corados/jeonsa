import AppKit
import Combine
import ServiceManagement
import Sparkle
import SwiftUI

/// Owns the floating pill, the menu bar item and the windows, and relays lock and sleep events to the model.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let model = AppModel()
    /// Checks the GitHub Releases feed and installs signed updates when Jeonsa quits, so a recording is never cut off.
    private let updates = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
    private var pill: NSPanel?
    private var pillContent: NSView?
    private var statusItem: NSStatusItem?
    private var menuClickMonitors: [Any] = []
    private var windows: [String: NSWindow] = [:]
    private var observation: AnyCancellable?
    private var screenLocked = false
    private var lidWatch: Timer?
    private var lidWasClosed = Lid.isClosed
    /// Set when Jeonsa opens or the lid opens; recording starts as soon as nothing is in the way.
    private var startPending = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        makeStatusItem()
        makePill()
        refresh()
        watchLockAndSleep()
        // Keep the pill's size, its visibility and the menu bar icon in step with the model.
        observation = model.objectWillChange.receive(on: RunLoop.main).sink { [weak self] _ in self?.refresh() }
        // `--start` begins recording at launch instead of waiting for the start button. Used for measurements.
        if CommandLine.arguments.contains("--start") { model.begin() }
        startPending = model.autoStart
        watchLid()
        openAtLoginOnce()
        // `--sample` fills the transcript with a made-up conversation, for checking the interface and for screenshots.
        if CommandLine.arguments.contains("--sample") { model.loadSample() }
        Task {
            // `--show transcript,settings` opens windows at launch, for checking the interface.
            if let index = CommandLine.arguments.firstIndex(of: "--show"), index + 1 < CommandLine.arguments.count {
                let names = CommandLine.arguments[index + 1].split(separator: ",")
                if names.contains("transcript") { showTranscript() }
                if names.contains("settings") { showSettings() }
            }
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let finishing = model.stop() else { return .terminateNow }
        Task {
            await finishing.value
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    // MARK: Pill

    private func makePill() {
        let content = NSHostingView(rootView: PillView(model: model,
                                                       showTranscript: { [weak self] in self?.showTranscript() },
                                                       showSettings: { [weak self] in self?.showSettings() }))
        let panel = NSPanel(contentRect: NSRect(origin: .zero, size: content.fittingSize),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.contentView = content
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false   // the glass effect draws its own shadow
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        if !panel.setFrameUsingName("JeonsaPill") { centerPill(panel) }
        panel.setFrameAutosaveName("JeonsaPill")
        pill = panel
        pillContent = content
    }

    private func centerPill(_ panel: NSPanel) {
        guard let screen = NSScreen.main else { return }
        let area = screen.visibleFrame
        panel.setFrameOrigin(NSPoint(x: area.midX - panel.frame.width / 2, y: area.minY + 16))
    }

    private func refresh() {
        let label = "Jeonsa, \(model.headline)"
        statusItem?.button?.image = NSImage(systemSymbolName: statusSymbol, accessibilityDescription: label)
        statusItem?.button?.toolTip = label
        guard let pill, let pillContent else { return }
        // The label changes length with the state; resize around the pill's centre so it does not appear to jump.
        let size = pillContent.fittingSize
        if size != pill.frame.size {
            let frame = pill.frame
            pill.setFrame(NSRect(x: frame.midX - size.width / 2, y: frame.minY, width: size.width, height: size.height), display: true)
        }
        if model.showPill { pill.orderFrontRegardless() } else { pill.orderOut(nil) }
    }

    // MARK: Menu bar

    private var statusSymbol: String {
        switch model.phase {
        case .failed: "exclamationmark.triangle"
        case .idle: "waveform.slash"
        case .starting, .stopping: "ellipsis.circle"
        case .recording: model.paused ? "pause.circle" : "waveform"
        }
    }

    private func makeStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
    }

    func menuWillOpen(_ menu: NSMenu) {
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        let global = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak menu] _ in
            menu?.cancelTrackingWithoutAnimation()
        }
        let local = NSEvent.addLocalMonitorForEvents(matching: clicks) { [weak self, weak menu] event in
            if let self, let window = event.window, window === self.pill || self.windows.values.contains(window) {
                menu?.cancelTrackingWithoutAnimation()
            }
            return event
        }
        menuClickMonitors = [global, local].compactMap { $0 }
    }

    func menuDidClose(_ menu: NSMenu) {
        menuClickMonitors.forEach(NSEvent.removeMonitor)
        menuClickMonitors.removeAll()
    }

    /// The menu is rebuilt each time it opens so that it always describes the current state.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(withTitle: model.headline, action: nil, keyEquivalent: "").isEnabled = false
        menu.addItem(.separator())
        switch model.phase {
        case .failed:
            add("Show What Is Wrong…", #selector(showTranscript), to: menu)
            add("End Session", #selector(stop), to: menu)
        case .idle:
            add("Start Recording", #selector(begin), to: menu)
        case .starting, .stopping:
            break
        case .recording:
            add("Stop Recording", #selector(stop), to: menu)
        }
        add("Show Transcript", #selector(showTranscript), to: menu)
        add("Open Transcripts Folder", #selector(openFolder), to: menu)
        menu.addItem(.separator())
        add(model.showPill ? "Hide Floating Pill" : "Show Floating Pill", #selector(togglePill), to: menu)
        add("Settings…", #selector(showSettings), to: menu, key: ",")
        menu.addItem(withTitle: "Check for Updates…", action: #selector(SPUStandardUpdaterController.checkForUpdates(_:)), keyEquivalent: "").target = updates
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Jeonsa", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    private func add(_ title: String, _ action: Selector, to menu: NSMenu, key: String = "") {
        menu.addItem(withTitle: title, action: action, keyEquivalent: key).target = self
    }

    @objc private func begin() { model.begin() }

    @objc private func stop() { model.stop() }

    @objc private func openFolder() { NSWorkspace.shared.open(model.transcriptFile.deletingLastPathComponent()) }

    @objc private func togglePill() {
        model.showPill.toggle()
        // Bring a re-shown pill back to a known place in case it was left off screen.
        if model.showPill, let pill, !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(pill.frame) }) { centerPill(pill) }
    }

    // MARK: Windows

    @objc private func showTranscript() {
        present("transcript", title: "Jeonsa", resizable: true) {
            TranscriptView(model: model)
        }
    }

    @objc private func showSettings() {
        present("settings", title: "Jeonsa Settings", resizable: false) { SettingsView(model: model, updater: updates.updater) }
    }

    private func present(_ key: String, title: String, resizable: Bool, @ViewBuilder content: () -> some View) {
        if windows[key] == nil {
            let host = NSHostingView(rootView: content())
            let window = NSWindow(contentRect: NSRect(origin: .zero, size: host.fittingSize),
                                  styleMask: resizable ? [.titled, .closable, .resizable, .miniaturizable] : [.titled, .closable],
                                  backing: .buffered, defer: false)
            window.title = title
            window.isReleasedWhenClosed = false
            window.contentView = host
            window.center()
            windows[key] = window
        }
        windows[key]?.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    /// Automatic recording is on by default, and it means Jeonsa opens at login. Set that up once, the first time
    /// Jeonsa runs from Applications; after that the switch in Settings decides.
    private func openAtLoginOnce() {
        let key = "autoStartLoginItemSet"
        guard model.autoStart, !UserDefaults.standard.bool(forKey: key), Bundle.main.bundlePath.hasPrefix("/Applications/") else { return }
        UserDefaults.standard.set(true, forKey: key)
        do {
            try SMAppService.mainApp.register()
            Log.write("Set to open at login")
        } catch {
            Log.write("Could not set Jeonsa to open at login: \(error.localizedDescription)")
        }
    }

    // MARK: Lid

    /// Opening the lid starts recording when automatic start is on. Closing it is handled by the model,
    /// which ends the session. Waits for an unlocked screen and for a closing session to finish saving.
    // ponytail: polls once a second; switch to an IOKit clamshell notification if that ever shows up in CPU use.
    private func watchLid() {
        lidWatch = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkLid() }
        }
        checkLid()
    }

    private func checkLid() {
        let closed = Lid.isClosed
        if lidWasClosed, !closed, model.autoStart { startPending = true }
        lidWasClosed = closed
        guard startPending else { return }
        if !model.autoStart || closed || model.phase == .recording || model.phase == .starting || model.phase == .failed {
            startPending = false
        } else if model.phase == .idle, !screenLocked {
            startPending = false
            Log.write("Starting automatically")
            model.begin()
        }
    }

    // MARK: Lock and sleep

    /// Recording pauses while the screen is locked and resumes when the user is back.
    /// Sleep ends the session: while recording the Mac never sleeps on its own, so sleep means the lid was closed.
    private func watchLockAndSleep() {
        let distributed = DistributedNotificationCenter.default()
        distributed.addObserver(forName: .init("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.screenLocked = true
                self?.model.systemWentAway()
            }
        }
        distributed.addObserver(forName: .init("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.screenLocked = false
                self?.model.systemCameBack()
            }
        }
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                Log.write("The Mac is going to sleep; ending the session")
                self?.model.stop()
            }
        }
    }
}
