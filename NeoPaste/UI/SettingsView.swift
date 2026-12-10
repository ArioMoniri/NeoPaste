//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import SwiftUI

enum SettingsTab: String, CaseIterable, Identifiable {
    case general, saving, location, formats, batch, shortcuts, privacy, about

    /// The pane a `neopaste://settings?tab=` link names, including names from before the panes were split.
    init?(link: String) {
        let name = link.lowercased()
        if let tab = SettingsTab(rawValue: name) {
            self = tab
            return
        }
        switch name {
        case "folder", "destination", "where", "finder": self = .location
        case "batchmode", "batch-mode": self = .batch
        case "format", "files", "names": self = .formats
        case "automation": self = .shortcuts
        case "confirmation", "feedback": self = .saving
        default: return nil
        }
    }

    var id: String { rawValue }
    var title: String {
        switch self {
        case .general: return String(localized: "General")
        case .saving: return String(localized: "Saving")
        case .location: return String(localized: "Location")
        case .formats: return String(localized: "Formats & Names")
        case .batch: return String(localized: "Batch Mode")
        case .shortcuts: return String(localized: "Shortcuts")
        case .privacy: return String(localized: "Privacy")
        case .about: return String(localized: "About")
        }
    }
    var subtitle: String {
        switch self {
        case .general: return String(localized: "Menu bar, startup, appearance and sync")
        case .saving: return String(localized: "How you save, how it’s confirmed and what happens after")
        case .location: return String(localized: "Where files go, and NeoPaste in Finder")
        case .formats: return String(localized: "File types, image size and file names")
        case .batch: return String(localized: "Saves every copy until you stop it")
        case .shortcuts: return String(localized: "Keyboard shortcuts and automation")
        case .privacy: return String(localized: "Pausing, apps to ignore, permissions and your data")
        case .about: return String(localized: "Version, updates and help")
        }
    }
    var symbol: String {
        switch self {
        case .general: return "gearshape"
        case .saving: return "square.and.arrow.down"
        case .location: return "folder"
        case .formats: return "doc.badge.gearshape"
        case .batch: return "square.stack.3d.down.right"
        case .shortcuts: return "keyboard"
        case .privacy: return "hand.raised"
        case .about: return "info.circle"
        }
    }
}

@MainActor
final class SettingsSelection: ObservableObject {
    @Published var tab: SettingsTab = .general
    /// A help page, the release history or the report form, shown as a card over Settings.
    @Published var sheet: SettingsSheet?
    /// What is typed in the sidebar's search field.
    @Published var query = ""
    /// A setting opened from search, for its pane to scroll to.
    @Published var reveal: SettingsReveal?
    /// The setting lit up for a moment after search opened it.
    @Published var flash: SettingsItem?
    private var flashTask: Task<Void, Never>?

    /// Shows the setting's pane, scrolls to it and lights it up briefly.
    func open(_ item: SettingsItem) {
        sheet = nil
        tab = item.tab
        reveal = SettingsReveal(item: item)
        flash = item.anchor
        flashTask?.cancel()
        flashTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            guard !Task.isCancelled else { return }
            self?.flash = nil
        }
        VoiceOver.announce(item.title)
    }
}

enum SettingsSheet: Equatable {
    case page(OnlineContent.Page)
    case releases
    /// The number makes a new draft open a fresh form.
    case feedback(Int)
}

struct SettingsView: View {
    @ObservedObject var selection: SettingsSelection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The result ↑ and ↓ have moved to; Return opens it.
    @State private var highlighted = 0
    /// Goes up when ⌘F asks for the search field.
    @State private var focusSearch = 0

    private var searching: Bool { !selection.query.trimmingCharacters(in: .whitespaces).isEmpty }
    private var results: [SettingsItem] { SettingsItem.search(selection.query) }

    var body: some View {
        // The sidebar is one rounded panel that runs to the top of the window, so the
        // close, minimise and zoom buttons sit inside it. The pane's name is its header.
        HStack(spacing: 0) {
            sidebar
                .frame(width: SettingsLayout.sidebarWidth)
                .padding(.leading, 8)
                .padding(.vertical, 8)
            VStack(spacing: 0) {
                header
                Divider()
                detail
                    .environmentObject(selection)
            }
        }
        .background {
            // ⌘F puts the cursor in the search field, unless a card covers it.
            Button("Search Settings") { focusSearch += 1 }
                .keyboardShortcut("f")
                .disabled(selection.sheet != nil)
                .opacity(0)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        }
        // Fills the window, title-bar strip included; a fixed height would leave a gap below.
        .frame(minWidth: SettingsLayout.width, maxWidth: .infinity,
               minHeight: SettingsLayout.height, maxHeight: .infinity)
        .ignoresSafeArea(.container, edges: .top)
        .accessibilityHidden(selection.sheet != nil)
        .overlay {
            PopupSheet(isPresented: selection.sheet != nil, dismiss: closeSheet) {
                if let sheet = selection.sheet { sheetContent(sheet) }
            }
            .ignoresSafeArea()
        }
    }

    private func closeSheet() { selection.sheet = nil }

