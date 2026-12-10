//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import SwiftUI

// MARK: - Index

/// Every setting Search can find: where it lives, how it is shown and the other words people use for it.
/// The raw value is also the row's id, so its pane can scroll to it.
enum SettingsItem: String, CaseIterable, Identifiable {
    // In each pane, in the order the rows show: search scrolls down through the ones above.
    // General
    case menuBarIcon, iconStyle, iconMissing, launchAtLogin, appearance, syncSettings
    // Saving
    case saveStyle, menuStyle, review, confirmStyle, confirmPosition, sound, haptics, afterSave, openAfterSave
    // Location
    case saveFolder, organise, finderWindow, finderSelection, finderMenu, finderMenuIcon
    // Formats & Names
    case imageFormat, textFormat, smartFormats, rememberFormat, imageQuality, imageSize, fileName
    // Batch Mode
    case batchMode, batchSave, batchRepeats, batchInto, batchDocument, batchLabels, batchAskFolder, batchSubfolder, batchIdle
    // Shortcuts
    case shortcutSave, shortcutSaveAsking, shortcutBatch, shortcutBatchDocument, shortcutFinderOther
    case urlScheme, shortcutsApp, commandLine
    // Privacy
    case pause, skipSecrets, focusFilter, ignoredApps, notifications, finderAccess, yourData
    // About
    case version, license, updates, whatsNew, feedback, helpSupport, helpPrivacy, helpSecurity, helpRoadmap
    case welcome, sourceCode, reset

    var id: String { rawValue }

    static func shortcut(_ action: ShortcutAction) -> SettingsItem {
        switch action {
        case .save: return .shortcutSave
        case .saveAsking: return .shortcutSaveAsking
        case .toggleBatch: return .shortcutBatch
        case .batchDocument: return .shortcutBatchDocument
        #if !APPSTORE
        case .finderOther: return .shortcutFinderOther
        #endif
        }
    }

    static func page(_ page: OnlineContent.Page) -> SettingsItem {
        switch page {
        case .support: return .helpSupport
        case .privacy: return .helpPrivacy
        case .security: return .helpSecurity
        case .roadmap: return .helpRoadmap
        }
    }

    /// Settings that exist in this build only.
    static var available: [SettingsItem] {
        #if APPSTORE
        // The App Store build has no Finder automation, and keeps its source link and licence terms
        // out of the app.
        return allCases.filter {
            ![.finderWindow, .finderSelection, .finderAccess, .shortcutFinderOther, .sourceCode, .license].contains($0)
        }
        #else
        return allCases
        #endif
    }

    var tab: SettingsTab {
        switch self {
        case .menuBarIcon, .iconStyle, .iconMissing, .launchAtLogin, .appearance, .syncSettings:
            return .general
        case .saveStyle, .menuStyle, .review, .confirmStyle, .confirmPosition, .sound, .haptics, .afterSave, .openAfterSave:
            return .saving
        case .saveFolder, .organise, .finderWindow, .finderSelection, .finderMenu, .finderMenuIcon:
            return .location
        case .imageFormat, .textFormat, .smartFormats, .rememberFormat, .imageQuality, .imageSize, .fileName:
            return .formats
        case .batchMode, .batchSave, .batchRepeats, .batchInto, .batchDocument, .batchLabels, .batchAskFolder,
             .batchSubfolder, .batchIdle:
            return .batch
        case .shortcutSave, .shortcutSaveAsking, .shortcutBatch, .shortcutBatchDocument, .shortcutFinderOther,
             .urlScheme, .shortcutsApp, .commandLine:
            return .shortcuts
        case .pause, .skipSecrets, .focusFilter, .ignoredApps, .notifications, .finderAccess, .yourData:
            return .privacy
        case .version, .license, .updates, .whatsNew, .feedback, .helpSupport, .helpPrivacy, .helpSecurity,
             .helpRoadmap, .welcome, .sourceCode, .reset:
            return .about
        }
    }

