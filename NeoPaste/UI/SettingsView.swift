//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import SwiftUI

enum SettingsTab: String, CaseIterable, Identifiable {
    case general, saving, shortcuts, privacy, about

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var symbol: String {
        switch self {
        case .general: return "gearshape"
        case .saving: return "square.and.arrow.down"
        case .shortcuts: return "keyboard"
        case .privacy: return "hand.raised"
        case .about: return "info.circle"
        }
    }
}

@MainActor
final class SettingsSelection: ObservableObject {
    @Published var tab: SettingsTab = .general
}

struct SettingsView: View {
    @ObservedObject var selection: SettingsSelection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            SettingsSidebar(selection: selection)
            detail
        }
        .frame(width: SettingsLayout.width, height: SettingsLayout.height)
        .background(Color(nsColor: .windowBackgroundColor))
        // The window uses a transparent, full-size title bar: lay out under it.
        .ignoresSafeArea()
    }

    private var detail: some View {
        ZStack {
            VStack(alignment: .leading, spacing: 0) {
                Text(selection.tab.title)
                    .font(.title.weight(.bold))
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .accessibilityAddTraits(.isHeader)
                pane(for: selection.tab)
            }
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

private enum SettingsLayout {
    static let width: CGFloat = 720
    static let height: CGFloat = 500
    static let sidebarWidth: CGFloat = 190
    /// Room for the traffic-light buttons above the first sidebar row.
    static let titleBarClearance: CGFloat = 36
    /// How far the floating glass sidebar sits from the window edge (macOS 26).
    static let glassInset: CGFloat = 8
    static let rowHeight: CGFloat = 30
    static let rowRadius: CGFloat = 8
}

// MARK: - Sidebar

private struct SettingsSidebar: View {
    @ObservedObject var selection: SettingsSelection

    var body: some View {
        if #available(macOS 26.0, *) {
            // Liquid Glass: a floating panel inset from the window edge, like system sidebars.
            rows(topClearance: SettingsLayout.titleBarClearance - SettingsLayout.glassInset)
                .frame(width: SettingsLayout.sidebarWidth)
                .frame(maxHeight: .infinity, alignment: .top)
                .glassSurface(cornerRadius: Radius.card)
                .padding([.leading, .top, .bottom], SettingsLayout.glassInset)
        } else {
            rows(topClearance: SettingsLayout.titleBarClearance)
                .frame(width: SettingsLayout.sidebarWidth)
                .frame(maxHeight: .infinity, alignment: .top)
                .background(SidebarMaterial())
                .overlay(alignment: .trailing) {
                    Rectangle()
                        .fill(Color(nsColor: .separatorColor))
                        .frame(width: 1)
                }
        }
    }

    private func rows(topClearance: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(SettingsTab.allCases.enumerated()), id: \.element) { index, tab in
                SidebarRow(tab: tab, selected: selection.tab == tab) {
                    selection.tab = tab
                }
                .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, topClearance)
        .padding(.bottom, 10)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Settings sections")
    }
}

private struct SidebarRow: View {
    let tab: SettingsTab
    let selected: Bool
    let action: () -> Void

    @State private var hovering = false
    @Environment(\.controlActiveState) private var activeState

    /// The accent highlight is only shown while the window is active, as in System Settings.
    private var emphasized: Bool { selected && activeState != .inactive }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(emphasized ? Color.white : Color.accentColor)
                    .frame(width: 22)
                    .accessibilityHidden(true)
                Text(tab.title)
                    .font(.system(size: 13))
                    .lineLimit(1)
            }
        }
        .buttonStyle(SidebarRowStyle(selected: selected, emphasized: emphasized, hovering: hovering))
        .onHover { hovering = $0 }
        .animation(Motion.quick, value: hovering)
        .animation(Motion.quick, value: selected)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct SidebarRowStyle: ButtonStyle {
    let selected: Bool
    let emphasized: Bool
    let hovering: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(emphasized ? Color.white : Color.primary)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: SettingsLayout.rowHeight)
            .background(fill(pressed: configuration.isPressed),
                        in: RoundedRectangle.squircle(SettingsLayout.rowRadius))
            .contentShape(RoundedRectangle.squircle(SettingsLayout.rowRadius))
    }

    private func fill(pressed: Bool) -> Color {
        if emphasized { return Color.accentColor.opacity(pressed ? 0.85 : 1) }
        if selected { return Color.primary.opacity(0.12) }
        if pressed { return Color.primary.opacity(0.12) }
        return Color.primary.opacity(hovering ? 0.07 : 0)
    }
}

