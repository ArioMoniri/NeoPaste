//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import PDFKit
import UniformTypeIdentifiers
import ZIPFoundation

/// Remembers the folder the user picked and hands out access to it.
@MainActor
enum SaveLocation {
    static var downloads: URL {
        FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
    }

    /// The folder the user chose, or Downloads when none was chosen or it is gone.
    static func folder() -> URL {
        guard let data = UserDefaults.standard.data(forKey: Keys.saveFolderBookmark) else { return downloads }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: data, options: bookmarkResolution,
                                 relativeTo: nil, bookmarkDataIsStale: &stale) else {
            warnUnavailable()
            return downloads
        }
        if stale { store(url) }
        return url
    }

    private static var warnedUnavailable = false

    /// Says once per session that the chosen folder is gone, so saves going to Downloads are no surprise.
    private static func warnUnavailable() {
        guard !warnedUnavailable else { return }
        warnedUnavailable = true
        // Later, not now: this can run while a view is being drawn.
        Task { @MainActor in
            HUD.shared.error(String(localized: "Your save folder isn’t available"),
                             hint: String(localized: "Saving to Downloads until it’s back. Choose it again in Settings → Location."),
                             failed: false)
        }
    }

    static var isCustom: Bool { UserDefaults.standard.data(forKey: Keys.saveFolderBookmark) != nil }

    static func store(_ url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        if let data = try? url.bookmarkData(options: bookmarkCreation, includingResourceValuesForKeys: nil, relativeTo: nil) {
            UserDefaults.standard.set(data, forKey: Keys.saveFolderBookmark)
        }
    }

    static func reset() { UserDefaults.standard.removeObject(forKey: Keys.saveFolderBookmark) }

    /// Shows the folder picker. Choosing a folder is also what grants access to it.
    @discardableResult
    static func choose() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = String(localized: "Use This Folder")
        panel.message = String(localized: "Choose where NeoPaste saves your clipboard.")
        panel.directoryURL = folder()
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        store(url)
        return url
    }

    /// Runs `body` with access to `url` (needed for sandboxed bookmarks, harmless otherwise).
    static func withAccess<T>(to url: URL, _ body: () throws -> T) rethrows -> T {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        return try body()
    }

    // MARK: Files picked in a panel

    private static var fileBookmarks: [String: Data] {
        (UserDefaults.standard.dictionary(forKey: Keys.fileBookmarks) as? [String: Data]) ?? [:]
    }

    /// Keeps a bookmark of a file picked in a panel, so the App Store build can still write to it
    /// after a relaunch. Bookmarks of files not in `wanted` are dropped.
    static func rememberFile(_ url: URL, keeping wanted: Set<String>) {
        guard let data = try? url.bookmarkData(options: bookmarkCreation, includingResourceValuesForKeys: nil,
                                               relativeTo: nil) else { return }
        var all = fileBookmarks.filter { wanted.contains($0.key) }
        all[url.standardizedFileURL.path] = data
        UserDefaults.standard.set(all, forKey: Keys.fileBookmarks)
    }

    /// The bookmarked copy of `url`, which carries the access the panel gave, if it was ever picked.
    private static func pickedFile(_ url: URL) -> URL? {
        guard let data = fileBookmarks[url.standardizedFileURL.path] else { return nil }
        var stale = false
        return try? URL(resolvingBookmarkData: data, options: bookmarkResolution, relativeTo: nil,
                        bookmarkDataIsStale: &stale)
    }

    /// Whether NeoPaste may write to `url` without asking. Always outside the sandbox; in the App Store
    /// build only inside the save folder or Downloads, or for a file picked in a panel before.
    static func mayWrite(_ url: URL) -> Bool {
        #if APPSTORE
        let path = url.standardizedFileURL.path
        let inside = [folder(), downloads].contains { path.hasPrefix($0.standardizedFileURL.path + "/") }
        return inside || pickedFile(url) != nil
        #else
        return true
        #endif
    }

    /// Runs `body` with access to a file: through its bookmark when it was picked in a panel, and to the save folder.
    static func withFileAccess<T>(to url: URL, _ body: () throws -> T) rethrows -> T {
        let picked = pickedFile(url)
        let access = picked?.startAccessingSecurityScopedResource() ?? false
        defer { if access { picked?.stopAccessingSecurityScopedResource() } }
        return try withAccess(to: folder(), body)
    }

    /// The security-scoped URLs that give access to a file: its own bookmark when it was picked in a
    /// panel, and the save folder. For work that ends later, such as sharing the file.
    static func accessScopes(for url: URL) -> [URL] {
        [pickedFile(url), folder()].compactMap { $0 }
    }

    private static var bookmarkCreation: URL.BookmarkCreationOptions {
        AppInfo.isAppStore ? [.withSecurityScope] : []
    }
    private static var bookmarkResolution: URL.BookmarkResolutionOptions {
        AppInfo.isAppStore ? [.withSecurityScope] : []
    }

    /// Display name with the home folder shortened to "~".
    static func displayPath(_ url: URL) -> String {
        (url.path as NSString).abbreviatingWithTildeInPath
    }

    #if !APPSTORE
    /// Where a save should land according to Finder: inside the selected folder, next to the
    /// selected file or app, or else in the folder the frontmost window shows.
    static func frontFinderFolder() -> URL? { frontFinderTarget()?.folder }

    /// The folder a save should land in according to Finder, and the file selected there when exactly
    /// one file (not a folder) is selected. The first call makes macOS ask once whether NeoPaste may
    /// talk to Finder.
    static func frontFinderTarget() -> (folder: URL, file: URL?)? {
        let source = """
        tell application "Finder"
            if (count of Finder windows) is 0 then return ""
            try
                set chosen to selection
                if (count of chosen) is 1 then
                    set theItem to item 1 of chosen
                    if class of theItem is folder then
                        return "D" & POSIX path of (theItem as alias)
                    else
                        return "F" & POSIX path of (theItem as alias)
                    end if
                else if (count of chosen) > 1 then
                    return "D" & POSIX path of ((container of item 1 of chosen) as alias)
                end if
            end try
            try
                return "D" & POSIX path of (target of front Finder window as alias)
            on error
                return ""
            end try
        end tell
        """
        var error: NSDictionary?
        guard let answer = NSAppleScript(source: source)?.executeAndReturnError(&error).stringValue,
              answer.count > 1 else { return nil }
        var path = String(answer.dropFirst())
        guard answer.hasPrefix("F") else { return (URL(fileURLWithPath: path, isDirectory: true), nil) }
        // A package such as an .rtfd ends in a slash; the file's own URL doesn't.
        if path.count > 1, path.hasSuffix("/") { path.removeLast() }
        let file = URL(fileURLWithPath: path)
        return (file.deletingLastPathComponent(), file)
    }
    #endif
}