    @ViewBuilder
    private func sheetContent(_ sheet: SettingsSheet) -> some View {
        switch sheet {
        case .page(let page): OnlinePageView(page: page).id(page)
        case .releases: ReleaseHistoryView()
        case .feedback(let draft): FeedbackView(close: closeSheet).id(draft)
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            // Room for the window buttons.
            Color.clear.frame(height: 38)
            SettingsSearchField(text: $selection.query, focusRequest: focusSearch, covered: selection.sheet != nil,
                                onMove: moveHighlight, onSubmit: openHighlighted)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 6)
            if searching {
                searchResults
            } else {
                ForEach(SettingsTab.allCases) { tab in
                    SidebarRow(tab: tab, selected: selection.tab == tab) { selection.tab = tab }
                }
                Spacer(minLength: 0)
            }
            SidebarFooter()
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 4)
        .frame(maxHeight: .infinity)
        .glassSurface(cornerRadius: 16)
        .onChangeCompat(of: selection.query) { query in
            highlighted = 0
            // Once typing pauses, VoiceOver hears how many settings match.
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 500_000_000)
                guard selection.query == query else { return }
                announceResults()
            }
        }
    }

    @ViewBuilder
    private var searchResults: some View {
        let found = results
        if found.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 22, weight: .light))
                    .foregroundStyle(.tertiary)
                Text("No settings found")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement(children: .combine)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(Array(found.enumerated()), id: \.element) { index, item in
                            SettingsResultRow(item: item, selected: index == highlighted) {
                                highlighted = index
                                selection.open(item)
                            }
                            .id(item)
                        }
                    }
                }
                .onChangeCompat(of: highlighted) { index in
                    guard found.indices.contains(index) else { return }
                    proxy.scrollTo(found[index])
                }
            }
            .frame(maxHeight: .infinity)
        }
    }

    private func moveHighlight(_ step: Int) {
        let found = results
        guard !found.isEmpty else { return }
        highlighted = min(max(highlighted + step, 0), found.count - 1)
        // Focus stays in the search field, so VoiceOver is told which result Return opens.
        let item = found[highlighted]
        VoiceOver.announce(item.title + ", " + item.tab.title)
    }

    /// Tells VoiceOver how many settings match the search.
    private func announceResults() {
        guard searching else { return }
        switch results.count {
        case 0: VoiceOver.announce(String(localized: "No settings found"))
        case 1: VoiceOver.announce(String(localized: "1 setting found"))
        case let count: VoiceOver.announce(String(localized: "\(count) settings found"))
        }
    }

    private func openHighlighted() {
        let found = results
        guard found.indices.contains(highlighted) else { return }
        selection.open(found[highlighted])
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(selection.tab.title)
                .font(.system(size: 14, weight: .semibold))
            Text(selection.tab.subtitle)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 22)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var detail: some View {
        ZStack {
            pane(for: selection.tab)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .id(selection.tab)
            .transition(paneTransition)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .animation(Motion.resolve(Motion.standard, reduceMotion: reduceMotion), value: selection.tab)
    }

    @ViewBuilder
    private func pane(for tab: SettingsTab) -> some View {
        switch tab {
        case .general: GeneralSettings()
        case .saving: SavingSettings()
        case .location: LocationSettings()
        case .formats: FormatSettings()
        case .batch: BatchSettings()
        case .shortcuts: ShortcutSettings()
        case .privacy: PrivacySettings()
        case .about: AboutSettings()
        }
    }

    /// The new pane fades in while rising a few points; the old one just fades.
    private var paneTransition: AnyTransition {
        if reduceMotion { return .opacity }
        return .asymmetric(insertion: AnyTransition.opacity.combined(with: .offset(x: 0, y: 6)),
                           removal: .opacity)
    }
}

/// Where a successful save is confirmed.
enum ConfirmStyle: String, CaseIterable, Identifiable {
    case banner, notification, both, none

    init(banner: Bool, notification: Bool) {
        switch (banner, notification) {
        case (true, true): self = .both
        case (false, true): self = .notification
        case (true, false): self = .banner
        case (false, false): self = .none
        }
    }

    var id: String { rawValue }
    var banner: Bool { self == .banner || self == .both }
    var notification: Bool { self == .notification || self == .both }
    var title: String {
        switch self {
        case .banner: return String(localized: "On screen")
        case .notification: return String(localized: "In Notification Center")
        case .both: return String(localized: "Both")
        case .none: return String(localized: "Nowhere")
        }
    }
}

enum SettingsLayout {
    static let width: CGFloat = 760
    static let height: CGFloat = 560
    static let sidebarWidth: CGFloat = 200
}

