//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit

/// Keeps the user's choices the same on every Mac signed in to the same iCloud account, when turned on.
/// The App Store build uses iCloud key-value storage. The direct download has no iCloud entitlement,
/// so it keeps a property list in iCloud Drive. The newest change wins.
@MainActor
final class SettingsSync: ObservableObject {
    static let shared = SettingsSync()

    /// The preferences that travel. The save folder, the Finder and notification choices, history,
    /// the last format used and update state belong to each Mac.
    static let keys: [String] = [
        Keys.shortcutSaveStyle, Keys.menuSaveStyle, Keys.reviewBeforeSave,
        Keys.imageFormat, Keys.textFormat, Keys.smartFormats, Keys.imageQuality, Keys.imageMaxDimension,
        Keys.rememberFormat, Keys.nameTemplate, Keys.folderOrganisation,
        Keys.afterSave, Keys.openAfterSave, Keys.showHUD, Keys.playSound, Keys.hapticFeedback, Keys.theme,
        Keys.menuBarIcon, Keys.finderMenuIcon, Keys.finderFileAction, Keys.showMenuBarIcon,
        Keys.batchSubfolder, Keys.batchAskFolder, Keys.batchFilter, Keys.batchInto, Keys.batchDocument,
        Keys.batchLabels, Keys.batchSkipRepeats, Keys.batchIdle,
        Keys.excludedApps, Keys.skipLikelySecrets,
        Keys.shortcutSave, Keys.shortcutSaveAsking, Keys.shortcutBatch, Keys.shortcutBatchDocument, Keys.shortcutFinderOther
    ]

    /// Whether iCloud can be used right now.
    @Published private(set) var available = false

    private let store = SyncStore()
    private var running = false
    /// The "iCloud or this Mac" question is open.
    private var asking = false
    private var pendingUpload: Task<Void, Never>?

    /// The synced values as last sent or received, so a change that came from iCloud isn't sent back.
    /// Kept across launches, so a change made just before quitting is still sent.
    private var lastSnapshot: NSDictionary {
        get { (UserDefaults.standard.dictionary(forKey: Keys.syncSnapshot) ?? [:]) as NSDictionary }
        set { UserDefaults.standard.set(newValue, forKey: Keys.syncSnapshot) }
    }