/// Converts clipboard content and writes it to disk. No UI in here.
@MainActor
enum FileSaver {
    struct Options {
        var quality: Double = Prefs.imageQuality
        var maxDimension: Int = Prefs.imageMaxDimension
    }

    /// The folder a direct save should go to right now, including any subfolder rule.
    static func destinationFolder(for content: ClipboardContent, batchFolder: URL? = nil) -> URL {
        if let batchFolder { return batchFolder }
        #if !APPSTORE
        if Prefs.useFinderWindow, let finder = SaveLocation.frontFinderFolder() { return finder }
        #endif
        let base = SaveLocation.folder()
        switch Prefs.organisation {
        case .none: return base
        case .byDate:
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyy-MM-dd"
            return base.appendingPathComponent(formatter.string(from: Date()), isDirectory: true)
        case .byType:
            let name: String
            switch content {
            case .image: name = "Images"
            case .text, .richText: name = "Text"
            case .pdf: name = "PDFs"
            case .files: name = "Files"
            case .empty: name = "Other"
            }
            return base.appendingPathComponent(name, isDirectory: true)
        }
    }

    static func fileExtension(for format: String, content: ClipboardContent) -> String {
        switch format {
        case "copy":
            if case .files(let urls) = content, let first = urls.first { return first.pathExtension }
            return ""
        case "folder": return ""
        case "ocr": return "txt"
        default: return format
        }
    }

    /// Suggested file name (without extension) for the content.
    static func suggestedName(for content: ClipboardContent, format: String, counter: Int = 1) -> String {
        if format == "copy", case .files(let urls) = content, let first = urls.first {
            return first.deletingPathExtension().lastPathComponent
        }
        return FileNamer.name(template: Prefs.nameTemplate, type: FileNamer.typeName(for: content),
                              counter: counter, text: content.plainText)
    }

