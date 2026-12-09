//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import ImageIO
import PDFKit
import UniformTypeIdentifiers
import Vision

// MARK: - Smart text detection

/// Recognises what a piece of copied text really is, so it gets a useful file extension.
enum SmartFormat {
    struct Detected: Equatable {
        let ext: String
        /// English, because it also names files (`{type}`).
        let label: String

        /// The label in the user's language, for menus.
        var localizedLabel: String {
            switch label {
            case "Link": return String(localized: "Link")
            case "Calendar": return String(localized: "Calendar")
            case "Contact": return String(localized: "Contact")
            case "Table": return String(localized: "Table")
            case "Script": return String(localized: "Script")
            default: return label
            }
        }
    }

    static func detect(_ raw: String) -> Detected? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        let lower = text.prefix(200).lowercased()
        let lines = text.split(whereSeparator: \.isNewline)

        if lines.count == 1, !text.contains(" "),
           let url = URL(string: text), let scheme = url.scheme?.lowercased(),
           ["http", "https"].contains(scheme), url.host != nil {
            return Detected(ext: "webloc", label: "Link")
        }
        if lower.hasPrefix("begin:vcalendar") { return Detected(ext: "ics", label: "Calendar") }
        if lower.hasPrefix("begin:vcard") { return Detected(ext: "vcf", label: "Contact") }
        if lower.hasPrefix("<svg") || (lower.hasPrefix("<?xml") && text.contains("<svg")) {
            return Detected(ext: "svg", label: "SVG")
        }
        if lower.hasPrefix("<!doctype html") || lower.hasPrefix("<html") {
            return Detected(ext: "html", label: "HTML")
        }
        if lower.hasPrefix("<?xml") {
            return Detected(ext: "xml", label: "XML")
        }
        if let first = text.first, first == "{" || first == "[",
           let data = text.data(using: .utf8),
           (try? JSONSerialization.jsonObject(with: data)) != nil {
            return Detected(ext: "json", label: "JSON")
        }
        if lines.count >= 2 {
            let tabs = lines.map { $0.filter { $0 == "\t" }.count }
            if let first = tabs.first, first >= 1, tabs.allSatisfy({ $0 == first }) {
                return Detected(ext: "csv", label: "Table")
            }
        }
        if lines.count >= 3 {
            let commas = lines.map { $0.filter { $0 == "," }.count }
            // Three columns or more, so that an address or a few lines of prose stay text.
            if let first = commas.first, first >= 2, commas.allSatisfy({ $0 == first }),
               lines.allSatisfy({ $0.count < 400 }), !looksLikeProse(lines) {
                return Detected(ext: "csv", label: "CSV")
            }
        }
        if let code = detectCode(text, lines: lines.map(String.init)) { return code }
        if text.contains("```") || lines.contains(where: { $0.hasPrefix("# ") || $0.hasPrefix("## ") }) {
            return Detected(ext: "md", label: "Markdown")
        }
        return nil
    }

    /// Most fields after a comma start with a space and a word: sentences, not a table.
    private static func looksLikeProse(_ lines: [Substring]) -> Bool {
        let fields = lines.flatMap { $0.split(separator: ",", omittingEmptySubsequences: false).dropFirst() }
        let wordy = fields.filter { $0.first == " " && $0.dropFirst().first?.isLetter == true }.count
        return wordy * 2 > fields.count
    }

    /// Source code, recognised only from strong signals so that prose is never renamed.
    /// A language needs two matching lines, or a shebang.
    private static func detectCode(_ text: String, lines: [String]) -> Detected? {
        let trimmed = lines.map { $0.trimmingCharacters(in: .whitespaces) }
        if let first = trimmed.first, first.hasPrefix("#!") {
            if first.contains("python") { return Detected(ext: "py", label: "Python") }
            if first.contains("node") { return Detected(ext: "js", label: "JavaScript") }
            return Detected(ext: "sh", label: "Script")
        }
        func hits(_ prefixes: [String], containing: [String] = []) -> Int {
            trimmed.filter { line in
                prefixes.contains(where: line.hasPrefix) || containing.contains(where: line.contains)
            }.count
        }
        let candidates: [(Detected, Int)] = [
            (Detected(ext: "swift", label: "Swift"),
             hits(["import SwiftUI", "import Foundation", "import AppKit", "import UIKit", "func ", "let ", "var ",
                   "struct ", "guard ", "@MainActor", "extension ", "private func ", "static func "])),
            (Detected(ext: "py", label: "Python"),
             hits(["def ", "import ", "from ", "class ", "elif ", "print(", "if __name__"], containing: ["self."])),
            (Detected(ext: "js", label: "JavaScript"),
             hits(["const ", "let ", "function ", "export ", "import ", "async function ", "module.exports"],
                  containing: ["=> {", "console.log(", "require("])),
            (Detected(ext: "sql", label: "SQL"),
             hits(["SELECT ", "INSERT INTO ", "UPDATE ", "DELETE FROM ", "CREATE TABLE ", "ALTER TABLE ",
                   "FROM ", "WHERE ", "JOIN ", "LEFT JOIN ", "GROUP BY ", "ORDER BY "])),
            (Detected(ext: "css", label: "CSS"),
             hits(["@media ", "@import ", "."], containing: ["px;", "color:", "display:", "margin:", "padding:"])),
            (Detected(ext: "c", label: "C"),
             hits(["#include ", "int main(", "#define ", "typedef ", "void "])),
        ]
        // Braces, semicolons or a colon-terminated block: prose rarely has them on most lines.
        let codeLike = trimmed.filter { line in
            line.hasSuffix("{") || line.hasSuffix("}") || line.hasSuffix(";") || line.hasSuffix(":")
                || line.hasSuffix(")") || line.hasSuffix(",")
        }.count
        guard trimmed.count >= 2, let best = candidates.max(by: { $0.1 < $1.1 }), best.1 >= 2 else { return nil }
        // Upper-case SQL keywords at the start of two lines are a strong enough signal on their own.
        let looksLikeCode = codeLike * 2 >= trimmed.filter({ !$0.isEmpty }).count
        guard looksLikeCode || best.0.ext == "sql" else { return nil }
        // Ties are ambiguous (for example `let` is Swift and JavaScript): keep the language-specific hints decisive.
        let top = candidates.filter { $0.1 == best.1 }
        if top.count > 1 {
            if text.contains("func ") || text.contains("guard ") { return Detected(ext: "swift", label: "Swift") }
            if text.contains("def ") || text.contains("self.") { return Detected(ext: "py", label: "Python") }
            if text.contains("=>") || text.contains("const ") || text.contains("function ") {
                return Detected(ext: "js", label: "JavaScript")
            }
            return nil
        }
        return best.0
    }

    static let imageFormats = ["png", "jpg", "heic", "tiff", "gif", "bmp", "pdf"]
    static let textFormats = ["txt", "md", "rtf", "html", "pdf"]
    /// Every extension `detect(_:)` can suggest for copied text: links, data and code.
    static let detectedFormats = ["webloc", "csv", "json", "xml", "svg", "ics", "vcf",
                                  "swift", "py", "js", "sql", "css", "c", "sh"]

    /// Every format a save can be asked for, without repeats, for menus such as the one in Shortcuts.
    static var allFormats: [String] {
        var seen = Set<String>()
        let all = imageFormats + ["ico", "ocr"] + textFormats + ["webarchive"] + detectedFormats + ["copy", "zip", "folder"]
        return all.filter { seen.insert($0).inserted }
    }

    /// Formats offered in the "Save As" menu for the given content, best guess first.
    static func formats(for content: ClipboardContent) -> [String] {
        switch content {
        case .image: return imageFormats + ["ico", "ocr"]
        case .text(let text):
            guard let detected = detect(text) else { return textFormats }
            switch detected.ext {
            case "html": return textFormats + ["webarchive"]
            case "csv": return ["csv", "json"] + textFormats
            default: return textFormats.contains(detected.ext) ? textFormats : [detected.ext] + textFormats
            }
        case .richText:
            let rich = ["rtf", "txt", "md", "html", "pdf", "webarchive"]
            // A range copied from Numbers or Excel is rich text whose plain text is the table.
            if let plain = content.plainText, detect(plain)?.ext == "csv" { return ["csv", "json"] + rich }
            return rich
        case .pdf: return ["pdf"]
        case .files(let urls): return urls.count == 1 ? ["copy", "zip"] : ["zip", "folder"]
        case .empty: return []
        }
    }

    /// The format used when the user just presses the shortcut.
    static func defaultFormat(for content: ClipboardContent) -> String {
        // A format picked by hand last time wins, when that is turned on and it still fits.
        func remembered() -> String? {
            guard let kind = formatKind(for: content), let last = Prefs.lastFormat(for: kind),
                  formats(for: content).contains(last) else { return nil }
            return last
        }
        switch content {
        case .image: return remembered() ?? Prefs.imageFormat
        case .text(let text):
            if Prefs.smartFormats, let detected = detect(text) { return detected.ext }
            return remembered() ?? Prefs.textFormat
        case .richText: return remembered() ?? (Prefs.textFormat == "txt" ? "rtf" : Prefs.textFormat)
        case .pdf: return "pdf"
        case .files(let urls): return urls.count == 1 ? "copy" : "zip"
        case .empty: return ""
        }
    }

    /// The name under which the last hand-picked format is remembered, or nil when it never is.
    static func formatKind(for content: ClipboardContent) -> String? {
        switch content {
        case .image: return "image"
        case .text: return "text"
        case .richText: return "richText"
        default: return nil
        }
    }

    /// Records a format the user picked by hand, for "Remember the format I chose last".
    static func noteChosen(_ format: String, for content: ClipboardContent) {
        // Reading the text out of one image is a one-off, not a new habit.
        guard format != "ocr", let kind = formatKind(for: content) else { return }
        Prefs.setLastFormat(format, for: kind)
    }

    static func title(for format: String) -> String {
        switch format {
        case "webarchive": return String(localized: "Web Archive")
        case "ico": return String(localized: "Windows Icon (.ico)")
        case "ics": return String(localized: "Calendar Event (.ics)")
        case "vcf": return String(localized: "Contact Card (.vcf)")
        case "copy": return String(localized: "Copy of the File")
        case "folder": return String(localized: "Folder of Copies")
        case "zip": return String(localized: "ZIP Archive")
        case "ocr": return String(localized: "Text in the Image (.txt)")
        case "webloc": return String(localized: "Web Link (.webloc)")
        case "md": return String(localized: "Markdown")
        case "txt": return String(localized: "Plain Text")
        case "jpg": return "JPEG"
        case "py": return String(localized: "Python")
        case "js": return "JavaScript"
        case "swift": return String(localized: "Swift")
        case "sh": return String(localized: "Shell Script")
        default: return format.uppercased()
        }
    }
}

