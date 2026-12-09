//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit

/// Compares dotted version strings such as "1.4" and "v1.10.2".
enum Version {
    static func parts(_ string: String) -> [Int] {
        var value = string.trimmingCharacters(in: .whitespaces)
        if value.hasPrefix("v") || value.hasPrefix("V") { value.removeFirst() }
        return value.split(separator: ".").map { Int($0.prefix { $0.isNumber }) ?? 0 }
    }

    static func isNewer(_ candidate: String, than current: String) -> Bool {
        let a = parts(candidate), b = parts(current)
        for index in 0..<max(a.count, b.count) {
            let left = index < a.count ? a[index] : 0
            let right = index < b.count ? b[index] : 0
            if left != right { return left > right }
        }
        return false
    }

    /// How far behind `latest` the running `current` version is, from 0 (same or newer) to 1.
    /// A major version counts most, then minor versions, then patches.
    static func staleness(of current: String, behind latest: String) -> Double {
        guard isNewer(latest, than: current) else { return 0 }
        let a = parts(latest), b = parts(current)
        func part(_ list: [Int], _ index: Int) -> Int { index < list.count ? list[index] : 0 }
        if part(a, 0) > part(b, 0) { return 1 }
        let minors = part(a, 1) - part(b, 1)
        let patches = minors > 0 ? part(a, 2) : part(a, 2) - part(b, 2)
        let steps = Double(max(0, minors) * 3 + max(0, patches))
        return min(1, 0.2 + steps * 0.1)
    }
}

#if !APPSTORE
import AppKit
import CryptoKit
import Security

struct ReleaseInfo: Equatable {
    let version: String
    let notes: String
    let page: URL
    let dmg: URL?
    let checksum: URL?
}

/// Checks GitHub Releases for a newer version and installs it after verifying it.
/// The Mac App Store build does not contain this file's logic; the store updates it.
@MainActor
final class Updater: ObservableObject {
    static let shared = Updater()

    enum State: Equatable {
        case idle
        case checking
        case upToDate
        case available(ReleaseInfo)
        case downloading(ReleaseInfo)
        case failed(String)
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var lastChecked: Date? =
        UserDefaults.standard.object(forKey: Keys.lastUpdateCheck) as? Date

    var available: ReleaseInfo? {
        switch state {
        case .available(let release), .downloading(let release): return release
        default: return nil
        }
    }

    /// Checks about once an hour, and only if the user left automatic checks on.
    /// Called at launch, on a timer and when the Mac wakes.
    func checkIfDue() {
        guard UserDefaults.standard.bool(forKey: Keys.autoCheckUpdates) else { return }
        // A fresh launch knows nothing yet, so it always asks once, however recent the last check was.
        if state != .idle, let last = lastChecked, Date().timeIntervalSince(last) < Self.checkInterval {
            // Already known: remind once a day until it is installed.
            if available != nil { announce() }
            return
        }
        Task { await check() }
    }

    /// A little under the hourly timer, so each tick checks. GitHub allows 60 such requests an hour.
    static let checkInterval: TimeInterval = 50 * 60

    func check() async {
        if case .downloading = state { return }
        state = .checking
        do {
            var request = URLRequest(url: URL(string: "https://api.github.com/repos/\(AppInfo.repo)/releases/latest")!)
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            request.timeoutInterval = 15
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }
            let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
            lastChecked = Date()
            UserDefaults.standard.set(lastChecked, forKey: Keys.lastUpdateCheck)
            guard Version.isNewer(release.tag_name, than: AppInfo.version) else {
                state = .upToDate
                return
            }
            let dmg = release.assets.first { $0.name.lowercased().hasSuffix(".dmg") }
            let sum = release.assets.first { $0.name.lowercased().hasSuffix(".dmg.sha256") }
            state = .available(ReleaseInfo(
                version: release.tag_name.trimmingCharacters(in: CharacterSet(charactersIn: "vV")),
                notes: release.body ?? "",
                page: URL(string: release.html_url) ?? AppInfo.repoURL,
                dmg: dmg.flatMap { URL(string: $0.browser_download_url) },
                checksum: sum.flatMap { URL(string: $0.browser_download_url) }))
            announce()
        } catch {
            state = .failed(String(localized: "Couldn’t check for updates. Check your connection and try again."))
        }
    }