/// One destination in the sidebar: filled when selected, tinted while the pointer is over it.
private struct SidebarRow: View {
    let tab: SettingsTab
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(selected ? Color.white : Color.accentColor)
                    .frame(width: 20)
                Text(tab.title)
                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Color.white : Color.primary)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .frame(height: 30)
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
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// The app's identity, resting quietly at the foot of the sidebar.
private struct SidebarFooter: View {
    var body: some View {
        HStack(spacing: 8) {
            LogoView(size: 26)
            VStack(alignment: .leading, spacing: 0) {
                Text("NeoPaste").font(.system(size: 12, weight: .semibold))
                Text("Version \(AppInfo.version)").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }
}

private extension View {
    /// Grouped form that sits directly on the detail pane's background, and scrolls to a
    /// setting opened from search.
    func settingsPane(_ tab: SettingsTab) -> some View {
        formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .modifier(RevealsSettings(tab: tab))
    }
}

// MARK: - General

private struct GeneralSettings: View {
    @State private var launchAtLogin = LoginItem.isEnabled
    @AppStorage(Keys.menuBarIcon) private var menuBarIcon = MenuBarIcon.fixed.rawValue
    @AppStorage(Keys.showMenuBarIcon) private var showMenuBarIcon = true
    @AppStorage(Keys.theme) private var theme = Theme.system.rawValue
    @ObservedObject private var shortcuts = ShortcutManager.shared
    /// Turning the icon off was refused because no Save shortcut is set.
    @State private var iconNeedsShortcut = false

    /// Without the icon the Save shortcut is the only way in, so the icon stays until one is set.
    private var menuBarIconShown: Binding<Bool> {
        Binding {
            showMenuBarIcon
        } set: { on in
            if !on, shortcuts.combos[.save] == nil {
                iconNeedsShortcut = true
                VoiceOver.announce(String(localized: "Record a Save shortcut first. Without the icon, it’s the only way to save."))
                return
            }
            iconNeedsShortcut = false
            showMenuBarIcon = on
        }
    }

    var body: some View {
        Form {
            Section("Menu bar") {
                Toggle(isOn: menuBarIconShown) {
                    Text("Show NeoPaste in the menu bar")
                    Text("Turn it off to work with the keyboard shortcuts alone. It still shows while Batch Mode or Pause is on. To get back here, open NeoPaste again from Applications or Spotlight.")
                }
                .settingAnchor(.menuBarIcon)
                if iconNeedsShortcut, shortcuts.combos[.save] == nil {
                    Text("Record a Save shortcut first. Without the icon, it’s the only way to save.")
                        .font(.callout)
                        .foregroundStyle(.orange)
                }
                if showMenuBarIcon {
                    Picker(selection: $menuBarIcon) {
                        ForEach(MenuBarIcon.allCases) { Text($0.title).tag($0.rawValue) }
                    } label: {
                        Text("Menu bar icon shows")
                        Text("It can change with the clipboard: a photo for an image, lines for text, a link, a document for files.")
                    }
                    .id(SettingsItem.iconStyle)
                    LabeledContent {
                        Button("Bring It Back") { StatusMenuController.shared.resetIcon() }
                    } label: {
                        Text("Can’t see the menu bar icon?")
                        Text("Puts it back at the left of the menu bar icons. If an app such as Thaw, Ice or Bartender manages your menu bar, show NeoPaste there too. You can always open Settings by opening NeoPaste again.")
                    }
                    .id(SettingsItem.iconMissing)
                }
            }

            Section("Startup and appearance") {
                Toggle("Open NeoPaste when I log in", isOn: $launchAtLogin)
                    .settingAnchor(.launchAtLogin)
                    .onChangeCompat(of: launchAtLogin) { on in
                        if !LoginItem.set(on) { launchAtLogin = LoginItem.isEnabled }
                    }
                Picker("Appearance", selection: $theme) {
                    ForEach(Theme.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .pickerStyle(.segmented)
                .settingAnchor(.appearance)
                .onChangeCompat(of: theme) { _ in Appearance.apply() }
            }

            Section("iCloud") {
                SyncSettingsRow()
                    .settingAnchor(.syncSettings)
            }
        }
        .settingsPane(.general)
    }
}

// MARK: - Saving

private struct SavingSettings: View {
    @AppStorage(Keys.shortcutSaveStyle) private var shortcutStyle = SaveStyle.direct.rawValue
    @AppStorage(Keys.menuSaveStyle) private var menuStyle = SaveStyle.direct.rawValue
    @AppStorage(Keys.reviewBeforeSave) private var reviewBeforeSave = false
    @AppStorage(Keys.showHUD) private var showHUD = true
    @AppStorage(Keys.postNotifications) private var postNotifications = false
    @AppStorage(Keys.hudPosition) private var hudPosition = HUDPosition.notch.rawValue
    @AppStorage(Keys.playSound) private var playSound = false
    @AppStorage(Keys.hapticFeedback) private var hapticFeedback = false
    @AppStorage(Keys.afterSave) private var afterSave = AfterSave.nothing.rawValue
    @AppStorage(Keys.openAfterSave) private var openAfterSave = false
    @ObservedObject private var permissions = PermissionCenter.shared

    /// The haptics toggle. Turning it on taps once, as a preview; a change from iCloud or a reset doesn't.
    private var hapticFeedbackOn: Binding<Bool> {
        Binding {
            hapticFeedback
        } set: { on in
            hapticFeedback = on
            if on { Cue.performer.perform(.levelChange, performanceTime: .now) }
        }
    }

    private var hasNotch: Bool { HUD.anyNotch }

    /// Says where exactly the message goes, and where it goes when that place can't be used.
    private var positionHint: String {
        switch HUDPosition(rawValue: hudPosition) ?? .notch {
        case .notch:
            return hasNotch ? String(localized: "Hangs from the notch. On other displays, at the top centre.")
                : String(localized: "Just under the menu bar, in the middle.")
        case .menuBarIcon: return String(localized: "When the icon is hidden, at the top right instead.")
        case .topRight:
            // Notification Center banners use the same corner.
            return postNotifications && showHUD ? String(localized: "Notification Center banners also appear here.")
                : String(localized: "Where notifications appear.")
        case .bottomCentre: return String(localized: "Just above the Dock.")
        }
    }

    /// One choice for where a save is confirmed, stored as the two switches the rest of the app reads.
    private var confirmation: Binding<ConfirmStyle> {
        Binding {
            ConfirmStyle(banner: showHUD, notification: postNotifications)
        } set: { style in
            showHUD = style.banner
            guard style.notification else {
                postNotifications = false
                return
            }
            Task {
                if await permissions.requestNotifications() == .granted {
                    postNotifications = true
                } else {
                    postNotifications = false
                    if !showHUD { showHUD = true }
                    if permissions.notifications == .denied { permissions.openNotificationSettings() }
                }
            }
        }
    }

    var body: some View {
        Form {
            Section("How to save") {
                Picker("With the shortcut", selection: $shortcutStyle) {
                    ForEach(SaveStyle.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .settingAnchor(.saveStyle)
                Picker("From the menu bar", selection: $menuStyle) {
                    ForEach(SaveStyle.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .settingAnchor(.menuStyle)
                Toggle(isOn: $reviewBeforeSave) {
                    Text("Review and edit first")
                    Text("Opens a window to edit text, crop or rotate images, trim a list of files, and name the result.")
                }
                .settingAnchor(.review)
            }

            Section("Confirmation") {
                Picker(selection: confirmation) {
                    ForEach(ConfirmStyle.allCases) { Text($0.title).tag($0) }
                } label: {
                    Text("Show each save")
                    if postNotifications, permissions.notifications == .denied {
                        Text("Notifications are turned off for NeoPaste in System Settings.")
                    } else {
                        #if APPSTORE
                        Text("Errors always show on screen.")
                        #else
                        Text("Errors and updates always show on screen.")
                        #endif
                    }
                }
                .settingAnchor(.confirmStyle)
                LabeledContent {
                    HStack {
                        Picker("Position on screen", selection: $hudPosition) {
                            ForEach(HUDPosition.allCases) { position in
                                Text(position.title(hasNotch: hasNotch)).tag(position.rawValue)
                            }
                        }
                        .labelsHidden()
                        .fixedSize()
                        Button("Preview") { HUD.shared.preview() }
                    }
                } label: {
                    Text("Position on screen")
                    Text(positionHint + " " + String(localized: "Errors show here too."))
                }
                .settingAnchor(.confirmPosition)
                Toggle("Play a sound", isOn: $playSound)
                    .settingAnchor(.sound)
                Toggle(isOn: hapticFeedbackOn) {
                    Text("Haptic feedback")
                    #if APPSTORE
                    Text("A tap on a Force Touch trackpad after each save, a lighter one in Batch Mode, and two when a save fails. You feel it only while a finger rests on the trackpad. A mouse or keyboard can’t tap, so keep the sound on too.")
                    #else
                    Text("A tap on your MacBook’s trackpad or Magic Trackpad after each save, a lighter one in Batch Mode, and two when a save fails. You feel it even when you save with a keyboard shortcut.")
                    #endif
                }
                .settingAnchor(.haptics)
            }

            Section("After saving") {
                Picker(selection: $afterSave) {
                    ForEach(AfterSave.allCases) { Text($0.title).tag($0.rawValue) }
                } label: {
                    Text("Clipboard after saving")
                    Text("With a file on the clipboard, ⌘V in Finder, Mail or a chat pastes the file itself.")
                }
                .settingAnchor(.afterSave)
                Toggle(isOn: $openAfterSave) {
                    Text("Open the saved file")
                    Text("Opens it in its usual app.")
                }
                .settingAnchor(.openAfterSave)
            }
        }
        .settingsPane(.saving)
    }
}

// MARK: - Location

private struct LocationSettings: View {
    @State private var folder = SaveLocation.folder()
    @AppStorage(Keys.folderOrganisation) private var organisation = FolderOrganisation.none.rawValue
    @AppStorage(Keys.finderMenuIcon) private var finderMenuIcon = MenuBarIcon.fixed.rawValue
    #if !APPSTORE
    @AppStorage(Keys.useFinderWindow) private var useFinderWindow = false
    @AppStorage(Keys.finderFileAction) private var finderFileAction = FinderFileAction.beside.rawValue
    @ObservedObject private var permissions = PermissionCenter.shared
    #endif

    var body: some View {
        Form {
            Section("Save folder") {
                LabeledContent {
                    HStack {
                        if SaveLocation.isCustom {
                            Button("Use Downloads") {
                                SaveLocation.reset()
                                folder = SaveLocation.folder()
                            }
                        }
                        Button("Choose…") {
                            if let url = SaveLocation.choose() { folder = url }
                        }
                    }
                } label: {
                    FolderPathLabel(url: folder)
                }
                .settingAnchor(.saveFolder)
                Picker("Subfolders", selection: $organisation) {
                    ForEach(FolderOrganisation.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .settingAnchor(.organise)
            }

            Section("Finder") {
                #if !APPSTORE
                Toggle(isOn: $useFinderWindow) {
                    Text("Save into the frontmost Finder window")
                    Text("Into the folder that is open or selected there. Uses the save folder when no Finder window is open.")
                }
                .settingAnchor(.finderWindow)
                .onChangeCompat(of: useFinderWindow) { on in
                    guard on else { return }
                    Task {
                        if await permissions.requestFinder() == .denied { useFinderWindow = false }
                    }
                }
                if useFinderWindow {
                    Picker(selection: $finderFileAction) {
                        ForEach(FinderFileAction.allCases) { Text($0.title).tag($0.rawValue) }
                    } label: {
                        Text("When a file is selected")
                        Text(finderFileHint)
                    }
                    .id(SettingsItem.finderSelection)
                }
                #endif
                FinderMenuToggle()
                    .settingAnchor(.finderMenu)
                Picker(selection: $finderMenuIcon) {
                    ForEach(MenuBarIcon.allCases) { Text($0.title).tag($0.rawValue) }
                } label: {
                    Text("Paste as File icon")
                    Text("Like the menu bar icon, it can change with the clipboard.")
                }
                .settingAnchor(.finderMenuIcon)
                .onChangeCompat(of: finderMenuIcon) { _ in SharedState.updateFinderSymbol() }
            }
        }
        .settingsPane(.location)
    }

    #if !APPSTORE
    private var finderFileHint: String {
        if finderFileAction == FinderFileAction.append.rawValue {
            return String(localized: "Saving adds the clipboard to the selected text, Markdown, CSV, RTF, code or PDF file, and combines a selected picture with a copied one into a new PDF. When the file can’t take what you copied, a new file is saved next to it and the message says so. Save New File Next to… is in the menu bar, and you can give it a shortcut in Shortcuts.")
        }
        return String(localized: "Saving makes a new file in the same folder and leaves the selected file as it is. Add to… is in the menu bar and in Finder’s right-click menu, and you can give it a shortcut in Shortcuts.")
    }
    #endif
}

// MARK: - Formats & Names

private struct FormatSettings: View {
    @AppStorage(Keys.imageFormat) private var imageFormat = "png"
    @AppStorage(Keys.textFormat) private var textFormat = "txt"
    @AppStorage(Keys.smartFormats) private var smartFormats = true
    @AppStorage(Keys.rememberFormat) private var rememberFormat = false
    @AppStorage(Keys.imageQuality) private var imageQuality = 0.85
    @AppStorage(Keys.imageMaxDimension) private var imageMaxDimension = 0
    @AppStorage(Keys.nameTemplate) private var nameTemplate = AppInfo.defaultTemplate

    private var lossy: Bool { imageFormat == "jpg" || imageFormat == "heic" }

    var body: some View {
        Form {
            Section("Formats") {
                Picker("Image format", selection: $imageFormat) {
                    ForEach(SmartFormat.imageFormats, id: \.self) { Text(SmartFormat.title(for: $0)).tag($0) }
                }
                .settingAnchor(.imageFormat)
                Picker("Text format", selection: $textFormat) {
                    ForEach(SmartFormat.textFormats, id: \.self) { Text(SmartFormat.title(for: $0)).tag($0) }
                }
                .settingAnchor(.textFormat)
                Toggle(isOn: $smartFormats) {
                    Text("Recognise what I copied")
                    Text("Links become .webloc, tables .csv, and JSON, SVG, HTML, XML and Markdown get their own extension.")
                }
                .settingAnchor(.smartFormats)
                Toggle(isOn: $rememberFormat) {
                    Text("Remember the format I chose last")
                    Text("After you pick a format from Save As, the save panel or Review and Edit, the next image or text is saved the same way.")
                }
                .settingAnchor(.rememberFormat)
            }

            Section("Images") {
                LabeledContent {
                    HStack {
                        Slider(value: $imageQuality, in: 0.3...1.0, step: 0.05)
                            .frame(width: 200)
                            .accessibilityValue("\(Int(imageQuality * 100)) percent")
                        Text("\(Int(imageQuality * 100))%").monospacedDigit().frame(width: 40, alignment: .trailing)
                    }
                } label: {
                    Text("Image quality")
                    Text(lossy ? String(localized: "Lower quality makes smaller files.")
                         : String(localized: "Quality applies to JPEG and HEIC. Choose one of them above for the smallest files."))
                }
                .disabled(!lossy)
                .settingAnchor(.imageQuality)
                Picker("Image size", selection: $imageMaxDimension) {
                    Text("Original size").tag(0)
                    Text("At most 3840 px").tag(3840)
                    Text("At most 2560 px").tag(2560)
                    Text("At most 1920 px").tag(1920)
                    Text("At most 1280 px").tag(1280)
                }
                .settingAnchor(.imageSize)
            }

            Section("File name") {
                LabeledContent("File name") {
                    VStack(alignment: .trailing, spacing: 4) {
                        TextField("File name", text: $nameTemplate, prompt: Text(AppInfo.defaultTemplate))
                            .labelsHidden()
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 260)
                        Text("Example: \(example)")
                            .font(.callout).foregroundStyle(.secondary)
                            .lineLimit(1).truncationMode(.middle)
                    }
                }
                .settingAnchor(.fileName)
                HStack(spacing: 6) {
                    Text("Insert").foregroundStyle(.secondary)
                    ForEach(["{type}", "{date}", "{time}", "{n}", "{text}"], id: \.self) { token in
                        Button(token) { nameTemplate += token }
                            .controlSize(.small)
                    }
                    Spacer()
                    Button("Reset") { nameTemplate = AppInfo.defaultTemplate }
                        .controlSize(.small)
                }
            }
        }
        .settingsPane(.formats)
    }

    private var example: String {
        let template = nameTemplate.trimmingCharacters(in: .whitespaces).isEmpty ? AppInfo.defaultTemplate : nameTemplate
        return FileNamer.name(template: template, type: "Image") + "." + imageFormat
    }
}

// MARK: - Batch Mode

private struct BatchSettings: View {
    @ObservedObject private var saver = SaveCoordinator.shared
    @AppStorage(Keys.batchFilter) private var batchFilter = BatchFilter.everything.rawValue
    @AppStorage(Keys.batchSubfolder) private var batchSubfolder = true
    @AppStorage(Keys.batchAskFolder) private var batchAskFolder = false
    @AppStorage(Keys.batchInto) private var batchInto = BatchInto.files.rawValue
    @AppStorage(Keys.batchDocument) private var batchDocument = BatchDocument.Kind.rtfd.rawValue
    @AppStorage(Keys.batchLabels) private var batchLabels = true
    @AppStorage(Keys.batchSkipRepeats) private var batchSkipRepeats = true
    @AppStorage(Keys.batchIdle) private var batchIdle = BatchIdle.never.rawValue

    private var batchStatus: String {
        saver.batchActive
            ? String(localized: "On — \(saver.batchCount) saved")
            : String(localized: "Saves every copy until you stop it.")
    }

    var body: some View {
        Form {
            Section {
                LabeledContent {
                    Button(saver.batchActive ? String(localized: "Stop") : String(localized: "Start")) {
                        saver.setBatch(!saver.batchActive)
                    }
                } label: {
                    Text("Batch Mode")
                    Text(batchStatus)
                }
                .settingAnchor(.batchMode)
            }

            Section("What to save") {
                Picker("What Batch Mode saves", selection: $batchFilter) {
                    ForEach(BatchFilter.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .settingAnchor(.batchSave)
                Toggle(isOn: $batchSkipRepeats) {
                    Text("Skip repeated copies")
                    Text("Copying the same thing twice in a row saves it once.")
                }
                .settingAnchor(.batchRepeats)
            }

            Section("Where copies go") {
                Picker("Save copies as", selection: $batchInto) {
                    ForEach(BatchInto.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .settingAnchor(.batchInto)
                if batchInto == BatchInto.document.rawValue {
                    Picker("Document", selection: $batchDocument) {
                        ForEach(BatchDocument.Kind.allCases) { Text($0.title).tag($0.rawValue) }
                    }
                    .settingAnchor(.batchDocument)
                    Text(documentHint).font(.callout).foregroundStyle(.secondary)
                    Toggle(isOn: $batchLabels) {
                        Text("Label each copy with the time and app")
                        Text("A small heading such as “14:03:22 · Safari” above every copy.")
                    }
                    .settingAnchor(.batchLabels)
                }
                Toggle(isOn: $batchAskFolder) {
                    Text("Ask for a folder when it starts")
                    #if APPSTORE
                    Text("Otherwise it uses the save folder.")
                    #else
                    Text("Otherwise it uses the save folder, or the frontmost Finder window if that is turned on.")
                    #endif
                }
                .settingAnchor(.batchAskFolder)
                if batchInto == BatchInto.files.rawValue {
                    Toggle(isOn: $batchSubfolder) {
                        Text("New folder for each run")
                        Text("Named “NeoPaste Batch” with the date and time it started.")
                    }
                    .id(SettingsItem.batchSubfolder)
                }
            }

            Section("Stopping") {
                Picker("Stop after inactivity", selection: $batchIdle) {
                    ForEach(BatchIdle.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .settingAnchor(.batchIdle)
            }
        }
        .settingsPane(.batch)
    }

    private var documentHint: String {
        switch BatchDocument.Kind(rawValue: batchDocument) ?? .rtfd {
        case .rtfd: return String(localized: "Text keeps its styling and pictures sit in line. Opens in TextEdit and Pages. It is a package, so zip it before sending it.")
        case .html: return String(localized: "One self-contained page with pictures and PDFs inside. Opens in any browser.")
        case .md: return String(localized: "Pictures and PDFs go in a folder next to the document and are linked from it.")
        case .txt: return String(localized: "Text only. Pictures and PDFs are noted by size, not kept.")
        }
    }
}

// MARK: - Shortcuts

private struct ShortcutSettings: View {
    var body: some View {
        Form {
            Section {
                ForEach(ShortcutAction.allCases) { action in
                    LabeledContent(action.title) { ShortcutRecorder(action: action) }
                        .settingAnchor(.shortcut(action))
                }
            } footer: {
                Text("Click a shortcut, then press the new keys. Esc cancels, Delete removes it. Shortcuts work in every app.")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Section("Automation") {
                LabeledContent("URL scheme") {
                    Text("neopaste://save?format=png").font(.system(.body, design: .monospaced)).textSelection(.enabled)
                }
                .settingAnchor(.urlScheme)
                Text("Use it from Terminal (`open neopaste://save`) or a launcher. `neopaste://batch` switches Batch Mode. In Finder, right-click a file and choose Services → Copy Contents to Clipboard.")
                    .font(.callout).foregroundStyle(.secondary)
                LabeledContent("Shortcuts app") {
                    Button("Open Shortcuts") {
                        if let url = URL(string: "shortcuts://") { NSWorkspace.shared.open(url) }
                    }
                }
                .settingAnchor(.shortcutsApp)
                Text("NeoPaste adds actions to Shortcuts: save the clipboard as a file, add it to your last text file, replace the last save, pause or resume, review, copy a file’s contents and switch Batch Mode. Most of them also show up in Spotlight.")
                    .font(.callout).foregroundStyle(.secondary)
                LabeledContent("Command line") {
                    Button("Copy Install Command") { CommandLineTool.copyInstallCommand() }
                        .disabled(CommandLineTool.url == nil)
                }
                .settingAnchor(.commandLine)
                Text("Run the copied command in Terminal once, then use `neopaste save`, `neopaste copy notes.txt` or `neopaste batch on` in scripts.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .settingsPane(.shortcuts)
    }
}

// MARK: - Privacy

private struct PrivacySettings: View {
    @ObservedObject private var permissions = PermissionCenter.shared
    @ObservedObject private var monitor = ClipboardMonitor.shared
    @AppStorage(Keys.postNotifications) private var postNotifications = false
    @AppStorage(Keys.useFinderWindow) private var useFinderWindow = false
    @State private var excluded = Prefs.excludedApps
    @AppStorage(Keys.skipLikelySecrets) private var skipLikelySecrets = true

    private func setExcluded(_ list: [String]) {
        excluded = list
        UserDefaults.standard.set(list, forKey: Keys.excludedApps)
    }

    var body: some View {
        Form {
            Section("Recording copies") {
                Toggle(isOn: $monitor.paused) {
                    Text("Pause history and Batch Mode")
                    Text("While paused, copies are not added to Recent Copies and Batch Mode saves nothing.")
                }
                .settingAnchor(.pause)
                Toggle(isOn: $skipLikelySecrets) {
                    Text("Skip codes, keys and card numbers")
                    Text("Copies that look like a one-time code from Messages or Mail, a card number, an API key or a private key are not added to Recent Copies and Batch Mode does not save them. The menu still shows them, and Save still works.")
                }
                .settingAnchor(.skipSecrets)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Pause during a Focus")
                    Text("To pause NeoPaste during a Focus, open System Settings → Focus, pick a Focus, add the NeoPaste filter and turn on Pause NeoPaste.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                .settingAnchor(.focusFilter)
            }

            Section {
                ForEach(excluded, id: \.self) { bundleID in
                    LabeledContent {
                        Button("Remove") { setExcluded(excluded.filter { $0 != bundleID }) }
                            .controlSize(.small)
                    } label: {
                        Label {
                            Text(ExcludedApps.name(for: bundleID))
                        } icon: {
                            Image(nsImage: ExcludedApps.icon(for: bundleID))
                                .resizable().frame(width: 18, height: 18)
                        }
                    }
                }
                Button("Add an App…") {
                    if let bundleID = ExcludedApps.choose(), !excluded.contains(bundleID) {
                        setExcluded(excluded + [bundleID])
                    }
                }
                .settingAnchor(.ignoredApps)
            } header: {
                Text("Apps to ignore")
            } footer: {
                Text("Copies made while one of these apps is in front are not added to Recent Copies and Batch Mode does not save them. You can still save them yourself. Copies from an iPhone or iPad through Universal Clipboard are not affected.")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Section {
                PermissionRow(symbol: "bell", title: String(localized: "Notifications"),
                              reason: String(localized: "Show a banner when a file is saved. Optional."),
                              state: permissions.notifications,
                              allow: {
                                  Task {
                                      if await permissions.requestNotifications() == .granted { postNotifications = true }
                                  }
                              },
                              openSettings: permissions.openNotificationSettings)
                .settingAnchor(.notifications)
                #if !APPSTORE
                PermissionRow(symbol: "macwindow", title: String(localized: "Finder"),
                              reason: String(localized: "Only for “Save into the frontmost Finder window”: asks Finder which folder is open."),
                              state: permissions.finder, needed: useFinderWindow || permissions.finder != .notAsked,
                              allow: { Task { await permissions.requestFinder() } },
                              openSettings: permissions.openAutomationSettings)
                .settingAnchor(.finderAccess)
                #endif
            } header: {
                Text("Permissions")
            } footer: {
                Text("NeoPaste asks for a permission only when you turn on the feature that needs it. It never needs Accessibility or Full Disk Access.")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Section("Your data") {
                Label("Clipboard content stays on this Mac. There is no account and no analytics.",
                      systemImage: "lock.shield")
                .settingAnchor(.yourData)
                Label("Recent copies are kept in memory only and are forgotten when you quit.",
                      systemImage: "memorychip")
                Label("Copies marked as secret by password managers are never kept or auto-saved.",
                      systemImage: "key")
                if skipLikelySecrets {
                    Label("Copies that look like codes, keys or card numbers are not kept or auto-saved either.",
                          systemImage: "creditcard")
                }
                #if !APPSTORE
                Label("NeoPaste goes online to check for updates (you can turn this off in About), and when you open release notes, a help page or send a report.",
                      systemImage: "network")
                #else
                Label("NeoPaste goes online only when you open release notes or a help page, or send a report.",
                      systemImage: "network")
                #endif
            }
        }
        .settingsPane(.privacy)
        .onAppear { permissions.refresh() }
    }
}

// MARK: - About

/// A row in About that opens one of NeoPaste's own windows.
private struct AboutRow: View {
    let title: String
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Label {
                    Text(title)
                } icon: {
                    // A fixed width keeps the titles lined up whatever the symbol's shape.
                    Image(systemName: symbol).frame(width: 18)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct AboutSettings: View {
    @State private var confirmReset = false
    #if !APPSTORE
    @ObservedObject private var updater = Updater.shared
    @AppStorage(Keys.autoCheckUpdates) private var autoCheck = true
    /// A check started from the button: shown for at least a moment, so it reads as a check.
    @State private var manualCheck = false
    /// Counts finished manual checks; each one makes the banner acknowledge the result.
    @State private var finishedChecks = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    #endif

    var body: some View {
        Form {
            Section {
                LabeledContent("Version", value: "\(AppInfo.version) (\(AppInfo.build))" + (AppInfo.isAppStore ? String(localized: " · Mac App Store") : ""))
                    .settingAnchor(.version)
                #if !APPSTORE
                // The App Store build is sold under Apple's licence, so it doesn't state these terms.
                LabeledContent("License", value: String(localized: "Free for personal, non-commercial use"))
                    .settingAnchor(.license)
                #endif
            } header: {
                VStack(spacing: 4) {
                    LogoView(size: 76)
                        .padding(.bottom, 8)
                    Text("NeoPaste").font(.title2.bold()).foregroundStyle(.primary)
                    Text("Save your clipboard as a file. Made by Ario Moniri.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                .textCase(nil)
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
                .padding(.bottom, 14)
            }

            #if !APPSTORE
            Section("Updates") {
                UpdateBanner(title: updateTitle, detail: updateDetail, highlighted: updater.available != nil,
                             busy: isChecking, acknowledged: finishedChecks, staleness: staleness) {
                    if case .available(let release) = updater.state, !isChecking {
                        Button("See What’s New in \(release.version)…") { Windows.showWhatsNew() }
                            .buttonStyle(.borderedProminent)
                            .tint(.white.opacity(0.28))
                    } else {
                        Button("Check Now", action: checkNow)
                            .disabled(isChecking || isDownloading)
                    }
                }
                .listRowInsets(EdgeInsets())
                Toggle("Check for updates automatically", isOn: $autoCheck)
                    .settingAnchor(.updates)
            }
            #else
            Section("Updates") {
                Text("Updates arrive through the Mac App Store.")
                    .foregroundStyle(.secondary)
                    .settingAnchor(.updates)
            }
            #endif

            Section {
                AboutRow(title: String(localized: "What’s New"), symbol: "sparkles") { Windows.showReleaseHistory() }
                    .settingAnchor(.whatsNew)
                AboutRow(title: String(localized: "Report a Problem or Suggest a Feature"), symbol: "bubble.left.and.bubble.right") {
                    Windows.showFeedback()
                }
                .settingAnchor(.feedback)
                ForEach(OnlineContent.Page.allCases) { page in
                    AboutRow(title: page.title, symbol: page.symbol) { Windows.showPage(page) }
                        .settingAnchor(.page(page))
                }
                AboutRow(title: String(localized: "Show the Welcome Guide Again"), symbol: "hand.wave") { Windows.showOnboarding() }
                    .settingAnchor(.welcome)
                #if !APPSTORE
                Link(destination: AppInfo.repoURL) {
                    Label {
                        Text("Source code on GitHub")
                    } icon: {
                        Image(systemName: "chevron.left.forwardslash.chevron.right").frame(width: 18)
                    }
                }
                .settingAnchor(.sourceCode)
                #endif
            } header: {
                Text("Help")
            } footer: {
                Text("Release notes and help pages come from the NeoPaste project and are read when you open them.")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Section {
                Button("Reset All Settings…", role: .destructive) { confirmReset = true }
                    .settingAnchor(.reset)
            }
        }
        .settingsPane(.about)
        .confirmationDialog("Reset all NeoPaste settings?", isPresented: $confirmReset) {
            Button("Reset", role: .destructive, action: reset)
        } message: {
            Text("Your shortcuts, save folder and preferences go back to their defaults. Saved files are not touched.")
        }
    }

    #if !APPSTORE
    private var isChecking: Bool { manualCheck || updater.state == .checking }

    private var isDownloading: Bool {
        if case .downloading = updater.state { return true }
        return false
    }

    /// GitHub answers in a fraction of a second; without a minimum the banner would flicker and land
    /// on the same text, as if nothing happened.
    private func checkNow() {
        withAnimation(Motion.resolve(Motion.standard, reduceMotion: reduceMotion)) { manualCheck = true }
        Task {
            async let minimum: Void? = try? Task.sleep(nanoseconds: 900_000_000)
            await updater.check()
            _ = await minimum
            withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
                manualCheck = false
                finishedChecks += 1
            }
        }
    }

    /// Colours the banner: 0 is green (up to date), rising through red to purple the further this
    /// copy is behind the latest release. Nil keeps the logo's colours (not checked, or no answer).
    private var staleness: Double? {
        switch updater.state {
        case .upToDate: return 0
        case .available(let release), .downloading(let release):
            return Version.staleness(of: AppInfo.version, behind: release.version)
        default: return nil
        }
    }

    private var updateTitle: String {
        if manualCheck { return String(localized: "Checking…") }
        switch updater.state {
        case .available(let release): return String(localized: "Version \(release.version) is available")
        case .downloading(let release): return String(localized: "Installing \(release.version)…")
        case .checking: return String(localized: "Checking…")
        case .failed: return String(localized: "Couldn’t check for updates")
        case .upToDate: return String(localized: "NeoPaste is up to date")
        case .idle: return String(localized: "Version \(AppInfo.version)")
        }
    }

    private var updateDetail: String {
        if case .failed(let message) = updater.state { return message }
        if case .downloading = updater.state { return String(localized: "NeoPaste will reopen when it’s done.") }
        if isChecking { return String(localized: "Asking GitHub for the latest version…") }
        guard let date = updater.lastChecked else { return String(localized: "Not checked yet.") }
        if Date().timeIntervalSince(date) < 60 { return String(localized: "Checked just now.") }
        return String(localized: "Last checked \(date.formatted(.relative(presentation: .named))).")
    }
    #endif

    private func reset() {
        LoginItem.set(false)
        SaveCoordinator.shared.setBatch(false)
        if let domain = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: domain)
        }
        UserDefaults.standard.set(true, forKey: Keys.onboardingDone)
        UserDefaults.standard.set(AppInfo.version, forKey: Keys.lastSeenVersion)
        SaveCoordinator.shared.clearRecents()
        ShortcutManager.shared.resetToDefaults()
        Appearance.apply()
        HUD.shared.info(String(localized: "Settings were reset"), symbol: "arrow.counterclockwise.circle.fill")
    }
}

#if !APPSTORE
/// The update status as a small living banner: the logo's colours drift behind frosted glass,
/// and it brightens and lifts while the pointer is over it.
private struct UpdateBanner<Action: View>: View {
    let title: String
    let detail: String
    let highlighted: Bool
    /// A check is running: the icon turns.
    var busy = false
    /// Goes up by one when a check the user asked for ends: the icon pops and a light sweeps across.
    var acknowledged = 0
    /// How far behind the latest release this copy is, 0...1; nil for the logo's colours.
    var staleness: Double?
    @ViewBuilder var action: () -> Action

    @State private var hovering = false
    @State private var spin = false
    @State private var pop = false
    @State private var sweep = false
    @State private var drift = false
    @State private var shimmer = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The hue the banner is built around: green when current, then amber, red and finally purple.
    private var baseHue: Double? {
        guard let staleness else { return nil }
        let hue = 0.36 - min(max(staleness, 0), 1) * 0.56
        return hue < 0 ? hue + 1 : hue
    }

    /// A wide band of colours that slides behind the text: neighbours of the base hue, so it stays
    /// a living gradient in one family of tones; without one, the logo's colours.
    private var colors: [Color] {
        if let hue = baseHue {
            let steps: [(Double, Double, Double)] = [(-0.05, 0.80, 0.72), (0.0, 0.85, 0.80), (0.05, 0.75, 0.88),
                                                     (0.02, 0.90, 0.66), (-0.04, 0.70, 0.84), (0.06, 0.82, 0.74),
                                                     (-0.05, 0.80, 0.72)]
            return steps.map { shift, saturation, brightness in
                var value = hue + shift
                if value < 0 { value += 1 } else if value > 1 { value -= 1 }
                return Color(hue: value, saturation: saturation, brightness: brightness)
            }
        }
        return [
            Color(red: 0.05, green: 0.70, blue: 0.78),
            Color(red: 0.14, green: 0.76, blue: 0.50),
            Color(red: 0.20, green: 0.50, blue: 0.96),
            Color(red: 0.56, green: 0.36, blue: 0.94),
            Color(red: 0.92, green: 0.34, blue: 0.62),
            Color(red: 0.97, green: 0.56, blue: 0.28),
            Color(red: 0.05, green: 0.70, blue: 0.78),
        ]
    }

    private var glow: Color {
        baseHue.map { Color(hue: $0, saturation: 0.8, brightness: 0.85) } ?? Color(red: 0.1, green: 0.7, blue: 0.8)
    }

    private var textChange: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity),
                                              removal: .move(edge: .top).combined(with: .opacity))
    }

    @ViewBuilder private var icon: some View {
        let symbol = busy ? "arrow.triangle.2.circlepath" : highlighted ? "arrow.down.circle.fill" : "checkmark.seal.fill"
        Image(systemName: symbol)
            .font(.system(size: busy ? 22 : 26, weight: busy ? .semibold : .regular))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(.white)
            .rotationEffect(.degrees(busy ? (spin ? 360 : 0) : (hovering && !reduceMotion && !highlighted ? 8 : 0)))
            .scaleEffect(pop ? 1.4 : (hovering && !reduceMotion ? 1.12 : 1))
            .id(symbol)
            .transition(.scale(scale: 0.6).combined(with: .opacity))
    }

    var body: some View {
        HStack(spacing: 12) {
            icon
                .frame(width: 30, height: 30)
            VStack(alignment: .leading, spacing: 2) {
                MarqueeText(text: title, font: .headline)
                    .foregroundStyle(.white)
                    .id(title)
                    .transition(textChange)
                MarqueeText(text: detail, font: .callout)
                    .foregroundStyle(.white.opacity(0.86))
                    .id(detail)
                    .transition(textChange)
            }
            .clipped()
            .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
            Spacer(minLength: 12)
            action()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background {
            ZStack {
                LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing)
                    .frame(width: 1500)
                    .offset(x: drift ? -420 : 420)
                    .saturation(hovering ? 1.25 : 1)
                    .brightness(hovering ? 0.05 : 0)
                    .hueRotation(.degrees(shimmer ? 12 : 0))
                    .animation(.easeInOut(duration: 1.2), value: staleness)
                // Keeps white text readable over the lighter colours.
                Color.black.opacity(0.14)
                // A sheen along the top edge, like glass catching light.
                LinearGradient(colors: [.white.opacity(hovering ? 0.26 : 0.16), .clear],
                               startPoint: .top, endPoint: .center)
                // The light that sweeps across once a check is done.
                GeometryReader { proxy in
                    LinearGradient(colors: [.clear, .white.opacity(0.38), .clear],
                                   startPoint: .leading, endPoint: .trailing)
                        .frame(width: proxy.size.width * 0.35)
                        .rotationEffect(.degrees(18))
                        .offset(x: sweep ? proxy.size.width * 1.2 : -proxy.size.width * 0.5)
                        .opacity(sweep ? 1 : 0)
                }
                .allowsHitTesting(false)
            }
        }
        .clipShape(RoundedRectangle.squircle(10))
        .overlay(
            RoundedRectangle.squircle(10)
                .strokeBorder(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0.08)],
                                             startPoint: .top, endPoint: .bottom), lineWidth: 1)
        )
        .shadow(color: glow.opacity(hovering ? 0.5 : 0), radius: 14, y: 3)
        .scaleEffect(hovering && !reduceMotion ? 1.01 : 1)
        .onHover { inside in
            withAnimation(Motion.resolve(Motion.standard, reduceMotion: reduceMotion)) { hovering = inside }
            guard !reduceMotion else { return }
            // While the pointer is over it, the tones breathe within their own family.
            if inside {
                withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { shimmer = true }
            } else {
                withAnimation(.easeOut(duration: 0.4)) { shimmer = false }
            }
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 9).repeatForever(autoreverses: true)) { drift = true }
        }
        .onChangeCompat(of: busy) { running in
            guard !reduceMotion else { return }
            if running {
                spin = false
                withAnimation(.linear(duration: 0.9).repeatForever(autoreverses: false)) { spin = true }
            } else {
                withAnimation(.easeOut(duration: 0.2)) { spin = false }
            }
        }
        .onChangeCompat(of: acknowledged) { _ in
            guard !reduceMotion else { return }
            pop = true
            withAnimation(.spring(response: 0.35, dampingFraction: 0.45)) { pop = false }
            sweep = false
            withAnimation(.easeInOut(duration: 0.8)) { sweep = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) { sweep = false }
        }
        .accessibilityElement(children: .contain)
    }
}

/// One line of text that scrolls in a seamless loop when it is wider than its space: it rests at
/// the start, glides through, and the edges fade. With Reduce Motion it wraps instead.
private struct MarqueeText: View {
    let text: String
    let font: Font

    @State private var textWidth: CGFloat = 0
    @State private var boxWidth: CGFloat = 0
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let gap: CGFloat = 36
    private let speed: CGFloat = 30
    private let rest: Double = 1.8

    private var overflows: Bool { boxWidth > 0 && textWidth > boxWidth + 0.5 }

    @ViewBuilder var body: some View {
        if reduceMotion {
            Text(text).font(font)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            marquee
                // The scrolling line repeats the text; VoiceOver reads it once.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(text)
        }
    }

    private var marquee: some View {
        // The hidden copy gives the line its height and takes the width it is offered.
        Text(text).font(font).lineLimit(1).hidden()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(GeometryReader { proxy in
                Color.clear
                    .onAppear { boxWidth = proxy.size.width }
                    .onChangeCompat(of: proxy.size.width) { boxWidth = $0 }
            })
            .background(alignment: .leading) {
                Text(text).font(font).lineLimit(1).fixedSize().hidden()
                    .background(GeometryReader { proxy in
                        Color.clear
                            .onAppear { textWidth = proxy.size.width }
                            .onChangeCompat(of: proxy.size.width) { textWidth = $0 }
                    })
            }
            .overlay(alignment: .leading) { line }
            .help(overflows ? text : "")
            .onChangeCompat(of: text) { _ in start = Date() }
    }

    @ViewBuilder private var line: some View {
        if overflows {
            TimelineView(.animation) { context in
                let distance = textWidth + gap
                let travel = Double(distance / speed)
                let elapsed = context.date.timeIntervalSince(start).truncatingRemainder(dividingBy: travel + rest)
                let offset = elapsed < rest ? 0 : CGFloat(Self.ease((elapsed - rest) / travel)) * distance
                HStack(spacing: gap) {
                    Text(text)
                    Text(text)
                }
                .font(font).lineLimit(1).fixedSize()
                .offset(x: -offset)
            }
            .frame(width: boxWidth, alignment: .leading)
            .clipped()
            .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.04),
                                         .init(color: .black, location: 0.9), .init(color: .clear, location: 1)],
                                 startPoint: .leading, endPoint: .trailing))
            .transition(.opacity)
        } else {
            Text(text).font(font).lineLimit(1)
                .frame(width: boxWidth, alignment: .leading)
        }
    }

    /// Starts and ends the glide gently, so each loop eases off the rest and settles back into it.
    private static func ease(_ t: Double) -> Double {
        let x = min(max(t, 0), 1)
        return x < 0.5 ? 2 * x * x : 1 - pow(-2 * x + 2, 2) / 2
    }
}
#endif