    /// The row to scroll to. Rows that only show in some states point at a neighbour that always shows.
    var anchor: SettingsItem {
        switch self {
        case .iconStyle, .iconMissing: return .menuBarIcon
        case .batchDocument, .batchLabels: return .batchInto
        case .batchSubfolder: return .batchAskFolder
        case .finderSelection: return .finderWindow
        default: return self
        }
    }

    var title: String {
        switch self {
        case .batchMode: return String(localized: "Batch Mode")
        case .pause: return String(localized: "Pause history and Batch Mode")
        case .saveFolder: return String(localized: "Save folder")
        case .finderWindow: return String(localized: "Save into the frontmost Finder window")
        case .finderSelection: return String(localized: "When a file is selected")
        case .finderMenuIcon: return String(localized: "Paste as File icon")
        case .saveStyle: return String(localized: "With the shortcut")
        case .menuStyle: return String(localized: "From the menu bar")
        case .review: return String(localized: "Review and edit first")
        case .confirmStyle: return String(localized: "Show each save")
        case .confirmPosition: return String(localized: "Position on screen")
        case .sound: return String(localized: "Play a sound")
        case .haptics: return String(localized: "Haptic feedback")
        case .menuBarIcon: return String(localized: "Show NeoPaste in the menu bar")
        case .iconStyle: return String(localized: "Menu bar icon shows")
        case .iconMissing: return String(localized: "Can’t see the menu bar icon?")
        case .launchAtLogin: return String(localized: "Open NeoPaste when I log in")
        case .appearance: return String(localized: "Appearance")
        case .syncSettings: return String(localized: "Sync settings with iCloud")
        case .imageFormat: return String(localized: "Image format")
        case .textFormat: return String(localized: "Text format")
        case .smartFormats: return String(localized: "Recognise what I copied")
        case .rememberFormat: return String(localized: "Remember the format I chose last")
        case .imageQuality: return String(localized: "Image quality")
        case .imageSize: return String(localized: "Image size")
        case .fileName: return String(localized: "File name")
        case .organise: return String(localized: "Subfolders")
        case .afterSave: return String(localized: "Clipboard after saving")
        case .openAfterSave: return String(localized: "Open the saved file")
        case .batchSave: return String(localized: "What Batch Mode saves")
        case .batchInto: return String(localized: "Save copies as")
        case .batchDocument: return String(localized: "Document")
        case .batchLabels: return String(localized: "Label each copy with the time and app")
        case .batchRepeats: return String(localized: "Skip repeated copies")
        case .batchIdle: return String(localized: "Stop after inactivity")
        case .batchAskFolder: return String(localized: "Ask for a folder when it starts")
        case .batchSubfolder: return String(localized: "New folder for each run")
        case .shortcutSave: return ShortcutAction.save.title
        case .shortcutSaveAsking: return ShortcutAction.saveAsking.title
        case .shortcutBatch: return ShortcutAction.toggleBatch.title
        case .shortcutBatchDocument: return ShortcutAction.batchDocument.title
        case .shortcutFinderOther:
            #if APPSTORE
            return ""
            #else
            return ShortcutAction.finderOther.title
            #endif
        case .finderMenu: return String(localized: "Paste as File in Finder")
        case .urlScheme: return String(localized: "URL scheme")
        case .shortcutsApp: return String(localized: "Shortcuts app")
        case .focusFilter: return String(localized: "Pause during a Focus")
        case .commandLine: return String(localized: "Command line")
        case .notifications: return String(localized: "Notifications")
        case .finderAccess: return String(localized: "Finder")
        case .ignoredApps: return String(localized: "Apps to ignore")
        case .skipSecrets: return String(localized: "Skip codes, keys and card numbers")
        case .yourData: return String(localized: "Your data")
        case .version: return String(localized: "Version")
        case .license: return String(localized: "License")
        case .updates: return String(localized: "Updates")
        case .whatsNew: return String(localized: "What’s New")
        case .feedback: return String(localized: "Report a Problem or Suggest a Feature")
        case .helpSupport: return OnlineContent.Page.support.title
        case .helpPrivacy: return OnlineContent.Page.privacy.title
        case .helpSecurity: return OnlineContent.Page.security.title
        case .helpRoadmap: return OnlineContent.Page.roadmap.title
        case .welcome: return String(localized: "Show the Welcome Guide Again")
        case .sourceCode: return String(localized: "Source code on GitHub")
        case .reset: return String(localized: "Reset All Settings…")
        }
    }

