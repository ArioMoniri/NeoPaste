//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import Foundation
import Testing
@testable import NeoPaste

struct SmartFormatTests {
    @Test func detectsLinks() {
        #expect(SmartFormat.detect("https://example.com/a?b=1")?.ext == "webloc")
        #expect(SmartFormat.detect("see https://example.com") == nil)
    }

    @Test func detectsStructuredText() {
        #expect(SmartFormat.detect("{\"a\": [1, 2]}")?.ext == "json")
        #expect(SmartFormat.detect("{not json}") == nil)
        #expect(SmartFormat.detect("<svg xmlns=\"http://www.w3.org/2000/svg\"></svg>")?.ext == "svg")
        #expect(SmartFormat.detect("<!DOCTYPE html><html></html>")?.ext == "html")
        #expect(SmartFormat.detect("<?xml version=\"1.0\"?><a/>")?.ext == "xml")
        #expect(SmartFormat.detect("# Title\n\nSome text")?.ext == "md")
    }

    @Test func detectsCode() {
        #expect(SmartFormat.detect("import SwiftUI\n\nstruct A: View {\n    var body: some View {\n        Text(\"hi\")\n    }\n}")?.ext == "swift")
        #expect(SmartFormat.detect("def main():\n    print(\"hi\")\n\nif __name__ == \"__main__\":\n    main()")?.ext == "py")
        #expect(SmartFormat.detect("const a = 1;\nfunction go() {\n  console.log(a);\n}")?.ext == "js")
        #expect(SmartFormat.detect("#!/bin/bash\necho hi")?.ext == "sh")
        #expect(SmartFormat.detect("SELECT id, name\nFROM users\nWHERE id = 1;")?.ext == "sql")
        #expect(SmartFormat.detect("Let me know when you are free.\nFrom there we can plan the import of the data.") == nil)
        #expect(SmartFormat.detect("Shopping:\nmilk,\neggs,\nbread") == nil)
    }

    @Test func detectsTables() {
        #expect(SmartFormat.detect("a\tb\n1\t2")?.ext == "csv")
        #expect(SmartFormat.detect("a,b\n1,2\n3,4")?.ext == "csv")
        #expect(SmartFormat.detect("Hello, world.\nThis is prose, mostly, really.") == nil)
    }

    @Test func plainTextStaysPlain() {
        #expect(SmartFormat.detect("just some words") == nil)
        #expect(SmartFormat.detect("   ") == nil)
    }
}

struct FileNamerTests {
    @Test func fillsTemplate() {
        let date = Date(timeIntervalSince1970: 0)
        let name = FileNamer.name(template: "{type}-{n}", type: "Image", date: date, counter: 7)
        #expect(name == "Image-7")
        let dated = FileNamer.name(template: "{date}", type: "Text", date: date)
        #expect(dated.count == 10 && dated.contains("-"))
    }

    @Test func namesFilesFromText() {
        let date = Date(timeIntervalSince1970: 0)
        #expect(FileNamer.snippet(from: "\n  Meeting notes: Q3/Q4 plan!\nsecond line") == "Meeting notes Q3 Q4 plan")
        #expect(FileNamer.snippet(from: " \n ... ") == nil)
        let long = FileNamer.snippet(from: String(repeating: "word ", count: 30))
        #expect((long?.count ?? 99) <= 40)
        #expect(FileNamer.name(template: "{text}", type: "Text", date: date, text: "Hello, world") == "Hello world")
        #expect(FileNamer.name(template: "{text}", type: "Image", date: date) == "Image")
    }

    @Test func sanitizesIllegalCharacters() {
        #expect(FileNamer.sanitize("a/b:c") == "a-b-c")
        #expect(FileNamer.sanitize("..hidden") == "hidden")
        #expect(FileNamer.sanitize("   ") == "Clipboard")
    }

    @Test func avoidsOverwriting() {
        let taken: Set<String> = ["/tmp/x/Note.txt", "/tmp/x/Note 2.txt"]
        let url = FileNamer.unique(URL(fileURLWithPath: "/tmp/x/Note.txt")) { taken.contains($0.path) }
        #expect(url.lastPathComponent == "Note 3.txt")
        let free = FileNamer.unique(URL(fileURLWithPath: "/tmp/x/Other.txt")) { taken.contains($0.path) }
        #expect(free.lastPathComponent == "Other.txt")
    }
}

