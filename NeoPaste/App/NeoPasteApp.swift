//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import SwiftUI

@main
struct NeoPasteApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        // NeoPaste lives in the menu bar; its windows are created on demand by `Windows`.
        Settings { EmptyView() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var updateTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        CrashReporter.install()
        Prefs.registerDefaults()
        Appearance.apply()
        Notifier.shared.install()
        PermissionCenter.shared.refresh()

        ClipboardMonitor.shared.start()
        NeoPasteFocusFilter.restoreAfterLaunch()
        SharedState.start()
        ShortcutManager.shared.handler = { action in
            switch action {
            case .save: SaveCoordinator.shared.saveNow(source: .shortcut)
            case .saveAsking: SaveCoordinator.shared.saveNow(source: .shortcut, override: .askWhere)
            case .toggleBatch: SaveCoordinator.shared.toggleBatch()
            case .batchDocument: SaveCoordinator.shared.toggleBatchDocument()
            #if !APPSTORE
            case .finderOther: SaveCoordinator.shared.saveForFinderSelection(append: Prefs.finderFileAction != .append)
            #endif
            }
        }
        ShortcutManager.shared.start()
        SettingsSync.shared.start()
        StatusMenuController.shared.install()
        // ⌘V, ⌘Z and ⌘A in Settings and the report form need menu items to travel through.
        EditMenu.install()
        NSApp.servicesProvider = ServiceProvider.shared

        #if !APPSTORE
        Updater.shared.checkIfDue()
        let timer = Timer(timeInterval: 3600, repeats: true) { _ in
            Task { @MainActor in Updater.shared.checkIfDue() }
        }
        RunLoop.main.add(timer, forMode: .common)
        updateTimer = timer
        // A laptop that is mostly asleep may never reach the timer; check after waking too.
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil,
                                                          queue: .main) { _ in
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 20_000_000_000)
                Updater.shared.checkIfDue()
            }
        }
        #endif

        let defaults = UserDefaults.standard
        if !defaults.bool(forKey: Keys.onboardingDone) {
            Windows.showOnboarding()
        } else if let seen = defaults.string(forKey: Keys.lastSeenVersion), seen != AppInfo.version {
            HUD.shared.info(String(localized: "NeoPaste updated to \(AppInfo.version)"),
                            subtitle: String(localized: "See what’s new in Settings → About."), symbol: "sparkles")
        }
        defaults.set(AppInfo.version, forKey: Keys.lastSeenVersion)

        // After a crash, offer to send what was recorded, once the menu-bar icon is in place.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            Task { @MainActor in CrashReporter.offerToSend() }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // Opening the app again (Spotlight, Finder) is how people look for a menu-bar app.
        Windows.showSettings()
        return false
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        urls.forEach(URLCommands.handle)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationWillTerminate(_ notification: Notification) {
        // Quitting, updating or logging out ends a Batch Mode run cleanly: the document is written
        // in full and the run is in Recent Saves.
        SaveCoordinator.shared.endBatchForQuit()
        SharedState.stop()
    }
}

/// `neopaste://` commands for scripts, Shortcuts and launchers. See docs/AUTOMATION.md.
@MainActor
enum URLCommands {
    private enum Change { case append, replace }

    /// Files the user let a link change during this run, so a script isn't asked about the same file twice.
    private static var allowed: Set<String> = []

