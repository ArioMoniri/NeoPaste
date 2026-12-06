//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import SwiftUI

/// "Review and Edit": look at what is about to be saved, change the text, name and format.
/// Replaces the old flow that drove Preview and TextEdit with AppleScript.
@MainActor
final class ReviewWindowController {
    static let shared = ReviewWindowController()
    private var window: NSWindow?

    static func canReview(_ content: ClipboardContent) -> Bool {
        switch content {
        case .image, .text, .richText: return true
        default: return false
        }
    }

    func show(_ content: ClipboardContent, format: String) {
        window?.close()
        let view = ReviewView(content: content, format: format) { [weak self] in self?.window?.close() }
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.styleMask = [.titled, .closable, .resizable]
        window.title = "Review Before Saving"
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 620, height: 480))
        window.contentMinSize = NSSize(width: 520, height: 380)
        window.center()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}

private struct ReviewView: View {
    let original: ClipboardContent
    let close: () -> Void

    @State private var text: String
    @State private var format: String
    @State private var name: String
    @State private var quality: Double = Prefs.imageQuality
    @State private var encodedSize: Int?
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let formats: [String]
    private let image: NSImage?

    init(content: ClipboardContent, format: String, close: @escaping () -> Void) {
        self.original = content
        self.close = close
        self.formats = SmartFormat.formats(for: content)
        _text = State(initialValue: content.plainText ?? "")
        _format = State(initialValue: format)
        _name = State(initialValue: FileSaver.suggestedName(for: content, format: format))
        if case .image(let data) = content { image = NSImage(data: data) } else { image = nil }
    }

    private var isImage: Bool { image != nil }
    private var lossy: Bool { isImage && (format == "jpg" || format == "heic") }

    /// The content to save: the edited text, or the untouched original when nothing changed.
    private var current: ClipboardContent {
        if isImage { return original }
        if text == original.plainText { return original }
        return .text(text)
    }

    var body: some View {
        VStack(spacing: 0) {
            preview
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            controls
                .padding(16)
        }
        .onAppear {
            withAnimation(Motion.resolve(Motion.gentle, reduceMotion: reduceMotion)) { appeared = true }
        }
        .task(id: "\(format)-\(quality)") { await measure() }
    }

    @ViewBuilder private var preview: some View {
        if let image {
            ZStack {
                Color(nsColor: .underPageBackgroundColor)
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(20)
                    .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
                    .scaleEffect(appeared || reduceMotion ? 1 : 0.97)
                    .opacity(appeared ? 1 : 0)
                    .accessibilityLabel("Image from the clipboard")
            }
        } else {
            TextEditor(text: $text)
                .font(.system(size: 13, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(10)
                .opacity(appeared ? 1 : 0)
                .background(Color(nsColor: .textBackgroundColor))
                .accessibilityLabel("Text to save")
        }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                TextField("File name", text: $name)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel("File name")
                Picker("Format", selection: $format) {
                    ForEach(formats, id: \.self) { Text(SmartFormat.title(for: $0)).tag($0) }
                }
                .labelsHidden()
                .frame(width: 170)
            }
            if lossy {
                HStack {
                    Text("Quality")
                    Slider(value: $quality, in: 0.3...1.0, step: 0.05)
                        .accessibilityValue("\(Int(quality * 100)) percent")
                    Text("\(Int(quality * 100))%").monospacedDigit().frame(width: 44, alignment: .trailing)
                }
                .transition(.opacity)
            }
            HStack {
                Text(detail)
                    .font(.callout)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 12)
                Button("Cancel", role: .cancel, action: close)
                    .keyboardShortcut(.cancelAction)
                Button("Save As…") {
                    close()
                    SaveCoordinator.shared.saveWithPanel(current, format: format, suggestedName: name)
                }
                Button("Save") { save() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!isImage && text.isEmpty)
            }
        }
        // The Quality row fades while the rows around it glide to their new place.
        .animation(Motion.resolve(Motion.standard, reduceMotion: reduceMotion), value: lossy)
    }

    private var detail: String {
        var parts: [String] = []
        if case .image(let data) = original, let size = ImageCodec.pixelSize(of: data) {
            parts.append("\(size.width) × \(size.height)")
        } else {
            let lines = text.split(whereSeparator: \.isNewline).count
            parts.append("\(lines) \(lines == 1 ? "line" : "lines")")
        }
        if let encodedSize {
            parts.append(ByteCountFormatter.string(fromByteCount: Int64(encodedSize), countStyle: .file))
        }
        parts.append("to \(SaveLocation.displayPath(FileSaver.destinationFolder(for: original)))")
        return parts.joined(separator: " · ")
    }

    private func measure() async {
        guard case .image(let data) = original else {
            encodedSize = nil
            return
        }
        let format = format, quality = quality, maxDimension = Prefs.imageMaxDimension
        let size = await Task.detached(priority: .utility) {
            try? ImageCodec.encode(data, as: format, quality: quality, maxDimension: maxDimension).count
        }.value
        encodedSize = size
    }

    private func save() {
        let content = current
        close()
        if lossy {
            do {
                let folder = FileSaver.destinationFolder(for: content)
                let options = FileSaver.Options(quality: quality, maxDimension: Prefs.imageMaxDimension)
                let url = try SaveLocation.withAccess(to: SaveLocation.folder()) { () -> URL in
                    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                    let target = folder.appendingPathComponent(FileNamer.sanitize(name)).appendingPathExtension(format)
                    return try FileSaver.write(content, format: format, to: FileNamer.unique(target), options: options)
                }
                SaveCoordinator.shared.didSave(url)
            } catch {
                HUD.shared.error("Couldn’t save the image", hint: "Check the save folder in Settings.")
            }
        } else {
            SaveCoordinator.shared.saveDirectly(content, format: format, name: name)
        }
    }
}

