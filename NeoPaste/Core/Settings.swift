//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import Foundation

/// Central place for every preference the app stores.
enum Keys {
    static let saveFolderBookmark = "saveFolderBookmark"
    static let useFinderWindow = "useFinderWindow"
    static let finderFileAction = "finderFileAction"
    static let shortcutSaveStyle = "shortcutSaveStyle"
    static let menuSaveStyle = "menuBarSaveStyle"
    static let reviewBeforeSave = "previewBeforeSave"
    static let imageFormat = "defaultImageFormat"
    static let textFormat = "defaultTextFormat"
    static let smartFormats = "smartFormats"
    static let imageQuality = "imageQuality"
    static let imageMaxDimension = "imageMaxDimension"
    static let nameTemplate = "nameTemplate"
    static let folderOrganisation = "folderOrganisation"
    static let theme = "theme"
    static let showHUD = "showHUD"
    static let hudPosition = "hudPosition"
    static let postNotifications = "showNotifications"
    static let playSound = "playSound"
    static let hapticFeedback = "hapticFeedback"
    static let askedForNotifications = "askedForNotifications"
    static let onboardingDone = "onboardingDone"
    static let recentFiles = "RecentFiles"
    static let lastTextFile = "lastTextFile"
    static let fileBookmarks = "fileBookmarks"
    static let batchSubfolder = "batchSubfolder"
    static let batchAskFolder = "batchAskFolder"
    static let menuBarIcon = "menuBarIcon"
    static let finderMenuIcon = "finderMenuIcon"
    static let showMenuBarIcon = "showMenuBarIcon"
    static let hiddenIconNoteOff = "hiddenIconNoteOff"
    static let afterSave = "afterSave"
    static let openAfterSave = "openAfterSave"
    static let batchFilter = "batchFilter"
    static let batchInto = "batchInto"
    static let batchDocument = "batchDocumentFormat"
    static let batchLabels = "batchLabels"
    static let batchSkipRepeats = "batchSkipRepeats"
    static let batchIdle = "batchIdleMinutes"
    static let rememberFormat = "rememberLastFormat"
    static let lastFormats = "lastFormats"
    static let excludedApps = "excludedApps"
    static let skipLikelySecrets = "skipLikelySecrets"
    /// Set while a Focus filter, not the user, has paused NeoPaste.
    static let focusPaused = "focusPausedNeoPaste"
    static let autoCheckUpdates = "automaticUpdates"
    static let lastUpdateCheck = "lastUpdateCheck"
    static let lastSeenVersion = "lastSeenVersion"
    static let announcedUpdate = "announcedUpdateVersion"
    static let announcedUpdateAt = "announcedUpdateDate"
    static let skippedUpdate = "skippedUpdateVersion"
    static let shortcutSave = "SaveClipboardShortcut"
    static let shortcutBatch = "ToggleBatchShortcut"
    static let shortcutBatchDocument = "BatchDocumentShortcut"
    static let shortcutFinderOther = "FinderOtherShortcut"
    static let shortcutSaveAsking = "SaveAskingShortcut"
    static let syncSettings = "syncSettingsWithICloud"
    /// When the synced settings last changed, here or on another Mac.
    static let syncUpdated = "syncSettingsUpdated"
    /// The synced values as last sent or received, so a change from iCloud isn't sent back.
    static let syncSnapshot = "syncSettingsSnapshot"
    /// The menu bar icon stays on this Mac only, because another Mac hid it and no Save shortcut is set here.
    static let syncKeptMenuBarIcon = "syncKeptMenuBarIcon"
}

enum SaveStyle: String, CaseIterable, Identifiable {
    case direct, dialog
    var id: String { rawValue }
    var title: String { self == .direct ? String(localized: "Save straight away") : String(localized: "Ask where to save") }
}

/// What the menu-bar icon shows.
/// What a save does with the one file selected in Finder.
enum FinderFileAction: String, CaseIterable, Identifiable {
    /// A new file in the same folder.
    case beside
    /// The clipboard goes on the end of that file.
    case append
    var id: String { rawValue }
    var title: String {
        self == .beside ? String(localized: "Save a new file next to it") : String(localized: "Add the clipboard to it")
    }
}

enum MenuBarIcon: String, CaseIterable, Identifiable {
    case fixed, content
    var id: String { rawValue }
    var title: String { self == .fixed ? String(localized: "Always the same") : String(localized: "What’s on the clipboard") }
}

/// What happens to the clipboard once a file has been saved.
enum AfterSave: String, CaseIterable, Identifiable {
    case nothing, copyFile, clear
    var id: String { rawValue }
    var title: String {
        switch self {
        case .nothing: return String(localized: "Leave the clipboard as it is")
        case .copyFile: return String(localized: "Put the saved file on the clipboard")
        case .clear: return String(localized: "Clear the clipboard")
        }
    }
}

