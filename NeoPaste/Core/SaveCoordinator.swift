//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import UniformTypeIdentifiers

/// The one place that decides how a save happens and what the user is told about it.
@MainActor
final class SaveCoordinator: ObservableObject {
    static let shared = SaveCoordinator()

    enum Source { case shortcut, menu, automation }
    /// A one-off change to how a single save happens, whatever Settings say.
    enum Override { case none, askWhere, review }

    @Published private(set) var recents: [URL] = []
    @Published private(set) var batchActive = false
    @Published private(set) var batchCount = 0
    /// The document this Batch Mode run writes into, once its first copy has arrived.
    @Published private(set) var batchDocumentURL: URL?

    private let monitor = ClipboardMonitor.shared
    private var batchFolder: URL?
    private var batchIdleTask: Task<Void, Never>?
    private var batchStarted = Date()
    private var batchInto = BatchInto.files
    private var batchKind = BatchDocument.Kind.rtfd
    private var batchDocument: BatchDocument?
    private var lastBatchContent: ClipboardContent?
    private static let appendable: Set<String> = ["txt", "md", "csv", "json", "html", "xml", "svg", "py", "js", "swift", "sh", "sql", "css", "c"]

    private init() {
        let paths = UserDefaults.standard.stringArray(forKey: Keys.recentFiles) ?? []
        recents = paths.map { URL(fileURLWithPath: $0) }
        monitor.onNewCopy = { [weak self] content in self?.handleNewCopy(content) }
    }

    // MARK: Saving

    func saveNow(source: Source, format: String? = nil, override: Override = .none, folder: URL? = nil) {
        let content = monitor.content
        guard !content.isEmpty else {
            HUD.shared.info(String(localized: "Clipboard is empty"), subtitle: String(localized: "Copy something first, then save."),
                            symbol: "doc.on.clipboard")
            return
        }
        if let format, !SmartFormat.formats(for: content).contains(format) {
            HUD.shared.error(String(localized: "Can’t save this as \(format.uppercased())"),
                             hint: String(localized: "The clipboard holds \(content.kind.lowercased())."))
            return
        }
        let chosen = format ?? SmartFormat.defaultFormat(for: content)
        // A format picked from the menu is a choice worth remembering; one from a script is not.
        if format != nil, source == .menu { SmartFormat.noteChosen(chosen, for: content) }
        let wantsReview = override == .review || (override == .none && Prefs.reviewBeforeSave && source != .automation)
        if wantsReview, ReviewWindowController.canReview(content) {
            ReviewWindowController.shared.show(content, format: chosen)
            return
        }
        var style: SaveStyle = source == .shortcut ? Prefs.shortcutStyle : (source == .menu ? Prefs.menuStyle : .direct)
        if override == .askWhere { style = .dialog }
        switch style {
        case .direct: saveDirectly(content, format: chosen, folder: folder)
        case .dialog: saveWithPanel(content, format: chosen)
        }
    }

    // MARK: Replacing and reading back

    /// The most recent save, when it still exists.
    var lastSave: URL? {
        recents.first { FileManager.default.fileExists(atPath: $0.path) }
    }

    /// The format to rewrite `url` in with `content`, or nil when the two don't fit together.
    static func replacementFormat(for url: URL, content: ClipboardContent) -> String? {
        var ext = url.pathExtension.lowercased()
        if ext == "jpeg" { ext = "jpg" }
        if case .image = content, ext == "txt" { return nil }
        if case .files = content { return nil }
        return SmartFormat.formats(for: content).contains(ext) ? ext : nil
    }