#if !APPSTORE
/// Shown when an update is available: what changed, and one button to install it.
struct WhatsNewView: View {
    let close: () -> Void
    @ObservedObject private var updater = Updater.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let release = updater.available {
                HStack(spacing: 12) {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 48, height: 48)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("What’s new in \(release.version)").font(.title3.bold())
                        Text("You have \(AppInfo.version).").foregroundStyle(.secondary)
                    }
                }
                ScrollView {
                    Text(Self.render(release.notes))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .padding(12)
                }
                .background(.quaternary.opacity(0.5), in: .squircle(Radius.card))
                .clipShape(RoundedRectangle.squircle(Radius.card))

                if isDownloading {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("Downloading and verifying… NeoPaste will reopen by itself.")
                            .foregroundStyle(.secondary)
                    }
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
                }
                HStack {
                    Link("Full changelog", destination: release.page)
                    Spacer()
                    Button("Later", action: close).keyboardShortcut(.cancelAction)
                    Button(release.dmg == nil ? "Open Download Page" : "Install and Relaunch") {
                        Task { await updater.install(release) }
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(updater.state == .downloading(release))
                }
            } else {
                Spacer()
                VStack(spacing: 8) {
                    Image(systemName: failed == nil ? "checkmark.circle" : "exclamationmark.triangle")
                        .font(.system(size: 40)).foregroundStyle(.secondary)
                    Text(failed ?? "NeoPaste is up to date.")
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                Spacer()
                HStack {
                    Spacer()
                    Button("Close", action: close).keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(20)
        .frame(width: 460, height: 480)
        .animation(Motion.resolve(Motion.standard, reduceMotion: reduceMotion), value: isDownloading)
    }

    private var isDownloading: Bool {
        if case .downloading = updater.state { return true }
        return false
    }

    private var failed: String? {
        if case .failed(let message) = updater.state { return message }
        return nil
    }

    /// Release notes are Markdown; show them with basic formatting, line by line.
    static func render(_ notes: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        let cleaned = notes
            .components(separatedBy: .newlines)
            .map { line -> String in
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("#") {
                    return "**" + trimmed.drop { $0 == "#" || $0 == " " } + "**"
                }
                if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
                    return "•  " + trimmed.dropFirst(2)
                }
                return line
            }
            .joined(separator: "\n")
        return (try? AttributedString(markdown: cleaned, options: options)) ?? AttributedString(notes)
    }
}
#endif
