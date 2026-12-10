//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import FinderSync
import SwiftUI

/// "Paste as File" in Finder's right-click menu, which the NeoPasteFinder extension adds.
enum FinderMenu {
    static var isOn: Bool { FIFinderSyncController.isExtensionEnabled }

    #if !APPSTORE
    /// Turns the extension on or off here, the way System Settings does, so nobody has to go there.
    /// The sandboxed App Store build can't, and opens System Settings instead.
    static func set(_ on: Bool) async -> Bool {
        let id = "com.Falcon.NeoPaste.Finder"
        let appex = Bundle.main.builtInPlugInsURL?.appendingPathComponent("NeoPasteFinder.appex").path ?? ""
        await Task.detached {
            // Registering first covers a copy of NeoPaste that macOS hasn't looked inside yet.
            if on { run(["-a", appex]) }
            run(["-e", on ? "use" : "ignore", "-i", id])
        }.value
        // Finder picks the change up within a moment.
        for _ in 0..<10 where isOn != on {
            try? await Task.sleep(nanoseconds: 200_000_000)
        }
        return isOn
    }

    /// pluginkit, given a few seconds at most so a stuck one can't hold the switch.
    private static func run(_ arguments: [String]) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pluginkit")
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let done = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in done.signal() }
        guard (try? process.run()) != nil else { return }
        if done.wait(timeout: .now() + 5) == .timedOut { process.terminate() }
    }
    #endif
}

/// The switch for it, in Settings → Location and in the welcome window.
struct FinderMenuToggle: View {
    @State private var on = FinderMenu.isOn
    @State private var busy = false

    var body: some View {
        #if APPSTORE
        LabeledContent {
            if on {
                Label("On", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                Button("Turn On…") { FIFinderSyncController.showExtensionManagementInterface() }
            }
        } label: {
            Text("Paste as File in Finder")
            Text("Right-click in a Finder window, on a folder or on a file and choose Paste as File. NeoPaste asks where to save, starting in that folder.")
            if !on {
                Text("Turn on NeoPaste under Finder in System Settings → General → Login Items & Extensions.")
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            on = FinderMenu.isOn
        }
        #else
        Toggle(isOn: Binding {
            on
        } set: { wanted in
            // Not disabled while it works: a disabled switch loses its knob and sends focus elsewhere.
            guard !busy else { return }
            on = wanted
            busy = true
            Task {
                on = await FinderMenu.set(wanted)
                busy = false
            }
        }) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Paste as File in Finder")
                Text("Right-click in a Finder window, on a folder or on a file and choose Paste as File to save the clipboard there as a new file. On a text file or PDF, Add Clipboard to… adds to it instead.")
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        // Changed in System Settings meanwhile.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            if !busy { on = FinderMenu.isOn }
        }
        #endif
    }
}
