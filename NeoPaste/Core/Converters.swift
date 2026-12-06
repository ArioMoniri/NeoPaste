//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import ImageIO
import UniformTypeIdentifiers

// MARK: - Markdown

/// Turns HTML and rich text into Markdown. Covers what people actually copy: headings,
/// paragraphs, emphasis, links, images, lists, quotes and code. Anything else becomes plain text.
enum Markdown {
    static func from(html: String) -> String {
        var text = html
        // Things that never belong in the result.
        for tag in ["script", "style", "head", "noscript", "svg"] {
            text = replace(text, "<\(tag)\\b[^>]*>[\\s\\S]*?</\(tag)>", "")
        }
        text = replace(text, "<!--[\\s\\S]*?-->", "")

        // Code blocks first, so nothing inside them is treated as markup.
        var blocks: [String] = []
        text = substitute(text, "<pre\\b[^>]*>([\\s\\S]*?)</pre>") { groups in
            let code = decodeEntities(replace(groups[1], "<[^>]+>", ""))
            blocks.append("\n\n```\n" + code.trimmingCharacters(in: .newlines) + "\n```\n\n")
            return "\u{0}\(blocks.count - 1)\u{0}"
        }

        text = replace(text, "\\s*\\n\\s*", " ")
        for level in 1...6 {
            text = replace(text, "<h\(level)\\b[^>]*>([\\s\\S]*?)</h\(level)>",
                           "\n\n" + String(repeating: "#", count: level) + " $1\n\n")
        }
        text = replace(text, "<(strong|b)\\b[^>]*>([\\s\\S]*?)</\\1>", "**$2**")
        text = replace(text, "<(em|i)\\b[^>]*>([\\s\\S]*?)</\\1>", "*$2*")
        text = replace(text, "<code\\b[^>]*>([\\s\\S]*?)</code>", "`$1`")
        text = replace(text, "<img\\b[^>]*?\\balt=\"([^\"]*)\"[^>]*?\\bsrc=\"([^\"]*)\"[^>]*>", "![$1]($2)")
        text = replace(text, "<img\\b[^>]*?\\bsrc=\"([^\"]*)\"[^>]*?\\balt=\"([^\"]*)\"[^>]*>", "![$2]($1)")
        text = replace(text, "<img\\b[^>]*?\\bsrc=\"([^\"]*)\"[^>]*>", "![]($1)")
        text = replace(text, "<a\\b[^>]*?\\bhref=\"([^\"]*)\"[^>]*>([\\s\\S]*?)</a>", "[$2]($1)")
        text = replace(text, "<blockquote\\b[^>]*>([\\s\\S]*?)</blockquote>", "\n\n> $1\n\n")
        text = replace(text, "<hr\\b[^>]*>", "\n\n---\n\n")
        text = replace(text, "<br\\b[^>]*>", "\n")

        // Lists: numbered items inside <ol>, dashes everywhere else.
        text = substitute(text, "<ol\\b[^>]*>([\\s\\S]*?)</ol>") { groups in
            var number = 0
            let items = substitute(groups[1], "<li\\b[^>]*>([\\s\\S]*?)</li>") { item in
                number += 1
                return "\n\(number). " + item[1].trimmingCharacters(in: .whitespaces)
            }
            return "\n" + items + "\n\n"
        }
        text = replace(text, "<li\\b[^>]*>([\\s\\S]*?)</li>", "\n- $1")
        text = replace(text, "</(ul|table)>", "\n\n")
        text = replace(text, "</(p|div|section|article|header|footer|tr)>", "\n\n")
        text = replace(text, "</(td|th)>", " ")
        text = replace(text, "<[^>]+>", "")
        text = decodeEntities(text)

        // Tidy: no trailing spaces, no leading spaces on a line, at most one blank line in a row.
        text = replace(text, "[ \\t]+\\n", "\n")
        text = replace(text, "\\n[ \\t]+", "\n")
        text = replace(text, "[ \\t]{2,}", " ")
        text = replace(text, "\\n{3,}", "\n\n")
        for (index, block) in blocks.enumerated() {
            text = text.replacingOccurrences(of: "\u{0}\(index)\u{0}", with: block)
        }
        text = replace(text, "\\n{3,}", "\n\n")
        return text.trimmingCharacters(in: .whitespacesAndNewlines) + "\n"
    }

