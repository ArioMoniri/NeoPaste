//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import Carbon.HIToolbox
import HotKey
import ServiceManagement
import SwiftUI

// MARK: - Shortcut recorder

/// A field that records a global shortcut. Click, press the keys; Esc cancels, Delete removes,
/// Tab and Return move on.
struct ShortcutRecorder: View {
    let action: ShortcutAction
    @ObservedObject private var manager = ShortcutManager.shared
    @State private var recording = false
    @State private var hint: String?
    @State private var eventMonitor: Any?

    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            HStack(spacing: 6) {
                Button(action: toggle) {
                    Text(label)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .frame(minWidth: 96)
                        .padding(.vertical, 3)
                }
                .buttonStyle(.bordered)
                .tint(recording ? .accentColor : nil)
                .accessibilityLabel("\(action.title) shortcut")
                .accessibilityValue(manager.display(action).isEmpty ? String(localized: "None") : manager.display(action))

                if manager.combos[action] != nil, !recording {
                    Button {
                        manager.set(nil, for: action)
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .help("Remove this shortcut")
                    .accessibilityLabel("Remove shortcut")
                }
            }
            if let hint {
                Text(hint).font(.caption).foregroundStyle(.orange)
            }
        }
        .onDisappear(perform: stop)
    }

    private var label: String {
        if recording { return String(localized: "Press keys…") }
        let text = manager.display(action)
        return text.isEmpty ? String(localized: "Record Shortcut") : text
    }

    private func toggle() { recording ? stop() : start() }

    private func start() {
        hint = nil
        recording = true
        manager.setPaused(true)
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handle(event) ? nil : event
        }
    }

    private func stop() {
        if let eventMonitor { NSEvent.removeMonitor(eventMonitor) }
        eventMonitor = nil
        if recording { manager.setPaused(false) }
        recording = false
    }

    /// Shows `text` under the field and reads it out with VoiceOver.
    private func warn(_ text: String) {
        hint = text
        VoiceOver.announce(text)
    }

    /// Returns false for a key that should go on to the window: Tab or Return without modifiers.
    private func handle(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        switch Int(event.keyCode) {
        case kVK_Escape:
            stop()
            return true
        case kVK_Delete where flags.isEmpty, kVK_ForwardDelete where flags.isEmpty:
            stop()
            manager.set(nil, for: action)
            return true
        case kVK_Tab where flags.isEmpty, kVK_Return where flags.isEmpty:
            stop()
            return false
        default:
            break
        }
        guard !flags.intersection([.command, .option, .control]).isEmpty else {
            warn(String(localized: "Include ⌘, ⌥ or ⌃ so it doesn’t clash with typing."))
            return true
        }
        var carbon: UInt32 = 0
        if flags.contains(.command) { carbon |= UInt32(cmdKey) }
        if flags.contains(.option) { carbon |= UInt32(optionKey) }
        if flags.contains(.control) { carbon |= UInt32(controlKey) }
        if flags.contains(.shift) { carbon |= UInt32(shiftKey) }
        let combo = KeyCombo(carbonKeyCode: UInt32(event.keyCode), carbonModifiers: carbon)
        guard combo.key != nil else {
            warn(String(localized: "That key can’t be used in a shortcut."))
            return true
        }
        let display = ShortcutManager.display(combo)
        if Self.reserved.contains(display) {
            warn(String(localized: "\(display) is used by macOS. Try another."))
            return true
        }
        if let other = manager.conflict(for: combo, excluding: action) {
            warn(String(localized: "Already used for “\(other.title)”."))
            return true
        }
        stop()
        manager.set(combo, for: action)
        // Allowed, but it takes the keys away from every other app while NeoPaste runs.
        if Self.common.contains(display) {
            warn(String(localized: "\(display) is a common app shortcut (Save, Print, New, Open). Other apps won’t get it while NeoPaste runs."))
        }
        return true
    }

    private static let reserved: Set<String> = ["⌘C", "⌘V", "⌘X", "⌘Q", "⌘W", "⌘A", "⌘Z", "⌘Tab", "⌘Space", "⌘H", "⌘M"]
    private static let common: Set<String> = ["⌘S", "⇧⌘S", "⌘P", "⌘N", "⌘O"]
}

// MARK: - Permission row

/// One optional permission: what it is for, its state, and a button to grant it in place.
struct PermissionRow: View {
    let symbol: String
    let title: String
    let reason: String
    let state: PermissionState
    /// When false the feature is off, so nothing has been (or needs to be) asked.
    var needed: Bool = true
    let allow: () -> Void
    let openSettings: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 28, height: 28)
                .background(.quaternary.opacity(0.6), in: RoundedRectangle.squircle(7))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(reason).font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            trailing
                .animation(Motion.resolve(Motion.standard, reduceMotion: reduceMotion), value: state)
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder private var trailing: some View {
        switch state {
        case .granted:
            Label("Allowed", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .labelStyle(.titleAndIcon)
                .transition(.opacity)
        case .denied:
            Button("Open System Settings", action: openSettings)
                .help("This was turned off in System Settings. Turn it back on there.")
        case .notAsked:
            if needed {
                Button("Allow…", action: allow)
            } else {
                Text("Not needed yet").foregroundStyle(.tertiary)
            }
        }
    }
}

// MARK: - Small pieces

struct KeyCap: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.quaternary, in: RoundedRectangle.squircle(6))
            .overlay(RoundedRectangle.squircle(6).strokeBorder(.primary.opacity(0.12)))
    }
}

struct FolderPathLabel: View {
    let url: URL
    var body: some View {
        Label {
            Text(SaveLocation.displayPath(url)).lineLimit(1).truncationMode(.middle)
        } icon: {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                .resizable().frame(width: 16, height: 16)
        }
    }
}

enum LoginItem {
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    /// Returns false when macOS refused the change.
    @discardableResult
    static func set(_ enabled: Bool) -> Bool {
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled { try SMAppService.mainApp.register() }
            } else if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            }
            return true
        } catch {
            return false
        }
    }
}