// MARK: - Images

enum ImageCodec {
    struct PixelSize: Equatable { let width: Int; let height: Int }

    static func pixelSize(of data: Data) -> PixelSize? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = props[kCGImagePropertyPixelWidth] as? Int,
              let height = props[kCGImagePropertyPixelHeight] as? Int else { return nil }
        return PixelSize(width: width, height: height)
    }

    private static func utType(for format: String) -> UTType? {
        switch format {
        case "png": return .png
        case "jpg", "jpeg": return .jpeg
        case "heic": return .heic
        case "tiff": return .tiff
        case "gif": return .gif
        case "bmp": return .bmp
        default: return nil
        }
    }

    /// Converts encoded image bytes to `format`. Quality applies to JPEG and HEIC;
    /// `maxDimension` (0 = keep) scales the longest side down.
    static func encode(_ data: Data, as format: String, quality: Double, maxDimension: Int) throws -> Data {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            throw SaveError.conversionFailed
        }
        if format == "ico" { return try ico(from: data) }
        if format == "pdf" {
            guard let image = NSImage(data: data), let page = PDFPage(image: image) else {
                throw SaveError.conversionFailed
            }
            let document = PDFDocument()
            document.insert(page, at: 0)
            guard let pdf = document.dataRepresentation() else { throw SaveError.conversionFailed }
            return pdf
        }
        guard let type = utType(for: format) else { throw SaveError.unsupportedFormat(format) }

        let size = pixelSize(of: data)
        let needsResize = maxDimension > 0 && max(size?.width ?? 0, size?.height ?? 0) > maxDimension
        let lossy = type == .jpeg || type == .heic
        if !needsResize, !lossy, let sourceType = CGImageSourceGetType(source) as String?,
           sourceType == type.identifier {
            return data // Same format and nothing to change: keep the original bytes.
        }

        let image: CGImage?
        if needsResize {
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxDimension
            ]
            image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        } else {
            image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        }
        guard let cgImage = image else { throw SaveError.conversionFailed }

        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, type.identifier as CFString, 1, nil) else {
            throw SaveError.unsupportedFormat(format)
        }
        var properties: [CFString: Any] = [:]
        if lossy { properties[kCGImageDestinationLossyCompressionQuality] = quality }
        // Carry the resolution over so Retina screenshots keep their point size.
        if !needsResize,
           let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
            if let dpi = props[kCGImagePropertyDPIWidth] { properties[kCGImagePropertyDPIWidth] = dpi }
            if let dpi = props[kCGImagePropertyDPIHeight] { properties[kCGImagePropertyDPIHeight] = dpi }
        }
        CGImageDestinationAddImage(destination, cgImage, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw SaveError.conversionFailed }
        return output as Data
    }
}

