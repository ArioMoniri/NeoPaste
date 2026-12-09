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
    case noTextFile
    case nothingToReplace
    case cantAppend(String)
    case cantReplace(String)
    case fileFailed(String)
    case cantReview

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .emptyClipboard: return "The clipboard is empty. Copy something first."
        case .wrongFormat(let format): return "The clipboard content can’t be saved as \(format)."
        case .saveFailed: return "NeoPaste couldn’t save the clipboard. Check the save folder in Settings."
        case .unreadable: return "That file is not text, an image or a PDF, so it can’t be put on the clipboard."
        case .noTextFile: return "There is no text file to add to yet. Save some text first."
        case .nothingToReplace: return "Nothing to replace yet. Save something first."
        case .cantAppend(let name): return "The clipboard content can’t be added to \(name)."
        case .cantReplace(let name): return "The clipboard content doesn’t fit \(name), so it was not replaced."
        case .fileFailed(let name): return "NeoPaste couldn’t change \(name). It may have been moved or locked."
        case .cantReview: return "Review and Edit can’t open what is on the clipboard. Copy text, an image or files."
        }
    }
}

/// The formats offered in the Format menu of Save Clipboard as a File: every format NeoPaste can save,
/// taken from SmartFormat so the menu grows with it. Whether one fits is checked when the action runs.
struct SaveFormatOptions: DynamicOptionsProvider {
    func results() async throws -> [String] {
        SmartFormat.allFormats
    }
}

struct SaveClipboardIntent: AppIntent {
    static var title: LocalizedStringResource = "Save Clipboard as a File"
    static var description = IntentDescription(
        "Saves what is on the clipboard as a file in NeoPaste’s save folder and returns the file.")
    static var openAppWhenRun = false

    @Parameter(title: "Format",
               description: "Leave empty for the usual format. The action fails when the format doesn’t fit what is on the clipboard.",
               optionsProvider: SaveFormatOptions())
    var format: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Save the clipboard as \(\.$format)")
    }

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

    static var parameterSummary: some ParameterSummary {
        Summary("Set Batch Mode to \(\.$on)") {
            \.$oneDocument
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        SaveCoordinator.shared.setBatch(on, into: oneDocument.map { $0 ? .document : .files })
        return .result()
    }
}

struct PauseIntent: AppIntent {
    static var title: LocalizedStringResource = "Pause or Resume NeoPaste"
    static var description = IntentDescription(
        "Pauses or resumes Recent Copies and Batch Mode. While paused, NeoPaste keeps nothing you copy.")
    static var openAppWhenRun = false

    @Parameter(title: "Paused", default: true, displayName: Bool.IntentDisplayName(true: "Pause", false: "Resume"))
    var on: Bool

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$on) NeoPaste")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        ClipboardMonitor.shared.paused = on
        return .result()
    }
}

struct AppendClipboardIntent: AppIntent {
    static var title: LocalizedStringResource = "Add Clipboard to Last Text File"
    static var description = IntentDescription(
        "Adds the clipboard to the end of the last text file NeoPaste saved or added to.")
    static var openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult {
        // Read the clipboard here: NeoPaste's own copy of it only catches up on its next check,
        // and a "Copy to Clipboard" step may have run a moment ago.
        let content = ClipboardMonitor.read(.general)
        guard !content.isEmpty else { throw IntentFailure.emptyClipboard }
        let coordinator = SaveCoordinator.shared
        guard let url = coordinator.lastTextFile else { throw IntentFailure.noTextFile }
        guard FileSaver.canAppend(content, to: url) else { throw IntentFailure.cantAppend(url.lastPathComponent) }
        guard coordinator.appendToLastTextFile(content) else { throw IntentFailure.fileFailed(url.lastPathComponent) }
        return .result()
    }
}

struct ReplaceLastSaveIntent: AppIntent {
    static var title: LocalizedStringResource = "Replace Last Saved File"
    static var description = IntentDescription(
        "Replaces the last file NeoPaste saved with the clipboard. The old version goes to the Trash.")
    static var openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult {
        let content = ClipboardMonitor.read(.general)
        guard !content.isEmpty else { throw IntentFailure.emptyClipboard }
        let coordinator = SaveCoordinator.shared
        guard let url = coordinator.lastSave else { throw IntentFailure.nothingToReplace }
        guard SaveCoordinator.replacementFormat(for: url, content: content) != nil else {
            throw IntentFailure.cantReplace(url.lastPathComponent)
        }
        guard coordinator.replaceLastSave(with: content) else { throw IntentFailure.fileFailed(url.lastPathComponent) }
        return .result()
    }
}

struct ReviewClipboardIntent: AppIntent {
    static var title: LocalizedStringResource = "Review and Edit Clipboard"
    static var description = IntentDescription(
        "Opens the clipboard in NeoPaste’s Review and Edit window before saving.")
    // NeoPaste is already running in the menu bar and actions run inside it. Opening the app would send a
    // reopen event, which shows Settings; the Review and Edit window brings NeoPaste forward by itself.
    static var openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult {
        let content = ClipboardMonitor.read(.general)
        guard !content.isEmpty else { throw IntentFailure.emptyClipboard }
        guard ReviewWindowController.canReview(content) else { throw IntentFailure.cantReview }
        SaveCoordinator.shared.review(content)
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
        // No "Resume" phrase: a phrase can't set Paused, so it would pause too.
        AppShortcut(intent: PauseIntent(),
                    phrases: ["Pause \(.applicationName)"])
        AppShortcut(intent: AppendClipboardIntent(),
                    phrases: ["Add the clipboard to my last file with \(.applicationName)"])
        AppShortcut(intent: ReplaceLastSaveIntent(),
                    phrases: ["Replace my last save with \(.applicationName)"])
        AppShortcut(intent: ReviewClipboardIntent(),
                    phrases: ["Review the clipboard in \(.applicationName)"])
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