    /// Opens the Software Update window by itself: NeoPaste lives in the menu bar, so a banner or a
    /// menu item is easy to miss. It happens when a version is first found, then at most once a day
    /// until it is installed or skipped. While a panel or alert is open, only the banner is shown.
    private func announce() {
        guard let release = available else { return }
        let defaults = UserDefaults.standard
        if defaults.string(forKey: Keys.skippedUpdate) == release.version { return }
        if defaults.string(forKey: Keys.announcedUpdate) == release.version,
           let last = defaults.object(forKey: Keys.announcedUpdateAt) as? Date,
           Date().timeIntervalSince(last) < 22 * 3600 { return }
        defaults.set(release.version, forKey: Keys.announcedUpdate)
        defaults.set(Date(), forKey: Keys.announcedUpdateAt)
        if NSApp.modalWindow != nil {
            HUD.shared.update(version: release.version, highlights: Self.highlights(of: release.notes)) {
                Windows.showWhatsNew()
            }
        } else {
            Windows.showWhatsNew(inFront: true)
        }
    }

    /// No more reminders for this version. The menu still offers it, and a newer one is announced again.
    func skip(_ release: ReleaseInfo) {
        UserDefaults.standard.set(release.version, forKey: Keys.skippedUpdate)
    }

    /// The first change in the release notes, short enough for the banner, and how many more there are.
    static func highlights(of notes: String) -> String {
        let items = notes.components(separatedBy: .newlines)
            .prefix { $0.trimmingCharacters(in: .whitespaces) != "---" }
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.hasPrefix("- ") || $0.hasPrefix("* ") }
        guard let first = items.first else { return "" }
        var text = String(first.dropFirst(2)).replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "`", with: "")
        if let stop = text.firstIndex(where: { ".:,;(".contains($0) }) { text = String(text[..<stop]) }
        text = text.trimmingCharacters(in: .whitespaces)
        if text.count > 36 { text = String(text.prefix(35)).trimmingCharacters(in: .whitespaces) + "…" }
        let more = items.count - 1
        return more > 0 ? String(localized: "\(text) and \(more) more") : text
    }

    /// Downloads the update, verifies it, swaps the app and relaunches.
    /// If anything cannot be verified, nothing is replaced and the release page opens instead.
    func install(_ release: ReleaseInfo) async {
        guard let dmgURL = release.dmg else {
            NSWorkspace.shared.open(release.page)
            return
        }
        state = .downloading(release)
        do {
            let (downloaded, _) = try await URLSession.shared.download(from: dmgURL)
            let dmg = FileManager.default.temporaryDirectory.appendingPathComponent("NeoPaste-\(release.version).dmg")
            try? FileManager.default.removeItem(at: dmg)
            try FileManager.default.moveItem(at: downloaded, to: dmg)

            if let checksumURL = release.checksum {
                let (sumData, _) = try await URLSession.shared.data(from: checksumURL)
                let expected = String(decoding: sumData, as: UTF8.self)
                    .split(whereSeparator: { $0 == " " || $0.isNewline }).first.map(String.init)?.lowercased()
                let actual = try Self.sha256(of: dmg)
                guard expected == actual else { throw UpdateError.checksumMismatch }
            }
            try await Task.detached(priority: .userInitiated) {
                try Self.installFromDiskImage(dmg)
            }.value
            NSApp.terminate(nil)
        } catch UpdateError.manualInstallNeeded {
            state = .available(release)
            NSWorkspace.shared.open(release.page)
        } catch {
            state = .failed((error as? UpdateError)?.message
                            ?? String(localized: "The update couldn’t be downloaded. Try again, or get it from the release page."))
        }
    }

    // MARK: Internals

    private struct GitHubRelease: Decodable {
        struct Asset: Decodable {
            let name: String
            let browser_download_url: String
        }
        let tag_name: String
        let body: String?
        let html_url: String
        let assets: [Asset]
    }

    enum UpdateError: Error {
        case checksumMismatch, badSignature, manualInstallNeeded, mountFailed

        var message: String? {
            switch self {
            case .checksumMismatch: return String(localized: "The download didn’t match its checksum, so it was not installed.")
            case .badSignature: return String(localized: "The download isn’t signed by NeoPaste’s developer, so it was not installed.")
            case .mountFailed: return String(localized: "The update couldn’t be opened. Get it from the release page instead.")
            case .manualInstallNeeded: return nil
            }
        }
    }

    nonisolated static func sha256(of url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// The Team ID this running copy was signed with, or nil for unsigned development builds.
    nonisolated static func ownTeamID() -> String? {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(Bundle.main.bundleURL as CFURL, [], &code) == errSecSuccess,
              let code else { return nil }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let dictionary = info as? [String: Any] else { return nil }
        return dictionary[kSecCodeInfoTeamIdentifier as String] as? String
    }

    nonisolated static func isSigned(_ app: URL, byTeam team: String) -> Bool {
        guard team.allSatisfy({ $0.isLetter || $0.isNumber }) else { return false }
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code else { return false }
        var requirement: SecRequirement?
        let text = "anchor apple generic and certificate leaf[subject.OU] = \"\(team)\""
        guard SecRequirementCreateWithString(text as CFString, [], &requirement) == errSecSuccess,
              let requirement else { return false }
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate)
        return SecStaticCodeCheckValidity(code, flags, requirement) == errSecSuccess
    }

    private nonisolated static func run(_ tool: String, _ arguments: [String]) throws -> Int32 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        return process.terminationStatus
    }

    private nonisolated static func installFromDiskImage(_ dmg: URL) throws {
        let fm = FileManager.default
        let current = Bundle.main.bundleURL
        let parent = current.deletingLastPathComponent()
        // Without a Team ID to compare against (development build) or a writable location,
        // leave the installed copy alone and let the user install by hand.
        guard let team = ownTeamID(), current.pathExtension == "app",
              fm.isWritableFile(atPath: parent.path) else { throw UpdateError.manualInstallNeeded }

        let mount = fm.temporaryDirectory.appendingPathComponent("NeoPasteUpdate-\(UUID().uuidString)")
        try fm.createDirectory(at: mount, withIntermediateDirectories: true)
        guard try run("/usr/bin/hdiutil", ["attach", dmg.path, "-nobrowse", "-readonly", "-noautoopen",
                                           "-mountpoint", mount.path]) == 0 else {
            throw UpdateError.mountFailed
        }
        defer { _ = try? run("/usr/bin/hdiutil", ["detach", mount.path, "-force"]) }

        let source = mount.appendingPathComponent("NeoPaste.app")
        guard fm.fileExists(atPath: source.path) else { throw UpdateError.mountFailed }
        guard isSigned(source, byTeam: team) else { throw UpdateError.badSignature }

        let staged = parent.appendingPathComponent(".NeoPaste-update-\(UUID().uuidString).app")
        try fm.copyItem(at: source, to: staged)
        guard isSigned(staged, byTeam: team) else {
            try? fm.removeItem(at: staged)
            throw UpdateError.badSignature
        }

        // Swap after this process exits. Paths are passed as arguments, never pasted into the script.
        let script = """
        while /bin/kill -0 "$1" 2>/dev/null; do /bin/sleep 0.2; done
        /bin/rm -rf "$2.previous"
        /bin/mv "$2" "$2.previous" && /bin/mv "$3" "$2" && /bin/rm -rf "$2.previous"
        /usr/bin/open "$2"
        """
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", script, "sh", String(ProcessInfo.processInfo.processIdentifier),
                             current.path, staged.path]
        try process.run()
    }
}
#endif
