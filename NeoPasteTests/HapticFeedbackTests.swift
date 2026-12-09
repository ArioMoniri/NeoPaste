//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import XCTest
@testable import NeoPaste

/// Notes each pattern instead of playing it, since a test Mac may have no Force Touch trackpad.
private final class RecordingPerformer: NSObject, NSHapticFeedbackPerformer {
    private(set) var patterns: [NSHapticFeedbackManager.FeedbackPattern] = []

    func perform(_ pattern: NSHapticFeedbackManager.FeedbackPattern,
                 performanceTime: NSHapticFeedbackManager.PerformanceTime) {
        patterns.append(pattern)
    }
}

@MainActor
final class HapticFeedbackTests: XCTestCase {
    private var recorder: RecordingPerformer!
    private var originalPerformer: NSHapticFeedbackPerformer!
    private var originalHaptics: Any?
    private var originalSound: Any?

    override func setUp() async throws {
        try await super.setUp()
        let defaults = UserDefaults.standard
        originalHaptics = defaults.object(forKey: Keys.hapticFeedback)
        originalSound = defaults.object(forKey: Keys.playSound)
        defaults.set(false, forKey: Keys.playSound)
        originalPerformer = Cue.performer
        recorder = RecordingPerformer()
        Cue.performer = recorder
    }

    override func tearDown() async throws {
        Cue.performer = originalPerformer
        let defaults = UserDefaults.standard
        if let originalHaptics { defaults.set(originalHaptics, forKey: Keys.hapticFeedback) } else {
            defaults.removeObject(forKey: Keys.hapticFeedback)
        }
        if let originalSound { defaults.set(originalSound, forKey: Keys.playSound) } else {
            defaults.removeObject(forKey: Keys.playSound)
        }
        try await super.tearDown()
    }

    private func setHaptics(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: Keys.hapticFeedback)
    }

    func testOffGivesNoTaps() async throws {
        setHaptics(false)
        Cue.saved()
        Cue.saved(batch: true)
        Cue.failed()
        try await Task.sleep(nanoseconds: 250_000_000)
        XCTAssertEqual(recorder.patterns, [])
    }

    func testSaveTapsLevelChange() {
        setHaptics(true)
        Cue.saved()
        XCTAssertEqual(recorder.patterns, [.levelChange])
    }

    func testBatchSaveTapsAlignment() {
        setHaptics(true)
        Cue.saved(batch: true)
        XCTAssertEqual(recorder.patterns, [.alignment])
    }

    func testFailureTapsTwice() async throws {
        setHaptics(true)
        Cue.failed()
        XCTAssertEqual(recorder.patterns, [.generic])
        try await Task.sleep(nanoseconds: 250_000_000)
        XCTAssertEqual(recorder.patterns, [.generic, .generic])
    }

    func testErrorHUDTapsTwice() async throws {
        setHaptics(true)
        HUD.shared.error("Test failure")
        XCTAssertEqual(recorder.patterns, [.generic])
        try await Task.sleep(nanoseconds: 250_000_000)
        XCTAssertEqual(recorder.patterns, [.generic, .generic])
    }

    func testTurningOffBetweenTapsStopsTheSecond() async throws {
        setHaptics(true)
        Cue.failed()
        setHaptics(false)
        try await Task.sleep(nanoseconds: 250_000_000)
        XCTAssertEqual(recorder.patterns, [.generic])
    }

    func testDefaultIsOff() {
        UserDefaults.standard.removeObject(forKey: Keys.hapticFeedback)
        XCTAssertFalse(Prefs.hapticFeedback)
    }
}
