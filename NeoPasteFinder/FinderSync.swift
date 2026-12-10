//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import FinderSync

/// Adds "Paste as File" to Finder's right-click menu, in a window, on a folder and on a file. It hands the
/// folder to NeoPaste with a `neopaste://save` link, so the save works and looks like any other. On one file
/// that can take more, a separate "Add Clipboard to …" adds to that file instead of making a new one.
final class FinderSync: FIFinderSync {
    private static let group = UserDefaults(suiteName: "FF68N39FU5.com.Falcon.NeoPaste")

    override init() {
        super.init()
        // Every folder: the menu is wanted wherever the user right-clicks.
        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/")]
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        guard menuKind == .contextualMenuForContainer || menuKind == .contextualMenuForItems else { return nil }
        let menu = NSMenu()
        let item = NSMenuItem(title: String(localized: "Paste as File"), action: #selector(pasteAsFile(_:)), keyEquivalent: "")
        // NeoPaste shares the symbol when it follows the clipboard (Settings → Location).
        let symbol = Self.group?.string(forKey: "finderSymbol") ?? "doc.on.clipboard"
        item.image = Self.menuGlyph(symbol) ?? Self.menuGlyph("doc.on.clipboard")
        menu.addItem(item)
        #if !APPSTORE
        // The App Store build may only change a file the user picks in a panel, so it doesn't offer this.
        if menuKind == .contextualMenuForItems, let file = Self.appendableSelection() {
            // A picture isn't changed: it and the clipboard make a new PDF, and the item says so.
            let title = AppendKind(for: file) == .image
                ? String(localized: "Combine with Clipboard into a PDF")
                : String(localized: "Add Clipboard to “\(file.lastPathComponent)”")
            let add = NSMenuItem(title: title, action: #selector(addToFile(_:)), keyEquivalent: "")
            add.image = Self.menuGlyph("text.append")
            menu.addItem(add)
        }
        #endif
        return menu
    }

    #if !APPSTORE
    /// The one selected file, when it is a kind NeoPaste can add to: text, a PDF or a picture.
    private static func appendableSelection() -> URL? {
        let selected = FIFinderSyncController.default().selectedItemURLs() ?? []
        guard selected.count == 1, let file = selected.first, AppendKind(for: file) != .refused else { return nil }
        // An RTFD is a folder on disk but one document to the user.
        guard !file.hasDirectoryPath || file.pathExtension.lowercased() == "rtfd" else { return nil }
        return file
    }

    /// Leaves the file for NeoPaste to take once, then asks it to add the clipboard. The path isn't in the
    /// link, so a web page opening the same link can't name a file.
    @objc private func addToFile(_ sender: AnyObject?) {
        guard let file = Self.appendableSelection(), let group = Self.group,
              let link = URL(string: "neopaste://append?from=finder") else { return }
        group.set(file.path, forKey: "finderAppendPath")
        group.set(Date(), forKey: "finderAppendDate")
        NSWorkspace.shared.open(link)
    }
    #endif

    /// A symbol drawn the way Finder's own menu icons are: a thin grey glyph for the current light or
    /// dark appearance. Drawn here, as Finder shows the menu's images as they are and would draw a
    /// template symbol solid black.
    private static func menuGlyph(_ name: String) -> NSImage? {
        guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 13, weight: .regular)) else { return nil }
        let size = NSSize(width: 16, height: 16)
        // One picture for ordinary displays and one for Retina, so it is sharp on both.
        // Retina first: Finder may only use the first picture it is given.
        let reps = [2, 1].compactMap { glyph(symbol, size: size, scale: CGFloat($0)) }
        guard !reps.isEmpty else { return nil }
        let image = NSImage(size: size)
        reps.forEach(image.addRepresentation)
        return image
    }

    private static func glyph(_ symbol: NSImage, size: NSSize, scale: CGFloat) -> NSBitmapImageRep? {
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                                            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        // Sized in points before drawing, so the drawing is in points at `scale` pixels each.
        bitmap.size = size
        guard let context = NSGraphicsContext(bitmapImageRep: bitmap) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = context
        context.imageInterpolation = .high
        NSApplication.shared.effectiveAppearance.performAsCurrentDrawingAppearance {
            let fitted = symbol.size
            // On whole pixels, so edges don't blur across two.
            let x = ((size.width - fitted.width) / 2 * scale).rounded() / scale
            let y = ((size.height - fitted.height) / 2 * scale).rounded() / scale
            symbol.draw(in: NSRect(x: x, y: y, width: fitted.width, height: fitted.height))
            NSColor.secondaryLabelColor.set()
            NSRect(origin: .zero, size: size).fill(using: .sourceIn)
        }
        return bitmap
    }

    /// Into the folder that was right-clicked, next to the file that was, or else into the folder the window shows.
    @objc private func pasteAsFile(_ sender: AnyObject?) {
        let controller = FIFinderSyncController.default()
        let selected = controller.selectedItemURLs() ?? []
        // Inside a selected folder; next to selected files, even in a list's expanded subfolder.
        let isFolder = selected.count == 1 && selected[0].hasDirectoryPath
            && (try? selected[0].resourceValues(forKeys: [.isPackageKey]).isPackage) != true
        let folder = isFolder ? selected[0] : selected.first?.deletingLastPathComponent() ?? controller.targetedURL()
        guard let folder else { return }
        var link = URLComponents()
        link.scheme = "neopaste"
        link.host = "save"
        link.queryItems = [URLQueryItem(name: "folder", value: folder.path)]
        if let url = link.url { NSWorkspace.shared.open(url) }
    }
}