struct VersionTests {
    @Test func comparesVersions() {
        #expect(Version.isNewer("v1.5.0", than: "1.4"))
        #expect(Version.isNewer("1.10", than: "1.9.9"))
        #expect(!Version.isNewer("1.5", than: "1.5.0"))
        #expect(!Version.isNewer("v1.4.0", than: "1.5.0"))
    }

    @Test func measuresHowFarBehind() {
        #expect(Version.staleness(of: "1.8.4", behind: "1.8.4") == 0)
        #expect(Version.staleness(of: "1.9.0", behind: "1.8.4") == 0)
        #expect(abs(Version.staleness(of: "1.8.3", behind: "1.8.4") - 0.3) < 0.001)
        #expect(Version.staleness(of: "1.8.3", behind: "1.8.6") < Version.staleness(of: "1.6.0", behind: "1.8.0"))
        #expect(Version.staleness(of: "1.8.4", behind: "2.0.0") == 1)
        #expect(Version.staleness(of: "1.2.0", behind: "1.9.0") == 1)
    }
}

@MainActor
struct CodecTests {
    #if !APPSTORE
    @Test func summarisesReleaseNotes() {
        let notes = "## What’s new\n\n- **Batch Mode.** Saves every copy.\n- Smart formats for code\n- A third thing"
        #expect(Updater.highlights(of: notes) == "Batch Mode and 2 more")
        #expect(Updater.highlights(of: "- HTML and rich text can be saved as Markdown, with headings") == "HTML and rich text can be saved as…")
        #expect(Updater.highlights(of: "No bullets here") == "")
    }

