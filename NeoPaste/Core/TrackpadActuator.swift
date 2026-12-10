//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

#if !APPSTORE
import AppKit
import IOKit

/// Taps the trackpad directly. NSHapticFeedbackManager taps only while a finger rests on the trackpad,
/// so a save from a keyboard shortcut was never felt. The trackpad's own actuator taps either way.
/// It is reached through MultitouchSupport, which has no public header: if a macOS release changes it,
/// this falls back to NSHapticFeedbackManager. The App Store build uses that only.
final class TrackpadActuator: NSObject, NSHapticFeedbackPerformer {
    static let shared = TrackpadActuator()

    private typealias CreateFromDeviceID = @convention(c) (UInt64) -> OpaquePointer?
    private typealias Open = @convention(c) (OpaquePointer) -> Int32
    private typealias Actuate = @convention(c) (OpaquePointer, Int32, UInt32, Float, Float) -> Int32

    private let fallback = NSHapticFeedbackManager.defaultPerformer
    private var actuator: OpaquePointer?
    private var open: Open?
    private var actuate: Actuate?

    private override init() {
        super.init()
        guard let library = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_LAZY),
              let create = dlsym(library, "MTActuatorCreateFromDeviceID"),
              let open = dlsym(library, "MTActuatorOpen"),
              let actuate = dlsym(library, "MTActuatorActuate"),
              let deviceID = Self.trackpadID(),
              let actuator = unsafeBitCast(create, to: CreateFromDeviceID.self)(deviceID) else { return }
        self.open = unsafeBitCast(open, to: Open.self)
        self.actuate = unsafeBitCast(actuate, to: Actuate.self)
        guard self.open?(actuator) == 0 else { return }
        self.actuator = actuator
    }

    func perform(_ pattern: NSHapticFeedbackManager.FeedbackPattern,
                 performanceTime: NSHapticFeedbackManager.PerformanceTime) {
        guard let actuator, let actuate else {
            fallback.perform(pattern, performanceTime: performanceTime)
            return
        }
        // The waveforms MultitouchSupport ships: 6 is a firm click, 3 a light one, 1 the lightest.
        let waveform: Int32 = switch pattern {
        case .levelChange: 6
        case .alignment: 1
        default: 3
        }
        if actuate(actuator, waveform, 0, 0, 2) != 0 {
            // The trackpad went away and came back, as after sleep: open it again once.
            _ = open?(actuator)
            if actuate(actuator, waveform, 0, 0, 2) != 0 {
                fallback.perform(pattern, performanceTime: performanceTime)
            }
        }
    }

    /// The built-in trackpad, or else a Magic Trackpad, that can tap.
    private static func trackpadID() -> UInt64? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("AppleMultitouchDevice"), &iterator) == KERN_SUCCESS
        else { return nil }
        defer { IOObjectRelease(iterator) }
        var external: UInt64?
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            func property(_ key: String) -> Any? {
                IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
            }
            guard property("ActuationSupported") as? Bool == true,
                  let id = (property("Multitouch ID") as? NSNumber)?.uint64Value else { continue }
            if property("MT Built-In") as? Bool == true { return id }
            external = external ?? id
        }
        return external
    }
}
#endif