/// The system sidebar material, for systems without Liquid Glass.
private struct SidebarMaterial: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .sidebar
        view.blendingMode = .behindWindow
        view.state = .followsWindowActiveState
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

private extension View {
    /// Grouped form that sits directly on the detail pane's background.
    func settingsPane() -> some View {
        formStyle(.grouped)
            .scrollContentBackground(.hidden)
    }
}

// MARK: - General

private struct GeneralSettings: View {
    @State private var folder = SaveLocation.folder()
    @State private var launchAtLogin = LoginItem.isEnabled
    @AppStorage(Keys.useFinderWindow) private var useFinderWindow = false
    @AppStorage(Keys.shortcutSaveStyle) private var shortcutStyle = SaveStyle.direct.rawValue
    @AppStorage(Keys.menuSaveStyle) private var menuStyle = SaveStyle.direct.rawValue
    @AppStorage(Keys.reviewBeforeSave) private var reviewBeforeSave = false
    @AppStorage(Keys.showHUD) private var showHUD = true
    @AppStorage(Keys.postNotifications) private var postNotifications = false
    @AppStorage(Keys.playSound) private var playSound = false
    @AppStorage(Keys.theme) private var theme = Theme.system.rawValue
    @ObservedObject private var permissions = PermissionCenter.shared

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
                #if !APPSTORE
                Toggle(isOn: $useFinderWindow) {
                    Text("Save into the frontmost Finder window")
                    Text("Falls back to the save folder when no Finder window is open.")
                }
                .onChangeCompat(of: useFinderWindow) { on in
                    guard on else { return }
                    Task {
                        if await permissions.requestFinder() == .denied { useFinderWindow = false }
                    }
                }
                #endif
            }

            Section("When I save") {
                Picker("With the shortcut", selection: $shortcutStyle) {
                    ForEach(SaveStyle.allCases) { Text($0.title).tag($0.rawValue) }
                }
                Picker("From the menu bar", selection: $menuStyle) {
                    ForEach(SaveStyle.allCases) { Text($0.title).tag($0.rawValue) }
                }
                Toggle(isOn: $reviewBeforeSave) {
                    Text("Review and edit first")
                    Text("Opens a window to check, edit and name text or images before saving.")
                }
            }

            Section("Confirmation") {
                Toggle("Show a confirmation under the menu bar", isOn: $showHUD)
                Toggle(isOn: $postNotifications) {
                    Text("Also post a notification")
                    if permissions.notifications == .denied {
                        Text("Notifications are turned off for NeoPaste in System Settings.")
                    }
                }
                .onChangeCompat(of: postNotifications) { on in
                    guard on else { return }
                    Task {
                        if await permissions.requestNotifications() != .granted {
                            postNotifications = false
                            if permissions.notifications == .denied { permissions.openNotificationSettings() }
                        }
                    }
                }
                Toggle("Play a sound", isOn: $playSound)
            }

            Section("App") {
                Toggle("Open NeoPaste when I log in", isOn: $launchAtLogin)
                    .onChangeCompat(of: launchAtLogin) { on in
                        if !LoginItem.set(on) { launchAtLogin = LoginItem.isEnabled }
                    }
                Picker("Appearance", selection: $theme) {
                    ForEach(Theme.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .pickerStyle(.segmented)
                .onChangeCompat(of: theme) { _ in Appearance.apply() }
            }
        }
        .settingsPane()
    }
}

// MARK: - Saving

private struct SavingSettings: View {
    @AppStorage(Keys.imageFormat) private var imageFormat = "png"
    @AppStorage(Keys.textFormat) private var textFormat = "txt"
    @AppStorage(Keys.smartFormats) private var smartFormats = true
    @AppStorage(Keys.imageQuality) private var imageQuality = 0.85
    @AppStorage(Keys.imageMaxDimension) private var imageMaxDimension = 0
    @AppStorage(Keys.nameTemplate) private var nameTemplate = AppInfo.defaultTemplate
    @AppStorage(Keys.folderOrganisation) private var organisation = FolderOrganisation.none.rawValue
    @AppStorage(Keys.batchSubfolder) private var batchSubfolder = true

    private var lossy: Bool { imageFormat == "jpg" || imageFormat == "heic" }

