//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import Foundation
import UniformTypeIdentifiers

/// How the clipboard is added to the end of a file. Shared with the Finder extension, which offers
/// "Add Clipboard to …" only on files that can take it.
enum AppendKind: Equatable {
    /// Plain text, Markdown and code: after a blank line.
    case text
    /// CSV: the rows, without a header the file already starts with.
    case table
    /// RTF and RTFD: the styled text, and in RTFD pictures too.
    case rich
    /// PDF: a copied picture or PDF goes on as new pages.
    case pdf
    /// A picture: it and a copied picture or PDF become a new PDF next to it. The picture isn't changed.
    case image
    /// JSON, HTML, XML and anything that isn't text: adding to the end would break the file.
    case refused

    init(for url: URL) {
        let ext = url.pathExtension.lowercased()
        switch ext {
        case "csv": self = .table
        case "rtf", "rtfd": self = .rich
        case "pdf": self = .pdf
        case "png", "jpg", "jpeg", "heic", "heif", "tiff", "tif", "gif", "webp", "bmp": self = .image
        case "txt", "text", "md", "markdown", "log", "py", "js", "ts", "swift", "sh", "sql", "css", "c", "h": self = .text
        case "", "json", "html", "htm", "xhtml", "xml", "svg", "plist", "webloc", "ics", "vcf": self = .refused
        default:
            guard let type = UTType(filenameExtension: ext), type.conforms(to: .text),
                  ![UTType.json, .html, .xml, .propertyList].contains(where: { type.conforms(to: $0) }) else {
                self = .refused
                return
            }
            self = .text
        }
    }
}
