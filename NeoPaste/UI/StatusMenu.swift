//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import Combine
import QuartzCore

/// The menu-bar icon and its menu. The menu is rebuilt each time it opens.
@MainActor
final class StatusMenuController: NSObject, NSMenuDelegate {
    static let shared = StatusMenuController()

    private var item: NSStatusItem?
    private let monitor = ClipboardMonitor.shared
    private let saver = SaveCoordinator.shared
    private let shortcuts = ShortcutManager.shared
    private var cancellables = Set<AnyCancellable>()
    private var flashing = false
    private var flashTask: Task<Void, Never>?
    private var shownSymbol: String?
    /// The share menu's picker for the newest save, kept alive while the menu shows its item.
    private var sharePicker: NSSharingServicePicker?
    private var shareAccess: ShareAccess?

    private func makeItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        // A stable name lets macOS remember where the icon sits; forcing it visible brings back an
        // icon that an earlier crash or a drag left hidden.
        item.autosaveName = Self.autosaveName
        item.isVisible = true
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        item.menu = menu
        self.item = item
        shownSymbol = nil
        refreshIcon()
    }

    /// Shows or removes the icon to match Settings. Without it, NeoPaste works through its keyboard
    /// shortcuts, and opening the app again shows Settings. While Batch Mode or Pause is on the icon
    /// stays, since it is the only sign of them and the way to turn them off.
    private func applyVisibility() {
        if Prefs.showMenuBarIcon || saver.batchActive || monitor.paused {
            guard item == nil else { return }
            makeItem()
            if Prefs.showMenuBarIcon { checkIconShown() }
        } else if let item {
            NSStatusBar.system.removeStatusItem(item)
            self.item = nil
        }
    }

    /// Forgets where the icon was and puts it back at the left end of the menu-bar icons. If a
    /// menu-bar manager still keeps it out of sight, says so and offers to open that app.
    func resetIcon() {
        if let item { NSStatusBar.system.removeStatusItem(item) }
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: "NSStatusItem Preferred Position \(Self.autosaveName)")
        defaults.removeObject(forKey: "NSStatusItem Visible \(Self.autosaveName)")
        makeItem()
        checkIconShown(afterReset: true)
    }

    /// Menu-bar managers that hide icons by pushing them off the screen, and the settings pane
    /// where their layout is (the apps' own names, not translated).
    private struct Manager {
        let bundleID: String
        let name: String
        let pane: String
    }

    private static let managers = [
        Manager(bundleID: "com.stonerl.Thaw", name: "Thaw", pane: "Layout"),
        Manager(bundleID: "com.jordanbaird.Ice", name: "Ice", pane: "Menu Bar Layout"),
        Manager(bundleID: "com.surteesstudios.Bartender", name: "Bartender", pane: "Menu Bar Items")
    ]

    /// Whether the icon sits on a screen. A manager's hidden section puts it far to the left.
    private var iconOnScreen: Bool? {
        guard let window = item?.button?.window else { return nil }
        let point = NSPoint(x: window.frame.midX, y: window.frame.midY)
        return NSScreen.screens.contains { $0.frame.contains(point) }
    }

    /// The icon's frame on screen, or nil when it is removed or out of sight.
    var iconFrame: NSRect? {
        guard let item, item.isVisible, let frame = item.button?.window?.frame,
              let screen = NSScreen.screens.first(where: { $0.frame.contains(NSPoint(x: frame.midX, y: frame.midY)) })
        else { return nil }
        // On a display with a notch, icons that don't fit are placed behind the camera housing.
        if let notch = HUD.notchSpan(of: screen), frame.maxX > notch.lowerBound, frame.minX < notch.upperBound {
            return nil
        }
        return frame
    }

    /// Checks a few seconds after the icon appears, once the manager has placed it. At launch the
    /// note can be turned off; after Bring It Back it always shows.
    func checkIconShown(afterReset: Bool = false) {
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard let self, Prefs.showMenuBarIcon, self.iconOnScreen == false else { return }
            if !afterReset && UserDefaults.standard.bool(forKey: Keys.hiddenIconNoteOff) { return }
            let running = NSWorkspace.shared.runningApplications
            for manager in Self.managers {
                guard let app = running.first(where: {
                    $0.bundleIdentifier == manager.bundleID || $0.localizedName == manager.name
                }) else { continue }
                self.explainHiddenIcon(manager: manager, app: app, allowOptOut: !afterReset)
                return
            }
            self.explainHiddenIcon(allowOptOut: !afterReset)
        }
    }

    /// No known manager is running: the menu bar is probably too full, or the icon is behind the
    /// camera housing.
    private func explainHiddenIcon(allowOptOut: Bool) {
        let alert = NSAlert()
        alert.messageText = String(localized: "NeoPaste’s menu bar icon is out of sight")
        alert.informativeText = String(localized: "The menu bar may be too full, or the icon may sit behind the camera housing. Quit a menu bar app you don’t need, or hold ⌘ and drag icons to make room. To reach Settings, open NeoPaste again from Applications or Spotlight.")
        alert.addButton(withTitle: String(localized: "OK"))
        alert.showsSuppressionButton = allowOptOut
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
        if allowOptOut, alert.suppressionButton?.state == .on {
            UserDefaults.standard.set(true, forKey: Keys.hiddenIconNoteOff)
        }
    }

    private func explainHiddenIcon(manager: Manager, app: NSRunningApplication, allowOptOut: Bool) {
        // Only Thaw can be sent to its settings reliably (a documented link). Ice and Bartender
        // may not show anything when opened again, so for them the note just says where to go.
        let canOpen = manager.name == "Thaw"
        let alert = NSAlert()
        alert.messageText = String(localized: "\(manager.name) is hiding NeoPaste’s menu bar icon")
        alert.informativeText = String(localized: "\(manager.name) put the icon in its Hidden section. Open \(manager.name)’s settings from its menu bar icon, choose \(manager.pane), and drag NeoPaste up to the items that are shown. It stays in view from then on.")
        if canOpen {
            alert.addButton(withTitle: String(localized: "Open \(manager.name) Settings"))
            alert.addButton(withTitle: String(localized: "Not Now"))
        } else {
            alert.addButton(withTitle: String(localized: "OK"))
        }
        alert.showsSuppressionButton = allowOptOut
        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        if allowOptOut, alert.suppressionButton?.state == .on {
            UserDefaults.standard.set(true, forKey: Keys.hiddenIconNoteOff)
        }
        guard canOpen, response == .alertFirstButtonReturn else { return }
        // Thaw 3 opens its quick layout editor; Thaw 2 doesn't know that link, so it gets Settings.
        let version = app.bundleURL.flatMap { Bundle(url: $0)?.infoDictionary?["CFBundleShortVersionString"] as? String }
        let major = version.flatMap { Int($0.split(separator: ".").first ?? "") } ?? 0
        if let url = URL(string: major >= 3 ? "thaw://toggle-layout-editor" : "thaw://open-settings") {
            NSWorkspace.shared.open(url)
        }
    }

    private static let autosaveName = "NeoPasteStatusItem"

    func install() {
        applyVisibility()

        saver.$batchActive.combineLatest(saver.$batchCount)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.applyVisibility()
                self?.refreshIcon()
            }
            .store(in: &cancellables)
        #if !APPSTORE
        Updater.shared.$state
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refreshIcon() }
            .store(in: &cancellables)
        #endif
        // The icon can follow the clipboard, and that choice can change in Settings.
        monitor.$content
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refreshIcon() }
            .store(in: &cancellables)
        monitor.$paused
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.applyVisibility()
                self?.refreshIcon()
            }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.applyVisibility()
                self?.refreshIcon()
            }
            .store(in: &cancellables)
    }

    /// The symbol for what is on the clipboard, used when the icon follows the content.
    static func symbol(for content: ClipboardContent) -> String {
        switch content {
        case .empty: return "doc.on.clipboard"
        case .image: return "photo"
        case .pdf: return "doc.richtext"
        case .files(let urls): return urls.count == 1 ? "doc" : "doc.on.doc"
        case .richText: return "textformat"
        case .text(let text):
            switch SmartFormat.detect(text)?.ext {
            case "webloc": return "link"
            case "csv": return "tablecells"
            case nil, "md": return "text.alignleft"
            default: return "chevron.left.forwardslash.chevron.right"
            }
        }
    }

    /// Briefly shows a checkmark in the menu bar after a successful save, then returns to the
    /// usual icon. In Batch Mode the filled stack and its count already say it, so nothing changes.
    func flashSaved() {
        guard let item, !saver.batchActive else { return }
        flashTask?.cancel()
        // Hold the current width so neighbouring menu-bar items don't shift for a moment.
        if !flashing, let width = item.button?.frame.width, width > 0 {
            item.length = width
        }
        flashing = true
        refreshIcon()
        flashTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard !Task.isCancelled, let self else { return }
            self.flashing = false
            self.flashTask = nil
            self.refreshIcon()
        }
    }

    private func refreshIcon() {
        guard let item, let button = item.button else { return }
        let batch = saver.batchActive
        var symbol = batch ? "square.stack.3d.down.right.fill" : "doc.on.clipboard"
        var label = batch ? String(localized: "NeoPaste, Batch Mode on") : "NeoPaste"
        // Paused: the icon is dimmed, as menu-bar apps do when they are standing by.
        button.appearsDisabled = monitor.paused
        if !batch, Prefs.menuBarIcon == .content, !monitor.content.isEmpty {
            symbol = Self.symbol(for: monitor.content)
            label = String(localized: "NeoPaste, \(monitor.content.kind.lowercased()) on the clipboard")
        }
        #if !APPSTORE
        if !batch, Updater.shared.available != nil {
            symbol = "arrow.down.circle"
            label = String(localized: "NeoPaste, update available")
        }
        #endif
        let showsCheck = flashing && !batch
        if showsCheck {
            symbol = "checkmark.circle"
            label = String(localized: "NeoPaste, saved")
        } else if item.length != NSStatusItem.variableLength {
            item.length = NSStatusItem.variableLength
        }
        // Symbol changes cross-fade; the first icon and plain count updates appear directly.
        if let shownSymbol, shownSymbol != symbol, let layer = button.layer {
            let fade = CATransition()
            fade.type = .fade
            fade.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0.12 : 0.22
            fade.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            layer.add(fade, forKey: "neopaste.symbolSwap")
        }
        let title = batch && saver.batchCount > 0 ? " \(saver.batchCount)" : ""
        button.toolTip = monitor.paused ? String(localized: "NeoPaste — paused")
            : (batch ? String(localized: "NeoPaste — Batch Mode is saving every copy") : "NeoPaste")
        if monitor.paused { label = String(localized: "\(label), paused") }
        button.setAccessibilityLabel(label)
        if shownSymbol == symbol, button.title == title, button.image != nil { return }
        shownSymbol = symbol
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
        image?.isTemplate = true
        button.image = image
        button.imagePosition = .imageLeading
        button.title = title
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        // While a panel opened from this menu is up, the item that opened it is still running:
        // rebuilding now would free it under its own feet. Keep the menu as it is until then.
        if NSApp.modalWindow != nil, menu.numberOfItems > 0 { return }
        menu.removeAllItems()
        let content = monitor.content

        let header = NSMenuItem(title: content.isEmpty ? String(localized: "Clipboard is empty — copy something first")
                                : String(localized: "Clipboard: \(content.summary)"), action: nil, keyEquivalent: "")
        header.isEnabled = false
        header.image = NSImage(systemSymbolName: content.symbol, accessibilityDescription: nil)
        menu.addItem(header)
        menu.addItem(.separator())

        let save = add(menu, String(localized: "Save Now"), #selector(saveNow), enabled: !content.isEmpty, symbol: "square.and.arrow.down")
        if let combo = shortcuts.combos[.save], let key = combo.key?.description, key.count == 1 {
            save.keyEquivalent = key.lowercased()
            save.keyEquivalentModifierMask = combo.modifiers
        }

        save.toolTip = String(localized: "Hold ⌥ to choose where, ⇧ to review and edit first")
        #if !APPSTORE
        addFinderSelectionItems(menu, save: save, content: content)
        #endif

        let formats = SmartFormat.formats(for: content)
        let saveAs = NSMenuItem(title: String(localized: "Save As"), action: nil, keyEquivalent: "")
        saveAs.image = NSImage(systemSymbolName: "doc.badge.gearshape", accessibilityDescription: nil)
        saveAs.isEnabled = !formats.isEmpty
        if !formats.isEmpty {
            let sub = NSMenu()
            sub.autoenablesItems = false
            let preferred = SmartFormat.defaultFormat(for: content)
            for format in formats {
                let entry = add(sub, SmartFormat.title(for: format), #selector(saveAs(_:)))
                entry.representedObject = format
                entry.toolTip = String(localized: "Hold ⌥ to choose where, ⇧ to review and edit first")
                if format == preferred { entry.state = .on }
            }
            saveAs.submenu = sub
        }
        menu.addItem(saveAs)

        add(menu, String(localized: "Review and Edit…"), #selector(review), enabled: ReviewWindowController.canReview(content),
            symbol: "eye")

        if let last = saver.lastTextFile, FileSaver.canAppend(content, to: last) {
            let title = FileSaver.appendKind(for: last) == .image ? SaveCoordinator.appendTitle(for: last)
                : String(localized: "Append to “\(last.lastPathComponent)”")
            add(menu, title, #selector(append), symbol: "text.append")
        }
        if content.plainText != nil || content.isPictureOrPDF {
            add(menu, String(localized: "Append to Other File…"), #selector(appendToChosen), symbol: "text.append")
        }
        let trashNote = String(localized: "The old version goes to the Trash.")
        if let last = saver.lastSave, SaveCoordinator.replacementFormat(for: last, content: content) != nil {
            let replace = add(menu, String(localized: "Replace “\(last.lastPathComponent)” (Old One to Trash)"),
                              #selector(replaceLast), symbol: "arrow.triangle.2.circlepath")
            replace.toolTip = trashNote
        }
        if !content.isEmpty {
            let replace = add(menu, String(localized: "Replace Other File…"), #selector(replaceChosen),
                              symbol: "arrow.triangle.2.circlepath")
            replace.toolTip = trashNote
        }
        add(menu, String(localized: "Copy a File’s Contents…"), #selector(copyContents), symbol: "doc.on.clipboard")
        menu.addItem(.separator())

        if saver.batchActive {
            let stop = add(menu, String(localized: "Stop Batch Mode (\(saver.batchCount) saved)"), #selector(toggleBatch),
                           symbol: "stop.circle")
            setKey(of: stop, to: .toggleBatch)
            if saver.batchDocumentURL != nil {
                // Read-only: the next copy rewrites the document, so edits made now would be lost.
                let preview = add(menu, String(localized: "Preview Batch Document"), #selector(previewBatchDocument),
                                  symbol: "eye")
                preview.toolTip = String(localized: "Read-only until Batch Mode is off")
            } else if saver.batchCount > 0 {
                add(menu, String(localized: "Show Batch Folder"), #selector(showBatchFolder), symbol: "folder")
            }
        } else {
            let start = add(menu, String(localized: "Start Batch Mode"), #selector(toggleBatch),
                            symbol: "square.stack.3d.down.right")
            setKey(of: start, to: .toggleBatch)
            // Start a run in a chosen way without changing Settings.
            let startAs = NSMenuItem(title: String(localized: "Start Batch Mode Into"), action: nil, keyEquivalent: "")
            startAs.image = NSImage(systemSymbolName: "square.stack.3d.down.right", accessibilityDescription: nil)
            let sub = NSMenu()
            add(sub, String(localized: "A File for Each Copy"), #selector(startBatchFiles), symbol: "folder")
            sub.addItem(.separator())
            for kind in BatchDocument.Kind.allCases {
                let row = add(sub, kind.title, #selector(startBatchInto(_:)), symbol: kind.symbol)
                row.representedObject = kind.rawValue
                // The "into one document" shortcut starts the document kind chosen in Settings.
                if kind == Prefs.batchDocument { setKey(of: row, to: .batchDocument) }
            }
            startAs.submenu = sub
            menu.addItem(startAs)
        }

        let pause = add(menu, String(localized: "Pause History and Batch Mode"), #selector(togglePause), symbol: "pause.circle")
        pause.state = monitor.paused ? .on : .off
        pause.toolTip = String(localized: "While paused, copies are not added to Recent Copies and Batch Mode saves nothing.")

        let history = monitor.history
        if !history.isEmpty {
            let recentCopies = NSMenuItem(title: String(localized: "Recent Copies"), action: nil, keyEquivalent: "")
            recentCopies.image = NSImage(systemSymbolName: "clock.arrow.circlepath", accessibilityDescription: nil)
            let sub = NSMenu()
            sub.autoenablesItems = false
            for (index, entry) in history.prefix(10).enumerated() {
                let summary = Self.clip(entry.content.summary)
                let row = add(sub, String(localized: "Save \(summary)"), #selector(saveHistoryItem(_:)))
                row.tag = index
                // No modifiers, so the ⌥ alternate below replaces it while Option is held.
                row.keyEquivalentModifierMask = []
                row.image = NSImage(systemSymbolName: entry.content.symbol, accessibilityDescription: nil)
                row.toolTip = String(localized: "Save this copy as a file (hold ⌥ to copy it again)")
                let again = add(sub, String(localized: "Copy Again: \(summary)"), #selector(copyHistoryItem(_:)))
                again.tag = index
                again.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: nil)
                again.isAlternate = true
                again.keyEquivalentModifierMask = .option
            }
            sub.addItem(.separator())
            add(sub, String(localized: "Save All \(history.count) as Files"), #selector(saveAll))
            add(sub, String(localized: "Forget These Copies"), #selector(clearHistory))
            recentCopies.submenu = sub
            menu.addItem(recentCopies)
        }

        let recents = saver.recents
        sharePicker = nil
        shareAccess = nil
        if !recents.isEmpty {
            let recentSaves = NSMenuItem(title: String(localized: "Recent Saves"), action: nil, keyEquivalent: "")
            recentSaves.image = NSImage(systemSymbolName: "tray.full", accessibilityDescription: nil)
            let sub = NSMenu()
            sub.autoenablesItems = false
            for url in recents {
                let reveal = add(sub, url.lastPathComponent, #selector(reveal(_:)))
                reveal.representedObject = url
                reveal.toolTip = String(localized: "Show in Finder (hold ⌥ to open)")
                let open = add(sub, String(localized: "Open \(url.lastPathComponent)"), #selector(open(_:)))
                open.representedObject = url
                open.isAlternate = true
                open.keyEquivalentModifierMask = .option
            }
            sub.addItem(.separator())
            if let url = saver.lastSave {
                let picker = NSSharingServicePicker(items: [url])
                let access = ShareAccess(scopes: SaveLocation.accessScopes(for: url))
                picker.delegate = access
                let share = picker.standardShareMenuItem
                share.title = String(localized: "Share Last Save")
                share.toolTip = url.lastPathComponent
                sub.addItem(share)
                sharePicker = picker
                shareAccess = access
            }
            add(sub, String(localized: "Clear List"), #selector(clearRecents))
            recentSaves.submenu = sub
            menu.addItem(recentSaves)
        }

        add(menu, String(localized: "Open Save Folder"), #selector(openFolder), symbol: "folder")
        menu.addItem(.separator())

        #if !APPSTORE
        if let release = Updater.shared.available {
            add(menu, String(localized: "Update to \(release.version)…"), #selector(showUpdate), symbol: "arrow.down.circle")
        }
        #endif
        let settings = add(menu, String(localized: "Settings…"), #selector(showSettings), symbol: "gearshape")
        settings.keyEquivalent = ","
        let quit = NSMenuItem(title: String(localized: "Quit NeoPaste"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.image = NSImage(systemSymbolName: "power", accessibilityDescription: nil)
        menu.addItem(quit)
    }

    #if !APPSTORE
    /// With a file selected in Finder, says by name what Save Now does to it, and offers the other choice:
    /// adding to that file and saving a new file next to it are never the same item.
    private func addFinderSelectionItems(_ menu: NSMenu, save: NSMenuItem, content: ClipboardContent) {
        // Opening this menu leaves Finder in front, so this asks Finder only when it is the app in use.
        // Only when Save Now saves straight away: the save panel and Review pick their own place.
        guard Prefs.useFinderWindow, Prefs.menuStyle == .direct, !Prefs.reviewBeforeSave, !content.isEmpty, !saver.batchActive,
              NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.finder",
              let file = SaveLocation.frontFinderTarget()?.file else { return }
        let name = file.lastPathComponent
        let fits = FileSaver.canAppend(content, to: file)
        let addTitle = SaveCoordinator.appendTitle(for: file)
        let besideTitle = String(localized: "Save New File Next to “\(name)”")
        let other: NSMenuItem
        if Prefs.finderFileAction == .append, fits {
            save.title = addTitle
            save.image = NSImage(systemSymbolName: "text.append", accessibilityDescription: nil)
            other = add(menu, besideTitle, #selector(saveBesideFinderFile), symbol: "square.and.arrow.down")
        } else if Prefs.finderFileAction == .beside, fits {
            save.title = besideTitle
            other = add(menu, addTitle, #selector(addToFinderFile), symbol: "text.append")
        } else {
            save.title = besideTitle
            return
        }
        setKey(of: other, to: .finderOther)
    }

    @objc private func addToFinderFile() { saver.saveForFinderSelection(append: true) }
    @objc private func saveBesideFinderFile() { saver.saveForFinderSelection(append: false) }
    #endif

    /// Shows the global shortcut for `action` next to `item`, when it is a single key.
    private func setKey(of item: NSMenuItem, to action: ShortcutAction) {
        guard let combo = shortcuts.combos[action], let key = combo.key?.description, key.count == 1 else { return }
        item.keyEquivalent = key.lowercased()
        item.keyEquivalentModifierMask = combo.modifiers
    }

    @discardableResult
    private func add(_ menu: NSMenu, _ title: String, _ action: Selector, enabled: Bool = true,
                     symbol: String? = nil) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        if let symbol { item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) }
        item.target = self
        item.isEnabled = enabled
        menu.addItem(item)
        return item
    }

    private static func clip(_ text: String) -> String {
        text.count > 44 ? String(text.prefix(43)) + "…" : text
    }

    // MARK: Actions

    /// A modifier held while choosing a menu item changes that one save, whatever Settings say.
    /// ⌃⌥ together is VoiceOver's own key, not a request to choose where.
    static func override(for flags: NSEvent.ModifierFlags) -> SaveCoordinator.Override {
        if flags.contains([.control, .option]) { return .none }
        if flags.contains(.option) { return .askWhere }
        if flags.contains(.shift) { return .review }
        return .none
    }

    @objc private func saveNow() {
        let override = Self.override(for: NSEvent.modifierFlags)
        afterMenuCloses { $0.saver.saveNow(source: .menu, override: override) }
    }

    @objc private func saveAs(_ sender: NSMenuItem) {
        guard let format = sender.representedObject as? String else { return }
        let override = Self.override(for: NSEvent.modifierFlags)
        afterMenuCloses { $0.saver.saveNow(source: .menu, format: format, override: override) }
    }

    @objc private func replaceLast() { saver.replaceLastSave() }
    @objc private func appendToChosen() { afterMenuCloses { $0.saver.appendToChosenFile() } }
    @objc private func replaceChosen() { afterMenuCloses { $0.saver.replaceChosenFile() } }
    @objc private func copyContents() { afterMenuCloses { $0.saver.chooseFileToCopy() } }
    @objc private func togglePause() { monitor.paused.toggle() }

    @objc private func review() { afterMenuCloses { $0.saver.review() } }
    @objc private func append() { saver.appendToLastTextFile() }
    @objc private func toggleBatch() { afterMenuCloses { $0.saver.toggleBatch() } }
    @objc private func startBatchFiles() { afterMenuCloses { $0.saver.setBatch(true, into: .files) } }
    @objc private func startBatchInto(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let kind = BatchDocument.Kind(rawValue: raw) else { return }
        afterMenuCloses { $0.saver.setBatch(true, into: .document, document: kind) }
    }

    /// Runs `work` once the menu has finished closing. Anything that can open a panel goes through
    /// here, so the panel's modal loop never runs inside the menu's own action call.
    private func afterMenuCloses(_ work: @escaping @MainActor (StatusMenuController) -> Void) {
        DispatchQueue.main.async { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                work(self)
            }
        }
    }
    /// Opens a locked copy, so edits can't be lost when the next copy rewrites the document.
    @objc private func previewBatchDocument() {
        guard let url = saver.batchDocumentURL else { return }
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent("Preview", isDirectory: true)
        let copy = folder.appendingPathComponent(url.lastPathComponent)
        do {
            if fm.fileExists(atPath: folder.path) {
                for old in try fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) {
                    try? fm.setAttributes([.immutable: false], ofItemAtPath: old.path)
                }
                try fm.removeItem(at: folder)
            }
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            try SaveLocation.withFileAccess(to: url) { try fm.copyItem(at: url, to: copy) }
            try fm.setAttributes([.immutable: true], ofItemAtPath: copy.path)
            NSWorkspace.shared.open(copy)
        } catch {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }

    @objc private func showBatchFolder() {
        guard let folder = saver.batchDestination else { return }
        NSWorkspace.shared.activateFileViewerSelecting([folder])
    }
    @objc private func saveAll() { saver.saveAllHistory() }
    @objc private func clearHistory() { monitor.clearHistory() }
    @objc private func clearRecents() { saver.clearRecents() }

    @objc private func saveHistoryItem(_ sender: NSMenuItem) {
        let history = monitor.history
        guard history.indices.contains(sender.tag) else { return }
        let content = history[sender.tag].content
        saver.saveDirectly(content, format: SmartFormat.defaultFormat(for: content))
    }

    @objc private func copyHistoryItem(_ sender: NSMenuItem) {
        let history = monitor.history
        guard history.indices.contains(sender.tag) else { return }
        let content = history[sender.tag].content
        monitor.place(content)
        HUD.shared.info(String(localized: "Copied again"), subtitle: content.summary, symbol: "doc.on.clipboard.fill")
    }

    @objc private func reveal(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    @objc private func open(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func openFolder() {
        NSWorkspace.shared.open(SaveLocation.folder())
    }

    @objc private func showSettings() { Windows.showSettings() }

    #if !APPSTORE
    @objc private func showUpdate() { Windows.showWhatsNew() }
    #endif
}

/// Keeps a shared file readable while the sharing service chosen for it works. The App Store build
/// reaches a file outside its container only inside a security scope, and a service such as AirDrop,
/// Mail or Messages reads the file after the menu has closed, so the scope opens when a service is
/// chosen and closes when it has shared or failed.
final class ShareAccess: NSObject, NSSharingServicePickerDelegate, NSSharingServiceDelegate {
    private let scopes: [URL]
    private var started: [URL] = []
    /// Holds on to itself while a service works, since the picker and service delegates are weak.
    private var keepAlive: ShareAccess?

    init(scopes: [URL]) {
        self.scopes = scopes
    }

    func sharingServicePicker(_ sharingServicePicker: NSSharingServicePicker,
                              delegateFor sharingService: NSSharingService) -> NSSharingServiceDelegate? {
        self
    }

    func sharingServicePicker(_ sharingServicePicker: NSSharingServicePicker, didChoose service: NSSharingService?) {
        end()
        guard service != nil else { return }
        started = scopes.filter { $0.startAccessingSecurityScopedResource() }
        keepAlive = self
    }

    func sharingService(_ sharingService: NSSharingService, didShareItems items: [Any]) {
        end()
    }

    func sharingService(_ sharingService: NSSharingService, didFailToShareItems items: [Any], error: Error) {
        end()
    }

    private func end() {
        for url in started { url.stopAccessingSecurityScopedResource() }
        started = []
        keepAlive = nil
    }
}