    /// Any web page can open a `neopaste://` link, so a link that changes a named file asks first.
    private static func confirmed(_ change: Change, _ file: URL) -> Bool {
        let key = "\(change)|\(file.standardizedFileURL.path)"
        if allowed.contains(key) { return true }
        let alert = NSAlert()
        switch change {
        case .append:
            alert.messageText = String(localized: "Add the clipboard to “\(file.lastPathComponent)”?")
        case .replace:
            alert.messageText = String(localized: "Replace “\(file.lastPathComponent)” with the clipboard?")
        }
        alert.informativeText = String(localized: "A link or script asked NeoPaste to change \(file.path).")
        alert.addButton(withTitle: change == .append ? String(localized: "Add Clipboard") : String(localized: "Replace"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return false }
        allowed.insert(key)
        return true
    }

    static func handle(_ url: URL) {
        guard url.scheme?.lowercased() == "neopaste" else { return }
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        func value(_ name: String) -> String? {
            components?.queryItems?.first { $0.name == name }?.value
        }
        /// The file named by `path`, with "~" expanded.
        func file() -> URL? {
            guard let path = value("path"), !path.isEmpty else { return nil }
            return URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
        }
        switch (url.host ?? "").lowercased() {
        case "save":
            let format = value("format")?.lowercased()
            var folder: URL?
            if let path = value("folder"), !path.isEmpty {
                folder = URL(fileURLWithPath: (path as NSString).expandingTildeInPath, isDirectory: true)
            }
            #if APPSTORE
            // The sandboxed build can only write where the user has pointed it, so it asks, starting in that folder.
            let asks = folder != nil || ["1", "true", "yes"].contains(value("ask") ?? "")
            #else
            let asks = ["1", "true", "yes"].contains(value("ask") ?? "")
            #endif
            SaveCoordinator.shared.saveNow(source: .automation, format: format == "jpeg" ? "jpg" : format,
                                           override: asks ? .askWhere : .none, folder: folder)
        case "replace":
            if let file = file() {
                guard confirmed(.replace, file) else { return }
                SaveCoordinator.shared.replaceFile(file)
            } else {
                SaveCoordinator.shared.replaceLastSave()
            }
        case "append":
            #if !APPSTORE
            if value("from") == "finder" {
                if let file = SharedState.takeFinderAppend() { SaveCoordinator.shared.appendClipboard(to: file) }
                return
            }
            #endif
            if let file = file() {
                guard confirmed(.append, file) else { return }
                SaveCoordinator.shared.appendClipboard(to: file)
            } else {
                SaveCoordinator.shared.appendToLastTextFile()
            }
        case "copy":
            if let file = file() {
                SaveCoordinator.shared.copyContents(of: file)
            } else {
                SaveCoordinator.shared.chooseFileToCopy()
            }
        case "pause":
            switch value("on") {
            case "1", "true", "yes": ClipboardMonitor.shared.paused = true
            case "0", "false", "no": ClipboardMonitor.shared.paused = false
            default: ClipboardMonitor.shared.paused.toggle()
            }
        case "batch":
            // `format` picks a document type and implies one document; `into` says files or document.
            let kind = value("format").flatMap { BatchDocument.Kind(rawValue: $0.lowercased() == "markdown" ? "md" : $0.lowercased()) }
            let into = value("into").flatMap { BatchInto(rawValue: $0.lowercased()) }
            switch value("on") {
            case "1", "true", "yes": SaveCoordinator.shared.setBatch(true, into: into, document: kind)
            case "0", "false", "no": SaveCoordinator.shared.setBatch(false)
            default: SaveCoordinator.shared.toggleBatch()
            }
        case "review":
            SaveCoordinator.shared.review()
        case "settings":
            Windows.showSettings(tab: value("tab").flatMap(SettingsTab.init(link:)))
        case "onboarding":
            Windows.showOnboarding()
        default:
            break
        }
    }
}

/// Finder ▸ Services: "Save Clipboard Here" on a folder, "Copy Contents to Clipboard" on a file.
@MainActor
final class ServiceProvider: NSObject {
    static let shared = ServiceProvider()

    @objc func copyFileContents(_ pasteboard: NSPasteboard, userData: String,
                                error: AutoreleasingUnsafeMutablePointer<NSString>) {
        guard let urls = pasteboard.readObjects(forClasses: [NSURL.self],
                                                options: [.urlReadingFileURLsOnly: true]) as? [URL],
              let file = urls.first(where: { !$0.hasDirectoryPath }) else {
            error.pointee = "Select a file to copy the contents of."
            return
        }
        SaveCoordinator.shared.copyContents(of: file)
    }

