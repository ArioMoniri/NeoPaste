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
}

@MainActor
struct CodecTests {
    #if !APPSTORE
    @Test func summarisesReleaseNotes() {
        let notes = "## What’s new\n\n- **Batch Mode.** Saves every copy.\n- Smart formats for code\n- A third thing"
        #expect(Updater.highlights(of: notes) == "Batch Mode · Smart formats for code")
        #expect(Updater.highlights(of: "No bullets here") == "")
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

    @Test func readsTextInImages() throws {
        let size = NSSize(width: 640, height: 200)
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 640, pixelsHigh: 200,
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.white.setFill()
        NSRect(origin: .zero, size: size).fill()
        NSAttributedString(string: "HELLO NEOPASTE", attributes: [
            .font: NSFont.boldSystemFont(ofSize: 56), .foregroundColor: NSColor.black
        ]).draw(at: NSPoint(x: 30, y: 60))
        NSGraphicsContext.restoreGraphicsState()
        let png = try #require(rep.representation(using: .png, properties: [:]))
        let text = try TextRecognizer.text(in: png)
        #expect(text.uppercased().contains("HELLO"))
        #expect(throws: SaveError.noTextFound) { try TextRecognizer.text(in: samplePNG()) }
        #expect(SmartFormat.formats(for: .image(png)).contains("ocr"))
        #expect(FileSaver.fileExtension(for: "ocr", content: .image(png)) == "txt")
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