    var symbol: String {
        switch self {
        case .batchMode, .batchSave: return "square.stack.3d.down.right"
        case .pause: return "pause.circle"
        case .saveFolder: return "folder"
        case .finderWindow, .finderAccess: return "macwindow"
        case .finderSelection: return "text.append"
        case .finderMenuIcon: return "contextualmenu.and.cursorarrow"
        case .saveStyle: return "keyboard"
        case .menuStyle: return "menubar.arrow.down.rectangle"
        case .review: return "pencil"
        case .confirmStyle: return "bell"
        case .confirmPosition: return "rectangle.topthird.inset.filled"
        case .sound: return "speaker.wave.2"
        case .haptics: return "hand.tap"
        case .menuBarIcon, .iconStyle: return "menubar.rectangle"
        case .iconMissing: return "eye"
        case .launchAtLogin: return "power"
        case .appearance: return "circle.lefthalf.filled"
        case .syncSettings: return "icloud"
        case .imageFormat: return "photo"
        case .textFormat: return "doc.text"
        case .smartFormats: return "wand.and.stars"
        case .rememberFormat: return "clock.arrow.circlepath"
        case .imageQuality: return "slider.horizontal.3"
        case .imageSize: return "arrow.up.left.and.arrow.down.right"
        case .fileName: return "textformat"
        case .organise: return "folder.badge.plus"
        case .afterSave: return "doc.on.clipboard"
        case .openAfterSave: return "arrow.up.forward.app"
        case .batchInto, .batchDocument: return "doc.richtext"
        case .batchLabels: return "tag"
        case .batchRepeats: return "repeat"
        case .batchIdle: return "timer"
        case .batchAskFolder: return "questionmark.folder"
        case .batchSubfolder: return "folder"
        case .shortcutSave, .shortcutSaveAsking, .shortcutBatch, .shortcutBatchDocument, .shortcutFinderOther: return "keyboard"
        case .finderMenu: return "contextualmenu.and.cursorarrow"
        case .urlScheme: return "link"
        case .shortcutsApp: return "square.stack.3d.up"
        case .focusFilter: return "moon"
        case .commandLine: return "terminal"
        case .notifications: return "bell.badge"
        case .ignoredApps: return "nosign"
        case .skipSecrets: return "key"
        case .yourData: return "lock.shield"
        case .version: return "info.circle"
        case .license: return "doc.plaintext"
        case .updates: return "arrow.down.circle"
        case .whatsNew: return "sparkles"
        case .feedback: return "bubble.left.and.bubble.right"
        case .helpSupport: return OnlineContent.Page.support.symbol
        case .helpPrivacy: return OnlineContent.Page.privacy.symbol
        case .helpSecurity: return OnlineContent.Page.security.symbol
        case .helpRoadmap: return OnlineContent.Page.roadmap.symbol
        case .welcome: return "hand.wave"
        case .sourceCode: return "chevron.left.forwardslash.chevron.right"
        case .reset: return "arrow.counterclockwise"
        }
    }