    /// Rich text as Markdown: bold, italic, links, and large bold lines as headings.
    static func from(attributed: NSAttributedString) -> String {
        var result = ""
        let whole = attributed.string as NSString
        whole.enumerateSubstrings(in: NSRange(location: 0, length: whole.length),
                                  options: [.byParagraphs]) { _, range, _, _ in
            var line = ""
            var largest: CGFloat = 0
            var allBold = range.length > 0
            attributed.enumerateAttributes(in: range) { attributes, runRange, _ in
                let run = whole.substring(with: runRange)
                let font = attributes[.font] as? NSFont
                let traits = font?.fontDescriptor.symbolicTraits ?? []
                largest = max(largest, font?.pointSize ?? 0)
                let isBlank = run.trimmingCharacters(in: .whitespaces).isEmpty
                if !traits.contains(.bold), !isBlank { allBold = false }
                var piece = run
                if !isBlank {
                    let leading = String(run.prefix(while: { $0 == " " }))
                    let trailing = String(run.reversed().prefix(while: { $0 == " " }))
                    var core = run.trimmingCharacters(in: .whitespaces)
                    if let link = attributes[.link] {
                        let target = (link as? URL)?.absoluteString ?? (link as? String) ?? ""
                        if !target.isEmpty { core = "[\(core)](\(target))" }
                    }
                    if traits.contains(.italic) { core = "*\(core)*" }
                    if traits.contains(.bold) { core = "**\(core)**" }
                    piece = leading + core + trailing
                }
                line += piece
            }
            // A whole line in large bold type is a heading; drop the bold markers again.
            if allBold, largest >= 15, !line.trimmingCharacters(in: .whitespaces).isEmpty {
                let level = largest >= 22 ? "#" : (largest >= 18 ? "##" : "###")
                line = level + " " + line.replacingOccurrences(of: "**", with: "")
            }
            result += line + "\n\n"
        }
        return replace(result, "\\n{3,}", "\n\n").trimmingCharacters(in: .whitespacesAndNewlines) + "\n"
    }

    static func decodeEntities(_ text: String) -> String {
        var result = text
        for (entity, value) in [("&nbsp;", " "), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""),
                                ("&#39;", "'"), ("&apos;", "'"), ("&mdash;", "—"), ("&ndash;", "–"),
                                ("&hellip;", "…"), ("&copy;", "©")] {
            result = result.replacingOccurrences(of: entity, with: value)
        }
        result = substitute(result, "&#(x?)([0-9a-fA-F]+);") { groups in
            let radix = groups[1].isEmpty ? 10 : 16
            guard let code = UInt32(groups[2], radix: radix), let scalar = Unicode.Scalar(code) else { return groups[0] }
            return String(Character(scalar))
        }
        return result.replacingOccurrences(of: "&amp;", with: "&")
    }

    private static func replace(_ text: String, _ pattern: String, _ template: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return text }
        return regex.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text),
                                              withTemplate: template)
    }

    /// Replaces each match with what `body` returns for its capture groups (group 0 is the match).
    private static func substitute(_ text: String, _ pattern: String, _ body: ([String]) -> String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return text }
        let source = text as NSString
        var result = ""
        var position = 0
        for match in regex.matches(in: text, range: NSRange(location: 0, length: source.length)) {
            result += source.substring(with: NSRange(location: position, length: match.range.location - position))
            let groups = (0..<match.numberOfRanges).map { index -> String in
                let range = match.range(at: index)
                return range.location == NSNotFound ? "" : source.substring(with: range)
            }
            result += body(groups)
            position = match.range.location + match.range.length
        }
        result += source.substring(from: position)
        return result
    }
}

// MARK: - Tables

enum TableCodec {
    /// Splits CSV or tab-separated text into rows of fields, honouring quoted fields.
    static func rows(from text: String) -> [[String]] {
        let separator: Character = text.contains("\t") ? "\t" : ","
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var quoted = false
        var index = text.startIndex
        while index < text.endIndex {
            let character = text[index]
            let next = text.index(after: index)
            if quoted {
                if character == "\"" {
                    if next < text.endIndex, text[next] == "\"" {
                        field.append("\"")
                        index = text.index(after: next)
                        continue
                    }
                    quoted = false
                } else {
                    field.append(character)
                }
            } else if character == "\"", field.isEmpty {
                quoted = true
            } else if character == separator {
                row.append(field)
                field = ""
            } else if character.isNewline {
                row.append(field)
                field = ""
                if row.contains(where: { !$0.isEmpty }) { rows.append(row) }
                row = []
            } else {
                field.append(character)
            }
            index = next
        }
        row.append(field)
        if row.contains(where: { !$0.isEmpty }) { rows.append(row) }
        return rows
    }