    func start() {
        NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil,
                                               queue: .main) { [weak self] _ in
            Task { @MainActor in self?.defaultsChanged() }
        }
        defaultsChanged()
    }

    func refreshAvailability() {
        available = store.isAvailable
    }

    private func defaultsChanged() {
        let defaults = UserDefaults.standard
        let on = defaults.bool(forKey: Keys.syncSettings)
        if on != running {
            on ? begin() : end()
            return
        }
        guard running else { return }
        // The icon was hidden on this Mac after all, so the other Macs' choice applies again.
        if defaults.bool(forKey: Keys.syncKeptMenuBarIcon), !Prefs.showMenuBarIcon {
            defaults.removeObject(forKey: Keys.syncKeptMenuBarIcon)
        }
        // Waits for a burst of changes (a slider, a reset) to settle before sending one copy.
        pendingUpload?.cancel()
        pendingUpload = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !Task.isCancelled else { return }
            self?.upload()
        }
    }

    private func begin() {
        running = true
        refreshAvailability()
        store.watch { [weak self] in self?.pull() }
        pull()
    }

    private func end() {
        running = false
        pendingUpload?.cancel()
        store.stopWatching()
        // Turning sync on again asks before an iCloud copy replaces what changed here meanwhile.
        let defaults = UserDefaults.standard
        for key in [Keys.syncUpdated, Keys.syncSnapshot, Keys.syncKeptMenuBarIcon] {
            defaults.removeObject(forKey: key)
        }
    }

    /// Sends the synced values when they changed here, or always when `force` is set.
    private func upload(force: Bool = false, at date: Date? = nil) {
        guard running else { return }
        pendingUpload?.cancel()
        let snapshot = Self.snapshot()
        guard force || snapshot != lastSnapshot else { return }
        // Whole seconds, as a property list keeps no more: a date cut short on the way would look older.
        let date = date ?? Date(timeIntervalSince1970: Date().timeIntervalSince1970.rounded(.down))
        lastSnapshot = snapshot
        UserDefaults.standard.set(date, forKey: Keys.syncUpdated)
        store.write(["updated": date, "settings": snapshot])
    }

    /// Takes the iCloud copy when it is newer than this Mac's, and sends this Mac's when it is newer.
    private func pull() {
        guard running, !asking else { return }
        store.read { [weak self] remote in
            guard let self, self.running, !self.asking else { return }
            let payload: [String: Any]
            switch remote {
            case .waiting: return
            case .empty: payload = [:]
            case .payload(let value): payload = value
            }
            guard let updated = payload["updated"] as? Date,
                  let settings = payload["settings"] as? [String: Any] else {
                // Nothing usable in iCloud yet: this Mac's settings go first.
                self.upload(force: true)
                return
            }
            guard let local = UserDefaults.standard.object(forKey: Keys.syncUpdated) as? Date else {
                self.join(settings, updated: updated)
                return
            }
            if SettingsSync.snapshot() != self.lastSnapshot {
                // Changed here since the last sync, for example just before quitting.
                self.upload()
            } else if updated > local {
                self.apply(settings, updated: updated)
            } else if updated < local {
                self.upload(force: true, at: local)
            }
        }
    }

    /// The first sync on this Mac while iCloud already has settings: asks which to keep, unless they match.
    private func join(_ settings: [String: Any], updated: Date) {
        if Self.snapshot() != settings as NSDictionary {
            asking = true
            let alert = NSAlert()
            alert.messageText = String(localized: "Use the settings from iCloud or from this Mac?")
            alert.informativeText = String(localized: "iCloud already has NeoPaste settings. The ones you choose are used on all your Macs that sync.")
            alert.addButton(withTitle: String(localized: "Use iCloud Settings"))
            alert.addButton(withTitle: String(localized: "Use This Mac’s Settings"))
            NSApp.activate(ignoringOtherApps: true)
            let useICloud = alert.runModal() == .alertFirstButtonReturn
            asking = false
            guard running else { return }
            if !useICloud {
                upload(force: true)
                return
            }
        }
        apply(settings, updated: updated)
    }

    private func apply(_ settings: [String: Any], updated: Date) {
        let defaults = UserDefaults.standard
        for key in Self.keys {
            if let value = settings[key] {
                defaults.set(value, forKey: key)
            } else {
                defaults.removeObject(forKey: key)
            }
        }
        ShortcutManager.shared.reload()
        // Without the icon the Save shortcut is the only way in, so the icon stays until one is set.
        // Only on this Mac: the other Macs keep it hidden.
        let keepIcon = !Prefs.showMenuBarIcon && ShortcutManager.shared.combos[.save] == nil
        if keepIcon { defaults.set(true, forKey: Keys.showMenuBarIcon) }
        defaults.set(keepIcon, forKey: Keys.syncKeptMenuBarIcon)
        Appearance.apply()
        lastSnapshot = Self.snapshot()
        defaults.set(updated, forKey: Keys.syncUpdated)
    }

    /// The synced values the user has set; defaults they never changed are left out.
    private static func snapshot() -> NSDictionary {
        let defaults = UserDefaults.standard
        let stored = Bundle.main.bundleIdentifier.flatMap(defaults.persistentDomain(forName:)) ?? [:]
        var values = stored.filter { keys.contains($0.key) }
        if defaults.bool(forKey: Keys.syncKeptMenuBarIcon) { values[Keys.showMenuBarIcon] = false }
        return values as NSDictionary
    }
}

/// What iCloud holds.
private enum Remote {
    case empty, waiting, payload([String: Any])
}