    /// Other words for the setting, matched along with its title. Kept in English: they catch the
    /// words people bring from other apps.
    var keywords: [String] {
        switch self {
        case .batchMode: return ["batch", "collect", "every copy", "record", "auto save", "start", "stop"]
        case .pause: return ["pause", "resume", "history", "recent copies"]
        case .saveFolder: return ["folder", "location", "destination", "downloads", "directory", "path", "where", "access", "permission"]
        case .finderWindow: return ["finder", "window", "frontmost", "current folder", "selected"]
        case .finderSelection: return ["finder", "selected file", "append", "add to", "next to", "beside", "same folder", "merge"]
        case .finderMenuIcon: return ["icon", "right click", "right-click", "finder", "paste as file", "clipboard"]
        case .saveStyle: return ["when i save", "ask", "dialog", "save panel", "straight away", "hotkey"]
        case .menuStyle: return ["when i save", "ask", "dialog", "save panel", "straight away", "menu bar", "menu"]
        case .review: return ["edit", "crop", "rotate", "preview", "review", "rename"]
        case .confirmStyle: return ["notification", "notification center", "confirmation", "banner", "alert", "nowhere"]
        case .confirmPosition: return ["show confirmations", "notification", "toast", "banner", "hud", "popup", "pop-up",
                                       "notch", "position", "place", "where", "corner", "top right", "bottom",
                                       "menu bar icon", "preview"]
        case .sound: return ["sound", "audio", "pop", "beep", "chime"]
        case .haptics: return ["haptic", "haptics", "vibration", "vibrate", "trackpad", "force touch", "tap", "feel"]
        case .menuBarIcon: return ["icon", "status item", "hide", "menu bar", "tray"]
        case .iconStyle: return ["icon", "clipboard", "changes"]
        case .iconMissing: return ["icon", "missing", "hidden", "lost", "bring back", "bartender", "ice", "thaw"]
        case .launchAtLogin: return ["login", "startup", "launch", "start", "boot", "autostart"]
        case .appearance: return ["theme", "dark mode", "light mode", "colour", "color"]
        case .syncSettings: return ["icloud", "sync", "other mac", "backup", "devices"]
        case .imageFormat: return ["png", "jpeg", "jpg", "heic", "tiff", "webp", "pdf", "image", "picture", "screenshot"]
        case .textFormat: return ["txt", "rtf", "markdown", "md", "html", "plain text"]
        case .smartFormats: return ["smart", "detect", "link", "webloc", "csv", "json", "svg", "recognize"]
        case .rememberFormat: return ["last", "remember", "format"]
        case .imageQuality: return ["jpeg", "heic", "compression", "quality", "smaller files"]
        case .imageSize: return ["resize", "scale", "pixels", "px", "dimension", "longest side", "shrink"]
        case .fileName: return ["name", "template", "rename", "pattern", "date", "time", "naming"]
        case .organise: return ["subfolder", "organise", "organize", "per day", "per type", "sort"]
        case .afterSave: return ["after saving", "clear", "copy file", "put file"]
        case .openAfterSave: return ["open", "launch", "show"]
        case .batchSave: return ["batch", "filter", "text only", "images only", "files only"]
        case .batchInto: return ["batch", "put copies in", "one document", "single file", "combine", "merge"]
        case .batchDocument: return ["batch", "rtfd", "rich text", "html", "markdown", "md", "txt", "type"]
        case .batchLabels: return ["batch", "label", "heading", "timestamp", "time", "app", "source"]
        case .batchRepeats: return ["batch", "duplicate", "repeat", "twice"]
        case .batchIdle: return ["batch", "idle", "turn off", "timeout", "minutes", "auto off"]
        case .batchAskFolder: return ["ask where", "folder", "batch"]
        case .batchSubfolder: return ["batch", "subfolder", "run", "own folder"]
        case .shortcutSave, .shortcutSaveAsking, .shortcutBatch, .shortcutBatchDocument:
            return ["hotkey", "shortcut", "keyboard", "key", "combo"]
        case .shortcutFinderOther: return ["hotkey", "shortcut", "finder", "selected file", "append", "add to", "next to"]
        case .finderMenu: return ["right click", "right-click", "context menu", "finder", "paste", "extension", "services", "icon"]
        case .urlScheme: return ["url", "deep link", "terminal", "open", "raycast", "alfred", "launcher", "automation"]
        case .shortcutsApp: return ["shortcuts", "siri", "spotlight", "automation", "actions", "workflow"]
        case .focusFilter: return ["focus", "do not disturb", "dnd", "filter"]
        case .commandLine: return ["cli", "terminal", "script", "install", "shell"]
        case .notifications: return ["permission", "allow", "notification center", "banner", "alert"]
        case .finderAccess: return ["automation", "permission", "apple events", "finder"]
        case .ignoredApps: return ["exclude", "ignore", "block", "password manager", "app"]
        case .skipSecrets: return ["secret", "password", "one-time", "otp", "2fa", "code", "credit card", "api key",
                                   "token", "sensitive"]
        case .yourData: return ["privacy", "analytics", "tracking", "online", "network", "data", "memory"]
        case .version: return ["version", "build", "about"]
        case .license: return ["licence", "license", "terms", "free", "personal", "commercial"]
        case .updates: return ["update", "check", "upgrade", "new version", "automatic"]
        case .whatsNew: return ["release notes", "changelog", "history", "new"]
        case .feedback: return ["bug", "feedback", "issue", "support", "contact", "idea", "request"]
        case .helpSupport: return ["help", "faq", "support", "question"]
        case .helpPrivacy: return ["privacy policy", "gdpr", "data"]
        case .helpSecurity: return ["security", "vulnerability"]
        case .helpRoadmap: return ["roadmap", "plans", "future"]
        case .welcome: return ["onboarding", "tour", "intro", "welcome", "tutorial", "guide"]
        case .sourceCode: return ["github", "source", "open source", "code"]
        case .reset: return ["reset", "defaults", "factory", "clear", "restore"]
        }
    }