    @Test func groupsReleaseNotes() {
        let notes = """
        > **Unsigned preview build.**

        ### Added

        - **Copy a File’s Contents**: the reverse of a save.
        - New formats: web archive
          and Windows icon.

        ### Fixed

        - A crash.

        ---

        SHA-256:
        - not an item
        """
        let sections = ReleaseNotes.sections(of: notes)
        #expect(sections.map(\.title) == ["Added", "Fixed"])
        #expect(sections[0].items == [
            ReleaseNotes.Item(title: "Copy a File’s Contents", text: "The reverse of a save."),
            ReleaseNotes.Item(title: nil, text: "New formats: web archive and Windows icon."),
        ])
        #expect(sections[1].items.count == 1)
    }
    #endif

    private func samplePNG(width: Int = 40, height: Int = 20) -> Data {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        return rep.representation(using: .png, properties: [:])!
    }

    @Test func convertsImages() throws {
        let png = samplePNG()
        #expect(ImageCodec.pixelSize(of: png) == ImageCodec.PixelSize(width: 40, height: 20))
        #expect(try ImageCodec.encode(png, as: "png", quality: 0.8, maxDimension: 0) == png)
        let jpeg = try ImageCodec.encode(png, as: "jpg", quality: 0.8, maxDimension: 0)
        #expect(jpeg.prefix(2) == Data([0xFF, 0xD8]))
        let small = try ImageCodec.encode(png, as: "png", quality: 0.8, maxDimension: 10)
        #expect(ImageCodec.pixelSize(of: small)?.width == 10)
        let pdf = try ImageCodec.encode(png, as: "pdf", quality: 0.8, maxDimension: 0)
        #expect(String(decoding: pdf.prefix(4), as: UTF8.self) == "%PDF")
    }

    @Test func editsImages() throws {
        let png = samplePNG() // 40 × 20
        let rotated = try #require(ImageCodec.apply(.rotateRight, to: png))
        #expect(ImageCodec.pixelSize(of: rotated) == ImageCodec.PixelSize(width: 20, height: 40))
        let back = try #require(ImageCodec.apply(.rotateLeft, to: rotated))
        #expect(ImageCodec.pixelSize(of: back) == ImageCodec.PixelSize(width: 40, height: 20))
        let flipped = try #require(ImageCodec.apply(.flipHorizontal, to: png))
        #expect(ImageCodec.pixelSize(of: flipped) == ImageCodec.PixelSize(width: 40, height: 20))
        let cropped = try #require(ImageCodec.apply(.crop(CGRect(x: 0.25, y: 0, width: 0.5, height: 0.5)), to: png))
        #expect(ImageCodec.pixelSize(of: cropped) == ImageCodec.PixelSize(width: 20, height: 10))
        let half = try #require(ImageCodec.apply(.scale(0.5), to: png))
        #expect(ImageCodec.pixelSize(of: half) == ImageCodec.PixelSize(width: 20, height: 10))
        #expect(ImageCodec.apply(.crop(.zero), to: png) == nil)
        #expect(ImageCodec.apply(.rotateLeft, to: Data("not an image".utf8)) == nil)
    }

    /// The recognition itself needs Vision's language model, which hosted CI runners do not
    /// always have, so only the plumbing around it is checked here.
    @Test func offersTextInImages() {
        let png = samplePNG()
        #expect(SmartFormat.formats(for: .image(png)).contains("ocr"))
        #expect(!SmartFormat.formats(for: .text("a")).contains("ocr"))
        #expect(FileSaver.fileExtension(for: "ocr", content: .image(png)) == "txt")
        #expect(throws: (any Error).self) { try TextRecognizer.text(in: Data("not an image".utf8)) }
    }

    @Test func filtersBatchCopies() {
        #expect(BatchFilter.everything.accepts(.text("a")))
        #expect(!BatchFilter.everything.accepts(.empty))
        #expect(BatchFilter.text.accepts(.richText(Data())))
        #expect(!BatchFilter.text.accepts(.image(Data())))
        #expect(BatchFilter.images.accepts(.image(Data())))
        #expect(BatchFilter.files.accepts(.files([URL(fileURLWithPath: "/tmp/a")])))
        #expect(!BatchFilter.files.accepts(.text("a")))
    }

    @Test func cleansUpText() {
        #expect(TextTools.trimLineEnds("a  \nb\t\n c") == "a\nb\n c")
        #expect(TextTools.removeEmptyLines("a\n\n  \nb") == "a\nb")
        #expect(TextTools.removeDuplicateLines("a\nb\na\nc\nb") == "a\nb\nc")
        #expect(TextTools.sortLines("item 10\nitem 2\nitem 1") == "item 1\nitem 2\nitem 10")
    }

    @Test func picksMenuBarSymbol() {
        #expect(StatusMenuController.symbol(for: .empty) == "doc.on.clipboard")
        #expect(StatusMenuController.symbol(for: .image(Data())) == "photo")
        #expect(StatusMenuController.symbol(for: .text("https://example.com")) == "link")
        #expect(StatusMenuController.symbol(for: .text("just some words")) == "text.alignleft")
        #expect(StatusMenuController.symbol(for: .files([URL(fileURLWithPath: "/a"), URL(fileURLWithPath: "/b")])) == "doc.on.doc")
    }

    @Test func convertsText() throws {
        #expect(TextCodec.csv(from: "a\tb,c\n1\t2") == "a,\"b,c\"\n1,2")
        let webloc = try TextCodec.encode(plain: "https://example.com", rich: nil, as: "webloc")
        let plist = try PropertyListSerialization.propertyList(from: webloc, format: nil) as? [String: String]
        #expect(plist?["URL"] == "https://example.com")
        let pdf = try TextCodec.encode(plain: String(repeating: "line\n", count: 300), rich: nil, as: "pdf")
        #expect(String(decoding: pdf.prefix(4), as: UTF8.self) == "%PDF")
        let html = try TextCodec.encode(plain: "a < b", rich: nil, as: "html")
        #expect(String(decoding: html, as: UTF8.self).contains("a &lt; b"))
    }

    @Test func convertsHTMLToMarkdown() {
        let html = """
        <html><head><title>x</title><style>p { color: red }</style></head><body>
        <h1>Title</h1>
        <p>Some <strong>bold</strong> and <em>soft</em> text with a <a href="https://example.com">link</a>.</p>
        <ul><li>one</li><li>two</li></ul>
        <ol><li>first</li><li>second</li></ol>
        <pre><code>let a = 1 &lt; 2</code></pre>
        <p>Fish &amp; chips &#8212; &#x41;</p>
        </body></html>
        """
        let markdown = Markdown.from(html: html)
        #expect(markdown.hasPrefix("# Title\n\n"))
        #expect(markdown.contains("Some **bold** and *soft* text with a [link](https://example.com)."))
        #expect(markdown.contains("- one\n- two"))
        #expect(markdown.contains("1. first\n2. second"))
        #expect(markdown.contains("```\nlet a = 1 < 2\n```"))
        #expect(markdown.contains("Fish & chips — A"))
        #expect(!markdown.contains("color: red") && !markdown.contains("<p>") && !markdown.contains("</"))
        #expect(!markdown.contains("\n\n\n"))
    }

    @Test func convertsRichTextToMarkdown() {
        let rich = NSMutableAttributedString(string: "Heading\n", attributes: [.font: NSFont.boldSystemFont(ofSize: 24)])
        rich.append(NSAttributedString(string: "plain ", attributes: [.font: NSFont.systemFont(ofSize: 13)]))
        rich.append(NSAttributedString(string: "bold", attributes: [.font: NSFont.boldSystemFont(ofSize: 13)]))
        rich.append(NSAttributedString(string: " and ", attributes: [.font: NSFont.systemFont(ofSize: 13)]))
        rich.append(NSAttributedString(string: "a link", attributes: [
            .font: NSFont.systemFont(ofSize: 13), .link: URL(string: "https://example.com")!
        ]))
        #expect(Markdown.from(attributed: rich) == "# Heading\n\nplain **bold** and [a link](https://example.com)\n")
    }

    @Test func convertsTablesToJSON() throws {
        #expect(TableCodec.rows(from: "a,b\n\"x, y\",\"say \"\"hi\"\"\"\n") == [["a", "b"], ["x, y", "say \"hi\""]])
        let json = try TableCodec.json(from: "name\tage\tzip\tok\nAda\t36\t01234\ttrue\nBob\t\t99\tfalse")
        let rows = try #require(try JSONSerialization.jsonObject(with: json) as? [[String: Any]])
        #expect(rows.count == 2)
        #expect(rows[0]["name"] as? String == "Ada")
        #expect(rows[0]["age"] as? Int == 36)
        #expect(rows[0]["zip"] as? String == "01234")
        #expect(rows[0]["ok"] as? Bool == true)
        #expect(rows[1]["age"] is NSNull)
        #expect(throws: (any Error).self) { try TableCodec.json(from: "only one row") }
        // Offered for tables only, and used by the text encoder.
        #expect(SmartFormat.formats(for: .text("a,b\n1,2\n3,4")).contains("json"))
        #expect(!SmartFormat.formats(for: .text("plain words")).contains("json"))
        let encoded = try TextCodec.encode(plain: "a,b\n1,2\n3,4", rich: nil, as: "json")
        #expect((try JSONSerialization.jsonObject(with: encoded) as? [[String: Any]])?.count == 2)
    }

    @Test func writesExtraFormats() throws {
        #expect(SmartFormat.detect("BEGIN:VCALENDAR\nVERSION:2.0\nEND:VCALENDAR")?.ext == "ics")
        #expect(SmartFormat.detect("BEGIN:VCARD\nVERSION:3.0\nEND:VCARD")?.ext == "vcf")

        let page = "<!DOCTYPE html><html><body><p>Hi</p></body></html>"
        #expect(SmartFormat.formats(for: .text(page)).contains("webarchive"))
        let archive = try TextCodec.encode(plain: page, rich: nil, as: "webarchive")
        let plist = try #require(try PropertyListSerialization.propertyList(from: archive, format: nil) as? [String: Any])
        let main = try #require(plist["WebMainResource"] as? [String: Any])
        #expect(main["WebResourceData"] as? Data == Data(page.utf8))
        #expect(String(decoding: try TextCodec.encode(plain: page, rich: nil, as: "md"), as: UTF8.self) == "Hi\n")

        let big = samplePNG(width: 600, height: 300)
        let icon = try ImageCodec.encode(big, as: "ico", quality: 1, maxDimension: 0)
        #expect(icon.prefix(6) == Data([0, 0, 1, 0, 1, 0]))
        #expect(icon[6] == 0 && icon[7] == 128) // 256 × 128
        #expect(ImageCodec.pixelSize(of: icon.dropFirst(22)) == ImageCodec.PixelSize(width: 256, height: 128))
        #expect(SmartFormat.formats(for: .image(big)).contains("ico"))
    }

    @Test func readsFilesBack() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("neopaste-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }

        let text = folder.appendingPathComponent("note.md")
        try Data("# Hello".utf8).write(to: text)
        #expect(try FileReader.content(of: text) == .text("# Hello"))

        let png = samplePNG()
        let image = folder.appendingPathComponent("shot.png")
        try png.write(to: image)
        #expect(try FileReader.content(of: image) == .image(png))

        let link = try FileSaver.save(.text("https://example.com"), format: "webloc", into: folder)
        #expect(try FileReader.content(of: link) == .text("https://example.com"))

        let binary = folder.appendingPathComponent("blob.bin")
        try Data([0, 1, 2, 3, 0, 255]).write(to: binary)
        #expect(throws: SaveError.unreadableFile) { try FileReader.content(of: binary) }
        #expect(throws: (any Error).self) { try FileReader.content(of: folder) }
    }

    @Test func choosesReplacementFormat() {
        let png = samplePNG()
        #expect(SaveCoordinator.replacementFormat(for: URL(fileURLWithPath: "/tmp/a.png"), content: .image(png)) == "png")
        #expect(SaveCoordinator.replacementFormat(for: URL(fileURLWithPath: "/tmp/a.JPEG"), content: .image(png)) == "jpg")
        #expect(SaveCoordinator.replacementFormat(for: URL(fileURLWithPath: "/tmp/a.txt"), content: .image(png)) == nil)
        #expect(SaveCoordinator.replacementFormat(for: URL(fileURLWithPath: "/tmp/a.txt"), content: .text("hi")) == "txt")
        #expect(SaveCoordinator.replacementFormat(for: URL(fileURLWithPath: "/tmp/a.png"), content: .text("hi")) == nil)
        #expect(SaveCoordinator.replacementFormat(for: URL(fileURLWithPath: "/tmp/a.zip"),
                                                  content: .files([URL(fileURLWithPath: "/tmp/b")])) == nil)
    }

    @Test func ignoresCopiesItShouldNotKeep() {
        let plain: [NSPasteboard.PasteboardType] = [.string]
        let secret = plain + [NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")]
        #expect(ClipboardMonitor.keeps(types: plain, frontApp: "com.apple.Safari", excluded: [], paused: false))
        #expect(!ClipboardMonitor.keeps(types: plain, frontApp: "com.apple.Safari", excluded: [], paused: true))
        #expect(!ClipboardMonitor.keeps(types: plain, frontApp: "com.bank.app", excluded: ["com.bank.app"], paused: false))
        #expect(ClipboardMonitor.keeps(types: plain, frontApp: nil, excluded: ["com.bank.app"], paused: false))
        #expect(!ClipboardMonitor.keeps(types: secret, frontApp: nil, excluded: [], paused: false))
    }

    @Test func modifiersChangeOneSave() {
        #expect(StatusMenuController.override(for: []) == .none)
        #expect(StatusMenuController.override(for: [.option]) == .askWhere)
        #expect(StatusMenuController.override(for: [.shift]) == .review)
        #expect(StatusMenuController.override(for: [.option, .shift]) == .askWhere)
    }

    @Test func remembersChosenFormat() {
        let defaults = UserDefaults.standard
        let before = (defaults.object(forKey: Keys.rememberFormat), defaults.object(forKey: Keys.lastFormats),
                      defaults.object(forKey: Keys.imageFormat))
        defer {
            defaults.set(before.0, forKey: Keys.rememberFormat)
            defaults.set(before.1, forKey: Keys.lastFormats)
            defaults.set(before.2, forKey: Keys.imageFormat)
        }
        let png = samplePNG()
        defaults.set("png", forKey: Keys.imageFormat)
        defaults.set(true, forKey: Keys.rememberFormat)
        defaults.removeObject(forKey: Keys.lastFormats)
        #expect(SmartFormat.defaultFormat(for: .image(png)) == "png")
        SmartFormat.noteChosen("heic", for: .image(png))
        #expect(SmartFormat.defaultFormat(for: .image(png)) == "heic")
        // Reading text out of one image is not a habit, and what was recognised still wins for text.
        SmartFormat.noteChosen("ocr", for: .image(png))
        #expect(SmartFormat.defaultFormat(for: .image(png)) == "heic")
        defaults.set(false, forKey: Keys.rememberFormat)
        #expect(SmartFormat.defaultFormat(for: .image(png)) == "png")
    }

    @Test func savesFilesWithoutOverwriting() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("neopaste-tests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let first = try FileSaver.save(.text("one"), format: "txt", into: folder)
        let second = try FileSaver.save(.text("two"), format: "txt", into: folder)
        #expect(first != second)
        #expect(try String(contentsOf: first, encoding: .utf8) == "one")
        try FileSaver.append("three", to: first)
        #expect(try String(contentsOf: first, encoding: .utf8) == "one\n\nthree")

        let zip = try FileSaver.save(.files([first, second]), format: "zip", into: folder)
        #expect((try zip.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) > 0)
        let copies = try FileSaver.save(.files([first, second]), format: "folder", into: folder)
        #expect(try FileManager.default.contentsOfDirectory(atPath: copies.path).count == 2)
    }
}

