//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import SwiftUI
import UserNotifications

// MARK: - HUD

/// What the HUD is saying right now.
struct HUDContent: Equatable {
    var symbol = "checkmark.circle.fill"
    var tint = Color.green
    var title = ""
    var subtitle = ""
    var fileURL: URL?
    /// Run on click instead of showing a file.
    var action: (() -> Void)?

    static func == (a: HUDContent, b: HUDContent) -> Bool {
        a.symbol == b.symbol && a.tint == b.tint && a.title == b.title && a.subtitle == b.subtitle && a.fileURL == b.fileURL
    }
}

@MainActor
final class HUDModel: ObservableObject {
    @Published var content = HUDContent()
    /// Drives the entrance and exit.
    @Published var visible = false
    /// The pointer is over the pill: auto-dismiss is paused.
    @Published var hovering = false
    /// Goes up whenever the symbol should bounce once.
    @Published var pulse = 0
    /// On a display with a camera housing: its height and width. Zero on other displays.
    @Published var notch = CGSize.zero
}

private enum HUDMetrics {
    /// Transparent room around the pill, for its shadow and its entrance movement.
    static let top: CGFloat = 10
    static let side: CGFloat = 28
    static let bottom: CGFloat = 32
    static let maxPillWidth: CGFloat = 400
    static let cornerRadius: CGFloat = Radius.panel
}

/// A small, non-activating confirmation that appears under the menu bar.
/// It needs no permission, never takes focus and goes away by itself.
@MainActor
final class HUD {
    static let shared = HUD()

    private let model = HUDModel()
    private var panel: NSPanel?
    private var container: HUDContainerView?
    private var entranceTask: Task<Void, Never>?
    private var dismissTask: Task<Void, Never>?
    private var orderOutTask: Task<Void, Never>?

    func saved(_ url: URL, title: String? = nil) {
        StatusMenuController.shared.flashSaved()
        show(HUDContent(symbol: "checkmark.circle.fill", tint: .green,
                        title: title ?? String(localized: "Saved \(url.lastPathComponent)"),
                        subtitle: String(localized: "In \(SaveLocation.displayPath(url.deletingLastPathComponent())) — click to show"),
                        fileURL: url),
             duration: 2.6, celebrates: true)
    }

    func info(_ title: String, subtitle: String = "", symbol: String = "info.circle.fill", url: URL? = nil) {
        show(HUDContent(symbol: symbol, tint: .accentColor, title: title, subtitle: subtitle, fileURL: url),
             duration: 2.6)
    }

    /// An update is ready: the version, what is in it, and one click to see the details.
    func update(version: String, highlights: String, action: @escaping () -> Void) {
        show(HUDContent(symbol: "arrow.down.circle.fill", tint: .accentColor,
                        title: String(localized: "NeoPaste \(version) is available"),
                        subtitle: highlights.isEmpty ? String(localized: "Click to see what’s new") : String(localized: "\(highlights) — click for details"),
                        fileURL: nil, action: action),
             duration: 9, always: true)
    }

    func error(_ message: String, hint: String = "") {
        show(HUDContent(symbol: "exclamationmark.triangle.fill", tint: .orange, title: message, subtitle: hint,
                        fileURL: nil),
             duration: 5, always: true)
    }

    // MARK: Showing and hiding

    private func show(_ content: HUDContent, duration: Double, always: Bool = false, celebrates: Bool = false) {
        // Spoken even when banners are off: the panel itself is never focused, so VoiceOver can't find it.
        VoiceOver.announce(content.subtitle.isEmpty ? content.title : "\(content.title), \(content.subtitle)")
        guard Prefs.showHUD || always else { return }
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let panel = self.panel ?? makePanel()
        self.panel = panel

        // A message that replaces a visible one changes in place: no second entrance.
        let replacing = model.visible && panel.isVisible
        layout(panel, for: content, growOnly: replacing)

        if replacing {
            withAnimation(Motion.resolve(Motion.standard, reduceMotion: reduceMotion)) {
                model.content = content
            }
            if !reduceMotion { model.pulse += 1 }
        } else {
            entranceTask?.cancel()
            orderOutTask?.cancel()
            model.content = content
            model.hovering = false
            panel.ignoresMouseEvents = false
            panel.orderFrontRegardless()
            entranceTask = Task { [weak self] in
                // One frame with the hidden state on screen, so the entrance has something to animate from.
                try? await Task.sleep(nanoseconds: 20_000_000)
                guard !Task.isCancelled, let self else { return }
                self.model.visible = true
                guard celebrates, !reduceMotion else { return }
                // The success symbol draws attention once, as the pill settles.
                try? await Task.sleep(nanoseconds: 260_000_000)
                guard !Task.isCancelled else { return }
                self.model.pulse += 1
            }
        }

        if model.hovering {
            dismissTask?.cancel()
        } else {
            scheduleDismiss(after: duration)
        }
    }

