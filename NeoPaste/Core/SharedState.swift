//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import Combine
import UniformTypeIdentifiers
import WidgetKit

/// What the widgets and Control Center buttons show, kept in the app group they can read, and the
/// commands they send back. The keys and names match NeoPasteWidgets/Shared.swift.
///
/// Like `neopaste://` links, any app on this Mac can post these commands; they do nothing a link can't.
@MainActor
enum SharedState {
    static let group = "FF68N39FU5.com.Falcon.NeoPaste"
    private static let commandPrefix = "com.Falcon.NeoPaste.command."
    /// The system limits how often an app may reload its widgets, so a Batch Mode count catches up at most this often.
    private static let countInterval: TimeInterval = 60

    private enum Command: String, CaseIterable {
        case save, pauseOn, pauseOff, batchOn, batchOff, review
    }

    /// What the widgets show.
    private struct Shown: Equatable {
        var paused: Bool
        var batch: Bool
        var count: Int
        var last: URL?
    }

    private static var subscription: AnyCancellable?
    private static var clipboardSubscription: AnyCancellable?
    private static let observer = CommandObserver()
    private static var shown: Shown?
    private static var lastReload = Date.distantPast
    private static var pendingReload: Task<Void, Never>?

    static func start() {
        let monitor = ClipboardMonitor.shared
        let saver = SaveCoordinator.shared
        subscription = Publishers.CombineLatest4(monitor.$paused, saver.$batchActive, saver.$batchCount, saver.$recents)
            .debounce(for: .milliseconds(300), scheduler: DispatchQueue.main)
            .sink { paused, batch, count, recents in
                update(Shown(paused: paused, batch: batch, count: count, last: recents.first))
            }
        clipboardSubscription = monitor.$content
            .removeDuplicates()
            .sink { _ in Task { @MainActor in updateFinderSymbol() } }
        let center = DistributedNotificationCenter.default()
        for command in Command.allCases {
            // Delivered at once: a menu-bar app is never the active app, and would otherwise only
            // get them when it next is.
            center.addObserver(observer, selector: #selector(CommandObserver.received(_:)),
                               name: .init(commandPrefix + command.rawValue), object: nil,
                               suspensionBehavior: .deliverImmediately)
        }
        // A widget button pressed while NeoPaste wasn't running started it: run what it asked for.
        guard let defaults = UserDefaults(suiteName: group),
              let name = defaults.string(forKey: "pendingCommand") else { return }
        let date = defaults.object(forKey: "pendingCommandDate") as? Date
        defaults.removeObject(forKey: "pendingCommand")
        defaults.removeObject(forKey: "pendingCommandDate")
        guard let command = Command(rawValue: name), let date, Date().timeIntervalSince(date) < 30 else { return }
        // After launch finishes, once the menu-bar icon is in place.
        Task { run(command) }
    }

    /// The symbol Paste as File shows in Finder's right-click menu: like the menu bar icon, it can
    /// follow what is on the clipboard. Only the symbol's name is shared, never the clipboard.
    static func updateFinderSymbol() {
        let content = ClipboardMonitor.shared.content
        let follows = Prefs.finderMenuIcon == .content && !content.isEmpty
        UserDefaults(suiteName: group)?.set(follows ? StatusMenuController.symbol(for: content) : nil, forKey: "finderSymbol")
    }

    #if !APPSTORE
    /// The file Finder's "Add Clipboard to …" was just chosen on. The extension leaves it here and then
    /// opens `neopaste://append?from=finder`; it is taken once and only while fresh. A web page can open
    /// that link but can't write here, so it can't make NeoPaste change a file of its choosing.
    static func takeFinderAppend() -> URL? {
        guard let defaults = UserDefaults(suiteName: group),
              let path = defaults.string(forKey: "finderAppendPath") else { return nil }
        let date = defaults.object(forKey: "finderAppendDate") as? Date
        defaults.removeObject(forKey: "finderAppendPath")
        defaults.removeObject(forKey: "finderAppendDate")
        guard let date, abs(date.timeIntervalSinceNow) < 10 else { return nil }
        return URL(fileURLWithPath: path)
    }
    #endif

    /// Lets the widgets say that NeoPaste isn't running, so their buttons start it.
    static func stop() {
        UserDefaults(suiteName: group)?.set(false, forKey: "running")
        reload()
    }

    private static func update(_ now: Shown, force: Bool = false) {
        guard let defaults = UserDefaults(suiteName: group) else { return }
        let before = shown
        shown = now
        defaults.set(true, forKey: "running")
        defaults.set(now.paused, forKey: "paused")
        defaults.set(now.batch, forKey: "batch")
        defaults.set(now.count, forKey: "batchCount")
        if now.last?.path != defaults.string(forKey: "lastPath") {
            let last = now.last
            defaults.set(last?.path, forKey: "lastPath")
            defaults.set(last?.lastPathComponent, forKey: "lastName")
            // A Batch Mode run of files is a folder, whose name can hold a dot ("19.06").
            let package = last.flatMap { UTType(filenameExtension: $0.pathExtension) }?.conforms(to: .package) == true
            let folder = last?.hasDirectoryPath == true && !package
            defaults.set(folder ? "folder" : last?.pathExtension.lowercased(), forKey: "lastKind")
            // Saved just now, unless NeoPaste is only starting and doesn't know when.
            defaults.set(before == nil || last == nil ? nil : Date(), forKey: "lastDate")
        }
        guard let before, !force else { return reload() }
        if before.paused != now.paused || before.batch != now.batch || before.last != now.last {
            reload()
        } else if before.count != now.count {
            reloadSoon()
        }
    }

    private static func reload() {
        pendingReload?.cancel()
        pendingReload = nil
        lastReload = Date()
        WidgetCenter.shared.reloadAllTimelines()
        if #available(macOS 26.0, *) {
            ControlCenter.shared.reloadAllControls()
        }
    }

    private static func reloadSoon() {
        guard pendingReload == nil else { return }
        let wait = max(0, countInterval - Date().timeIntervalSince(lastReload))
        pendingReload = Task {
            try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            guard !Task.isCancelled else { return }
            reload()
        }
    }

    fileprivate static func received(_ name: String) {
        guard let command = Command(rawValue: String(name.dropFirst(commandPrefix.count))) else { return }
        run(command)
    }

    /// Runs a command from a widget or control the same way the menu does.
    private static func run(_ command: Command) {
        let monitor = ClipboardMonitor.shared
        let saver = SaveCoordinator.shared
        switch command {
        case .save: saver.saveNow(source: .menu)
        case .pauseOn: monitor.paused = true
        case .pauseOff: monitor.paused = false
        case .batchOn: saver.setBatch(true)
        case .batchOff: saver.setBatch(false)
        case .review: saver.review()
        }
        // The control showed the value it asked for; put back the real one, even when nothing changed
        // (a Batch Mode folder panel that was cancelled).
        update(Shown(paused: monitor.paused, batch: saver.batchActive, count: saver.batchCount,
                     last: saver.recents.first), force: true)
    }
}

private final class CommandObserver: NSObject {
    @objc func received(_ notification: Notification) {
        let name = notification.name.rawValue
        Task { @MainActor in SharedState.received(name) }
    }
}
