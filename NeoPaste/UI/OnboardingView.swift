//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import SwiftUI

/// First run: three short steps. Nothing here is required; every step has a sensible default
/// and permissions are only requested when the user switches the matching option on.
struct OnboardingView: View {
    let finish: () -> Void

    @State private var step = 0
    @State private var forward = true
    @State private var folder = SaveLocation.folder()
    @State private var launchAtLogin = LoginItem.isEnabled
    @AppStorage(Keys.postNotifications) private var postNotifications = false
    @AppStorage(Keys.useFinderWindow) private var useFinderWindow = false
    @ObservedObject private var permissions = PermissionCenter.shared
    @ObservedObject private var shortcuts = ShortcutManager.shared
    @ObservedObject private var saver = SaveCoordinator.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let lastStep = 2

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch step {
                case 0: welcome
                case 1: location
                default: tryIt
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 40)
            .padding(.top, 44)
            .id(step)
            .transition(reduceMotion ? .opacity : .asymmetric(
                insertion: .offset(x: forward ? 24 : -24).combined(with: .opacity),
                removal: .offset(x: forward ? -24 : 24).combined(with: .opacity)))

            footer
        }
        .frame(width: 520, height: 440)
        .background(.background)
    }

    // MARK: Steps

    private var welcome: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 84, height: 84)
                .accessibilityHidden(true)
            Text("Save your clipboard as a file")
                .font(.title2.bold())
            Text("Copy anything — text, code, a screenshot, files. Press your shortcut and it’s a file.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 8) {
                HStack {
                    Text("Your shortcut")
                    Spacer()
                    ShortcutRecorder(action: .save)
                }
                Text("Click it to record a different one. NeoPaste lives in the menu bar, not the Dock.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .padding(.top, 6)
            Spacer(minLength: 0)
        }
    }

    private var location: some View {
        VStack(spacing: 14) {
            stepIcon("folder")
            Text("Where should files go?")
                .font(.title2.bold())
            Text("Downloads works out of the box. Pick another folder any time — iCloud Drive keeps saves in sync across your Macs.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 10) {
                HStack {
                    FolderPathLabel(url: folder)
                    Spacer()
                    Button("Choose…") {
                        if let url = SaveLocation.choose() { folder = url }
                    }
                }
                #if !APPSTORE
                Divider()
                Toggle(isOn: $useFinderWindow) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Save into the frontmost Finder window")
                        Text(finderHint).font(.callout).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .toggleStyle(.switch)
                .onChangeCompat(of: useFinderWindow) { on in
                    guard on else { return }
                    Task {
                        if await permissions.requestFinder() == .denied { useFinderWindow = false }
                    }
                }
                #endif
            }
            .padding(14)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .padding(.top, 6)
            Spacer(minLength: 0)
        }
    }

    private var tryIt: some View {
        VStack(spacing: 14) {
            stepIcon(saver.recents.isEmpty ? "sparkles" : "checkmark.circle.fill",
                     tint: saver.recents.isEmpty ? .accentColor : .green)
            Text(saver.recents.isEmpty ? "Try it" : "That’s it")
                .font(.title2.bold())
                .contentTransition(.opacity)
            HStack(spacing: 6) {
                Text("Copy something, then press")
                KeyCap(text: shortcuts.display(.save).isEmpty ? "your shortcut" : shortcuts.display(.save))
            }
            .foregroundStyle(.secondary)

            VStack(spacing: 10) {
                Toggle(isOn: $postNotifications) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Also notify me when a file is saved")
                        Text(notificationHint).font(.callout).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .toggleStyle(.switch)
                .onChangeCompat(of: postNotifications) { on in
                    guard on else { return }
                    Task {
                        if await permissions.requestNotifications() != .granted { postNotifications = false }
                    }
                }
                Divider()
                Toggle(isOn: $launchAtLogin) {
                    Text("Open NeoPaste when I log in").frame(maxWidth: .infinity, alignment: .leading)
                }
                    .toggleStyle(.switch)
                    .onChangeCompat(of: launchAtLogin) { on in
                        if !LoginItem.set(on) { launchAtLogin = LoginItem.isEnabled }
                    }
            }
            .padding(14)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .padding(.top, 6)
            Spacer(minLength: 0)
        }
    }

    private var notificationHint: String {
        permissions.notifications == .denied
            ? "Notifications are off in System Settings. A small confirmation still appears under the menu bar."
            : "Optional. A small confirmation appears under the menu bar either way."
    }

    #if !APPSTORE
    private var finderHint: String {
        permissions.finder == .denied
            ? "Finder access was declined. Allow it in System Settings → Privacy & Security → Automation."
            : "macOS will ask once to let NeoPaste see which folder is open."
    }
    #endif

    private func stepIcon(_ name: String, tint: Color = .accentColor) -> some View {
        Image(systemName: name)
            .font(.system(size: 52, weight: .regular))
            .foregroundStyle(tint)
            .frame(height: 84)
            .symbolSwapTransition()
            .accessibilityHidden(true)
    }

    // MARK: Footer

    private var footer: some View {
        HStack {
            if step > 0 {
                Button("Back") { go(to: step - 1) }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
            } else {
                Button("Skip") { complete() }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            HStack(spacing: 6) {
                ForEach(0...lastStep, id: \.self) { index in
                    Circle()
                        .fill(index == step ? Color.accentColor : Color.secondary.opacity(0.3))
                        .frame(width: 6, height: 6)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Step \(step + 1) of \(lastStep + 1)")
            Spacer()
            Button(step == lastStep ? "Done" : "Continue") {
                step == lastStep ? complete() : go(to: step + 1)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 20)
    }

    private func go(to next: Int) {
        forward = next > step
        withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .easeInOut(duration: 0.28)) {
            step = next
        }
    }

    private func complete() {
        UserDefaults.standard.set(true, forKey: Keys.onboardingDone)
        finish()
    }
}
