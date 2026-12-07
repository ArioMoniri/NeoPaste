//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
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
                                 relativeTo: nil, bookmarkDataIsStale: &stale) else { return downloads }
        if stale { store(url) }
        return url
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
    /// The first call makes macOS ask once whether NeoPaste may talk to Finder.
    static func frontFinderFolder() -> URL? {
        let source = """
        tell application "Finder"
            if (count of Finder windows) is 0 then return ""
            try
                set chosen to selection
                if (count of chosen) is 1 then
                    set theItem to item 1 of chosen
                    if class of theItem is folder then
                        return POSIX path of (theItem as alias)
                    else
                        return POSIX path of ((container of theItem) as alias)
                    end if
                else if (count of chosen) > 1 then
                    return POSIX path of ((container of item 1 of chosen) as alias)
                end if
            end try
            try
                return POSIX path of (target of front Finder window as alias)
            on error
                return ""
            end try
        end tell
        """
        var error: NSDictionary?
        guard let path = NSAppleScript(source: source)?.executeAndReturnError(&error).stringValue,
              !path.isEmpty else { return nil }
        return URL(fileURLWithPath: path, isDirectory: true)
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

    /// Adds text to the end of an existing text file, separated by a blank line.
    static func append(_ text: String, to url: URL) throws {
        try SaveLocation.withAccess(to: SaveLocation.folder()) {
            let handle = try FileHandle(forWritingTo: url)
            defer { try? handle.close() }
            try handle.seekToEnd()
            try handle.write(contentsOf: Data(("\n\n" + text).utf8))
        }
    }
}
