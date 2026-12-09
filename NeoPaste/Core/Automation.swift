//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppIntents
import AppKit
import UniformTypeIdentifiers

// MARK: - Shortcuts actions

/// What an action reports when it cannot do its job; Shortcuts shows the text to the user.
enum IntentFailure: Error, CustomLocalizedStringResourceConvertible {
    case emptyClipboard
    case wrongFormat(String)
    case saveFailed
    case unreadable

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .emptyClipboard: return "The clipboard is empty. Copy something first."
        case .wrongFormat(let format): return "The clipboard content can’t be saved as \(format)."
        case .saveFailed: return "NeoPaste couldn’t save the clipboard. Check the save folder in Settings."
        case .unreadable: return "That file is not text, an image or a PDF, so it can’t be put on the clipboard."
        }
    }
}

struct SaveClipboardIntent: AppIntent {
    static var title: LocalizedStringResource = "Save Clipboard as a File"
    static var description = IntentDescription(
        "Saves what is on the clipboard as a file in NeoPaste’s save folder and returns the file.")
    static var openAppWhenRun = false

    @Parameter(title: "Format",
               description: "For example png, jpg, pdf, txt or md. Leave empty for the usual format.")
    var format: String?

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        let content = ClipboardMonitor.read(.general)
        guard !content.isEmpty else { throw IntentFailure.emptyClipboard }
        var chosen = SmartFormat.defaultFormat(for: content)
        if let format = format?.trimmingCharacters(in: .whitespaces).lowercased(), !format.isEmpty {
            chosen = format == "jpeg" ? "jpg" : format
            guard SmartFormat.formats(for: content).contains(chosen) else {
                throw IntentFailure.wrongFormat(chosen.uppercased())
            }
        }
        guard let url = SaveCoordinator.shared.saveDirectly(content, format: chosen) else {
            throw IntentFailure.saveFailed
        }
        return .result(value: IntentFile(fileURL: url))
    }
}

struct CopyFileContentsIntent: AppIntent {
    static var title: LocalizedStringResource = "Copy a File’s Contents"
    static var description = IntentDescription(
        "Puts the text, image or PDF inside a file on the clipboard, as if you had copied it.")
    static var openAppWhenRun = false

    @Parameter(title: "File")
    var file: IntentFile

    @MainActor
    func perform() async throws -> some IntentResult {
        // Shortcuts hands over the bytes; write them out so the type can be read from the name.
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("neopaste-intent-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent(FileNamer.sanitize(file.filename))
        try file.data.write(to: url)
        guard let content = try? FileReader.content(of: url) else { throw IntentFailure.unreadable }
        ClipboardMonitor.shared.place(content)
        return .result()
    }
}

struct SetBatchModeIntent: AppIntent {
    static var title: LocalizedStringResource = "Set Batch Mode"
    static var description = IntentDescription(
        "Turns Batch Mode on or off. While it is on, NeoPaste saves everything you copy.")
    static var openAppWhenRun = false

    @Parameter(title: "On", default: true)
    var on: Bool

    @Parameter(title: "Into One Document",
               description: "Collect the run in one document instead of a file for each copy. Leave empty to follow Settings.")
    var oneDocument: Bool?

    @MainActor
    func perform() async throws -> some IntentResult {
        SaveCoordinator.shared.setBatch(on, into: oneDocument.map { $0 ? .document : .files })
        return .result()
    }
}

struct NeoPasteShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: SaveClipboardIntent(),
                    phrases: ["Save the clipboard with \(.applicationName)",
                              "Save my clipboard as a file with \(.applicationName)"])
        AppShortcut(intent: SetBatchModeIntent(),
                    phrases: ["Set \(.applicationName) Batch Mode"])
    }
}

// MARK: - Command line

/// The `neopaste` script that ships inside the app, for Terminal and shell scripts.
@MainActor
enum CommandLineTool {
    static var url: URL? { Bundle.main.url(forResource: "neopaste", withExtension: nil) }

    /// The one command that makes `neopaste` available in Terminal.
    static var installCommand: String? {
        url.map { "sudo mkdir -p /usr/local/bin && sudo ln -sf '\($0.path)' /usr/local/bin/neopaste" }
    }

    /// Puts the install command on the clipboard.
    static func copyInstallCommand() {
        guard let command = installCommand else { return }
        ClipboardMonitor.shared.place(.text(command))
        HUD.shared.info(String(localized: "Install command copied"), subtitle: String(localized: "Paste it into Terminal and press Return."),
                        symbol: "terminal")
    }
}

// MARK: - Apps to ignore

@MainActor
enum ExcludedApps {
    static func name(for bundleID: String) -> String {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return bundleID }
        return FileManager.default.displayName(atPath: url.path)
    }

    static func icon(for bundleID: String) -> NSImage {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return NSWorkspace.shared.icon(for: .applicationBundle)
    }

    /// Asks for an app and returns its bundle identifier.
    static func choose() -> String? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        panel.prompt = String(localized: "Ignore This App")
        panel.message = String(localized: "Choose an app, for example a password manager. NeoPaste will not keep what you copy there.")
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        return Bundle(url: url)?.bundleIdentifier
    }
}
