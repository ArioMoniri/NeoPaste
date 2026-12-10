//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import FinderSync
import SwiftUI

/// "Paste as File" in Finder's right-click menu, which the NeoPasteFinder extension adds once the
/// user turns it on in System Settings. Settings → Shortcuts.
struct FinderMenuRow: View {
    @State private var enabled = FIFinderSyncController.isExtensionEnabled

    var body: some View {
        LabeledContent {
            if enabled {
                Label("On", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                Button("Turn On…") { FIFinderSyncController.showExtensionManagementInterface() }
            }
        } label: {
            Text("Paste as File in Finder")
            #if APPSTORE
            Text("Right-click in a Finder window or on a folder and choose Paste as File. NeoPaste asks where to save, starting in that folder.")
            #else
            Text("Right-click in a Finder window or on a folder and choose Paste as File to save the clipboard there.")
            #endif
            if !enabled {
                Text("Turn on NeoPaste under Finder in System Settings → General → Login Items & Extensions.")
            }
        }
        // Turned on in System Settings meanwhile.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            enabled = FIFinderSyncController.isExtensionEnabled
        }
    }
}
