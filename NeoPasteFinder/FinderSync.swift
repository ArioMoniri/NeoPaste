//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import FinderSync

/// Adds "Paste as File" to Finder's right-click menu, in a window and on a folder. It hands the folder
/// to NeoPaste with a `neopaste://save` link, so the save works and looks like any other.
final class FinderSync: FIFinderSync {
    override init() {
        super.init()
        // Every folder: the menu is wanted wherever the user right-clicks.
        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/")]
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        guard menuKind == .contextualMenuForContainer || menuKind == .contextualMenuForItems else { return nil }
        let menu = NSMenu()
        let item = NSMenuItem(title: String(localized: "Paste as File"), action: #selector(pasteAsFile(_:)), keyEquivalent: "")
        // NeoPaste shares the symbol when it follows the clipboard (Settings → General).
        let symbol = UserDefaults(suiteName: "FF68N39FU5.com.Falcon.NeoPaste")?.string(forKey: "finderSymbol") ?? "doc.on.clipboard"
        item.image = Self.menuGlyph(symbol) ?? Self.menuGlyph("doc.on.clipboard")
        menu.addItem(item)
        return menu
    }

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

    /// Into the folder that was right-clicked, or else the folder the window shows.
    @objc private func pasteAsFile(_ sender: AnyObject?) {
        let controller = FIFinderSyncController.default()
        let selected = controller.selectedItemURLs() ?? []
        let folder = selected.count == 1 && selected[0].hasDirectoryPath ? selected[0] : controller.targetedURL()
        guard let folder else { return }
        var link = URLComponents()
        link.scheme = "neopaste"
        link.host = "save"
        link.queryItems = [URLQueryItem(name: "folder", value: folder.path)]
        if let url = link.url { NSWorkspace.shared.open(url) }
    }
}