/// One editing step in the Review window. Rectangles are in unit coordinates, origin top-left.
enum ImageEdit: Equatable {
    case rotateLeft, rotateRight, flipHorizontal, flipVertical
    case crop(CGRect)
    case scale(Double)
}

extension ImageCodec {
    /// Applies `edit` to encoded image bytes and returns the result as PNG, or nil when it can't be done.
    static func apply(_ edit: ImageEdit, to data: Data) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let width = image.width, height = image.height
        guard width > 0, height > 0 else { return nil }

        let result: CGImage?
        switch edit {
        case .crop(let unit):
            let rect = CGRect(x: unit.minX * CGFloat(width), y: unit.minY * CGFloat(height),
                              width: unit.width * CGFloat(width), height: unit.height * CGFloat(height))
                .integral
                .intersection(CGRect(x: 0, y: 0, width: width, height: height))
            guard rect.width >= 1, rect.height >= 1 else { return nil }
            result = image.cropping(to: rect)
        case .scale(let factor):
            guard factor > 0 else { return nil }
            let newWidth = max(1, Int((Double(width) * factor).rounded()))
            let newHeight = max(1, Int((Double(height) * factor).rounded()))
            result = draw(width: newWidth, height: newHeight) { context in
                context.interpolationQuality = .high
                context.draw(image, in: CGRect(x: 0, y: 0, width: newWidth, height: newHeight))
            }
        case .rotateLeft, .rotateRight:
            result = draw(width: height, height: width) { context in
                if edit == .rotateRight {
                    context.translateBy(x: 0, y: CGFloat(width))
                    context.rotate(by: -.pi / 2)
                } else {
                    context.translateBy(x: CGFloat(height), y: 0)
                    context.rotate(by: .pi / 2)
                }
                context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            }
        case .flipHorizontal, .flipVertical:
            result = draw(width: width, height: height) { context in
                if edit == .flipHorizontal {
                    context.translateBy(x: CGFloat(width), y: 0)
                    context.scaleBy(x: -1, y: 1)
                } else {
                    context.translateBy(x: 0, y: CGFloat(height))
                    context.scaleBy(x: 1, y: -1)
                }
                context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            }
        }
        guard let edited = result else { return nil }

        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.png.identifier as CFString, 1, nil) else {
            return nil
        }
        var properties: [CFString: Any] = [:]
        // Keep the resolution, so a Retina screenshot stays the same size in points.
        var keepsResolution = true
        if case .scale = edit { keepsResolution = false }
        if keepsResolution,
           let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
            if let dpi = props[kCGImagePropertyDPIWidth] { properties[kCGImagePropertyDPIWidth] = dpi }
            if let dpi = props[kCGImagePropertyDPIHeight] { properties[kCGImagePropertyDPIHeight] = dpi }
        }
        CGImageDestinationAddImage(destination, edited, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }

    private static func draw(width: Int, height: Int, _ body: (CGContext) -> Void) -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            return nil
        }
        body(context)
        return context.makeImage()
    }
}

