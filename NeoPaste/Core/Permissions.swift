//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import UserNotifications

enum PermissionState: Equatable {
    case notAsked, granted, denied
}

/// Knows the state of the few optional permissions NeoPaste can use, and asks for each
/// one only when the feature that needs it is switched on.
@MainActor
final class PermissionCenter: ObservableObject {
    static let shared = PermissionCenter()

    @Published private(set) var notifications: PermissionState = .notAsked
    @Published private(set) var finder: PermissionState = .notAsked

    private init() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    func refresh() {
        Task {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            switch settings.authorizationStatus {
            case .authorized, .provisional: notifications = .granted
            case .denied: notifications = .denied
            default: notifications = .notAsked
            }
        }
        #if !APPSTORE
        Task {
            let status = await Self.finderStatus(ask: false)
            finder = status
        }
        #endif
    }

    // MARK: Notifications

    /// Shows the system prompt the first time; afterwards it only reports the state.
    @discardableResult
    func requestNotifications() async -> PermissionState {
        let center = UNUserNotificationCenter.current()
        let current = await center.notificationSettings().authorizationStatus
        if current == .notDetermined {
            UserDefaults.standard.set(true, forKey: Keys.askedForNotifications)
            NSApp.activate(ignoringOtherApps: true)
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            notifications = granted ? .granted : .denied
        } else {
            notifications = (current == .authorized || current == .provisional) ? .granted : .denied
        }
        return notifications
    }

    func openNotificationSettings() {
        open("x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(Bundle.main.bundleIdentifier ?? "")")
    }

    // MARK: Finder automation (direct build only)

    #if !APPSTORE
    @discardableResult
    func requestFinder() async -> PermissionState {
        let status = await Self.finderStatus(ask: true)
        finder = status
        return status
    }

    func openAutomationSettings() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")
    }

    private nonisolated static func finderStatus(ask: Bool) async -> PermissionState {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let target = NSAppleEventDescriptor(bundleIdentifier: "com.apple.finder")
                guard let desc = target.aeDesc else {
                    continuation.resume(returning: .notAsked)
                    return
                }
                let status = AEDeterminePermissionToAutomateTarget(desc, typeWildCard, typeWildCard, ask)
                switch status {
                case noErr: continuation.resume(returning: .granted)
                case OSStatus(errAEEventNotPermitted): continuation.resume(returning: .denied)
                default: continuation.resume(returning: .notAsked)
                }
            }
        }
    }
    #endif

    private func open(_ string: String) {
        if let url = URL(string: string) { NSWorkspace.shared.open(url) }
    }
}