    private func scheduleDismiss(after seconds: Double) {
        dismissTask?.cancel()
        dismissTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            self.hide()
        }
    }

    private func hide() {
        entranceTask?.cancel()
        dismissTask?.cancel()
        orderOutTask?.cancel()
        model.visible = false
        model.hovering = false
        panel?.ignoresMouseEvents = true
        orderOutTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 320_000_000)
            guard !Task.isCancelled, let self else { return }
            self.panel?.orderOut(nil)
        }
    }

    private func hoverChanged(_ inside: Bool) {
        guard model.visible else { return }
        model.hovering = inside
        if inside {
            dismissTask?.cancel()
        } else {
            scheduleDismiss(after: 1.2)
        }
    }

    private func clicked() {
        guard model.visible else { return }
        if let action = model.content.action {
            action()
        } else if let url = model.content.fileURL {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
        hide()
    }

    // MARK: Panel

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 340, height: 90),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        // The window shadow would trace the panel's rectangle; the pill draws its own.
        panel.hasShadow = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.ignoresMouseEvents = true

        let container = HUDContainerView(frame: NSRect(x: 0, y: 0, width: 340, height: 90))
        container.onHover = { [weak self] inside in self?.hoverChanged(inside) }
        container.onClick = { [weak self] in self?.clicked() }
        let hosting = NSHostingView(rootView: HUDView(model: model))
        hosting.sizingOptions = []
        hosting.frame = container.bounds
        hosting.autoresizingMask = [.width, .height]
        container.addSubview(hosting)
        panel.contentView = container
        self.container = container
        return panel
    }

    /// Sizes the panel to the pill plus its transparent margin and pins it under the menu bar.
    /// While a message is being replaced the panel only grows, so the pill never jumps.
    private func layout(_ panel: NSPanel, for content: HUDContent, growOnly: Bool) {
        let screen = (growOnly ? panel.screen : nil) ?? NSScreen.main ?? NSScreen.screens.first
        let notch = screen.map(Self.notch(of:)) ?? .zero
        if model.notch != notch { model.notch = notch }
        let hasNotch = notch.height > 0
        // With a notch the message hangs from it, so it starts at the very top of the display.
        let top = hasNotch ? 0 : HUDMetrics.top

        let measured = NSHostingController(rootView: HUDPill(content: content, notch: notch))
            .sizeThatFits(in: CGSize(width: HUDMetrics.maxPillWidth, height: 400))
        let pill = CGSize(width: min(HUDMetrics.maxPillWidth, max(80, measured.width.rounded(.up))),
                          height: max(40, measured.height.rounded(.up)))
        var size = CGSize(width: pill.width + HUDMetrics.side * 2,
                          height: pill.height + top + HUDMetrics.bottom)
        if growOnly {
            size.width = max(size.width, panel.frame.width)
            size.height = max(size.height, panel.frame.height)
        }
        if let screen {
            let area = hasNotch ? screen.frame : screen.visibleFrame
            let origin = NSPoint(x: (area.midX - size.width / 2).rounded(), y: area.maxY - size.height)
            panel.setFrame(NSRect(origin: origin, size: size), display: true)
        } else {
            panel.setContentSize(size)
        }
        container?.topMargin = top
        container?.pillSize = pill
    }

    /// The camera housing of a built-in display: its height and width, or zero when there is none.
    private static func notch(of screen: NSScreen) -> CGSize {
        guard let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea,
              screen.safeAreaInsets.top > 0 else { return .zero }
        let width = screen.frame.width - left.width - right.width
        return width > 0 ? CGSize(width: width, height: screen.safeAreaInsets.top) : .zero
    }
}

/// Hosts the SwiftUI pill and handles the pointer in AppKit, where hover and clicks are
/// reliable in a panel that never becomes key. Only the pill itself reacts; the margin does not.
private final class HUDContainerView: NSView {
    var onHover: ((Bool) -> Void)?
    var onClick: (() -> Void)?
    var pillSize: CGSize = .zero {
        didSet { if pillSize != oldValue { rebuildTrackingArea() } }
    }
    /// Transparent room above the pill; zero when it hangs from the notch.
    var topMargin: CGFloat = HUDMetrics.top {
        didSet { if topMargin != oldValue { rebuildTrackingArea() } }
    }
    private var trackingArea: NSTrackingArea?

    private var pillRect: NSRect {
        NSRect(x: (bounds.width - pillSize.width) / 2,
               y: bounds.height - topMargin - pillSize.height,
               width: pillSize.width, height: pillSize.height)
    }

