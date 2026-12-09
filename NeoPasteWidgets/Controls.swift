//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppIntents
import SwiftUI
import WidgetKit

// Buttons for Control Center and the menu bar, from macOS 26.

@available(macOS 26.0, *)
struct SaveClipboardControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.Falcon.NeoPaste.save") {
            ControlWidgetButton(action: SaveClipboardAction()) {
                Label(Strings.text("Save Clipboard"), systemImage: "square.and.arrow.down")
            }
        }
        .displayName(Strings.resource("Save Clipboard"))
        .description(Strings.resource("Saves what is on the clipboard as a file."))
    }
}

@available(macOS 26.0, *)
struct ReviewClipboardControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.Falcon.NeoPaste.review") {
            ControlWidgetButton(action: ReviewClipboardAction()) {
                Label(Strings.text("Review and Edit"), systemImage: "square.and.pencil")
            }
        }
        .displayName(Strings.resource("Review and Edit"))
        .description(Strings.resource("Opens the clipboard in Review and Edit before saving."))
    }
}

@available(macOS 26.0, *)
struct PausedValue: ControlValueProvider {
    var previewValue: Bool { false }

    func currentValue() async throws -> Bool {
        NeoPasteState.read().paused
    }
}

@available(macOS 26.0, *)
struct PauseControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.Falcon.NeoPaste.pause", provider: PausedValue()) { paused in
            ControlWidgetToggle(Strings.text("Pause NeoPaste"), isOn: paused, action: SetPausedAction()) { on in
                Label(on ? Strings.text("Paused") : Strings.text("Running"), systemImage: on ? "pause.circle.fill" : "pause.circle")
            }
            .tint(.orange)
        }
        .displayName(Strings.resource("Pause NeoPaste"))
        .description(Strings.resource("While paused, NeoPaste keeps nothing you copy."))
    }
}

@available(macOS 26.0, *)
struct BatchValue: ControlValueProvider {
    var previewValue: Bool { false }

    func currentValue() async throws -> Bool {
        NeoPasteState.read().batch
    }
}

@available(macOS 26.0, *)
struct BatchControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.Falcon.NeoPaste.batch", provider: BatchValue()) { on in
            ControlWidgetToggle(Strings.text("Batch Mode"), isOn: on, action: SetBatchAction()) { on in
                Label(on ? Strings.text("On") : Strings.text("Off"),
                      systemImage: on ? "square.stack.3d.down.right.fill" : "square.stack.3d.down.right")
            }
            .tint(.neoPaste)
        }
        .displayName(Strings.resource("Batch Mode"))
        .description(Strings.resource("While on, NeoPaste saves everything you copy."))
    }
}