#if APPSTORE

/// iCloud key-value storage, which needs the ubiquity-kvstore entitlement.
@MainActor
private final class SyncStore {
    private let kvs = NSUbiquitousKeyValueStore.default
    private let key = "settings"
    private var observer: NSObjectProtocol?
    private var settle: Task<Void, Never>?
    /// iCloud has had its chance to deliver what it holds, so a missing copy really is missing.
    private var ready = false

    /// Key-value storage keeps changes on the Mac and sends them once an iCloud account is signed in.
    let isAvailable = true

    func read(_ done: @escaping @MainActor (Remote) -> Void) {
        if let payload = kvs.dictionary(forKey: key) {
            done(.payload(payload))
        } else {
            // Sending now would replace the copy from another Mac before it arrives.
            done(ready ? .empty : .waiting)
        }
    }

    func write(_ payload: [String: Any]) {
        kvs.set(payload, forKey: key)
        kvs.synchronize()
    }

    func watch(_ changed: @escaping @MainActor () -> Void) {
        observer = NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: kvs, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.ready = true
                changed()
            }
        }
        kvs.synchronize()
        // The first download isn't always announced, for example when iCloud has nothing yet.
        settle = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 30_000_000_000)
            guard !Task.isCancelled, let self, !self.ready else { return }
            self.ready = true
            changed()
        }
    }

    func stopWatching() {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        settle?.cancel()
        ready = false
    }
}

#else

/// A property list in iCloud Drive, checked every minute and whenever NeoPaste comes forward.
@MainActor
private final class SyncStore {
    private static let drive = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs", isDirectory: true)
    private static let file = drive.appendingPathComponent("NeoPaste/Settings.plist")
    private var timer: Timer?
    private var observer: NSObjectProtocol?

    /// A best guess: the folder can stay behind after iCloud Drive is turned off.
    var isAvailable: Bool { FileManager.default.fileExists(atPath: Self.drive.path) }

    func read(_ done: @escaping @MainActor (Remote) -> Void) {
        let file = Self.file
        // Off the main thread: iCloud Drive may download the file first.
        Task.detached(priority: .utility) {
            let manager = FileManager.default
            let data = try? Data(contentsOf: file)
            // On macOS 13 a file that isn't downloaded yet is a hidden ".name.icloud" placeholder;
            // later it keeps its name but can't be read until it is downloaded.
            let placeholder = file.deletingLastPathComponent().appendingPathComponent(".\(file.lastPathComponent).icloud")
            let present = manager.fileExists(atPath: file.path) || manager.fileExists(atPath: placeholder.path)
            if data == nil, present { try? manager.startDownloadingUbiquitousItem(at: file) }
            await MainActor.run {
                if let data {
                    let plist = try? PropertyListSerialization.propertyList(from: data, format: nil)
                    // A file that was read but is broken is replaced by this Mac's settings.
                    done((plist as? [String: Any]).map(Remote.payload) ?? .empty)
                } else {
                    // Not there yet, or offline: tries again next time rather than writing over it.
                    done(present ? .waiting : .empty)
                }
            }
        }
    }

    func write(_ payload: [String: Any]) {
        guard isAvailable,
              let data = try? PropertyListSerialization.data(fromPropertyList: payload, format: .xml, options: 0)
        else { return }
        let file = Self.file
        Task.detached(priority: .utility) {
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                     withIntermediateDirectories: true)
            try? data.write(to: file, options: .atomic)
        }
    }

    func watch(_ changed: @escaping @MainActor () -> Void) {
        let timer = Timer(timeInterval: 60, repeats: true) { _ in
            Task { @MainActor in changed() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        observer = NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification,
                                                          object: nil, queue: .main) { _ in
            Task { @MainActor in changed() }
        }
    }

    func stopWatching() {
        timer?.invalidate()
        timer = nil
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
    }
}

#endif