    private func rebuildTrackingArea() {
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(rect: pillRect, options: [.mouseEnteredAndExited, .activeAlways],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        trackingArea = area
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        rebuildTrackingArea()
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        return pillRect.contains(local) ? self : nil
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseEntered(with event: NSEvent) { onHover?(true) }
    override func mouseExited(with event: NSEvent) { onHover?(false) }

    override func mouseUp(with event: NSEvent) {
        let local = convert(event.locationInWindow, from: nil)
        if pillRect.contains(local) { onClick?() }
    }
}

/// The pill in its transparent margin, with the entrance and exit.
private struct HUDView: View {
    @ObservedObject var model: HUDModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let shown = model.visible
        let hasNotch = model.notch.height > 0
        HUDPill(content: model.content, hovering: model.hovering, pulse: model.pulse, reduceMotion: reduceMotion,
                notch: model.notch)
            // Under the menu bar the pill drops in; from the notch it grows out of it.
            .scaleEffect(x: shown || reduceMotion ? 1 : (hasNotch ? 0.7 : 0.96),
                         y: shown || reduceMotion ? 1 : (hasNotch ? 0.5 : 0.96), anchor: .top)
            .offset(y: shown || reduceMotion || hasNotch ? 0 : -8)
            .opacity(shown ? 1 : 0)
            .animation(Motion.resolve(shown ? Motion.gentle : .easeIn(duration: 0.2), reduceMotion: reduceMotion),
                       value: shown)
            .padding(.top, hasNotch ? 0 : HUDMetrics.top)
            .padding(.horizontal, HUDMetrics.side)
            .padding(.bottom, HUDMetrics.bottom)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .accessibilityElement(children: .combine)
    }
}

/// The glass pill itself. Also used off screen to measure a message before it is shown.
private struct HUDPill: View {
    let content: HUDContent
    var hovering = false
    var pulse = 0
    var reduceMotion = false
    /// The display's camera housing; zero when there is none.
    var notch = CGSize.zero

    /// Counters ("Batch Mode · 3 saved") roll their digits; other titles cross-fade.
    private var titleTransition: ContentTransition {
        if reduceMotion { return .opacity }
        return content.title.contains(where: { $0.isNumber }) ? .numericText() : .opacity
    }

    @ViewBuilder var body: some View {
        if notch.height > 0 {
            // An extension of the notch: black, square against the bezel, rounded below.
            row
                .padding(.horizontal, 18)
                .padding(.top, notch.height + 6)
                .padding(.bottom, 10)
                .frame(minWidth: notch.width + 44)
                .background(
                    UnevenRoundedRectangle(bottomLeadingRadius: 20, bottomTrailingRadius: 20, style: .continuous)
                        .fill(Color.black)
                        .overlay(
                            UnevenRoundedRectangle(bottomLeadingRadius: 20, bottomTrailingRadius: 20, style: .continuous)
                                .fill(Color.white.opacity(hovering ? 0.08 : 0))
                                .animation(Motion.quick, value: hovering)
                        )
                )
                .environment(\.colorScheme, .dark)
                .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
        } else {
            row
                .padding(.leading, 14)
                .padding(.trailing, 20)
                .padding(.vertical, 9)
                .frame(minHeight: 46)
                .background(
                    // A quiet lift under the pointer: the pill can be clicked.
                    RoundedRectangle.squircle(HUDMetrics.cornerRadius)
                        .fill(Color.primary.opacity(hovering ? 0.07 : 0))
                        .animation(Motion.quick, value: hovering)
                )
                .glassSurface(cornerRadius: HUDMetrics.cornerRadius)
                .modifier(HUDFallbackShadow())
        }
    }

    private var row: some View {
        HStack(spacing: 11) {
            Image(systemName: content.symbol)
                .font(.system(size: 22, weight: .medium))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(content.tint)
                .symbolSwapTransition()
                .symbolBounce(on: pulse)
                .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(content.title)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .contentTransition(titleTransition)
                if !content.subtitle.isEmpty {
                    Text(content.subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .contentTransition(.opacity)
                        .transition(.opacity)
                }
            }
        }
    }
}

/// Liquid Glass brings its own depth; the material fallback needs a soft shadow.
private struct HUDFallbackShadow: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content
        } else {
            content.shadow(color: .black.opacity(0.16), radius: 12, y: 5)
        }
    }
}

// MARK: - VoiceOver

@MainActor
enum VoiceOver {
    /// Asks VoiceOver to read `text` out; does nothing when VoiceOver is off.
    static func announce(_ text: String) {
        guard !text.isEmpty else { return }
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                             userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue])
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
        content.title = title ?? String(localized: "Saved \(url.lastPathComponent)")
        content.body = body ?? String(localized: "In \(SaveLocation.displayPath(url.deletingLastPathComponent())). Click to show in Finder.")
        content.userInfo = ["path": url.path]
        post(content)
    }

    func failed(_ message: String) {
        guard Prefs.postNotifications, PermissionCenter.shared.notifications == .granted else { return }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Couldn’t save the clipboard")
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
