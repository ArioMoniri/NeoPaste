//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import Carbon.HIToolbox
import HotKey

enum ShortcutAction: String, CaseIterable, Identifiable {
    case save
    case saveAsking
    case toggleBatch
    case batchDocument
    #if !APPSTORE
    /// Whichever of "add to it" and "save next to it" the setting for a file selected in Finder isn't.
    case finderOther
    #endif

    var id: String { rawValue }

    var defaultsKey: String {
        switch self {
        case .save: return Keys.shortcutSave
        case .saveAsking: return Keys.shortcutSaveAsking
        case .toggleBatch: return Keys.shortcutBatch
        case .batchDocument: return Keys.shortcutBatchDocument
        #if !APPSTORE
        case .finderOther: return Keys.shortcutFinderOther
        #endif
        }
    }

    var title: String {
        switch self {
        case .save: return String(localized: "Save clipboard")
        case .saveAsking: return String(localized: "Save and ask where")
        case .toggleBatch: return String(localized: "Turn Batch Mode on or off")
        case .batchDocument: return String(localized: "Batch Mode into one document")
        #if !APPSTORE
        case .finderOther:
            return Prefs.finderFileAction == .append ? String(localized: "Save next to the file selected in Finder")
                : String(localized: "Add to the file selected in Finder")
        #endif
        }
    }

    /// ⌃⌥⌘V: free in common apps, unlike ⇧⌘S (Save As or Duplicate).
    var defaultCombo: KeyCombo? {
        switch self {
        case .save: return KeyCombo(key: .v, modifiers: [.control, .option, .command])
        default: return nil
        }
    }

    /// The Save default before ⌃⌥⌘V. An upgrade that never changed it keeps it, so the keys
    /// people already use go on working; Settings → Shortcuts can change it.
    static let legacySave = KeyCombo(key: .s, modifiers: [.command, .shift])
}

private struct StoredCombo: Codable {
    let keyCode: UInt32
    let modifiers: UInt32
}

/// Registers the global shortcuts. Uses Carbon hot keys, which need no special permission.
@MainActor
final class ShortcutManager: ObservableObject {
    static let shared = ShortcutManager()

    @Published private(set) var combos: [ShortcutAction: KeyCombo] = [:]
    var handler: ((ShortcutAction) -> Void)?

    private var hotKeys: [ShortcutAction: HotKey] = [:]
    private var paused = false
    private static let carbonMask = UInt32(cmdKey | shiftKey | optionKey | controlKey)

    func start() {
        // Settles the Save shortcut once: an install that finished onboarding before this version
        // was using ⇧⌘S and keeps it; a new one stores today's default.
        if UserDefaults.standard.data(forKey: ShortcutAction.save.defaultsKey) == nil {
            let upgrading = UserDefaults.standard.bool(forKey: Keys.onboardingDone)
            if let combo = upgrading ? ShortcutAction.legacySave : ShortcutAction.save.defaultCombo {
                store(combo, for: .save)
            }
        }
        for action in ShortcutAction.allCases {
            let data = UserDefaults.standard.data(forKey: action.defaultsKey)
            if let data, data.isEmpty { continue } // The user removed this shortcut on purpose.
            if let combo = data.flatMap(Self.decode) ?? action.defaultCombo {
                combos[action] = combo
                register(action)
            }
        }
    }

    /// Registers the shortcuts again from what is stored, after settings arrived from another Mac.
    func reload() {
        hotKeys.removeAll()
        combos.removeAll()
        start()
    }

    func set(_ combo: KeyCombo?, for action: ShortcutAction) {
        hotKeys[action] = nil
        if let combo {
            combos[action] = combo
            store(combo, for: action)
            register(action)
        } else {
            combos[action] = nil
            // An empty value means "the user removed it", as opposed to "never set".
            UserDefaults.standard.set(Data(), forKey: action.defaultsKey)
        }
    }

    func resetToDefaults() {
        for action in ShortcutAction.allCases {
            UserDefaults.standard.removeObject(forKey: action.defaultsKey)
            hotKeys[action] = nil
            combos[action] = nil
            // Stored so that start() gives today's defaults, not an upgrade's earlier Save shortcut.
            if let combo = action.defaultCombo { store(combo, for: action) }
        }
        start()
    }

    private func store(_ combo: KeyCombo, for action: ShortcutAction) {
        let stored = StoredCombo(keyCode: combo.carbonKeyCode, modifiers: combo.carbonModifiers)
        UserDefaults.standard.set(try? JSONEncoder().encode(stored), forKey: action.defaultsKey)
    }

    /// Pauses the shortcuts while the user is recording a new one.
    func setPaused(_ paused: Bool) {
        self.paused = paused
        hotKeys.values.forEach { $0.isPaused = paused }
    }

    /// The action already using `combo`, if any (other than `action`).
    func conflict(for combo: KeyCombo, excluding action: ShortcutAction) -> ShortcutAction? {
        combos.first { $0.key != action && $0.value == combo }?.key
    }

    func display(_ action: ShortcutAction) -> String {
        combos[action].map(Self.display) ?? ""
    }

    static func display(_ combo: KeyCombo) -> String {
        var text = ""
        let flags = combo.modifiers
        if flags.contains(.control) { text += "⌃" }
        if flags.contains(.option) { text += "⌥" }
        if flags.contains(.shift) { text += "⇧" }
        if flags.contains(.command) { text += "⌘" }
        text += combo.key?.description ?? "?"
        return text
    }

    private static func decode(_ data: Data) -> KeyCombo? {
        guard let stored = try? JSONDecoder().decode(StoredCombo.self, from: data) else { return nil }
        // Versions before 1.5 stored AppKit flags here by mistake; fall back to the default then.
        guard stored.modifiers & ~carbonMask == 0, stored.modifiers != 0 else { return nil }
        return KeyCombo(carbonKeyCode: stored.keyCode, carbonModifiers: stored.modifiers)
    }

    private func register(_ action: ShortcutAction) {
        guard let combo = combos[action], combo.key != nil else {
            combos[action] = nil
            return
        }
        let hotKey = HotKey(keyCombo: combo)
        // Shortcuts registered while one is being recorded stay quiet too.
        if paused { hotKey.isPaused = true }
        hotKey.keyDownHandler = { [weak self] in
            Task { @MainActor in self?.handler?(action) }
        }
        hotKeys[action] = hotKey
    }
}