@MainActor
struct BatchDocumentTests {
    private func png() -> Data {
        let image = NSImage(size: NSSize(width: 4, height: 3), flipped: false) { rect in
            NSColor.red.setFill(); rect.fill(); return true
        }
        let rep = NSBitmapImageRep(data: image.tiffRepresentation!)!
        return rep.representation(using: .png, properties: [:])!
    }

    @Test func skipsRepeatsAndFilteredCopies() {
        #expect(SaveCoordinator.batchTakes(.text("a"), filter: .everything, skipRepeats: true, last: nil))
        #expect(!SaveCoordinator.batchTakes(.text("a"), filter: .everything, skipRepeats: true, last: .text("a")))
        #expect(SaveCoordinator.batchTakes(.text("a"), filter: .everything, skipRepeats: false, last: .text("a")))
        #expect(!SaveCoordinator.batchTakes(.text("a"), filter: .images, skipRepeats: true, last: nil))
    }

    @Test func rendersRichTextAsSimpleHTML() {
        let text = NSMutableAttributedString(string: "Hi <you> ", attributes: [.font: NSFont.systemFont(ofSize: 13)])
        text.append(NSAttributedString(string: "bold", attributes: [.font: NSFont.boldSystemFont(ofSize: 13)]))
        text.append(NSAttributedString(string: " link", attributes: [.link: URL(string: "https://example.com")!]))
        let html = BatchRender.html(from: text)
        #expect(html.contains("Hi &lt;you&gt; "))
        #expect(html.contains("<strong>bold</strong>"))
        #expect(html.contains("<a href=\"https://example.com\"> link</a>"))
    }