    /// Saves into `folder` under an automatically chosen, non-clashing name.
    static func save(_ content: ClipboardContent, format: String, into folder: URL,
                     counter: Int = 1, options: Options = Options()) throws -> URL {
        let root = SaveLocation.folder()
        return try SaveLocation.withAccess(to: root) {
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            } catch {
                throw SaveError.folderUnavailable
            }
            let ext = fileExtension(for: format, content: content)
            var url = folder.appendingPathComponent(suggestedName(for: content, format: format, counter: counter))
            if !ext.isEmpty { url = url.appendingPathExtension(ext) }
            return try write(content, format: format, to: FileNamer.unique(url), options: options)
        }
    }

    /// Writes to an exact URL (the save panel already asked about replacing).
    @discardableResult
    static func write(_ content: ClipboardContent, format: String, to url: URL,
                      options: Options = Options()) throws -> URL {
        let fm = FileManager.default
        switch content {
        case .empty:
            throw SaveError.nothingToSave
        case .image(let data) where format == "ocr":
            try Data(TextRecognizer.text(in: data).utf8).write(to: url, options: .atomic)
        case .image(let data):
            let encoded = try ImageCodec.encode(data, as: format, quality: options.quality,
                                                maxDimension: options.maxDimension)
            try encoded.write(to: url, options: .atomic)
        case .text(let text):
            try TextCodec.encode(plain: text, rich: nil, as: format).write(to: url, options: .atomic)
        case .richText(let rtf):
            let plain = NSAttributedString(rtf: rtf, documentAttributes: nil)?.string ?? ""
            try TextCodec.encode(plain: plain, rich: rtf, as: format).write(to: url, options: .atomic)
        case .pdf(let data):
            try data.write(to: url, options: .atomic)
        case .files(let urls):
            guard !urls.isEmpty else { throw SaveError.nothingToSave }
            switch format {
            case "zip":
                if fm.fileExists(atPath: url.path) { try fm.removeItem(at: url) }
                let archive = try Archive(url: url, accessMode: .create)
                for file in urls {
                    try add(file, to: archive)
                }
            case "folder":
                try fm.createDirectory(at: url, withIntermediateDirectories: true)
                for file in urls {
                    try fm.copyItem(at: file, to: FileNamer.unique(url.appendingPathComponent(file.lastPathComponent)))
                }
            default:
                if fm.fileExists(atPath: url.path) { try fm.removeItem(at: url) }
                try fm.copyItem(at: urls[0], to: url)
            }
        }
        return url
    }

    private static func add(_ file: URL, to archive: Archive) throws {
        let fm = FileManager.default
        var isDirectory: ObjCBool = false
        guard fm.fileExists(atPath: file.path, isDirectory: &isDirectory) else { return }
        let base = file.deletingLastPathComponent()
        if isDirectory.boolValue {
            let children = fm.enumerator(at: file, includingPropertiesForKeys: nil)
            try archive.addEntry(with: file.lastPathComponent + "/", relativeTo: base)
            while let child = children?.nextObject() as? URL {
                let relative = String(child.path.dropFirst(base.path.count + 1))
                try archive.addEntry(with: relative, relativeTo: base)
            }
        } else {
            try archive.addEntry(with: file.lastPathComponent, relativeTo: base)
        }
    }

    // MARK: Appending

    static func appendKind(for url: URL) -> AppendKind { AppendKind(for: url) }

    /// Whether `content` can be added to the end of `url` without breaking it.
    static func canAppend(_ content: ClipboardContent, to url: URL) -> Bool {
        switch appendKind(for: url) {
        case .refused: return false
        case .rich:
            if case .image = content { return url.pathExtension.lowercased() == "rtfd" }
            return content.plainText != nil
        case .text, .table: return content.plainText != nil
        case .pdf: return content.isPictureOrPDF
        case .image:
            #if APPSTORE
            // The new PDF goes next to the picture, and the sandbox only opens the picture itself.
            return false
            #else
            return content.isPictureOrPDF
            #endif
        }
    }

    /// Adds the clipboard's picture or pages to the end of a PDF and returns it. For a picture, makes a new
    /// PDF next to it, the picture first, and returns that; the picture itself is left as it is.
    static func appendPages(_ content: ClipboardContent, to url: URL) throws -> URL {
        let document: PDFDocument
        let target: URL
        if appendKind(for: url) == .image {
            guard let image = NSImage(contentsOf: url), let page = PDFPage(image: image) else { throw SaveError.conversionFailed }
            document = PDFDocument()
            document.insert(page, at: 0)
            target = FileNamer.unique(url.deletingPathExtension().appendingPathExtension("pdf"))
        } else {
            guard let existing = PDFDocument(url: url) else { throw SaveError.conversionFailed }
            document = existing
            target = url
        }
        for page in try pages(of: content) { document.insert(page, at: document.pageCount) }
        // Written whole and then swapped in, so a failure leaves the old PDF as it was.
        guard let data = document.dataRepresentation() else { throw SaveError.conversionFailed }
        try data.write(to: target, options: .atomic)
        return target
    }

    private static func pages(of content: ClipboardContent) throws -> [PDFPage] {
        switch content {
        case .image(let data):
            guard let image = NSImage(data: data), let page = PDFPage(image: image) else { throw SaveError.conversionFailed }
            return [page]
        case .pdf(let data):
            guard let pdf = PDFDocument(data: data) else { throw SaveError.conversionFailed }
            return (0..<pdf.pageCount).compactMap { pdf.page(at: $0)?.copy() as? PDFPage }
        default:
            throw SaveError.conversionFailed
        }
    }

    /// What to write after a file that ends with `fileEnd` (its last two characters) and, for a table,
    /// starts with the line `header`.
    static func appendix(_ text: String, table: Bool, fileEnd: String, header: String?) -> String {
        // Scalars, not characters: in Swift "\r\n" is one character, which hasSuffix("\n") misses.
        let end = Array(fileEnd.unicodeScalars)
        let endsLine = end.last == "\n"
        let endsParagraph = endsLine && end.count >= 2 && end[end.count - 2] == "\n"
        guard table else {
            if end.isEmpty || endsParagraph { return text }
            return (endsLine ? "\n" : "\n\n") + text
        }
        var rows = TextCodec.csv(from: text).components(separatedBy: .newlines)
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        if let header, let first = rows.first,
           first.trimmingCharacters(in: .whitespaces) == header.trimmingCharacters(in: .whitespaces) {
            rows.removeFirst()
        }
        guard !rows.isEmpty else { return "" }
        let lead = end.isEmpty || endsLine ? "" : "\n"
        return lead + rows.joined(separator: "\n") + "\n"
    }

    /// Adds text to the end of a text file or CSV table. Only the ends of the file are read.
    static func append(_ text: String, to url: URL) throws {
        let table = appendKind(for: url) == .table
        let handle = try FileHandle(forUpdating: url)
        defer { try? handle.close() }
        let size = try handle.seekToEnd()
        var fileEnd = ""
        var header: String?
        if size > 0 {
            try handle.seek(toOffset: size - min(size, 2))
            fileEnd = String(decoding: try handle.readToEnd() ?? Data(), as: UTF8.self)
            if table {
                try handle.seek(toOffset: 0)
                let head = try handle.read(upToCount: 64 * 1024) ?? Data()
                header = String(decoding: head, as: UTF8.self).components(separatedBy: .newlines).first
            }
        }
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(appendix(text, table: table, fileEnd: fileEnd, header: header).utf8))
    }

    /// Adds the clipboard to the end of an RTF or RTFD document, keeping the document's own settings.
    static func appendRich(_ content: ClipboardContent, to url: URL) throws {
        let rtfd = url.pathExtension.lowercased() == "rtfd"
        let type: NSAttributedString.DocumentType = rtfd ? .rtfd : .rtf
        var attributes: NSDictionary?
        let read = try NSAttributedString(url: url, options: [.documentType: type], documentAttributes: &attributes)
        let document = NSMutableAttributedString(attributedString: read)
        // Plain text takes on the style the document ends with, so it reads as part of it.
        var body: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13)]
        if document.length > 0 {
            var last = document.attributes(at: document.length - 1, effectiveRange: nil)
            last[.attachment] = nil
            last[.link] = nil
            if last[.font] != nil { body = last }
        }
        let addition: NSAttributedString
        switch content {
        case .richText(let data):
            guard let rich = NSAttributedString(rtf: data, documentAttributes: nil) else { throw SaveError.conversionFailed }
            addition = rich
        case .text(let text):
            addition = NSAttributedString(string: text, attributes: body)
        case .image(let data) where rtfd:
            let wrapper = FileWrapper(regularFileWithContents: try ImageCodec.encode(data, as: "png", quality: 1, maxDimension: 0))
            wrapper.preferredFilename = FileNamer.name(template: AppInfo.defaultTemplate, type: "Image") + ".png"
            addition = NSAttributedString(attachment: NSTextAttachment(fileWrapper: wrapper))
        default:
            throw SaveError.conversionFailed
        }
        if document.length > 0 { document.append(NSAttributedString(string: "\n\n", attributes: body)) }
        document.append(addition)

        var settings = (attributes as? [NSAttributedString.DocumentAttributeKey: Any]) ?? [:]
        settings[.documentType] = type
        let range = NSRange(location: 0, length: document.length)
        if rtfd {
            guard let wrapper = document.rtfdFileWrapper(from: range, documentAttributes: settings) else {
                throw SaveError.conversionFailed
            }
            try wrapper.write(to: url, options: .atomic, originalContentsURL: nil)
        } else {
            guard let data = document.rtf(from: range, documentAttributes: settings) else { throw SaveError.conversionFailed }
            try data.write(to: url, options: .atomic)
        }
    }
}