    /// Settings matching every word of `query`, best first: titles that start with it, then titles
    /// that contain it, then matches on the pane's name or other words. Case and accents are ignored.
    static func search(_ query: String) -> [SettingsItem] {
        let words = fold(query).split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return [] }
        let phrase = words.joined(separator: " ")
        // Within each rank, settings keep the order the panes show them in.
        var ranks: [[SettingsItem]] = [[], [], []]
        for item in available {
            let title = fold(item.title)
            let haystack = [title, fold(item.tab.title)] + item.keywords.map(fold)
            guard words.allSatisfy({ word in haystack.contains { $0.contains(word) } }) else { continue }
            ranks[title.hasPrefix(phrase) ? 0 : (title.contains(phrase) ? 1 : 2)].append(item)
        }
        return ranks.flatMap { $0 }
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
    }
}

// MARK: - Search field

/// The system search field, so ↑ and ↓ move through the results, Return opens one and Esc clears,
/// all while typing.
struct SettingsSearchField: NSViewRepresentable {
    @Binding var text: String
    /// Goes up each time ⌘F asks for the field.
    let focusRequest: Int
    /// While a card covers Settings, the field gives up the keyboard and is disabled: its focus
    /// ring is drawn by AppKit above SwiftUI and would show through the card.
    let covered: Bool
    let onMove: (Int) -> Void
    let onSubmit: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSSearchField {
        let field = NSSearchField()
        field.placeholderString = String(localized: "Search")
        field.setAccessibilityLabel(String(localized: "Search Settings"))
        field.sendsSearchStringImmediately = true
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.delegate = context.coordinator
        field.target = context.coordinator
        field.action = #selector(Coordinator.searched(_:))
        return field
    }

    func updateNSView(_ field: NSSearchField, context: Context) {
        context.coordinator.parent = self
        if field.stringValue != text { field.stringValue = text }
        if covered, field.currentEditor() != nil { field.window?.makeFirstResponder(nil) }
        field.isEnabled = !covered
        if context.coordinator.focusRequest != focusRequest {
            context.coordinator.focusRequest = focusRequest
            DispatchQueue.main.async { field.window?.makeFirstResponder(field) }
        }
    }

    final class Coordinator: NSObject, NSSearchFieldDelegate {
        var parent: SettingsSearchField
        var focusRequest: Int
        init(_ parent: SettingsSearchField) {
            self.parent = parent
            focusRequest = parent.focusRequest
        }

