//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import SwiftUI

/// The "Sync settings with iCloud" switch in Settings → General.
struct SyncSettingsRow: View {
    @AppStorage(Keys.syncSettings) private var syncSettings = false
    @ObservedObject private var sync = SettingsSync.shared

    private var detail: String {
        #if !APPSTORE
        if !sync.available { return String(localized: "Turn on iCloud Drive in System Settings to sync.") }
        #endif
        return String(localized: "Formats, names, shortcuts and other choices. The save folder stays on each Mac.")
    }

    var body: some View {
        Toggle(isOn: $syncSettings) {
            Text("Sync settings with iCloud")
            Text(detail)
        }
        .disabled(!sync.available && !syncSettings)
        .onAppear { sync.refreshAvailability() }
        // iCloud Drive may have been turned on in System Settings meanwhile.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            sync.refreshAvailability()
        }
    }
}
