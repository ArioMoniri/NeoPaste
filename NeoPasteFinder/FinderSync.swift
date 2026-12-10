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
        item.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: nil)
        menu.addItem(item)
        return menu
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
