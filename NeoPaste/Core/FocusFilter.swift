//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppIntents

/// The NeoPaste filter in System Settings → Focus: pauses NeoPaste while a Focus is on.
struct NeoPasteFocusFilter: SetFocusFilterIntent {
    static var title: LocalizedStringResource = "NeoPaste"
    static var description = IntentDescription("Pause NeoPaste while this Focus is on.")

    @Parameter(title: "Pause NeoPaste", default: false)
    var pause: Bool

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: pause ? "Paused" : "Not paused")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        // When the Focus ends, the system runs this again with the defaults.
        // Only a pause this filter made is undone; a pause or resume by hand takes the pause over
        // (ClipboardMonitor clears the Focus mark then).
        let monitor = ClipboardMonitor.shared
        if pause, !monitor.paused {
            monitor.setPausedForFocus(true)
        } else if !pause, monitor.pausedByFocus {
            monitor.setPausedForFocus(false)
        }
        return .result()
    }

    /// The pause itself is not kept between launches, but the Focus mark is. After a relaunch during a
    /// Focus that paused NeoPaste, pause again, then ask the system whether that Focus is still on.
    @MainActor
    static func restoreAfterLaunch() {
        let monitor = ClipboardMonitor.shared
        guard monitor.pausedByFocus else { return }
        monitor.setPausedForFocus(true)
        Task { @MainActor in
            // When the system can't say, the pause stays until the Focus ends or the user resumes.
            guard let current = try? await NeoPasteFocusFilter.current else { return }
            if !current.pause, monitor.pausedByFocus { monitor.setPausedForFocus(false) }
        }
    }
}
