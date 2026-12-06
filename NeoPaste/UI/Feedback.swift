//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import SwiftUI
import UserNotifications

// MARK: - HUD

@MainActor
final class HUDModel: ObservableObject {
    @Published var symbol = "checkmark.circle.fill"
    @Published var tint = Color.green
    @Published var title = ""
    @Published var subtitle = ""
    @Published var fileURL: URL?
    @Published var visible = false
}

/// A small, non-activating confirmation that appears under the menu bar.
/// It needs no permission, never takes focus and goes away by itself.
@MainActor
final class HUD {
    static let shared = HUD()

    private let model = HUDModel()
    private var panel: NSPanel?
    private var hideTask: Task<Void, Never>?

    func saved(_ url: URL, title: String? = nil) {
        show(symbol: "checkmark.circle.fill", tint: .green,
             title: title ?? "Saved \(url.lastPathComponent)",
             subtitle: "In \(SaveLocation.displayPath(url.deletingLastPathComponent())) — click to show",
             url: url, duration: 2.6)
    }

    func info(_ title: String, subtitle: String = "", symbol: String = "info.circle.fill", url: URL? = nil) {
        show(symbol: symbol, tint: .accentColor, title: title, subtitle: subtitle, url: url, duration: 2.6)
    }

    func error(_ message: String, hint: String = "") {
        show(symbol: "exclamationmark.triangle.fill", tint: .orange, title: message, subtitle: hint,
             url: nil, duration: 5)
    }

    private func show(symbol: String, tint: Color, title: String, subtitle: String, url: URL?, duration: Double) {
        guard Prefs.showHUD || tint == .orange else { return }
        model.symbol = symbol
        model.tint = tint
        model.title = title
        model.subtitle = subtitle
        model.fileURL = url

        let panel = self.panel ?? makePanel()
        self.panel = panel
        position(panel)
        panel.orderFrontRegardless()
        model.visible = true

        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            self.model.visible = false
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            self.panel?.orderOut(nil)
        }
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 340, height: 72),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.contentView = NSHostingView(rootView: HUDView(model: model))
        return panel
    }

    private func position(_ panel: NSPanel) {
        let screen = NSScreen.main ?? NSScreen.screens.first
        guard let frame = screen?.visibleFrame else { return }
        let size = panel.frame.size
        panel.setFrameOrigin(NSPoint(x: frame.midX - size.width / 2, y: frame.maxY - size.height - 8))
    }
}

private struct HUDView: View {
    @ObservedObject var model: HUDModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: model.symbol)
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(model.tint)
                .contentTransition(.symbolEffect(.replace))
            VStack(alignment: .leading, spacing: 2) {
                Text(model.title)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                if !model.subtitle.isEmpty {
                    Text(model.subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .frame(width: 320, height: 52)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.primary.opacity(0.08)))
        .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
        .padding(10)
        .scaleEffect(model.visible || reduceMotion ? 1 : 0.96)
        .opacity(model.visible ? 1 : 0)
        .animation(reduceMotion ? .easeInOut(duration: 0.15)
                   : (model.visible ? .spring(response: 0.3, dampingFraction: 0.85) : .easeIn(duration: 0.18)),
                   value: model.visible)
        .contentShape(Rectangle())
        .onTapGesture {
            if let url = model.fileURL { NSWorkspace.shared.activateFileViewerSelecting([url]) }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - System notifications (optional)

@MainActor
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Notifier()

    func install() {
        UNUserNotificationCenter.current().delegate = self
    }

    func saved(_ url: URL, title: String? = nil, body: String? = nil) {
        guard Prefs.postNotifications, PermissionCenter.shared.notifications == .granted else { return }
        let content = UNMutableNotificationContent()
        content.title = title ?? "Saved \(url.lastPathComponent)"
        content.body = body ?? "In \(SaveLocation.displayPath(url.deletingLastPathComponent())). Click to show in Finder."
        content.userInfo = ["path": url.path]
        post(content)
    }

    func failed(_ message: String) {
        guard Prefs.postNotifications, PermissionCenter.shared.notifications == .granted else { return }
        let content = UNMutableNotificationContent()
        content.title = "Couldn’t save the clipboard"
        content.body = message
        post(content)
    }

    private func post(_ content: UNMutableNotificationContent) {
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse) async {
        guard let path = response.notification.request.content.userInfo["path"] as? String else { return }
        await MainActor.run {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
        }
    }
}

enum Sound {
    @MainActor static func saved() {
        guard Prefs.playSound else { return }
        NSSound(named: "Pop")?.play()
    }
}