    @objc func saveClipboardHere(_ pasteboard: NSPasteboard, userData: String,
                                 error: AutoreleasingUnsafeMutablePointer<NSString>) {
        guard let urls = pasteboard.readObjects(forClasses: [NSURL.self],
                                                options: [.urlReadingFileURLsOnly: true]) as? [URL],
              let folder = urls.first(where: { $0.hasDirectoryPath }) else {
            error.pointee = "Select a folder to save the clipboard into."
            return
        }
        let content = ClipboardMonitor.shared.content
        guard !content.isEmpty else {
            HUD.shared.info(String(localized: "Clipboard is empty"), subtitle: String(localized: "Copy something first, then save."),
                            symbol: "doc.on.clipboard")
            return
        }
        let access = folder.startAccessingSecurityScopedResource()
        defer { if access { folder.stopAccessingSecurityScopedResource() } }
        do {
            let url = try FileSaver.save(content, format: SmartFormat.defaultFormat(for: content), into: folder)
            HUD.shared.saved(url)
            Cue.saved()
        } catch {
            HUD.shared.error(String(localized: "Couldn’t save into \(folder.lastPathComponent)"),
                             hint: String(localized: "NeoPaste may not have access to that folder."))
        }
    }
}

@MainActor
enum Appearance {
    static func apply() {
        switch Prefs.theme {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
}

/// Creates and reuses the app's few windows.
@MainActor
enum Windows {
    private static var windows: [String: NSWindow] = [:]
    static let settingsSelection = SettingsSelection()

    static func showSettings(tab: SettingsTab? = nil) {
        if let tab {
            // Leaves any search, so the sidebar shows the pane it was sent to.
            settingsSelection.query = ""
            settingsSelection.tab = tab
        }
        show("settings", title: String(localized: "NeoPaste Settings"),
             style: [.titled, .closable, .miniaturizable, .fullSizeContentView],
             size: NSSize(width: SettingsLayout.width, height: SettingsLayout.height)) {
            SettingsView(selection: settingsSelection)
        } configure: { window in
            // No title bar of its own: the sidebar panel runs to the top edge and holds the
            // window buttons, and each pane carries its name as a header.
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.isMovableByWindowBackground = true
            // An empty toolbar makes the title bar taller, which moves the window buttons
            // down and in, so they sit inside the sidebar panel instead of on its edge.
            window.toolbar = NSToolbar(identifier: "NeoPasteSettings")
            window.toolbarStyle = .unified
            window.titlebarSeparatorStyle = .none
            // A card or a search left open shouldn't greet you the next time Settings opens.
            NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window,
                                                   queue: .main) { _ in
                Task { @MainActor in
                    settingsSelection.sheet = nil
                    settingsSelection.query = ""
                }
            }
        }
    }

    static func showOnboarding() {
        show("onboarding", title: String(localized: "Welcome to NeoPaste"), style: [.titled, .closable, .fullSizeContentView],
             size: NSSize(width: 520, height: 440)) {
            OnboardingView { close("onboarding") }
        } configure: { window in
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.isMovableByWindowBackground = true
            // Closing the window counts as Skip, so the guide doesn't open again at every launch.
            NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window,
                                                   queue: .main) { _ in
                UserDefaults.standard.set(true, forKey: Keys.onboardingDone)
            }
        }
    }

    /// While Settings is open, help pages, the release history and the report form open as a
    /// card over it; otherwise each gets a window of its own.
    private static func showInSettings(_ sheet: SettingsSheet) -> Bool {
        guard let window = windows["settings"], window.isVisible, !window.isMiniaturized else { return false }
        settingsSelection.sheet = sheet
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        return true
    }