    /// A table as JSON: one object per row, keyed by the first row. Numbers and booleans keep their type.
    static func json(from text: String) throws -> Data {
        let rows = rows(from: text)
        guard let header = rows.first, rows.count >= 2 else { throw SaveError.conversionFailed }
        let keys = header.enumerated().map { index, name -> String in
            let trimmed = name.trimmingCharacters(in: .whitespaces)
            return trimmed.isEmpty ? "column\(index + 1)" : trimmed
        }
        let objects: [[String: Any]] = rows.dropFirst().map { row in
            var object: [String: Any] = [:]
            for (index, key) in keys.enumerated() {
                object[key] = value(index < row.count ? row[index] : "")
            }
            return object
        }
        return try JSONSerialization.data(withJSONObject: objects, options: [.prettyPrinted, .sortedKeys])
    }

    private static func value(_ field: String) -> Any {
        let trimmed = field.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return NSNull() }
        if trimmed == "true" { return true }
        if trimmed == "false" { return false }
        // Leading zeros mean an identifier (a postcode, a phone number), not a number.
        let digits = trimmed.hasPrefix("-") ? String(trimmed.dropFirst()) : trimmed
        if digits.hasPrefix("0"), digits.count > 1, !digits.hasPrefix("0.") { return trimmed }
        if let integer = Int(trimmed) { return integer }
        if let number = Double(trimmed), number.isFinite, !trimmed.lowercased().contains("n") { return number }
        return trimmed
    }
}

// MARK: - Web archive

enum WebArchive {
    /// A Safari web archive holding one HTML page.
    static func data(html: String) throws -> Data {
        let main: [String: Any] = [
            "WebResourceData": Data(html.utf8),
            "WebResourceFrameName": "",
            "WebResourceMIMEType": "text/html",
            "WebResourceTextEncodingName": "UTF-8",
            "WebResourceURL": "about:blank"
        ]
        return try PropertyListSerialization.data(fromPropertyList: ["WebMainResource": main],
                                                  format: .binary, options: 0)
    }
}

// MARK: - Icons

extension ImageCodec {
    /// A Windows icon holding the image as PNG, scaled to fit 256 × 256 as the format requires.
    static func ico(from data: Data) throws -> Data {
        let size = pixelSize(of: data)
        let limit = max(size?.width ?? 0, size?.height ?? 0) > 256 ? 256 : 0
        let png = try encode(data, as: "png", quality: 1, maxDimension: limit)
        guard let final = pixelSize(of: png), final.width <= 256, final.height <= 256 else {
            throw SaveError.conversionFailed
        }
        var icon = Data()
        func append16(_ value: Int) { icon.append(contentsOf: [UInt8(value & 0xFF), UInt8((value >> 8) & 0xFF)]) }
        func append32(_ value: Int) { append16(value & 0xFFFF); append16((value >> 16) & 0xFFFF) }
        append16(0)                              // reserved
        append16(1)                              // type: icon
        append16(1)                              // one image
        icon.append(UInt8(final.width % 256))    // 0 means 256
        icon.append(UInt8(final.height % 256))
        icon.append(0)                           // no palette
        icon.append(0)                           // reserved
        append16(1)                              // colour planes
        append16(32)                             // bits per pixel
        append32(png.count)
        append32(22)                             // offset of the image data
        icon.append(png)
        return icon
    }
}

// MARK: - Reading files back

/// The reverse of a save: what a file would be if it had been copied as content.
enum FileReader {
    static let textLimit = 20 * 1024 * 1024

    static func content(of url: URL) throws -> ClipboardContent {
        let values = try url.resourceValues(forKeys: [.isDirectoryKey, .contentTypeKey, .fileSizeKey])
        guard values.isDirectory != true else { throw SaveError.unreadableFile }
        let type = values.contentType ?? UTType(filenameExtension: url.pathExtension)
        let data = try Data(contentsOf: url)
        guard !data.isEmpty else { throw SaveError.nothingToSave }

        if let type {
            if type.conforms(to: .pdf) { return .pdf(data) }
            if type.conforms(to: .rtf), NSAttributedString(rtf: data, documentAttributes: nil) != nil {
                return .richText(data)
            }
            if type.conforms(to: .image), !type.conforms(to: .svg), ImageCodec.pixelSize(of: data) != nil {
                return .image(data)
            }
            if type.conforms(to: .internetLocation) || url.pathExtension.lowercased() == "webloc",
               let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
               let link = plist["URL"] as? String {
                return .text(link)
            }
        }
        guard data.count <= textLimit, !data.contains(0),
              let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .utf16),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw SaveError.unreadableFile
        }
        return .text(text)
    }
}
