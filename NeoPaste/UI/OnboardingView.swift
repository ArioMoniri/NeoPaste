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
    /// Flips once, shortly after the first save, to give the checkmark a single bounce.
    @State private var celebrate = false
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
            // A ZStack so the leaving and arriving steps overlap instead of sharing the height.
            ZStack {
                page
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 40)
                    .padding(.top, 44)
                    .id(step)
                    .transition(stepTransition)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            footer
        }
        .frame(width: 520, height: 440)
        .background(.background)
        // Closing the window counts as done, so the guide doesn't come back at every launch.
        .onDisappear { UserDefaults.standard.set(true, forKey: Keys.onboardingDone) }
    }

    @ViewBuilder private var page: some View {
        switch step {
        case 0: welcome
        case 1: location
        default: tryIt
        }
    }

    /// A short directional slide with a fade; a plain cross-fade with Reduce Motion.
    private var stepTransition: AnyTransition {
        if reduceMotion { return .opacity }
        let distance: CGFloat = 28
        return .asymmetric(
            insertion: .offset(x: forward ? distance : -distance).combined(with: .opacity),
            removal: .offset(x: forward ? -distance : distance).combined(with: .opacity))
    }

    // MARK: Steps

    private var welcome: some View {
        VStack(spacing: 14) {
            LogoView(size: 92)
                .modifier(HeroArrival())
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
                Text("Click it to record another; Esc cancels. Look for NeoPaste in the menu bar at the top right, not in the Dock.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .card()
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
            .card()
            .padding(.top, 6)
            Spacer(minLength: 0)
        }
    }

    private var tryIt: some View {
        let saved = !saver.recents.isEmpty
        return VStack(spacing: 14) {
            stepIcon(saved ? "checkmark.circle.fill" : "sparkles", tint: saved ? .green : .accentColor)
                .symbolBounce(on: celebrate)
            Text(saved ? String(localized: "That’s it") : String(localized: "Try it"))
                .font(.title2.bold())
                .contentTransition(.opacity)
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    Text("Copy something, then press")
                    KeyCap(text: shortcuts.display(.save).isEmpty ? String(localized: "your shortcut") : shortcuts.display(.save))
                }
                Text("For many copies in a row, start Batch Mode from the menu.")
                    .font(.callout)
            }
            .foregroundStyle(.secondary)

            VStack(spacing: 10) {
                Toggle(isOn: $postNotifications) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Also notify me when a file is saved")
                        Text(notificationHint).font(.callout).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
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
                FinderMenuToggle()
                Divider()
                Toggle(isOn: $launchAtLogin) {
                    Text("Open NeoPaste when I log in").frame(maxWidth: .infinity, alignment: .leading)
                }
                    .toggleStyle(.switch)
                    .onChangeCompat(of: launchAtLogin) { on in
                        if !LoginItem.set(on) { launchAtLogin = LoginItem.isEnabled }
                    }
            }
            .card()
            .padding(.top, 6)
            Spacer(minLength: 0)
        }
        // The first save swaps the symbol and cross-fades the title.
        .animation(Motion.resolve(Motion.standard, reduceMotion: reduceMotion), value: saved)
        .onChangeCompat(of: saved) { nowSaved in
            guard nowSaved, !reduceMotion else { return }
            // Bounce once the swap has settled, so the two effects don't fight.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { celebrate.toggle() }
        }
    }

    private var notificationHint: String {
        permissions.notifications == .denied
            ? String(localized: "Notifications are off in System Settings. A small confirmation still appears under the menu bar.")
            : String(localized: "Optional. A small confirmation appears under the menu bar either way.")
    }

    #if !APPSTORE
    private var finderHint: String {
        permissions.finder == .denied
            ? String(localized: "Finder access was declined. Allow it in System Settings → Privacy & Security → Automation.")
            : String(localized: "macOS will ask once to let NeoPaste see which folder is open.")
    }
    #endif

    private func stepIcon(_ name: String, tint: Color = .accentColor) -> some View {
        Image(systemName: name)
            .font(.system(size: 52, weight: .regular))
            .foregroundStyle(tint)
            .frame(height: 68)
            .symbolSwapTransition()
            .modifier(HeroArrival())
            .accessibilityHidden(true)
    }

    // MARK: Footer

    private var footer: some View {
        // Dots are centred on the window, independent of the buttons; both buttons keep a
        // fixed footprint so nothing shifts when their titles change.
        ZStack {
            pageDots
            HStack {
                Button {
                    if step > 0 { go(to: step - 1) } else { complete() }
                } label: {
                    Text(step > 0 ? String(localized: "Back") : String(localized: "Skip"))
                        .frame(width: 72, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .keyboardShortcut(step == 0 ? KeyboardShortcut.cancelAction : nil)
                Spacer()
                Button {
                    if step == lastStep { complete() } else { go(to: step + 1) }
                } label: {
                    Text(step == lastStep ? String(localized: "Done") : String(localized: "Continue"))
                        .frame(minWidth: 76)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 20)
    }

    /// The active dot stretches into a short capsule; the row keeps a constant width.
    private var pageDots: some View {
        HStack(spacing: 6) {
            ForEach(0...lastStep, id: \.self) { index in
                Capsule(style: .continuous)
                    .fill(index == step ? Color.accentColor : Color.secondary.opacity(0.3))
                    .frame(width: index == step ? 18 : 6, height: 6)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Step \(step + 1) of \(lastStep + 1)")
    }

    private func go(to next: Int) {
        guard next != step, (0...lastStep).contains(next) else { return }
        // Set the direction first, in its own update, so the step that is leaving picks up
        // the right removal edge before the animated change.
        forward = next > step
        DispatchQueue.main.async {
            withAnimation(Motion.resolve(Motion.standard, reduceMotion: reduceMotion)) {
                step = next
            }
        }
    }

    private func complete() {
        UserDefaults.standard.set(true, forKey: Keys.onboardingDone)
        finish()
    }
}

/// The hero image of a step settles in with a small scale and fade (fade only with Reduce Motion).
private struct HeroArrival: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var arrived = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(arrived || reduceMotion ? 1 : 0.86)
            .opacity(arrived ? 1 : 0)
            .onAppear {
                withAnimation(Motion.resolve(Motion.gentle, reduceMotion: reduceMotion).delay(0.06)) {
                    arrived = true
                }
            }
    }
}
