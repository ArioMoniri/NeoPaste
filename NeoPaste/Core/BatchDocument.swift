//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit

/// One file that a Batch Mode run fills with everything copied, in order: text, rich text,
/// images, PDFs and file links. It is rewritten after every copy, so it can be opened mid-run.
@MainActor
final class BatchDocument {
    enum Kind: String, CaseIterable, Identifiable {
        case rtfd, html, md, txt
        var id: String { rawValue }
        var title: String {
            switch self {
            case .rtfd: return String(localized: "Rich text with images (RTFD)")
            case .html: return String(localized: "Web page (HTML)")
            case .md: return String(localized: "Markdown")
            case .txt: return String(localized: "Plain text")
            }
        }
        var symbol: String {
            switch self {
            case .rtfd: return "doc.richtext"
            case .html: return "globe"
            case .md: return "text.badge.checkmark"
            case .txt: return "doc.plaintext"
            }
        }
    }

    let kind: Kind
    let url: URL
    private(set) var count = 0
    private let title: String
    private let labels: Bool
    private var fragments: [String] = []
    private let rich = NSMutableAttributedString()

    init(kind: Kind, url: URL, labels: Bool) {
        self.kind = kind
        self.url = url
        self.labels = labels
        title = url.deletingPathExtension().lastPathComponent
    }

    /// Where Markdown keeps the pictures and PDFs it links to.
    var assetsFolder: URL {
        url.deletingLastPathComponent().appendingPathComponent("\(title) files", isDirectory: true)
    }

    /// Adds `content` to the end and writes the document again.
    func add(_ content: ClipboardContent, app: String?, date: Date) throws {
        let piece = try BatchPiece(content, number: count + 1)
        let label = labels ? BatchRender.label(date: date, app: app) : nil
        switch kind {
        case .html:
            fragments.append(BatchRender.html(piece, label: label))
            try Data(BatchRender.htmlDocument(title: title, fragments: fragments).utf8).write(to: url, options: .atomic)
        case .md:
            if let asset = piece.asset {
                try FileManager.default.createDirectory(at: assetsFolder, withIntermediateDirectories: true)
                try asset.data.write(to: assetsFolder.appendingPathComponent(asset.name), options: .atomic)
            }
            fragments.append(BatchRender.markdown(piece, label: label, assets: assetsFolder.lastPathComponent))
            try Data(BatchRender.markdownDocument(title: title, fragments: fragments).utf8).write(to: url, options: .atomic)
        case .txt:
            fragments.append(BatchRender.plain(piece, label: label))
            try Data(BatchRender.plainDocument(fragments: fragments).utf8).write(to: url, options: .atomic)
        case .rtfd:
            appendRich(piece, label: label)
            let range = NSRange(location: 0, length: rich.length)
            guard let wrapper = rich.rtfdFileWrapper(from: range, documentAttributes: [.documentType: NSAttributedString.DocumentType.rtfd]) else {
                throw SaveError.conversionFailed
            }
            try wrapper.write(to: url, options: .atomic, originalContentsURL: nil)
        }
        count += 1
    }

    private func appendRich(_ piece: BatchPiece, label: String?) {
        let body: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13)]
        if rich.length > 0 { rich.append(NSAttributedString(string: "\n\n", attributes: body)) }
        if let label {
            rich.append(NSAttributedString(string: label + "\n", attributes: [
                .font: NSFont.systemFont(ofSize: 11, weight: .semibold), .foregroundColor: NSColor.secondaryLabelColor
            ]))
        }
        switch piece {
        case .text(let text):
            rich.append(NSAttributedString(string: text, attributes: body))
        case .rich(let attributed):
            rich.append(attributed)
        case .image(let asset), .pdf(let asset):
            let wrapper = FileWrapper(regularFileWithContents: asset.data)
            wrapper.preferredFilename = asset.name
            let attachment = NSTextAttachment(fileWrapper: wrapper)
            rich.append(NSAttributedString(attachment: attachment))
        case .files(let urls):
            for (index, file) in urls.enumerated() {
                if index > 0 { rich.append(NSAttributedString(string: "\n", attributes: body)) }
                var attributes = body
                attributes[.link] = file
                rich.append(NSAttributedString(string: file.path, attributes: attributes))
            }
        }
    }
}

