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
    /// Whether the running batch saves a file for each copy or collects everything in one document.
    @Published private(set) var batchInto = BatchInto.files

    private let monitor = ClipboardMonitor.shared
    private var batchFolder: URL?
    /// True when the run made a folder of its own, which goes again if nothing was saved in it.
    private var batchMadeFolder = false
    /// The save folder, kept open during a run so the document can be written in the background.
    private var batchAccess: URL?
    private var batchIdleTask: Task<Void, Never>?
    private var batchStarted = Date()
    private var batchKind = BatchDocument.Kind.rtfd
    private var batchDocument: BatchDocument?
    private var batchFailed = 0
    private var lastBatchContent: ClipboardContent?
    private var lastBatchURL: URL?
    private var lastSkipNotice = Date.distantPast

    /// How a Batch Mode run ended.
    private enum BatchEnd { case user, idle(minutes: Int), switching, quit }
    /// What a file picked in a panel is for.
    private enum Target { case append, replace }

    private init() {
        let paths = UserDefaults.standard.stringArray(forKey: Keys.recentFiles) ?? []
        recents = paths.map { URL(fileURLWithPath: $0) }
        monitor.onNewCopy = { [weak self] content in self?.handleNewCopy(content) }
        monitor.onSkippedSecret = { [weak self] in self?.handleSkippedSecret() }
    }

    // MARK: Saving

    func saveNow(source: Source, format: String? = nil, override: Override = .none, folder: URL? = nil) {
        guard let content = clipboard() else { return }
        // Batch Mode has this copy already; a second file of it would only be a duplicate.
        if batchActive, source != .automation, format == nil, override == .none, content == lastBatchContent {
            HUD.shared.info(String(localized: "Already saved by Batch Mode"), subtitle: lastBatchURL?.lastPathComponent ?? "",
                            symbol: "checkmark.circle", url: lastBatchURL)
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
        case .direct:
            #if !APPSTORE
            // Set to add to the file selected in Finder. When the clipboard doesn't fit that file,
            // a new file next to it is the better outcome than an error.
            if folder == nil, format == nil, source != .automation, !batchActive, Prefs.useFinderWindow,
               Prefs.finderFileAction == .append, let file = SaveLocation.frontFinderTarget()?.file {
                if FileSaver.canAppend(content, to: file) {
                    append(content, to: file)
                } else {
                    // Saving shouldn't fail because, say, a picture is selected. The message says plainly
                    // that a new file was made instead, so it isn't mistaken for the selected one.
                    saveDirectly(content, format: chosen, folder: file.deletingLastPathComponent(),
                                 title: { String(localized: "Saved \($0.lastPathComponent), as \(file.lastPathComponent) can’t take this") })
                }
                return
            }
            #endif
            saveDirectly(content, format: chosen, folder: folder)
        case .dialog: saveWithPanel(content, format: chosen, startIn: folder)
        }
    }

    #if !APPSTORE
    /// The other choice from Settings → Location → "When a file is selected", for the file selected in Finder:
    /// adds the clipboard to it, or saves a new file next to it.
    func saveForFinderSelection(append wanted: Bool) {
        guard let content = clipboard() else { return }
        let target = SaveLocation.frontFinderTarget()
        guard wanted else {
            saveDirectly(content, format: SmartFormat.defaultFormat(for: content), folder: target?.folder,
                         title: target?.file.map { file in { (saved: URL) in String(localized: "Saved \(saved.lastPathComponent) next to \(file.lastPathComponent)") } })
            return
        }
        guard let file = target?.file else {
            HUD.shared.info(String(localized: "Select a file in Finder first"),
                            subtitle: String(localized: "Then the clipboard can be added to it."), symbol: "text.append")
            return
        }
        append(content, to: file)
    }
    #endif

    /// What is on the clipboard, or nil after saying that it is empty.
    /// `given` is content a Shortcuts action has just read itself: the monitor only catches up on its next poll,
    /// so a "Copy to Clipboard" step right before would otherwise be missed.
    private func clipboard(_ given: ClipboardContent? = nil) -> ClipboardContent? {
        let content = given ?? monitor.content
        guard content.isEmpty else { return content }
        HUD.shared.info(String(localized: "Clipboard is empty"), subtitle: String(localized: "Copy something first, then save."),
                        symbol: "doc.on.clipboard")
        return nil
    }

    // MARK: Replacing and appending

    /// The most recent save, when it still exists.
    var lastSave: URL? {
        recents.first { FileManager.default.fileExists(atPath: $0.path) }
    }

    /// The file the menu's Append adds to: the last one saved or added to that can take more text.
    var lastTextFile: URL? {
        guard let path = UserDefaults.standard.string(forKey: Keys.lastTextFile) else { return nil }
        let url = URL(fileURLWithPath: path)
        guard FileSaver.appendKind(for: url) != .refused,
              SaveLocation.withFileAccess(to: url, { FileManager.default.fileExists(atPath: path) }) else { return nil }
        return url
    }

    /// The format to rewrite `url` in with `content`, or nil when the two don't fit together.
    static func replacementFormat(for url: URL, content: ClipboardContent) -> String? {
        var ext = url.pathExtension.lowercased()
        if ext == "jpeg" { ext = "jpg" }
        if case .image = content, ext == "txt" { return nil }
        if case .files = content { return nil }
        if SmartFormat.formats(for: content).contains(ext) { return ext }
        // Text fits any plain-text file, such as code, a log or a CSV table, and is written as it is.
        if content.plainText != nil, [AppendKind.text, .table].contains(FileSaver.appendKind(for: url)) { return ext }
        return nil
    }

    /// Replaces the last saved file with the clipboard, keeping its name and place.
    /// Returns whether the file was replaced.
    @discardableResult
    func replaceLastSave(with given: ClipboardContent? = nil) -> Bool {
        guard let content = clipboard(given) else { return false }
        guard let url = lastSave else {
            HUD.shared.info(String(localized: "Nothing to replace yet"), subtitle: String(localized: "Save something first."), symbol: "arrow.triangle.2.circlepath")
            return false
        }
        return replace(url, with: content)
    }

    /// Asks for any file, then replaces it with the clipboard.
    func replaceChosenFile() {
        guard let content = clipboard(), let url = chooseTarget(.replace) else { return }
        replace(url, with: content)
    }

    /// Replaces `url` with the clipboard. A file the App Store build was never given is picked in a panel first.
    func replaceFile(_ url: URL) {
        guard let content = clipboard(),
              let target = SaveLocation.mayWrite(url) ? url : chooseTarget(.replace, near: url) else { return }
        replace(target, with: content)
    }

    /// Adds the clipboard to the end of the last text file saved or added to.
    /// Returns whether it was added.
    @discardableResult
    func appendToLastTextFile(_ given: ClipboardContent? = nil) -> Bool {
        guard let content = clipboard(given) else { return false }
        guard let url = lastTextFile else {
            HUD.shared.info(String(localized: "No text file yet"), subtitle: String(localized: "Save some text first, then append to it."),
                            symbol: "text.append")
            return false
        }
        return append(content, to: url)
    }

    /// Asks for any file, then adds the clipboard to its end.
    func appendToChosenFile() {
        guard let content = clipboard(), let url = chooseTarget(.append) else { return }
        append(content, to: url)
    }

    /// Adds the clipboard to the end of `url`. A file the App Store build was never given is picked in a panel first.
    func appendClipboard(to url: URL) {
        guard let content = clipboard(),
              let target = SaveLocation.mayWrite(url) ? url : chooseTarget(.append, near: url) else { return }
        append(content, to: target)
    }

    @discardableResult
    private func replace(_ url: URL, with content: ClipboardContent) -> Bool {
        guard let format = Self.replacementFormat(for: url, content: content) else {
            HUD.shared.error(String(localized: "Can’t replace \(url.lastPathComponent)"),
                             hint: String(localized: "The clipboard holds \(content.kind.lowercased()), which doesn’t fit that file."))
            return false
        }
        guard SaveLocation.withFileAccess(to: url, { FileManager.default.fileExists(atPath: url.path) }) else {
            HUD.shared.error(String(localized: "Can’t replace \(url.lastPathComponent)"),
                             hint: String(localized: "That file doesn’t exist any more."))
            return false
        }
        var trashed = false
        do {
            try SaveLocation.withFileAccess(to: url) {
                // The old version goes to the Trash first, so a replace can be undone from there.
                try FileManager.default.trashItem(at: url, resultingItemURL: nil)
                trashed = true
                try FileSaver.write(content, format: format, to: url)
                // The old bookmark now follows the old file into the Trash.
                keepAccess(to: url)
            }
        } catch {
            if trashed {
                report(error, file: url)
            } else {
                HUD.shared.error(String(localized: "Couldn’t move \(url.lastPathComponent) to the Trash"),
                                 hint: String(localized: "It was left as it is, so nothing was replaced."))
            }
            return false
        }
        remember(url)
        applyAfterSave(url)
        HUD.shared.info(String(localized: "Replaced \(url.lastPathComponent)"),
                        subtitle: String(localized: "The old version is in the Trash."),
                        symbol: "arrow.triangle.2.circlepath", url: url)
        Cue.saved()
        return true
    }

    @discardableResult
    private func append(_ content: ClipboardContent, to url: URL) -> Bool {
        guard FileSaver.canAppend(content, to: url) else {
            let hint = FileSaver.appendKind(for: url) == .refused
                ? String(localized: "Adding to its end would break it. Text, Markdown, CSV, RTF, code and PDF files work, and pictures combine into a PDF.")
                : String(localized: "The clipboard holds \(content.kind.lowercased()), which doesn’t fit that file.")
            HUD.shared.error(String(localized: "Can’t add to \(url.lastPathComponent)"), hint: hint)
            return false
        }
        guard SaveLocation.withFileAccess(to: url, { FileManager.default.fileExists(atPath: url.path) }) else {
            HUD.shared.error(String(localized: "Can’t add to \(url.lastPathComponent)"),
                             hint: String(localized: "That file doesn’t exist any more."))
            return false
        }
        let kind = FileSaver.appendKind(for: url)
        if kind == .pdf || kind == .image {
            return appendPages(content, to: url)
        }
        do {
            try SaveLocation.withFileAccess(to: url) {
                if FileSaver.appendKind(for: url) == .rich {
                    try FileSaver.appendRich(content, to: url)
                } else if let text = content.plainText {
                    try FileSaver.append(text, to: url)
                }
            }
            // The menu's Append goes to this file from now on.
            UserDefaults.standard.set(url.path, forKey: Keys.lastTextFile)
            HUD.shared.saved(url, title: String(localized: "Added to \(url.lastPathComponent)"))
            Cue.saved()
            return true
        } catch {
            report(error, file: url)
            return false
        }
    }

    /// A picture or PDF onto a PDF as new pages; onto a picture, into a new PDF that starts with it.
    /// That PDF becomes the menu's Append target, so more can be added one copy at a time.
    private func appendPages(_ content: ClipboardContent, to url: URL) -> Bool {
        do {
            let pdf = try SaveLocation.withFileAccess(to: url) { try FileSaver.appendPages(content, to: url) }
            UserDefaults.standard.set(pdf.path, forKey: Keys.lastTextFile)
            if pdf == url {
                HUD.shared.saved(pdf, title: String(localized: "Added a page to \(pdf.lastPathComponent)"))
            } else {
                remember(pdf)
                HUD.shared.saved(pdf, title: String(localized: "Made \(pdf.lastPathComponent) from \(url.lastPathComponent) and the clipboard"))
            }
            Cue.saved()
            return true
        } catch {
            report(error, file: url)
            return false
        }
    }

    /// What adding the clipboard to `url` is called in menus: a picture isn't changed, it is combined into a new PDF.
    static func appendTitle(for url: URL) -> String {
        FileSaver.appendKind(for: url) == .image
            ? String(localized: "Combine “\(url.lastPathComponent)” and Clipboard into a PDF")
            : String(localized: "Add to “\(url.lastPathComponent)”")
    }

    /// Asks for an existing file to append to or replace. In the App Store build, picking it is what gives access.
    private func chooseTarget(_ purpose: Target, near file: URL? = nil) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        switch purpose {
        case .append:
            panel.prompt = String(localized: "Add Clipboard")
            panel.message = String(localized: "Choose a file to add the clipboard to. Text, Markdown, CSV, RTF, code and PDF files work.")
        case .replace:
            panel.prompt = String(localized: "Replace")
            panel.message = String(localized: "Choose a file to replace with the clipboard. The old version goes to the Trash.")
        }
        let start = file ?? (purpose == .append ? lastTextFile : lastSave)
        panel.directoryURL = start?.deletingLastPathComponent() ?? SaveLocation.folder()
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        keepAccess(to: url)
        return url
    }

    /// Keeps write access to a file picked in a panel, for Append and Replace after a relaunch.
    private func keepAccess(to url: URL) {
        var wanted = Set(recents.map(\.standardizedFileURL.path))
        if let path = UserDefaults.standard.string(forKey: Keys.lastTextFile) {
            wanted.insert(URL(fileURLWithPath: path).standardizedFileURL.path)
        }
        SaveLocation.rememberFile(url, keeping: wanted)
    }

    // MARK: Reading back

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

    /// Opens the clipboard, or `given` content an action read itself, in Review and Edit.
    /// Returns whether there was something to review.
    @discardableResult
    func review(_ given: ClipboardContent? = nil) -> Bool {
        let content = given ?? monitor.content
        guard ReviewWindowController.canReview(content) else {
            HUD.shared.info(String(localized: "Nothing to review"), subtitle: String(localized: "Copy text or an image first."), symbol: "doc.on.clipboard")
            return false
        }
        ReviewWindowController.shared.show(content, format: SmartFormat.defaultFormat(for: content))
        return true
    }

    /// Saves without asking. `batch` is for Batch Mode's own copies, which go into the run's folder;
    /// everything else lands in the usual place.
    @discardableResult
    func saveDirectly(_ content: ClipboardContent, format: String, name: String? = nil, quiet: Bool = false,
                      folder override: URL? = nil, batch: Bool = false, title: ((URL) -> String)? = nil) -> URL? {
        do {
            let folder = override
                ?? FileSaver.destinationFolder(for: content, batchFolder: batch ? batchFolder : nil)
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
                url = try FileSaver.save(content, format: format, into: folder, counter: batch ? batchCount + 1 : 1)
            }
            finish(url, quiet: quiet, title: title)
            return url
        } catch {
            report(error)
            return nil
        }
    }

    func saveWithPanel(_ content: ClipboardContent, format: String, suggestedName: String? = nil, startIn folder: URL? = nil) {
        let formats = SmartFormat.formats(for: content)
        let panel = NSSavePanel()
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.directoryURL = folder ?? FileSaver.destinationFolder(for: content)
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
            keepAccess(to: saved)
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
        Cue.saved()
    }

    func clearRecents() {
        recents = []
        UserDefaults.standard.removeObject(forKey: Keys.recentFiles)
    }

    // MARK: Batch mode

    func toggleBatch() { setBatch(!batchActive) }

    /// The "one document" shortcut: starts or stops a document run, and turns a run of files into a document.
    func toggleBatchDocument() {
        guard batchActive, batchInto == .files else {
            setBatch(!batchActive, into: .document)
            return
        }
        stopBatch(.switching)
        setBatch(true, into: .document)
    }

    /// Where the running batch is saving: its document, or else its folder.
    var batchDestination: URL? { batchDocumentURL ?? batchFolder }

    /// Turns Batch Mode on or off. `into` and `document` override Settings for this run only.
    func setBatch(_ on: Bool, into: BatchInto? = nil, document: BatchDocument.Kind? = nil) {
        guard on != batchActive else { return }
        if on {
            startBatch(into: into, document: document)
        } else {
            stopBatch(.user)
        }
    }

    /// Ends a run as NeoPaste quits, so its document is complete and it is in Recent Saves next time.
    func endBatchForQuit() {
        guard batchActive else { return }
        stopBatch(.quit)
    }

    private func startBatch(into: BatchInto?, document: BatchDocument.Kind?) {
        var base = FileSaver.destinationFolder(for: .empty)
        if Prefs.batchAskFolder {
            // Cancelling the panel means "not now": Batch Mode stays off.
            guard let chosen = Self.askForBatchFolder(startingAt: base) else { return }
            base = chosen
        }
        batchStarted = Date()
        let mode = into ?? (document != nil ? .document : Prefs.batchInto)
        let kind = document ?? Prefs.batchDocument
        // A document already holds the whole run, so it needs no folder of its own.
        let ownFolder = Prefs.batchSubfolder && mode == .files
        let folder = ownFolder ? base.appendingPathComponent(batchRunName, isDirectory: true) : base
        let root = SaveLocation.folder()
        do {
            // Made now, so the start message and the menu can point at it before the first copy.
            try SaveLocation.withAccess(to: root) {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            }
        } catch {
            report(error)
            return
        }
        batchAccess = root.startAccessingSecurityScopedResource() ? root : nil
        batchInto = mode
        batchKind = kind
        batchFolder = folder
        batchMadeFolder = ownFolder
        batchDocument = nil
        batchDocumentURL = nil
        lastBatchContent = nil
        lastBatchURL = nil
        batchCount = 0
        batchFailed = 0
        // While paused, copies never reach Batch Mode, so a run would save nothing.
        let unpaused = monitor.paused
        if unpaused { monitor.paused = false }
        batchActive = true

        var details = [String(localized: "Into \(SaveLocation.displayPath(folder))")]
        if Prefs.batchFilter != .everything { details.insert(Prefs.batchFilter.title, at: 0) }
        if mode == .document, !kind.keepsPictures { details.append(String(localized: "Pictures aren’t kept")) }
        if Prefs.batchIdle != .never {
            details.append(String(localized: "Off after \(Prefs.batchIdle.rawValue) minutes without a copy"))
        }
        let title = unpaused ? String(localized: "Batch Mode is on, and Pause is off") : String(localized: "Batch Mode is on")
        HUD.shared.info(title, subtitle: details.joined(separator: " · "), symbol: "square.stack.3d.down.right.fill", url: folder)
        restartBatchIdleTimer()
    }

    private func stopBatch(_ end: BatchEnd) {
        batchIdleTask?.cancel()
        do {
            try batchDocument?.finish()
        } catch {
            report(error)
        }
        batchActive = false
        let destination = batchDestination
        let saved = batchCount, failed = batchFailed
        if saved > 0, let destination {
            // Remembered once, now: mid-run, every copy would push the user's own saves out of Recent Saves.
            // A run of files without a folder of its own saved into the save folder itself, which is no
            // "save" to list or to replace: its last file stands for it instead.
            if batchInto == .files, !batchMadeFolder {
                if let last = lastBatchURL { remember(last) }
            } else {
                remember(destination)
            }
        } else if batchMadeFolder, let folder = batchFolder,
                  (try? FileManager.default.contentsOfDirectory(atPath: folder.path))?.isEmpty == true {
            try? FileManager.default.removeItem(at: folder)
        }
        batchAccess?.stopAccessingSecurityScopedResource()
        batchAccess = nil
        batchFolder = nil
        batchDocument = nil
        batchDocumentURL = nil
        lastBatchContent = nil
        lastBatchURL = nil

        var summary = String(localized: "Batch Mode is off")
        if saved > 0, let destination {
            let items = saved == 1 ? String(localized: "1 item") : String(localized: "\(saved) items")
            let files = saved == 1 ? String(localized: "1 file") : String(localized: "\(saved) files")
            summary = batchInto == .document
                ? String(localized: "Batch finished — \(items) in \(destination.lastPathComponent)")
                : String(localized: "Batch finished — \(files) saved")
        }
        if failed > 0 { summary += " · " + String(localized: "\(failed) couldn’t be saved") }

        switch end {
        case .switching, .quit:
            break
        case .user:
            if saved > 0, let destination {
                let place = SaveLocation.displayPath(batchInto == .document ? destination.deletingLastPathComponent() : destination)
                HUD.shared.info(summary, subtitle: String(localized: "In \(place) — click to show"),
                                symbol: "checkmark.circle.fill", url: destination)
                Notifier.shared.saved(destination, title: summary, body: String(localized: "In \(place). Click to show in Finder."))
            } else {
                HUD.shared.info(summary, symbol: "square.stack.3d.down.right")
            }
        case .idle(let minutes):
            // Loud on purpose: what is copied from now on isn't saved, and the user may be looking elsewhere.
            let title = String(localized: "Batch Mode turned off after \(minutes) minutes without a copy")
            let hint = saved > 0 ? summary : String(localized: "Copies from now on aren’t saved.")
            HUD.shared.error(title, hint: hint)
            if let destination { Notifier.shared.saved(destination, title: title, body: hint) }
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
        guard batchActive else { return }
        // Any copy shows the user is still at work, even one this run leaves out.
        restartBatchIdleTimer()
        guard Self.batchTakes(content, filter: Prefs.batchFilter, skipRepeats: Prefs.batchSkipRepeats,
                              last: lastBatchContent) else {
            noteSkipped(content)
            return
        }
        let saved: URL?
        if batchInto == .document {
            saved = addToBatchDocument(content)
        } else {
            saved = saveDirectly(content, format: SmartFormat.defaultFormat(for: content), quiet: true, batch: true)
        }
        guard let url = saved else {
            batchFailed += 1
            return
        }
        lastBatchContent = content
        lastBatchURL = url
        batchCount += 1
        if batchInto == .document, !batchKind.keepsPictures, Self.isPicture(content) {
            HUD.shared.info(String(localized: "Picture noted, not kept"),
                            subtitle: String(localized: "A plain-text document keeps text only."), symbol: "photo")
        } else {
            HUD.shared.saved(url, title: String(localized: "Batch Mode · \(batchCount) saved"))
        }
        Cue.saved(batch: true)
    }

    /// A copy left out because it looks like a code, card number or key: the user is still at work,
    /// and a run should say why nothing was saved.
    private func handleSkippedSecret() {
        guard batchActive else { return }
        restartBatchIdleTimer()
        guard Date().timeIntervalSince(lastSkipNotice) > 4 else { return }
        lastSkipNotice = Date()
        HUD.shared.info(String(localized: "Looks like a code or key, not saved"),
                        subtitle: String(localized: "You can turn this off in Settings → Privacy."), symbol: "lock")
    }

    private static func isPicture(_ content: ClipboardContent) -> Bool {
        switch content {
        case .image, .pdf: return true
        default: return false
        }
    }

    /// A quiet word about a copy the run leaves out, at most every few seconds.
    private func noteSkipped(_ content: ClipboardContent) {
        guard Date().timeIntervalSince(lastSkipNotice) > 4 else { return }
        lastSkipNotice = Date()
        let title = Prefs.batchFilter.accepts(content)
            ? String(localized: "Skipped — same as the last copy")
            : String(localized: "Skipped — Batch Mode is set to “\(Prefs.batchFilter.title)”")
        HUD.shared.info(title, symbol: "forward.end")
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
                    document.onFailure = { [weak self] error in self?.report(error) }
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
            guard !Task.isCancelled, let self, self.batchActive else { return }
            self.stopBatch(.idle(minutes: minutes))
        }
    }

    // MARK: Results

    /// For saves performed elsewhere (the review window) that still need recents and feedback.
    func didSave(_ url: URL) { finish(url, quiet: false) }

    private func finish(_ url: URL, quiet: Bool, title: ((URL) -> String)? = nil) {
        // Batch Mode's quiet saves stay out of Recent Saves; the run is added once, when it ends.
        guard !quiet else { return }
        remember(url)
        applyAfterSave(url)
        HUD.shared.saved(url, title: title?(url))
        Notifier.shared.saved(url)
        Cue.saved()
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
        // A saved picture doesn't take over from the last text file; combining one into a PDF is asked for by name.
        if ![.refused, .image].contains(FileSaver.appendKind(for: url)) {
            UserDefaults.standard.set(url.path, forKey: Keys.lastTextFile)
        }
    }

    /// Shows what went wrong. `file` is the file a chosen-file append or replace was writing to.
    private func report(_ error: Error, file: URL? = nil) {
        if let saveError = error as? SaveError, saveError == .cancelled { return }
        let cocoa = error as NSError
        let message: String
        var hint = String(localized: "Choose a save folder in Settings → Location.")
        if cocoa.domain == NSCocoaErrorDomain,
           [NSFileWriteNoPermissionError, NSFileReadNoPermissionError, NSFileWriteVolumeReadOnlyError].contains(cocoa.code) {
            if let file {
                message = String(localized: "NeoPaste can’t write to \(file.lastPathComponent)")
                hint = String(localized: "Choose the file again so NeoPaste may write to it.")
            } else {
                message = String(localized: "NeoPaste can’t write to that folder")
            }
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
        let label = NSTextField(labelWithString: String(localized: "Format:"))
        let stack = NSStackView(views: [label, popup])
        stack.orientation = .horizontal
        stack.spacing = 8
        stack.edgeInsets = NSEdgeInsets(top: 12, left: 20, bottom: 12, right: 20)
        view = stack
        super.init()
        popup.target = self
        popup.action = #selector(changed)
        popup.setAccessibilityTitleUIElement(label)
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