// MARK: - Text

@MainActor
enum TextCodec {
    static func encode(plain text: String, rich: Data?, as format: String) throws -> Data {
        switch format {
        case "rtf":
            if let rich { return rich }
            let attributed = NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: 13)])
            guard let data = attributed.rtf(from: NSRange(location: 0, length: attributed.length)) else {
                throw SaveError.conversionFailed
            }
            return data
        case "html":
            if let rich, let attributed = NSAttributedString(rtf: rich, documentAttributes: nil) {
                return try attributed.data(
                    from: NSRange(location: 0, length: attributed.length),
                    documentAttributes: [.documentType: NSAttributedString.DocumentType.html])
            }
            if SmartFormat.detect(text)?.ext == "html" { return Data(text.utf8) }
            let escaped = text
                .replacingOccurrences(of: "&", with: "&amp;")
                .replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;")
            let html = """
            <!DOCTYPE html>
            <html><head><meta charset="utf-8"><title>Clipboard</title></head>
            <body><pre>\(escaped)</pre></body></html>
            """
            return Data(html.utf8)
        case "pdf":
            return try pdf(from: text, rich: rich)
        case "webloc":
            let link = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return try PropertyListSerialization.data(fromPropertyList: ["URL": link], format: .xml, options: 0)
        case "csv":
            return Data(csv(from: text).utf8)
        case "md":
            if let rich, let attributed = NSAttributedString(rtf: rich, documentAttributes: nil) {
                return Data(Markdown.from(attributed: attributed).utf8)
            }
            if SmartFormat.detect(text)?.ext == "html" { return Data(Markdown.from(html: text).utf8) }
            return Data(text.utf8)
        case "json":
            if SmartFormat.detect(text)?.ext == "csv" { return try TableCodec.json(from: text) }
            return Data(text.utf8)
        case "webarchive":
            let html = try encode(plain: text, rich: rich, as: "html")
            return try WebArchive.data(html: String(decoding: html, as: UTF8.self))
        default:
            return Data(text.utf8)
        }
    }

    /// Turns tab-separated text (as copied from spreadsheets) into CSV. Real CSV passes through.
    static func csv(from text: String) -> String {
        guard text.contains("\t") else { return text }
        return text.components(separatedBy: .newlines).map { line in
            line.components(separatedBy: "\t").map { field -> String in
                if field.contains(",") || field.contains("\"") || field.contains("\n") {
                    return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
                }
                return field
            }.joined(separator: ",")
        }.joined(separator: "\n")
    }

    /// Lays the text out on US Letter / A4-sized pages and returns a paginated PDF.
    static func pdf(from text: String, rich: Data?) throws -> Data {
        let attributed: NSAttributedString
        if let rich, let value = NSAttributedString(rtf: rich, documentAttributes: nil) {
            attributed = value
        } else {
            attributed = NSAttributedString(string: text, attributes: [
                .font: NSFont.monospacedSystemFont(ofSize: 11, weight: .regular),
                .foregroundColor: NSColor.black
            ])
        }
        let pageSize = NSSize(width: 595, height: 842)
        let margin: CGFloat = 48
        let contentSize = NSSize(width: pageSize.width - margin * 2, height: pageSize.height - margin * 2)

        let storage = NSTextStorage(attributedString: attributed)
        let layout = NSLayoutManager()
        storage.addLayoutManager(layout)

        let output = NSMutableData()
        var mediaBox = CGRect(origin: .zero, size: pageSize)
        guard let consumer = CGDataConsumer(data: output),
              let context = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
            throw SaveError.conversionFailed
        }
        var glyphsDone = 0
        let total = layout.numberOfGlyphs
        var pages = 0
        repeat {
            let container = NSTextContainer(size: contentSize)
            container.lineFragmentPadding = 0
            layout.addTextContainer(container)
            let range = layout.glyphRange(for: container)
            context.beginPDFPage(nil)
            let graphics = NSGraphicsContext(cgContext: context, flipped: true)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = graphics
            context.translateBy(x: 0, y: pageSize.height)
            context.scaleBy(x: 1, y: -1)
            layout.drawBackground(forGlyphRange: range, at: NSPoint(x: margin, y: margin))
            layout.drawGlyphs(forGlyphRange: range, at: NSPoint(x: margin, y: margin))
            NSGraphicsContext.restoreGraphicsState()
            context.endPDFPage()
            glyphsDone = NSMaxRange(range)
            pages += 1
            if range.length == 0 { break }
        } while glyphsDone < total && pages < 2000
        context.closePDF()
        return output as Data
    }
}