/// One copy, made ready for a batch document: images as PNG, rich text decoded.
enum BatchPiece {
    struct Asset {
        let name: String
        let data: Data
        let mime: String
        var pixelSize: ImageCodec.PixelSize?
    }

    case text(String)
    case rich(NSAttributedString)
    case image(Asset)
    case pdf(Asset)
    case files([URL])

    init(_ content: ClipboardContent, number: Int) throws {
        switch content {
        case .text(let text):
            self = .text(text)
        case .richText(let data):
            guard let attributed = NSAttributedString(rtf: data, documentAttributes: nil) else { throw SaveError.conversionFailed }
            self = .rich(attributed)
        case .image(let data):
            // Copied images are often TIFF, which browsers can't show; PNG works everywhere.
            let png = try ImageCodec.encode(data, as: "png", quality: 1, maxDimension: 0)
            let size = ImageCodec.pixelSize(of: data)
            self = .image(Asset(name: String(format: "Image %03d.png", number), data: png, mime: "image/png", pixelSize: size))
        case .pdf(let data):
            self = .pdf(Asset(name: String(format: "Document %03d.pdf", number), data: data, mime: "application/pdf"))
        case .files(let urls):
            self = .files(urls)
        case .empty:
            throw SaveError.conversionFailed
        }
    }

    var asset: Asset? {
        switch self {
        case .image(let asset), .pdf(let asset): return asset
        default: return nil
        }
    }
}

/// Turns batch pieces into HTML, Markdown and plain text. Kept free of state so it can be tested.
enum BatchRender {
    static func label(date: Date, app: String?) -> String {
        let time = date.formatted(date: .omitted, time: .standard)
        guard let app, !app.isEmpty else { return time }
        return "\(time) · \(app)"
    }

    // MARK: HTML

    static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    static func html(_ piece: BatchPiece, label: String?) -> String {
        var out = "<section>\n"
        if let label { out += "<p class=\"meta\">\(escape(label))</p>\n" }
        switch piece {
        case .text(let text):
            out += "<pre>\(escape(text))</pre>\n"
        case .rich(let attributed):
            out += "<div class=\"rich\">\(html(from: attributed))</div>\n"
        case .image(let asset):
            let size = asset.pixelSize.map { " width=\"\($0.width)\" height=\"\($0.height)\"" } ?? ""
            out += "<img src=\"data:\(asset.mime);base64,\(asset.data.base64EncodedString())\" alt=\"\(escape(asset.name))\"\(size)>\n"
        case .pdf(let asset):
            out += "<object data=\"data:\(asset.mime);base64,\(asset.data.base64EncodedString())\" type=\"\(asset.mime)\">"
            out += "\(escape(asset.name))</object>\n"
        case .files(let urls):
            out += "<ul class=\"files\">\n"
            for file in urls {
                out += "<li><a href=\"\(escape(file.absoluteString))\">\(escape(file.path))</a></li>\n"
            }
            out += "</ul>\n"
        }
        return out + "</section>\n"
    }