    /// Writes the clipboard over the last saved file, keeping its name and place.
    func replaceLastSave() {
        let content = monitor.content
        guard !content.isEmpty else {
            HUD.shared.info(String(localized: "Clipboard is empty"), subtitle: String(localized: "Copy something first, then save."),
                            symbol: "doc.on.clipboard")
            return
        }
        guard let url = lastSave else {
            HUD.shared.info(String(localized: "Nothing to replace yet"), subtitle: String(localized: "Save something first."), symbol: "arrow.triangle.2.circlepath")
            return
        }
        guard let format = Self.replacementFormat(for: url, content: content) else {
            HUD.shared.error(String(localized: "Can’t replace \(url.lastPathComponent)"),
                             hint: String(localized: "The clipboard holds \(content.kind.lowercased()), which doesn’t fit that file."))
            return
        }
        do {
            try SaveLocation.withAccess(to: SaveLocation.folder()) {
                _ = try FileSaver.write(content, format: format, to: url)
            }
            remember(url)
            applyAfterSave(url)
            HUD.shared.saved(url, title: String(localized: "Replaced \(url.lastPathComponent)"))
            Sound.saved()
        } catch {
            report(error)
        }
    }

    /// Puts what is inside a file on the clipboard: its text, its image, its PDF.
    func copyContents(of url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            let content = try FileReader.content(of: url)
            monitor.place(content)
            HUD.shared.info(String(localized: "Copied the contents of \(url.lastPathComponent)"),
                            subtitle: content.summary, symbol: "doc.on.clipboard.fill")
        } catch let error as SaveError {
            HUD.shared.error(String(localized: "Can’t copy \(url.lastPathComponent)"), hint: error.errorDescription ?? "")
        } catch {
            HUD.shared.error(String(localized: "Can’t read \(url.lastPathComponent)"), hint: error.localizedDescription)
        }
    }

    /// Asks for a file, then puts its contents on the clipboard.
    func chooseFileToCopy() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.prompt = String(localized: "Copy Contents")
        panel.message = String(localized: "Choose a text file, an image or a PDF. Its contents go on the clipboard.")
        panel.directoryURL = lastSave?.deletingLastPathComponent() ?? SaveLocation.folder()
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        copyContents(of: url)
    }

    func review() {
        let content = monitor.content
        guard ReviewWindowController.canReview(content) else {
            HUD.shared.info(String(localized: "Nothing to review"), subtitle: String(localized: "Copy text or an image first."), symbol: "doc.on.clipboard")
            return
        }
        ReviewWindowController.shared.show(content, format: SmartFormat.defaultFormat(for: content))
    }

    @discardableResult
    func saveDirectly(_ content: ClipboardContent, format: String, name: String? = nil, quiet: Bool = false,
                      folder override: URL? = nil) -> URL? {
        do {
            let folder = override
                ?? FileSaver.destinationFolder(for: content, batchFolder: batchActive ? batchFolder : nil)
            let url: URL
            if let name {
                url = try SaveLocation.withAccess(to: SaveLocation.folder()) {
                    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                    var target = folder.appendingPathComponent(FileNamer.sanitize(name))
                    let ext = FileSaver.fileExtension(for: format, content: content)
                    if !ext.isEmpty { target = target.appendingPathExtension(ext) }
                    return try FileSaver.write(content, format: format, to: FileNamer.unique(target))
                }
            } else {
                url = try FileSaver.save(content, format: format, into: folder, counter: batchCount + 1)
            }
            finish(url, quiet: quiet)
            return url
        } catch {
            report(error)
            return nil
        }
    }

    func saveWithPanel(_ content: ClipboardContent, format: String, suggestedName: String? = nil) {
        let formats = SmartFormat.formats(for: content)
        let panel = NSSavePanel()
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.directoryURL = FileSaver.destinationFolder(for: content)
        panel.nameFieldStringValue = suggestedName ?? FileSaver.suggestedName(for: content, format: format)

        let picker = FormatPicker(formats: formats, selected: format, content: content, panel: panel)
        if formats.count > 1 { panel.accessoryView = picker.view }
        picker.apply()

        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let saved = try FileSaver.write(content, format: picker.selected, to: url)
            if picker.userPicked { SmartFormat.noteChosen(picker.selected, for: content) }
            finish(saved, quiet: false)
        } catch {
            report(error)
        }
    }

    /// Saves every item copied since NeoPaste started (kept in memory only).
    func saveAllHistory() {
        let items = monitor.history
        guard !items.isEmpty else { return }
        var saved: [URL] = []
        for (index, item) in items.reversed().enumerated() {
            do {
                let folder = FileSaver.destinationFolder(for: item.content)
                let url = try FileSaver.save(item.content, format: SmartFormat.defaultFormat(for: item.content),
                                             into: folder, counter: index + 1)
                saved.append(url)
                remember(url)
            } catch {
                continue
            }
        }
        guard let last = saved.last else {
            HUD.shared.error(String(localized: "Couldn’t save the recent copies"), hint: String(localized: "Check the save folder in Settings."))
            return
        }
        HUD.shared.saved(last, title: String(localized: "Saved \(saved.count) recent copies"))
        Notifier.shared.saved(last, title: String(localized: "Saved \(saved.count) recent copies"))
        Sound.saved()
    }

    func appendToLastTextFile() {
        guard let text = monitor.content.plainText else {
            HUD.shared.info(String(localized: "Nothing to append"), subtitle: String(localized: "Copy some text first."), symbol: "text.append")
            return
        }
        guard let url = lastTextFile else {
            HUD.shared.info(String(localized: "No text file yet"), subtitle: String(localized: "Save some text first, then append to it."),
                            symbol: "text.append")
            return
        }
        do {
            try FileSaver.append(text, to: url)
            HUD.shared.saved(url, title: String(localized: "Added to \(url.lastPathComponent)"))
            Sound.saved()
        } catch {
            report(error)
        }
    }

    var lastTextFile: URL? {
        guard let path = UserDefaults.standard.string(forKey: Keys.lastTextFile),
              FileManager.default.fileExists(atPath: path) else { return nil }
        return URL(fileURLWithPath: path)
    }

    func clearRecents() {
        recents = []
        UserDefaults.standard.removeObject(forKey: Keys.recentFiles)
    }

    // MARK: Batch mode

    func toggleBatch() { setBatch(!batchActive) }

    /// Where the running batch is saving: its document, or else its folder.
    var batchDestination: URL? { batchDocumentURL ?? batchFolder }

    /// Turns Batch Mode on or off. `into` and `document` override Settings for this run only.
    func setBatch(_ on: Bool, into: BatchInto? = nil, document: BatchDocument.Kind? = nil) {
        guard on != batchActive else { return }
        if on {
            var base = FileSaver.destinationFolder(for: .empty)
            if Prefs.batchAskFolder {
                // Cancelling the panel means "not now": Batch Mode stays off.
                guard let chosen = Self.askForBatchFolder(startingAt: base) else { return }
                base = chosen
            }
            batchStarted = Date()
            batchInto = into ?? (document != nil ? .document : Prefs.batchInto)
            batchKind = document ?? Prefs.batchDocument
            // A document already holds the whole run, so it needs no folder of its own.
            if Prefs.batchSubfolder, batchInto == .files {
                batchFolder = base.appendingPathComponent(batchRunName, isDirectory: true)
            } else {
                batchFolder = base
            }
            batchDocument = nil
            batchDocumentURL = nil
            lastBatchContent = nil
            batchCount = 0
            batchActive = true
            let subtitle = batchInto == .document
                ? String(localized: "Everything you copy goes into one document.")
                : String(localized: "Everything you copy is saved automatically.")
            HUD.shared.info(String(localized: "Batch Mode is on"), subtitle: subtitle, symbol: "square.stack.3d.down.right.fill")
            restartBatchIdleTimer()
        } else {
            batchIdleTask?.cancel()
            batchActive = false
            let destination = batchDestination
            // Added to Recent Saves only now: mid-run, Append or Replace would be overwritten by the next copy.
            if let document = batchDocumentURL { remember(document) }
            batchFolder = nil
            batchDocument = nil
            batchDocumentURL = nil
            lastBatchContent = nil
            if batchCount > 0, let destination {
                let items = batchCount == 1 ? String(localized: "1 item") : String(localized: "\(batchCount) items")
                let files = batchCount == 1 ? String(localized: "1 file") : String(localized: "\(batchCount) files")
                let title = batchInto == .document
                    ? String(localized: "Batch finished — \(items) in \(destination.lastPathComponent)")
                    : String(localized: "Batch finished — \(files) saved")
                let place = SaveLocation.displayPath(batchInto == .document ? destination.deletingLastPathComponent() : destination)
                HUD.shared.info(title, subtitle: String(localized: "In \(place) — click to show"),
                                symbol: "checkmark.circle.fill", url: destination)
                Notifier.shared.saved(destination, title: title,
                                      body: String(localized: "In \(place). Click to show in Finder."))
            } else {
                HUD.shared.info(String(localized: "Batch Mode is off"), symbol: "square.stack.3d.down.right")
            }
        }
    }

    /// "NeoPaste Batch 2026-12-07 14.03": the name of a run's folder or document.
    private var batchRunName: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH.mm"
        return "NeoPaste Batch \(formatter.string(from: batchStarted))"
    }

    private static func askForBatchFolder(startingAt folder: URL) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = String(localized: "Start Batch Mode")
        panel.message = String(localized: "Choose where this Batch Mode run saves what you copy.")
        panel.directoryURL = folder
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK else { return nil }
        return panel.url
    }

    /// Whether Batch Mode should take `content`, given what it took last.
    static func batchTakes(_ content: ClipboardContent, filter: BatchFilter, skipRepeats: Bool,
                           last: ClipboardContent?) -> Bool {
        guard filter.accepts(content) else { return false }
        return !(skipRepeats && content == last)
    }

    private func handleNewCopy(_ content: ClipboardContent) {
        guard batchActive, Self.batchTakes(content, filter: Prefs.batchFilter, skipRepeats: Prefs.batchSkipRepeats,
                                           last: lastBatchContent) else { return }
        let saved: URL?
        if batchInto == .document {
            saved = addToBatchDocument(content)
        } else {
            saved = saveDirectly(content, format: SmartFormat.defaultFormat(for: content), quiet: true)
        }
        guard let url = saved else { return }
        lastBatchContent = content
        batchCount += 1
        HUD.shared.saved(url, title: String(localized: "Batch Mode · \(batchCount) saved"))
        Sound.saved()
        restartBatchIdleTimer()
    }

    private func addToBatchDocument(_ content: ClipboardContent) -> URL? {
        do {
            return try SaveLocation.withAccess(to: SaveLocation.folder()) {
                let document: BatchDocument
                if let current = batchDocument {
                    document = current
                } else {
                    guard let folder = batchFolder else { throw SaveError.folderUnavailable }
                    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                    let target = folder.appendingPathComponent(batchRunName).appendingPathExtension(batchKind.rawValue)
                    document = BatchDocument(kind: batchKind, url: FileNamer.unique(target), labels: Prefs.batchLabels)
                    batchDocument = document
                }
                // The app in front when the clipboard changed is, in practice, the one that copied.
                try document.add(content, app: NSWorkspace.shared.frontmostApplication?.localizedName, date: Date())
                batchDocumentURL = document.url
                return document.url
            }
        } catch {
            report(error)
            return nil
        }
    }

    private func restartBatchIdleTimer() {
        batchIdleTask?.cancel()
        let minutes = Prefs.batchIdle.rawValue
        guard minutes > 0 else { return }
        batchIdleTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(minutes) * 60 * 1_000_000_000)
            guard !Task.isCancelled else { return }
            self?.setBatch(false)
        }
    }

    // MARK: Results

    /// For saves performed elsewhere (the review window) that still need recents and feedback.
    func didSave(_ url: URL) { finish(url, quiet: false) }

    private func finish(_ url: URL, quiet: Bool) {
        remember(url)
        guard !quiet else { return }
        applyAfterSave(url)
        HUD.shared.saved(url)
        Notifier.shared.saved(url)
        Sound.saved()
    }

    /// The "After saving" choices. Skipped in Batch Mode, where the clipboard keeps changing anyway.
    private func applyAfterSave(_ url: URL) {
        guard !batchActive else { return }
        switch Prefs.afterSave {
        case .nothing: break
        case .copyFile: monitor.placeFile(url)
        case .clear: monitor.clearClipboard()
        }
        if Prefs.openAfterSave { NSWorkspace.shared.open(url) }
    }

    private func remember(_ url: URL) {
        var list = recents.filter { $0 != url }
        list.insert(url, at: 0)
        recents = Array(list.prefix(8))
        UserDefaults.standard.set(recents.map(\.path), forKey: Keys.recentFiles)
        if Self.appendable.contains(url.pathExtension.lowercased()) {
            UserDefaults.standard.set(url.path, forKey: Keys.lastTextFile)
        }
    }

    private func report(_ error: Error) {
        if let saveError = error as? SaveError, saveError == .cancelled { return }
        let cocoa = error as NSError
        let message: String
        var hint = String(localized: "Choose a save folder in Settings → General.")
        if cocoa.domain == NSCocoaErrorDomain,
           [NSFileWriteNoPermissionError, NSFileReadNoPermissionError, NSFileWriteVolumeReadOnlyError].contains(cocoa.code) {
            message = String(localized: "NeoPaste can’t write to that folder")
        } else if let saveError = error as? SaveError {
            message = saveError.errorDescription ?? String(localized: "Couldn’t save the clipboard")
            if saveError != .folderUnavailable { hint = "" }
        } else {
            message = String(localized: "Couldn’t save: \(error.localizedDescription)")
            hint = ""
        }
        HUD.shared.error(message, hint: hint)
        Notifier.shared.failed(message)
    }
}

