//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import Testing
@testable import NeoPaste

/// Notes each pattern instead of playing it, since a test Mac may have no Force Touch trackpad.
private final class RecordingPerformer: NSObject, NSHapticFeedbackPerformer {
    private(set) var patterns: [NSHapticFeedbackManager.FeedbackPattern] = []

    func perform(_ pattern: NSHapticFeedbackManager.FeedbackPattern,
                 performanceTime: NSHapticFeedbackManager.PerformanceTime) {
        patterns.append(pattern)
    }

    func reset() { patterns = [] }
}

/// Serialized: every test swaps the shared performer and the haptics setting.
@MainActor
@Suite(.serialized)
struct HapticFeedbackTests {
    /// Runs `body` with a recorder in place of the real performer, the sound off and haptics set to `haptics`,
    /// then puts all three back as they were.
    private func withRecorder(haptics: Bool, _ body: (RecordingPerformer) async throws -> Void) async rethrows {
        let defaults = UserDefaults.standard
        let originalHaptics = defaults.object(forKey: Keys.hapticFeedback)
        let originalSound = defaults.object(forKey: Keys.playSound)
        let originalPerformer = Cue.performer
        let recorder = RecordingPerformer()
        defaults.set(false, forKey: Keys.playSound)
        defaults.set(haptics, forKey: Keys.hapticFeedback)
        Cue.performer = recorder
        defer {
            Cue.performer = originalPerformer
            if let originalHaptics { defaults.set(originalHaptics, forKey: Keys.hapticFeedback) } else {
                defaults.removeObject(forKey: Keys.hapticFeedback)
            }
            if let originalSound { defaults.set(originalSound, forKey: Keys.playSound) } else {
                defaults.removeObject(forKey: Keys.playSound)
            }
        }
        try await body(recorder)
    }

    private func setHaptics(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: Keys.hapticFeedback)
    }

    @Test func offGivesNoTaps() async throws {
        try await withRecorder(haptics: false) { recorder in
            Cue.saved()
            Cue.saved(batch: true)
            Cue.failed()
            try await Task.sleep(nanoseconds: 250_000_000)
            #expect(recorder.patterns == [])
        }
    }

    @Test func saveTapsLevelChange() async {
        await withRecorder(haptics: true) { recorder in
            Cue.saved()
            #expect(recorder.patterns == [.levelChange])
        }
    }

    @Test func batchSaveTapsGeneric() async {
        await withRecorder(haptics: true) { recorder in
            Cue.saved(batch: true)
            #expect(recorder.patterns == [.generic])
        }
    }

    @Test func failureTapsTwice() async throws {
        try await withRecorder(haptics: true) { recorder in
            Cue.failed()
            #expect(recorder.patterns == [.generic])
            try await Task.sleep(nanoseconds: 250_000_000)
            #expect(recorder.patterns == [.generic, .generic])
        }
    }

    @Test func errorHUDTapsTwice() async throws {
        try await withRecorder(haptics: true) { recorder in
            HUD.shared.error("Test failure")
            #expect(recorder.patterns == [.generic])
            try await Task.sleep(nanoseconds: 250_000_000)
            #expect(recorder.patterns == [.generic, .generic])
        }
    }

    @Test func turningOffBetweenTapsStopsTheSecond() async throws {
        try await withRecorder(haptics: true) { recorder in
            Cue.failed()
            setHaptics(false)
            try await Task.sleep(nanoseconds: 250_000_000)
            #expect(recorder.patterns == [.generic])
        }
    }

    /// Only the user turning the toggle on gets a preview tap: a value arriving from iCloud sync or
    /// written elsewhere must not tap. This catches a stray tap only while the Settings view is alive in
    /// the test host, which isn't always the case, so a pass here is a smoke check rather than proof.
    @Test func turningOnOutsideSettingsDoesNotTap() async throws {
        try await withRecorder(haptics: false) { recorder in
            HUD.shared.error("Test failure")
            try await Task.sleep(nanoseconds: 250_000_000)
            recorder.reset()
            setHaptics(true)
            try await Task.sleep(nanoseconds: 300_000_000)
            setHaptics(false)
            try await Task.sleep(nanoseconds: 100_000_000)
            setHaptics(true)
            try await Task.sleep(nanoseconds: 300_000_000)
            #expect(recorder.patterns == [])
        }
    }

    /// "Your save folder isn't available" warns about a save that still went through, so it doesn't tap.
    @Test func warningDoesNotTap() async throws {
        try await withRecorder(haptics: true) { recorder in
            HUD.shared.error("Test warning", failed: false)
            try await Task.sleep(nanoseconds: 250_000_000)
            #expect(recorder.patterns == [])
        }
    }

    @Test func defaultIsOff() async {
        await withRecorder(haptics: false) { _ in
            UserDefaults.standard.removeObject(forKey: Keys.hapticFeedback)
            #expect(!Prefs.hapticFeedback)
        }
    }
}
