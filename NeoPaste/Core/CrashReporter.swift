//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit

/// The file descriptor the crash handlers write to. Opened at launch, because a signal handler
/// may not allocate or open files.
private var crashLogDescriptor: Int32 = -1

/// Writes a short report when NeoPaste crashes, and offers to send it on the next launch.
/// Reports hold the version, the kind of crash and the call stack: never clipboard content.
@MainActor
enum CrashReporter {
    static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("NeoPaste", isDirectory: true).appendingPathComponent("Crashes", isDirectory: true)
    }

    private static var liveLog: URL { folder.appendingPathComponent("current.log") }

    /// Call first thing at launch.
    static func install() {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // Whatever the last run wrote before dying becomes a report waiting to be sent.
        if let data = try? Data(contentsOf: liveLog), !data.isEmpty {
            let report = header() + String(decoding: data, as: UTF8.self)
            try? Data(report.utf8).write(to: folder.appendingPathComponent("crash-\(stamp()).txt"))
        }
        crashLogDescriptor = open(liveLog.path, O_WRONLY | O_CREAT | O_TRUNC, 0o600)

        // Uncaught Objective-C exceptions would otherwise be logged and ignored, leaving the app
        // in a broken state; crash instead, so it is recorded and the next launch starts clean.
        UserDefaults.standard.register(defaults: ["NSApplicationCrashOnExceptions": true])
        NSSetUncaughtExceptionHandler { exception in
            let text = "Uncaught exception: \(exception.name.rawValue)\n\(exception.reason ?? "")\n"
                + exception.callStackSymbols.joined(separator: "\n") + "\n"
            text.withCString { pointer in _ = write(crashLogDescriptor, pointer, strlen(pointer)) }
        }
        for signal in [SIGABRT, SIGSEGV, SIGBUS, SIGILL, SIGFPE, SIGTRAP] {
            Darwin.signal(signal, crashSignalHandler)
        }
    }

    /// Reports not yet sent or dismissed, oldest first.
    static func pendingReports() -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.lastPathComponent.hasPrefix("crash-") }.sorted { $0.path < $1.path }
    }

    static func discard(_ reports: [URL]) {
        reports.forEach { try? FileManager.default.removeItem(at: $0) }
    }

    /// After a crash, asks once whether to send what was recorded.
    static func offerToSend() {
        let reports = pendingReports()
        guard !reports.isEmpty else { return }
        let alert = NSAlert()
        alert.messageText = String(localized: "NeoPaste quit unexpectedly")
        alert.informativeText = String(localized: "A crash report was saved. Sending it helps fix the problem. It holds technical details only, never what was on your clipboard.")
        alert.addButton(withTitle: String(localized: "Send Report…"))
        alert.addButton(withTitle: String(localized: "Don’t Send"))
        NSApp.activate(ignoringOtherApps: true)
        let send = alert.runModal() == .alertFirstButtonReturn
        let text = reports.compactMap { try? String(contentsOf: $0, encoding: .utf8) }.joined(separator: "\n\n")
        discard(reports)
        guard send else { return }
        // GitHub issues hold 65,536 characters; keep the start, where the crashed thread is.
        let log = "```\n" + String(text.prefix(15000)) + "\n```"
        Windows.showFeedback(draft: FeedbackDraft(form: "bug_report", title: String(localized: "NeoPaste crashed"),
                                                  values: ["what-happened": String(localized: "NeoPaste quit unexpectedly."),
                                                           "logs": log]))
    }

    private static func header() -> String {
        "\(Feedback.environment)\nRecorded \(Date().formatted(.iso8601))\n\n"
    }

    private static func stamp() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: Date())
    }
}

/// Runs inside a crashing process, so it only makes async-signal-safe calls and uses stack memory.
/// Writes the signal number and the call stack, then lets the crash go on so macOS records it too.
private func crashSignalHandler(_ signal: Int32) {
    let fd = crashLogDescriptor
    if fd >= 0 {
        let prefix: StaticString = "Signal "
        _ = write(fd, prefix.utf8Start, prefix.utf8CodeUnitCount)
        withUnsafeTemporaryAllocation(of: UInt8.self, capacity: 12) { buffer in
            var value = signal
            var end = buffer.count - 1
            buffer[end] = 10 // newline
            repeat {
                end -= 1
                buffer[end] = UInt8(48 + value % 10)
                value /= 10
            } while value > 0 && end > 0
            _ = write(fd, buffer.baseAddress! + end, buffer.count - end)
        }
        withUnsafeTemporaryAllocation(of: UnsafeMutableRawPointer?.self, capacity: 64) { frames in
            let count = backtrace(frames.baseAddress, 64)
            backtrace_symbols_fd(frames.baseAddress, count, fd)
        }
    }
    Darwin.signal(signal, SIG_DFL)
    raise(signal)
}