// MARK: - File names

enum FileNamer {
    /// Fills a template such as `{type}_{date}_{time}`. Unknown tokens are left as typed.
    /// `{text}` becomes the first words of the copied text, or the type when there is no text.
    static func name(template: String, type: String, date: Date = Date(), counter: Int = 1,
                     text: String? = nil) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let day = dateFormatter.string(from: date)
        dateFormatter.dateFormat = "HH.mm.ss"
        let time = dateFormatter.string(from: date)

        var name = template
        let words = text.flatMap(snippet) ?? type
        for (token, value) in ["{type}": type, "{date}": day, "{time}": time, "{n}": String(counter), "{text}": words] {
            name = name.replacingOccurrences(of: token, with: value)
        }
        return sanitize(name)
    }

    /// The first words of the first line that has any, short enough for a file name.
    static func snippet(from text: String) -> String? {
        guard let line = text.split(whereSeparator: \.isNewline)
            .map({ $0.trimmingCharacters(in: .whitespaces) })
            .first(where: { $0.contains(where: { $0.isLetter || $0.isNumber }) }) else { return nil }
        let allowed = line.map { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" ? $0 : " " }
        var result = ""
        for word in String(allowed).split(separator: " ") {
            if !result.isEmpty, result.count + word.count + 1 > 40 { break }
            result += result.isEmpty ? String(word.prefix(40)) : " " + word
        }
        return result.isEmpty ? nil : result
    }

    static func sanitize(_ name: String) -> String {
        let illegal = CharacterSet(charactersIn: "/:\\\0\n\r\t")
        var cleaned = name.components(separatedBy: illegal).joined(separator: "-")
            .trimmingCharacters(in: .whitespaces)
        while cleaned.hasPrefix(".") { cleaned.removeFirst() }
        if cleaned.isEmpty { cleaned = "Clipboard" }
        return String(cleaned.prefix(200))
    }

    /// Returns `url`, or the first "name 2.ext", "name 3.ext"… that does not exist yet.
    static func unique(_ url: URL, exists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }) -> URL {
        guard exists(url) else { return url }
        let ext = url.pathExtension
        let base = url.deletingPathExtension().lastPathComponent
        let folder = url.deletingLastPathComponent()
        var index = 2
        while true {
            let name = ext.isEmpty ? "\(base) \(index)" : "\(base) \(index).\(ext)"
            let candidate = folder.appendingPathComponent(name)
            if !exists(candidate) { return candidate }
            index += 1
        }
    }

    static func typeName(for content: ClipboardContent) -> String {
        switch content {
        case .image: return "Image"
        case .text(let text):
            if let label = SmartFormat.detect(text)?.label, Prefs.smartFormats { return label }
            return "Text"
        case .richText: return "Text"
        case .pdf: return "Document"
        case .files: return "Files"
        case .empty: return "Clipboard"
        }
    }
}

// MARK: - Text in images

/// Reads the text in an image with the Vision framework. Everything happens on the Mac.
enum TextRecognizer {
    static func text(in data: Data) throws -> String {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw SaveError.conversionFailed
        }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        guard !lines.isEmpty else { throw SaveError.noTextFound }
        return lines.joined(separator: "\n")
    }
}

// MARK: - Errors

enum SaveError: LocalizedError, Equatable {
    case nothingToSave
    case conversionFailed
    case unsupportedFormat(String)
    case folderUnavailable
    case cancelled
    case noTextFound
    case unreadableFile

    var errorDescription: String? {
        switch self {
        case .nothingToSave: return String(localized: "There is nothing on the clipboard to save.")
        case .conversionFailed: return String(localized: "The clipboard content could not be converted to that format.")
        case .unsupportedFormat(let format): return String(localized: "“\(format)” is not a format NeoPaste can write.")
        case .folderUnavailable: return String(localized: "NeoPaste cannot write to the save folder. Choose it again in Settings.")
        case .cancelled: return "Cancelled."
        case .noTextFound: return String(localized: "No text was found in the image.")
        case .unreadableFile: return String(localized: "That file is not text, an image or a PDF, so it can’t be put on the clipboard.")
        }
    }
}