    @Test func writesOneHTMLPageWithEverything() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("neopaste-batch-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let document = BatchDocument(kind: .html, url: folder.appendingPathComponent("Run.html"), labels: true)
        try document.add(.text("first <copy>"), app: "Safari", date: Date())
        try document.add(.image(png()), app: nil, date: Date())
        try document.add(.files([URL(fileURLWithPath: "/tmp/a b.txt")]), app: "Finder", date: Date())
        #expect(document.count == 3)
        let html = try String(contentsOf: document.url, encoding: .utf8)
        #expect(html.contains("<pre>first &lt;copy&gt;</pre>"))
        #expect(html.contains("· Safari"))
        #expect(html.contains("data:image/png;base64,"))
        #expect(html.contains("width=\"4\" height=\"3\""))
        #expect(html.contains("file:///tmp/a%20b.txt"))
        #expect(html.contains("3 items"))
    }

    @Test func writesMarkdownWithImagesBeside() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("neopaste-batch-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let document = BatchDocument(kind: .md, url: folder.appendingPathComponent("Run.md"), labels: false)
        try document.add(.text("note"), app: nil, date: Date())
        try document.add(.image(png()), app: nil, date: Date())
        let markdown = try String(contentsOf: document.url, encoding: .utf8)
        #expect(markdown == "# Run\n\nnote\n\n---\n\n![Image 002.png](Run%20files/Image%20002.png)\n")
        #expect(FileManager.default.fileExists(atPath: document.assetsFolder.appendingPathComponent("Image 002.png").path))
    }