        /// Typing, and the field's own clear button.
        @objc func searched(_ sender: NSSearchField) {
            if parent.text != sender.stringValue { parent.text = sender.stringValue }
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSSearchField else { return }
            searched(field)
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            switch selector {
            case #selector(NSResponder.moveUp(_:)):
                parent.onMove(-1)
            case #selector(NSResponder.moveDown(_:)):
                parent.onMove(1)
            case #selector(NSResponder.insertNewline(_:)):
                parent.onSubmit()
            case #selector(NSResponder.cancelOperation(_:)):
                // Esc clears; a second Esc leaves the field.
                if parent.text.isEmpty {
                    control.window?.makeFirstResponder(nil)
                } else {
                    control.stringValue = ""
                    parent.text = ""
                }
            default:
                return false
            }
            return true
        }
    }
}

// MARK: - Results

/// One search result in the sidebar: the setting, and the pane it is in.
struct SettingsResultRow: View {
    let item: SettingsItem
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: item.symbol)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(selected ? Color.white : Color.accentColor)
                    .frame(width: 20)
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.title)
                        .font(.system(size: 12.5, weight: selected ? .semibold : .regular))
                        .foregroundStyle(selected ? Color.white : Color.primary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(item.tab.title)
                        .font(.system(size: 11))
                        .foregroundStyle(selected ? Color.white.opacity(0.8) : Color.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .frame(minHeight: 30)
            .background(
                RoundedRectangle.squircle(8)
                    .fill(selected ? Color.accentColor : Color.primary.opacity(hovering ? 0.08 : 0))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in
            withAnimation(Motion.quick) { hovering = inside }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.title + ", " + item.tab.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: - Scrolling to a setting

/// A setting found by search, for its pane to scroll to. Each search opens a new one, so
/// opening the same setting twice still scrolls.
struct SettingsReveal: Equatable {
    let item: SettingsItem
    let id = UUID()
}

extension View {
    /// Marks a row search can scroll to and light up. Put it before `onChangeCompat`: after it, the form
    /// can't find the row.
    func settingAnchor(_ item: SettingsItem) -> some View {
        modifier(SettingAnchor(item: item))
    }
}

private struct SettingAnchor: ViewModifier {
    let item: SettingsItem
    @EnvironmentObject private var selection: SettingsSelection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle.squircle(6)
                    .fill(Color.accentColor.opacity(selection.flash == item ? 0.2 : 0))
                    .padding(.horizontal, -6)
                    .padding(.vertical, -4)
                    .animation(Motion.resolve(.easeInOut(duration: 0.35), reduceMotion: reduceMotion),
                               value: selection.flash)
            )
            .id(item)
    }
}

/// Lets a pane's form scroll to the setting search opened.
struct RevealsSettings: ViewModifier {
    let tab: SettingsTab
    @EnvironmentObject private var selection: SettingsSelection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        ScrollViewReader { proxy in
            content
                .onAppear { reveal(selection.reveal, with: proxy) }
                .onChangeCompat(of: selection.reveal) { reveal($0, with: proxy) }
        }
    }

    private func reveal(_ target: SettingsReveal?, with proxy: ScrollViewProxy) {
        guard let target, target.item.tab == tab else { return }
        Task { @MainActor in
            // Lets a pane that is just arriving lay out its rows first.
            try? await Task.sleep(nanoseconds: 120_000_000)
            guard selection.reveal == target else { return }
            // A grouped form only builds the rows near what is on screen, and scrolling to a row not built yet
            // does nothing. So it steps down through the rows above the target, each one building the next.
            let rows = SettingsItem.allCases.filter { $0.tab == tab }
            for row in rows.prefix(while: { $0 != target.item }) + [target.item] {
                proxy.scrollTo(row, anchor: .bottom)
                try? await Task.sleep(nanoseconds: 30_000_000)
            }
            withAnimation(Motion.resolve(Motion.standard, reduceMotion: reduceMotion)) {
                proxy.scrollTo(target.item.anchor, anchor: .center)
            }
            selection.reveal = nil
        }
    }
}