    static func showReleaseHistory() {
        if showInSettings(.releases) { return }
        show("releases", title: String(localized: "What’s New in NeoPaste"), style: [.titled, .closable, .resizable, .fullSizeContentView],
             size: NSSize(width: 580, height: 660), resizable: true) {
            ReleaseHistoryView()
        } configure: { transparentTitleBar($0) }
    }

    static func showPage(_ page: OnlineContent.Page) {
        if showInSettings(.page(page)) { return }
        show("page-\(page.rawValue)", title: page.title, style: [.titled, .closable, .resizable, .fullSizeContentView],
             size: NSSize(width: 600, height: 640), resizable: true) {
            OnlinePageView(page: page)
        } configure: { transparentTitleBar($0) }
    }

    /// Answers to fill in when the report form next opens, such as a crash log.
    static var feedbackDraft: FeedbackDraft?
    private static var drafts = 0

    static func showFeedback(draft: FeedbackDraft? = nil) {
        if let draft {
            feedbackDraft = draft
            drafts += 1
            close("feedback")
        }
        if showInSettings(.feedback(drafts)) { return }
        show("feedback", title: String(localized: "Report a Problem or Suggest a Feature"),
             style: [.titled, .closable, .resizable, .fullSizeContentView],
             size: NSSize(width: 580, height: 700), resizable: true) {
            FeedbackView { close("feedback") }
        } configure: { transparentTitleBar($0) }
    }

    private static func transparentTitleBar(_ window: NSWindow) {
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
    }

    #if !APPSTORE
    /// `inFront` is for the window NeoPaste opens by itself. From macOS 14 an app in the
    /// background can't bring itself forward, so the window would open behind whatever you're
    /// using; floating it puts it on top, on the screen and Space you're on, until you click it.
    static func showWhatsNew(inFront: Bool = false) {
        show("whatsnew", title: String(localized: "Software Update"), style: [.titled, .closable, .fullSizeContentView],
             size: NSSize(width: 540, height: 600)) {
            WhatsNewView { close("whatsnew") }
        } configure: { window in
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.isMovableByWindowBackground = true
        }
        guard inFront, let window = windows["whatsnew"] else { return }
        window.collectionBehavior.insert(.moveToActiveSpace)
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main {
            let visible = screen.visibleFrame
            window.setFrameOrigin(NSPoint(x: visible.midX - window.frame.width / 2,
                                          y: visible.midY - window.frame.height / 2))
        }
        window.level = .floating
        window.orderFrontRegardless()
        if let floatObserver { NotificationCenter.default.removeObserver(floatObserver) }
        floatObserver = NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification,
                                                               object: window, queue: .main) { _ in
            Task { @MainActor in
                window.level = .normal
                if let floatObserver { NotificationCenter.default.removeObserver(floatObserver) }
                floatObserver = nil
            }
        }
    }

    private static var floatObserver: NSObjectProtocol?
    #endif

    static func show<Content: View>(_ id: String, title: String, style: NSWindow.StyleMask, size: NSSize? = nil,
                                    resizable: Bool = false,
                                    @ViewBuilder content: () -> Content,
                                    configure: (NSWindow) -> Void = { _ in }) {
        if let window = windows[id] {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }
        let controller = NSHostingController(rootView: content())
        let window = NSWindow(contentViewController: controller)
        window.styleMask = style
        window.title = title
        window.isReleasedWhenClosed = false
        configure(window)
        // The hosting view has no size until it is laid out; without this the window opens off-centre.
        // With a full-size content view the title bar overlaps the content, so size to the content alone.
        if let size {
            // Stop the hosting controller from re-sizing the window to content plus the title-bar inset.
            controller.sizingOptions = []
            window.setContentSize(size)
            window.contentMinSize = size
            if !resizable { window.contentMaxSize = size }
        } else {
            window.setContentSize(controller.view.fittingSize)
        }
        window.center()
        windows[id] = window
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window,
                                               queue: .main) { _ in
            Task { @MainActor in windows[id] = nil }
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    static func close(_ id: String) {
        windows[id]?.close()
    }
}