    /// Bold, italic, underline, strikethrough and links: enough to keep the look of copied text
    /// without the style sheet AppKit's HTML export brings along.
    static func html(from attributed: NSAttributedString) -> String {
        var out = ""
        attributed.enumerateAttributes(in: NSRange(location: 0, length: attributed.length)) { attributes, range, _ in
            var text = escape((attributed.string as NSString).substring(with: range))
                .replacingOccurrences(of: "\n", with: "<br>\n")
            guard !text.isEmpty else { return }
            if let font = attributes[.font] as? NSFont {
                let traits = font.fontDescriptor.symbolicTraits
                if font.isFixedPitch { text = "<code>\(text)</code>" }
                if traits.contains(.italic) { text = "<em>\(text)</em>" }
                if traits.contains(.bold) { text = "<strong>\(text)</strong>" }
            }
            if let underline = attributes[.underlineStyle] as? Int, underline != 0, attributes[.link] == nil {
                text = "<u>\(text)</u>"
            }
            if let strike = attributes[.strikethroughStyle] as? Int, strike != 0 { text = "<s>\(text)</s>" }
            let link = (attributes[.link] as? URL)?.absoluteString ?? attributes[.link] as? String
            if let link { text = "<a href=\"\(escape(link))\">\(text)</a>" }
            out += text
        }
        return out
    }

    static func htmlDocument(title: String, fragments: [String]) -> String {
        """
        <!DOCTYPE html>
        <html lang="en"><head><meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <meta name="generator" content="NeoPaste">
        <title>\(escape(title))</title>
        <style>
        :root { color-scheme: light dark; }
        body { font: 15px/1.5 -apple-system, system-ui, sans-serif; max-width: 860px; margin: 40px auto; padding: 0 24px; }
        h1 { font-size: 22px; margin-bottom: 4px; }
        .count { color: GrayText; margin-top: 0; }
        section { border-top: 1px solid rgba(128,128,128,.3); padding: 14px 0; }
        .meta { color: GrayText; font-size: 12px; font-weight: 600; margin: 0 0 6px; }
        pre { white-space: pre-wrap; word-wrap: break-word; font: 13px/1.45 ui-monospace, Menlo, monospace; margin: 0; }
        img { max-width: 100%; height: auto; border-radius: 6px; }
        object { width: 100%; height: 70vh; border: 1px solid rgba(128,128,128,.3); border-radius: 6px; }
        .files { margin: 0; padding-left: 20px; }
        </style></head>
        <body>
        <h1>\(escape(title))</h1>
        <p class="count">\(fragments.count) \(fragments.count == 1 ? "item" : "items")</p>
        \(fragments.joined())</body></html>

        """
    }

    // MARK: Markdown

    static func markdown(_ piece: BatchPiece, label: String?, assets: String) -> String {
        var out = label.map { "**\($0)**\n\n" } ?? ""
        let folder = assets.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? assets
        switch piece {
        case .text(let text):
            out += text
        case .rich(let attributed):
            out += Markdown.from(attributed: attributed)
        case .image(let asset):
            let name = asset.name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? asset.name
            out += "![\(asset.name)](\(folder)/\(name))"
        case .pdf(let asset):
            let name = asset.name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? asset.name
            out += "[\(asset.name)](\(folder)/\(name))"
        case .files(let urls):
            out += urls.map { "- [\($0.lastPathComponent)](\($0.absoluteString))" }.joined(separator: "\n")
        }
        return out.trimmingCharacters(in: .newlines)
    }

    static func markdownDocument(title: String, fragments: [String]) -> String {
        "# \(title)\n\n" + fragments.joined(separator: "\n\n---\n\n") + "\n"
    }

    // MARK: Plain text

    static func plain(_ piece: BatchPiece, label: String?) -> String {
        var out = label.map { "[\($0)]\n" } ?? ""
        switch piece {
        case .text(let text): out += text
        case .rich(let attributed): out += attributed.string
        case .image(let asset):
            if let size = asset.pixelSize { out += "[Image \(size.width)×\(size.height)]" } else { out += "[Image]" }
        case .pdf: out += "[PDF document]"
        case .files(let urls): out += urls.map(\.path).joined(separator: "\n")
        }
        return out.trimmingCharacters(in: .newlines)
    }

    static func plainDocument(fragments: [String]) -> String {
        fragments.joined(separator: "\n\n") + "\n"
    }
}