/// The "Format" pop-up shown in the save panel. Changing it updates the file extension.
@MainActor
private final class FormatPicker: NSObject {
    let view: NSView
    private let popup: NSPopUpButton
    private let formats: [String]
    private let content: ClipboardContent
    private weak var panel: NSSavePanel?
    private(set) var selected: String
    /// True once the user has picked a format in the panel themselves.
    private(set) var userPicked = false

    init(formats: [String], selected: String, content: ClipboardContent, panel: NSSavePanel) {
        self.formats = formats
        self.selected = formats.contains(selected) ? selected : (formats.first ?? selected)
        self.content = content
        self.panel = panel
        popup = NSPopUpButton(frame: .zero, pullsDown: false)
        popup.addItems(withTitles: formats.map(SmartFormat.title))
        let label = NSTextField(labelWithString: "Format:")
        let stack = NSStackView(views: [label, popup])
        stack.orientation = .horizontal
        stack.spacing = 8
        stack.edgeInsets = NSEdgeInsets(top: 12, left: 20, bottom: 12, right: 20)
        view = stack
        super.init()
        popup.target = self
        popup.action = #selector(changed)
        if let index = formats.firstIndex(of: self.selected) { popup.selectItem(at: index) }
    }

    @objc private func changed() {
        let index = popup.indexOfSelectedItem
        guard formats.indices.contains(index) else { return }
        selected = formats[index]
        userPicked = true
        apply()
    }

    func apply() {
        guard let panel else { return }
        let ext = FileSaver.fileExtension(for: selected, content: content)
        if selected == "folder" || ext.isEmpty {
            panel.allowedContentTypes = []
        } else if let type = UTType(filenameExtension: ext) {
            panel.allowedContentTypes = [type]
        } else {
            panel.allowedContentTypes = []
            let base = (panel.nameFieldStringValue as NSString).deletingPathExtension
            panel.nameFieldStringValue = "\(base).\(ext)"
        }
    }
}