/// Which copies Batch Mode saves.
enum BatchFilter: String, CaseIterable, Identifiable {
    case everything, text, images, files
    var id: String { rawValue }
    var title: String {
        switch self {
        case .everything: return String(localized: "Everything")
        case .text: return String(localized: "Text only")
        case .images: return String(localized: "Images only")
        case .files: return String(localized: "Files only")
        }
    }

    func accepts(_ content: ClipboardContent) -> Bool {
        switch (self, content) {
        case (_, .empty): return false
        case (.everything, _): return true
        case (.text, .text), (.text, .richText): return true
        case (.images, .image): return true
        case (.files, .files), (.files, .pdf): return true
        default: return false
        }
    }
}

/// Where Batch Mode puts what it saves.
enum BatchInto: String, CaseIterable, Identifiable {
    case files, document
    var id: String { rawValue }
    var title: String {
        switch self {
        case .files: return String(localized: "A file for each copy")
        case .document: return String(localized: "One document for the whole run")
        }
    }
}

/// How long Batch Mode waits for a copy before it turns itself off.
enum BatchIdle: Int, CaseIterable, Identifiable {
    case tenMinutes = 10, halfHour = 30, hour = 60, never = 0
    var id: Int { rawValue }
    var title: String {
        switch self {
        case .tenMinutes: return String(localized: "After 10 minutes")
        case .halfHour: return String(localized: "After 30 minutes")
        case .hour: return String(localized: "After an hour")
        case .never: return String(localized: "Never")
        }
    }
}

/// Where on screen saves, errors and updates are confirmed.
enum HUDPosition: String, CaseIterable, Identifiable {
    case notch, menuBarIcon, topRight, bottomCentre
    var id: String { rawValue }

    /// Without a notch, the first place is simply the top centre of the screen.
    func title(hasNotch: Bool) -> String {
        switch self {
        case .notch: return hasNotch ? String(localized: "At the notch") : String(localized: "Top centre")
        case .menuBarIcon: return String(localized: "Under the menu bar icon")
        case .topRight: return String(localized: "Top right")
        case .bottomCentre: return String(localized: "Bottom centre")
        }
    }
}

enum Theme: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: return String(localized: "System")
        case .light: return String(localized: "Light")
        case .dark: return String(localized: "Dark")
        }
    }
}

enum FolderOrganisation: String, CaseIterable, Identifiable {
    case none, byDate, byType
    var id: String { rawValue }
    var title: String {
        switch self {
        case .none: return String(localized: "No subfolders")
        case .byDate: return String(localized: "A folder per day")
        case .byType: return String(localized: "A folder per type")
        }
    }
}

enum AppInfo {
    static let name = "NeoPaste"
    static let repo = "ArioMoniri/NeoPaste"
    static let repoURL = URL(string: "https://github.com/ArioMoniri/NeoPaste")!
    static let websiteURL = URL(string: "https://neopaste.replit.app")!
    static let defaultTemplate = "{type}_{date}_{time}"

    static var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    }
    static var build: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0"
    }
    /// True for the Mac App Store build, which is sandboxed and updated by the store.
    static var isAppStore: Bool {
        #if APPSTORE
        return true
        #else
        return false
        #endif
    }
}

struct Prefs {
    private static var d: UserDefaults { .standard }

    static func registerDefaults() {
        d.register(defaults: [
            Keys.shortcutSaveStyle: SaveStyle.direct.rawValue,
            Keys.menuSaveStyle: SaveStyle.direct.rawValue,
            Keys.imageFormat: "png",
            Keys.textFormat: "txt",
            Keys.smartFormats: true,
            Keys.imageQuality: 0.85,
            Keys.imageMaxDimension: 0,
            Keys.nameTemplate: AppInfo.defaultTemplate,
            Keys.folderOrganisation: FolderOrganisation.none.rawValue,
            Keys.theme: Theme.system.rawValue,
            Keys.showHUD: true,
            Keys.hudPosition: HUDPosition.notch.rawValue,
            Keys.postNotifications: false,
            Keys.playSound: false,
            Keys.hapticFeedback: false,
            Keys.batchSubfolder: true,
            Keys.batchAskFolder: false,
            Keys.menuBarIcon: MenuBarIcon.fixed.rawValue,
            Keys.finderMenuIcon: MenuBarIcon.fixed.rawValue,
            Keys.finderFileAction: FinderFileAction.beside.rawValue,
            Keys.showMenuBarIcon: true,
            Keys.afterSave: AfterSave.nothing.rawValue,
            Keys.openAfterSave: false,
            Keys.batchFilter: BatchFilter.everything.rawValue,
            Keys.batchInto: BatchInto.files.rawValue,
            Keys.batchDocument: BatchDocument.Kind.rtfd.rawValue,
            Keys.batchLabels: true,
            Keys.batchSkipRepeats: true,
            Keys.batchIdle: BatchIdle.never.rawValue,
            Keys.rememberFormat: false,
            Keys.skipLikelySecrets: true,
            Keys.autoCheckUpdates: true
        ])
    }

