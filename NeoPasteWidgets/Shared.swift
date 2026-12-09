//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppIntents
import AppKit
import SwiftUI

/// NeoPaste's state as the app last wrote it. The keys match NeoPaste/Core/SharedState.swift.
struct NeoPasteState {
    var running = true
    var paused = false
    var batch = false
    var batchCount = 0
    var lastName: String?
    var lastKind: String?
    var lastDate: Date?

    static let group = "FF68N39FU5.com.Falcon.NeoPaste"
    static let appID = "com.Falcon.NeoPaste"

    static var isAppRunning: Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: appID).isEmpty
    }

    static func read() -> NeoPasteState {
        guard let defaults = UserDefaults(suiteName: group) else { return NeoPasteState() }
        // The flag alone stays set after a crash or a force quit.
        let running = defaults.bool(forKey: "running") && isAppRunning
        return NeoPasteState(running: running,
                             paused: running && defaults.bool(forKey: "paused"),
                             batch: running && defaults.bool(forKey: "batch"),
                             batchCount: defaults.integer(forKey: "batchCount"),
                             lastName: defaults.string(forKey: "lastName"),
                             lastKind: defaults.string(forKey: "lastKind"),
                             lastDate: defaults.object(forKey: "lastDate") as? Date)
    }

    /// Shows a value a control asked for until NeoPaste writes the real one.
    static func expect(_ value: Bool, forKey key: String) {
        UserDefaults(suiteName: group)?.set(value, forKey: key)
    }
}

/// Commands for NeoPaste, which runs them the way its menu does.
enum Command: String {
    case save, pauseOn, pauseOff, batchOn, batchOff, review

    func send() {
        guard NeoPasteState.isAppRunning else {
            // NeoPaste runs it as it starts, the same way as when it is running.
            let defaults = UserDefaults(suiteName: NeoPasteState.group)
            defaults?.set(rawValue, forKey: "pendingCommand")
            defaults?.set(Date(), forKey: "pendingCommandDate")
            NSWorkspace.shared.openApplication(at: Strings.appBundle.bundleURL, configuration: .init())
            return
        }
        // No user info: a sandboxed extension may not send any.
        DistributedNotificationCenter.default().postNotificationName(
            .init("com.Falcon.NeoPaste.command.\(rawValue)"), object: nil, userInfo: nil, deliverImmediately: true)
    }
}

/// The extension shows the app's own translations, so they live in one place.
enum Strings {
    static let appBundle: Bundle = {
        // NeoPaste.app/Contents/PlugIns/NeoPasteWidgets.appex
        let app = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return Bundle(url: app) ?? .main
    }()

    static func text(_ key: String.LocalizationValue) -> String {
        String(localized: key, bundle: appBundle)
    }

    static func resource(_ key: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(key, bundle: .atURL(appBundle.bundleURL))
    }
}

/// NeoPaste's teal.
extension Color {
    static let neoPaste = Color(red: 0.05, green: 0.70, blue: 0.78)
}

// MARK: - Actions

struct SaveClipboardAction: AppIntent {
    static var title: LocalizedStringResource = "Save Clipboard"
    static var isDiscoverable = false

    func perform() async throws -> some IntentResult {
        Command.save.send()
        return .result()
    }
}

struct ReviewClipboardAction: AppIntent {
    static var title: LocalizedStringResource = "Review and Edit"
    static var isDiscoverable = false

    func perform() async throws -> some IntentResult {
        Command.review.send()
        return .result()
    }
}

struct SetPausedAction: SetValueIntent {
    static var title: LocalizedStringResource = "Pause NeoPaste"
    static var isDiscoverable = false

    @Parameter(title: "Paused")
    var value: Bool

    init() {}

    init(_ value: Bool) {
        self.value = value
    }

    func perform() async throws -> some IntentResult {
        NeoPasteState.expect(value, forKey: "paused")
        (value ? Command.pauseOn : .pauseOff).send()
        return .result()
    }
}

struct SetBatchAction: SetValueIntent {
    static var title: LocalizedStringResource = "Batch Mode"
    static var isDiscoverable = false

    @Parameter(title: "On")
    var value: Bool

    init() {}

    init(_ value: Bool) {
        self.value = value
    }

    func perform() async throws -> some IntentResult {
        NeoPasteState.expect(value, forKey: "batch")
        (value ? Command.batchOn : .batchOff).send()
        return .result()
    }
}
