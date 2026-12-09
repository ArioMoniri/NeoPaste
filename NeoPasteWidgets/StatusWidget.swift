//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import SwiftUI
import UniformTypeIdentifiers
import WidgetKit

struct StatusEntry: TimelineEntry {
    let date: Date
    let state: NeoPasteState
}

struct StatusProvider: TimelineProvider {
    private static let sample = NeoPasteState(lastName: "Clipboard 2026-01-01.png", lastKind: "png",
                                              lastDate: Date().addingTimeInterval(-300))

    func placeholder(in context: Context) -> StatusEntry {
        StatusEntry(date: Date(), state: Self.sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (StatusEntry) -> Void) {
        completion(StatusEntry(date: Date(), state: context.isPreview ? Self.sample : .read()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StatusEntry>) -> Void) {
        // NeoPaste reloads the widget when its state changes; the refresh notices when it quits unexpectedly.
        let now = Date()
        completion(Timeline(entries: [StatusEntry(date: now, state: .read())],
                            policy: .after(now.addingTimeInterval(15 * 60))))
    }
}

struct StatusWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "com.Falcon.NeoPaste.status", provider: StatusProvider()) { entry in
            StatusView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName(Text(verbatim: "NeoPaste"))
        .description(Strings.resource("See whether NeoPaste is paused or in Batch Mode, and save the clipboard."))
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct StatusView: View {
    let entry: StatusEntry
    @Environment(\.widgetFamily) private var family

    private var state: NeoPasteState { entry.state }

    var body: some View {
        if family == .systemMedium {
            HStack(spacing: 16) {
                summary
                VStack(spacing: 6) {
                    saveButton(labelled: true)
                    pauseButton(labelled: true)
                    batchButton(labelled: true)
                }
                .frame(maxWidth: 140)
            }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                summary
                HStack(spacing: 6) {
                    saveButton(labelled: false)
                    pauseButton(labelled: false)
                    batchButton(labelled: false)
                }
            }
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "doc.on.clipboard.fill")
                    .foregroundStyle(Color.neoPaste)
                Text(verbatim: "NeoPaste")
                    .font(.headline)
            }
            Label(status.title, systemImage: status.symbol)
                .font(.caption.weight(.semibold))
                .foregroundStyle(status.color)
                .lineLimit(1)
            Spacer(minLength: 4)
            lastSave
            Spacer(minLength: 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var lastSave: some View {
        if let name = state.lastName {
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: symbol(forKind: state.lastKind))
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: name)
                        .font(.caption)
                        .lineLimit(2)
                        .truncationMode(.middle)
                    if let date = state.lastDate {
                        // Counts up by itself, between timeline updates.
                        Text(date, style: .relative)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        } else {
            Text(Strings.text("Nothing saved yet"))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var status: (title: String, symbol: String, color: Color) {
        if !state.running {
            return (Strings.text("Not running"), "moon.zzz", .secondary)
        }
        if state.paused {
            return (Strings.text("Paused"), "pause.circle.fill", .orange)
        }
        if state.batch {
            return (Strings.text("Batch Mode · \(state.batchCount) saved"), "square.stack.3d.down.right.fill", .neoPaste)
        }
        return (Strings.text("Ready"), "checkmark.circle.fill", .neoPaste)
    }

    private func symbol(forKind kind: String?) -> String {
        if kind == "folder" { return "folder" }
        guard let kind, let type = UTType(filenameExtension: kind) else { return "doc" }
        if type.conforms(to: .image) { return "photo" }
        if type.conforms(to: .pdf) { return "doc.richtext" }
        if type.conforms(to: .text) { return "doc.text" }
        return "doc"
    }

    // MARK: Buttons

    private func saveButton(labelled: Bool) -> some View {
        Button(intent: SaveClipboardAction()) {
            ActionLabel(title: Strings.text("Save Clipboard"), symbol: "square.and.arrow.down", labelled: labelled)
        }
        .tint(.neoPaste)
    }

    private func pauseButton(labelled: Bool) -> some View {
        Button(intent: SetPausedAction(!state.paused)) {
            ActionLabel(title: state.paused ? Strings.text("Resume NeoPaste") : Strings.text("Pause NeoPaste"),
                        symbol: state.paused ? "play.fill" : "pause.fill", labelled: labelled)
        }
        .tint(state.paused ? .orange : nil)
    }

    private func batchButton(labelled: Bool) -> some View {
        Button(intent: SetBatchAction(!state.batch)) {
            ActionLabel(title: Strings.text("Batch Mode"),
                        symbol: state.batch ? "square.stack.3d.down.right.fill" : "square.stack.3d.down.right",
                        labelled: labelled)
        }
        .tint(state.batch ? .neoPaste : nil)
        .accessibilityValue(state.batch ? Strings.text("On") : Strings.text("Off"))
    }
}

/// A widget button: an icon on the small widget, an icon and its name on the medium one.
private struct ActionLabel: View {
    let title: String
    let symbol: String
    let labelled: Bool

    var body: some View {
        if labelled {
            Label(title, systemImage: symbol)
                .font(.caption.weight(.medium))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Image(systemName: symbol)
                .frame(maxWidth: .infinity)
                .accessibilityLabel(title)
        }
    }
}