    static var shortcutStyle: SaveStyle { SaveStyle(rawValue: d.string(forKey: Keys.shortcutSaveStyle) ?? "") ?? .direct }
    static var menuStyle: SaveStyle { SaveStyle(rawValue: d.string(forKey: Keys.menuSaveStyle) ?? "") ?? .direct }
    static var reviewBeforeSave: Bool { d.bool(forKey: Keys.reviewBeforeSave) }
    static var useFinderWindow: Bool { d.bool(forKey: Keys.useFinderWindow) }
    static var finderFileAction: FinderFileAction {
        FinderFileAction(rawValue: d.string(forKey: Keys.finderFileAction) ?? "") ?? .beside
    }
    static var imageFormat: String { d.string(forKey: Keys.imageFormat) ?? "png" }
    static var textFormat: String { d.string(forKey: Keys.textFormat) ?? "txt" }
    static var smartFormats: Bool { d.bool(forKey: Keys.smartFormats) }
    static var imageQuality: Double { min(1, max(0.1, d.double(forKey: Keys.imageQuality))) }
    static var imageMaxDimension: Int { d.integer(forKey: Keys.imageMaxDimension) }
    static var nameTemplate: String {
        let t = d.string(forKey: Keys.nameTemplate) ?? ""
        return t.trimmingCharacters(in: .whitespaces).isEmpty ? AppInfo.defaultTemplate : t
    }
    static var organisation: FolderOrganisation {
        FolderOrganisation(rawValue: d.string(forKey: Keys.folderOrganisation) ?? "") ?? .none
    }
    static var theme: Theme { Theme(rawValue: d.string(forKey: Keys.theme) ?? "") ?? .system }
    static var showHUD: Bool { d.bool(forKey: Keys.showHUD) }
    static var hudPosition: HUDPosition { HUDPosition(rawValue: d.string(forKey: Keys.hudPosition) ?? "") ?? .notch }
    static var postNotifications: Bool { d.bool(forKey: Keys.postNotifications) }
    static var playSound: Bool { d.bool(forKey: Keys.playSound) }
    static var hapticFeedback: Bool { d.bool(forKey: Keys.hapticFeedback) }
    static var batchSubfolder: Bool { d.bool(forKey: Keys.batchSubfolder) }
    static var batchAskFolder: Bool { d.bool(forKey: Keys.batchAskFolder) }
    static var showMenuBarIcon: Bool { d.bool(forKey: Keys.showMenuBarIcon) }
    static var menuBarIcon: MenuBarIcon { MenuBarIcon(rawValue: d.string(forKey: Keys.menuBarIcon) ?? "") ?? .fixed }
    static var finderMenuIcon: MenuBarIcon { MenuBarIcon(rawValue: d.string(forKey: Keys.finderMenuIcon) ?? "") ?? .fixed }
    static var afterSave: AfterSave { AfterSave(rawValue: d.string(forKey: Keys.afterSave) ?? "") ?? .nothing }
    static var openAfterSave: Bool { d.bool(forKey: Keys.openAfterSave) }
    static var batchFilter: BatchFilter { BatchFilter(rawValue: d.string(forKey: Keys.batchFilter) ?? "") ?? .everything }
    static var batchInto: BatchInto { BatchInto(rawValue: d.string(forKey: Keys.batchInto) ?? "") ?? .files }
    static var batchDocument: BatchDocument.Kind {
        BatchDocument.Kind(rawValue: d.string(forKey: Keys.batchDocument) ?? "") ?? .rtfd
    }
    static var batchLabels: Bool { d.bool(forKey: Keys.batchLabels) }
    static var batchSkipRepeats: Bool { d.bool(forKey: Keys.batchSkipRepeats) }
    static var batchIdle: BatchIdle { BatchIdle(rawValue: d.integer(forKey: Keys.batchIdle)) ?? .never }
    static var rememberFormat: Bool { d.bool(forKey: Keys.rememberFormat) }
    /// Bundle identifiers of apps whose copies are never kept or auto-saved.
    static var excludedApps: [String] { d.stringArray(forKey: Keys.excludedApps) ?? [] }
    /// Whether copies that look like one-time codes, card numbers or keys stay out of Recent Copies and Batch Mode.
    static var skipLikelySecrets: Bool { d.bool(forKey: Keys.skipLikelySecrets) }

    /// The format last chosen by hand for a kind of content ("image", "text"…), if it is being remembered.
    static func lastFormat(for kind: String) -> String? {
        guard rememberFormat else { return nil }
        return (d.dictionary(forKey: Keys.lastFormats) as? [String: String])?[kind]
    }

    static func setLastFormat(_ format: String, for kind: String) {
        var all = (d.dictionary(forKey: Keys.lastFormats) as? [String: String]) ?? [:]
        all[kind] = format
        d.set(all, forKey: Keys.lastFormats)
    }
}