    var body: some View {
        Form {
            Section("Formats") {
                Picker("Images", selection: $imageFormat) {
                    ForEach(SmartFormat.imageFormats, id: \.self) { Text(SmartFormat.title(for: $0)).tag($0) }
                }
                Picker("Text", selection: $textFormat) {
                    ForEach(SmartFormat.textFormats, id: \.self) { Text(SmartFormat.title(for: $0)).tag($0) }
                }
                Toggle(isOn: $smartFormats) {
                    Text("Recognise what I copied")
                    Text("Links become .webloc, tables .csv, and JSON, SVG, HTML, XML and Markdown get their own extension.")
                }
            }

            Section("Image size") {
                LabeledContent("Quality") {
                    HStack {
                        Slider(value: $imageQuality, in: 0.3...1.0, step: 0.05)
                            .frame(width: 200)
                            .accessibilityValue("\(Int(imageQuality * 100)) percent")
                        Text("\(Int(imageQuality * 100))%").monospacedDigit().frame(width: 40, alignment: .trailing)
                    }
                }
                .disabled(!lossy)
                .help(lossy ? "Lower quality makes smaller files." : "Quality applies to JPEG and HEIC.")
                Picker("Longest side", selection: $imageMaxDimension) {
                    Text("Original size").tag(0)
                    Text("At most 3840 px").tag(3840)
                    Text("At most 2560 px").tag(2560)
                    Text("At most 1920 px").tag(1920)
                    Text("At most 1280 px").tag(1280)
                }
                if !lossy {
                    Text("Quality applies to JPEG and HEIC. Choose one of them above for the smallest files.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }

            Section("Names and folders") {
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
                HStack(spacing: 6) {
                    Text("Insert").foregroundStyle(.secondary)
                    ForEach(["{type}", "{date}", "{time}", "{n}"], id: \.self) { token in
                        Button(token) { nameTemplate += token }
                            .controlSize(.small)
                    }
                    Spacer()
                    Button("Reset") { nameTemplate = AppInfo.defaultTemplate }
                        .controlSize(.small)
                }
                Picker("Organise into", selection: $organisation) {
                    ForEach(FolderOrganisation.allCases) { Text($0.title).tag($0.rawValue) }
                }
                Toggle(isOn: $batchSubfolder) {
                    Text("Give each Batch Mode run its own folder")
                    Text("Named “NeoPaste Batch” with the date and time it started.")
                }
            }
        }
        .settingsPane()
    }

    private var example: String {
        let template = nameTemplate.trimmingCharacters(in: .whitespaces).isEmpty ? AppInfo.defaultTemplate : nameTemplate
        return FileNamer.name(template: template, type: "Image") + "." + imageFormat
    }
}

// MARK: - Shortcuts

private struct ShortcutSettings: View {
    var body: some View {
        Form {
            Section {
                ForEach(ShortcutAction.allCases) { action in
                    LabeledContent(action.title) { ShortcutRecorder(action: action) }
                }
            } footer: {
                Text("Click a shortcut, then press the new keys. Esc cancels, Delete removes it. Shortcuts work in every app.")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Section("Automation") {
                LabeledContent("URL scheme") {
                    Text("neopaste://save?format=png").font(.system(.body, design: .monospaced)).textSelection(.enabled)
                }
                Text("Use it from Shortcuts, Terminal (`open neopaste://save`) or a launcher. `neopaste://batch` switches Batch Mode. In Finder, right-click a folder and choose Services → Save Clipboard Here.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .settingsPane()
    }
}

// MARK: - Privacy

private struct PrivacySettings: View {
    @ObservedObject private var permissions = PermissionCenter.shared
    @AppStorage(Keys.postNotifications) private var postNotifications = false
    @AppStorage(Keys.useFinderWindow) private var useFinderWindow = false
    @State private var folder = SaveLocation.folder()

    var body: some View {
        Form {
            Section {
                PermissionRow(symbol: "bell", title: "Notifications",
                              reason: "Show a banner when a file is saved. Optional.",
                              state: permissions.notifications,
                              allow: {
                                  Task {
                                      if await permissions.requestNotifications() == .granted { postNotifications = true }
                                  }
                              },
                              openSettings: permissions.openNotificationSettings)
                PermissionRow(symbol: "folder", title: "Save folder",
                              reason: "NeoPaste writes to \(SaveLocation.displayPath(folder)). Choosing a folder is what grants access to it.",
                              state: .granted, allow: {}, openSettings: {})
                #if !APPSTORE
                PermissionRow(symbol: "macwindow", title: "Finder",
                              reason: "Only for “Save into the frontmost Finder window”: asks Finder which folder is open.",
                              state: permissions.finder, needed: useFinderWindow || permissions.finder != .notAsked,
                              allow: { Task { await permissions.requestFinder() } },
                              openSettings: permissions.openAutomationSettings)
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
                Label("Recent copies are kept in memory only and are forgotten when you quit.",
                      systemImage: "memorychip")
                Label("Copies marked as secret by password managers are never kept or auto-saved.",
                      systemImage: "key")
                #if !APPSTORE
                Label("The only network request is the update check to GitHub. Turn it off in About.",
                      systemImage: "network")
                #else
                Label("This version makes no network requests.", systemImage: "network.slash")
                #endif
            }
        }
        .settingsPane()
        .onAppear {
            permissions.refresh()
            folder = SaveLocation.folder()
        }
    }
}

// MARK: - About

private struct AboutSettings: View {
    @State private var confirmReset = false
    #if !APPSTORE
    @ObservedObject private var updater = Updater.shared
    @AppStorage(Keys.autoCheckUpdates) private var autoCheck = true
    #endif

    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable().frame(width: 56, height: 56)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("NeoPaste").font(.title3.bold())
                        Text("Version \(AppInfo.version) (\(AppInfo.build))" + (AppInfo.isAppStore ? " · Mac App Store" : ""))
                            .foregroundStyle(.secondary)
                        Text("Made by Ario Moniri. Free for personal, non-commercial use.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }

            #if !APPSTORE
            Section("Updates") {
                LabeledContent {
                    switch updater.state {
                    case .available(let release):
                        Button("See What’s New in \(release.version)…") { Windows.showWhatsNew() }
                            .buttonStyle(.borderedProminent)
                    case .checking:
                        ProgressView().controlSize(.small)
                    case .downloading:
                        ProgressView().controlSize(.small)
                    default:
                        Button("Check Now") { Task { await updater.check() } }
                    }
                } label: {
                    Text(updateTitle)
                    Text(updateDetail)
                }
                Toggle("Check for updates automatically", isOn: $autoCheck)
            }
            #else
            Section("Updates") {
                Text("Updates arrive through the Mac App Store.")
                    .foregroundStyle(.secondary)
            }
            #endif

            Section("Help") {
                Link(destination: AppInfo.repoURL.appendingPathComponent("blob/main/CHANGELOG.md")) {
                    Label("What’s new", systemImage: "sparkles")
                }
                Link(destination: AppInfo.repoURL.appendingPathComponent("issues/new/choose")) {
                    Label("Report a problem or suggest a feature", systemImage: "ladybug")
                }
                Link(destination: AppInfo.repoURL) {
                    Label("Source code on GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                }
                Link(destination: AppInfo.repoURL.appendingPathComponent("blob/main/PRIVACY.md")) {
                    Label("Privacy policy", systemImage: "hand.raised")
                }
                Button("Show the welcome guide again") { Windows.showOnboarding() }
            }

            Section {
                Button("Reset All Settings…", role: .destructive) { confirmReset = true }
            }
        }
        .settingsPane()
        .confirmationDialog("Reset all NeoPaste settings?", isPresented: $confirmReset) {
            Button("Reset", role: .destructive, action: reset)
        } message: {
            Text("Your shortcuts, save folder and preferences go back to their defaults. Saved files are not touched.")
        }
    }

    #if !APPSTORE
    private var updateTitle: String {
        switch updater.state {
        case .available(let release): return "Version \(release.version) is available"
        case .downloading(let release): return "Installing \(release.version)…"
        case .checking: return "Checking…"
        case .failed: return "Couldn’t check for updates"
        case .upToDate: return "NeoPaste is up to date"
        case .idle: return "Version \(AppInfo.version)"
        }
    }

    private var updateDetail: String {
        if case .failed(let message) = updater.state { return message }
        if case .downloading = updater.state { return "NeoPaste will reopen when it’s done." }
        guard let date = updater.lastChecked else { return "Not checked yet." }
        return "Last checked \(date.formatted(.relative(presentation: .named)))."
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
        HUD.shared.info("Settings were reset", symbol: "arrow.counterclockwise.circle.fill")
    }
}