    @Test func writesPlainTextAndRTFD() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("neopaste-batch-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let text = BatchDocument(kind: .txt, url: folder.appendingPathComponent("Run.txt"), labels: false)
        try text.add(.text("one"), app: nil, date: Date())
        try text.add(.image(png()), app: nil, date: Date())
        #expect(try String(contentsOf: text.url, encoding: .utf8) == "one\n\n[Image 4×3]\n")

        let rich = BatchDocument(kind: .rtfd, url: folder.appendingPathComponent("Run.rtfd"), labels: true)
        try rich.add(.text("hello"), app: "Notes", date: Date())
        try rich.add(.image(png()), app: nil, date: Date())
        let contents = try FileManager.default.contentsOfDirectory(atPath: rich.url.path)
        #expect(contents.contains("TXT.rtf"))
        #expect(contents.contains("Image 002.png"))
    }
}

struct OnlineContentTests {
    private func repoFile(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test func readsTheRepositoryIssueForms() throws {
        let bug = try #require(IssueForm(id: "bug_report", yaml: try repoFile(".github/ISSUE_TEMPLATE/bug_report.yml")))
        #expect(bug.name == "Bug report")
        #expect(bug.labels == ["bug"])
        #expect(bug.fields.first?.kind == .markdown)
        #expect(bug.fields.first?.value.contains("Thanks for taking the time") == true)
        let steps = try #require(bug.fields.first { $0.id == "steps" })
        #expect(steps.kind == .textarea && steps.required)
        #expect(steps.placeholder.hasPrefix("1. Copy"))
        let build = try #require(bug.fields.first { $0.id == "build" })
        #expect(build.options == ["Direct download", "Mac App Store", "Homebrew"])
        let logs = try #require(bug.fields.first { $0.id == "logs" })
        #expect(!logs.required)

        let feature = try #require(IssueForm(id: "feature_request", yaml: try repoFile(".github/ISSUE_TEMPLATE/feature_request.yml")))
        #expect(feature.labels == ["enhancement"])
        #expect(feature.fields.filter(\.required).count == 2)
    }

    @Test func writesTheIssueLikeGitHub() {
        let form = IssueForm(id: "x", name: "X", about: "", labels: [], fields: [
            .init(id: "a", kind: .textarea, label: "What happened", description: "", placeholder: "", options: [], required: true, value: ""),
            .init(id: "b", kind: .input, label: "Version", description: "", placeholder: "", options: [], required: false, value: "")
        ])
        #expect(form.missing(values: [:]) == ["What happened"])
        #expect(form.missing(values: ["a": " text "]).isEmpty)
        #expect(form.body(values: ["a": "It broke"]) == "### What happened\n\nIt broke\n\n### Version\n\n_No response_")
    }

    @Test func parsesYAMLShapes() throws {
        let yaml = """
        name: "Quoted"   # comment
        labels: [one, "two"]
        flag: true
        list:
        - a
        - b
        nested:
          text: >
            folded
            lines
          deeper:
            - key: value
              other: 2
        """
        let root = try #require(MiniYAML.parse(yaml) as? [String: Any])
        #expect(root["name"] as? String == "Quoted")
        #expect((root["labels"] as? [Any])?.compactMap { $0 as? String } == ["one", "two"])
        #expect(root["flag"] as? Bool == true)
        #expect((root["list"] as? [Any])?.count == 2)
        let nested = try #require(root["nested"] as? [String: Any])
        #expect(nested["text"] as? String == "folded lines")
        let first = try #require((nested["deeper"] as? [Any])?.first as? [String: Any])
        #expect(first["key"] as? String == "value")
        #expect(first["other"] as? String == "2")
    }

    @Test func readsReleasesAndSkipsDrafts() throws {
        let json = """
        [{"tag_name": "v1.7.0", "body": "### Added\\n\\n- Thing", "published_at": "2026-12-07T07:10:00Z"},
         {"tag_name": "v1.8.0-beta", "body": "", "published_at": null, "prerelease": true},
         {"tag_name": "v1.6.1", "body": null, "published_at": "2026-12-07T01:00:00Z", "draft": false}]
        """
        let releases = try OnlineContent.parseReleases(Data(json.utf8))
        #expect(releases.map(\.version) == ["1.7.0", "1.6.1"])
        #expect(releases[0].date != nil)
        #expect(ReleaseNotes.sections(of: releases[0].notes).first?.title == "Added")
    }

    @Test func splitsHelpPagesIntoBlocks() {
        let blocks = MarkdownBlocks.parse("""
        # Title

        Intro line one
        line two.

        ## Part
        - first
        1. step
        | A | B |
        | --- | --- |
        | 1 | 2 |
        ```
        code
        ```
        """, dropTitle: true)
        #expect(blocks == [
            .paragraph("Intro line one line two."), .heading(2, "Part"), .bullet("first"), .numbered("1", "step"),
            .table([["A", "B"], ["1", "2"]]), .code("code")
        ])
    }
}
