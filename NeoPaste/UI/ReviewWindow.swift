//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// "Review and Edit": change what is about to be saved, then name it and pick the format.
/// Images can be rotated, flipped, cropped and scaled; rich text keeps its formatting;
/// a list of copied files can be trimmed.
@MainActor
final class ReviewWindowController: NSObject, NSWindowDelegate {
    static let shared = ReviewWindowController()
    private var window: NSWindow?
    /// The open window holds edits that haven't been saved.
    var dirty = false

    static func canReview(_ content: ClipboardContent) -> Bool {
        switch content {
        case .image, .text, .richText, .files: return true
        default: return false
        }
    }

    func show(_ content: ClipboardContent, format: String) {
        // Unsaved edits are never replaced: the open window comes forward instead.
        if let window, window.isVisible, dirty {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            HUD.shared.info(String(localized: "Review and Edit is still open"),
                            subtitle: String(localized: "Save or cancel those changes first."), symbol: "eye")
            return
        }
        window?.close()
        dirty = false
        EditMenu.install()
        // Worked out once: it can ask Finder, and the footer and both saves must agree.
        let destination = FileSaver.destinationFolder(for: content)
        let view = ReviewView(content: content, format: format, destination: destination, host: self)
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.styleMask = [.titled, .closable, .resizable]
        window.delegate = self
        window.title = String(localized: "Review and Edit")
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 700, height: 540))
        window.contentMinSize = NSSize(width: 600, height: 420)
        window.center()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    /// Closes without asking, once the edits are saved.
    func close() {
        dirty = false
        window?.close()
    }

    /// Cancel, Esc or the close button: asks first when there are unsaved edits.
    func cancel() {
        guard dirty, let window else {
            close()
            return
        }
        // Esc or the close button again while the question is up: it is already being asked.
        guard window.attachedSheet == nil else { return }
        let alert = NSAlert()
        alert.messageText = String(localized: "Discard changes?")
        alert.informativeText = String(localized: "Your edits haven’t been saved.")
        alert.addButton(withTitle: String(localized: "Discard"))
        alert.addButton(withTitle: String(localized: "Keep Editing"))
        alert.beginSheetModal(for: window) { [weak self] response in
            if response == .alertFirstButtonReturn { self?.close() }
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard dirty else { return true }
        cancel()
        return false
    }

    /// Save As… as a sheet: cancelling it leaves the edits in place, and the window closes only
    /// once the file is written.
    func saveAs(_ content: ClipboardContent, format: String, name: String, in folder: URL,
                options: FileSaver.Options) {
        guard let window else { return }
        let ext = FileSaver.fileExtension(for: format, content: content)
        let panel = NSSavePanel()
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.directoryURL = folder
        if format != "folder", !ext.isEmpty, let type = UTType(filenameExtension: ext) {
            panel.allowedContentTypes = [type]
            panel.nameFieldStringValue = name
        } else {
            panel.nameFieldStringValue = ext.isEmpty ? name : "\(name).\(ext)"
        }
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            do {
                let saved = try FileSaver.write(content, format: format, to: url, options: options)
                SaveCoordinator.shared.didSave(saved)
                self?.close()
            } catch {
                HUD.shared.error(String(localized: "Couldn’t save the clipboard"), hint: error.localizedDescription)
            }
        }
    }
}

/// A menu-bar app has no menu bar of its own, so the usual editing shortcuts (⌘V, ⌘Z, ⌘A…)
/// have nothing to travel through. This gives the app a minimal main menu carrying them.
@MainActor
enum EditMenu {
    static func install() {
        guard NSApp.mainMenu?.item(withTitle: String(localized: "Edit")) == nil else { return }
        let main = NSApp.mainMenu ?? NSMenu()
        if main.items.isEmpty {
            let app = NSMenuItem()
            app.submenu = NSMenu()
            main.addItem(app)
        }
        let edit = NSMenu(title: String(localized: "Edit"))
        edit.addItem(withTitle: String(localized: "Undo"), action: Selector(("undo:")), keyEquivalent: "z")
        let redo = edit.addItem(withTitle: String(localized: "Redo"), action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(.separator())
        edit.addItem(withTitle: String(localized: "Cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: String(localized: "Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: String(localized: "Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: String(localized: "Select All"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        edit.addItem(.separator())
        edit.addItem(withTitle: String(localized: "Find…"), action: #selector(NSTextView.performFindPanelAction(_:)), keyEquivalent: "f").tag = 1
        let item = NSMenuItem(title: String(localized: "Edit"), action: nil, keyEquivalent: "")
        item.submenu = edit
        main.addItem(item)
        NSApp.mainMenu = main
    }
}

private struct ReviewView: View {
    let original: ClipboardContent
    /// Where Save writes: the usual destination, never a Batch Mode folder.
    let destination: URL
    let host: ReviewWindowController
    private let startName: String

    @State private var text: String
    @State private var rich: NSAttributedString
    @State private var richChanged = false
    @State private var imageData: Data?
    @State private var image: NSImage?
    @State private var undoStack: [Data] = []
    @State private var cropping = false
    @State private var selection: CGRect?
    @State private var files: [URL]
    @State private var format: String
    @State private var name: String
    @State private var quality: Double = Prefs.imageQuality
    @State private var encodedSize: Int?
    @State private var appeared = false
    @StateObject private var richBox = RichTextBox()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(content: ClipboardContent, format: String, destination: URL, host: ReviewWindowController) {
        self.original = content
        self.destination = destination
        self.host = host
        let startName = FileSaver.suggestedName(for: content, format: format)
        self.startName = startName
        _text = State(initialValue: content.plainText ?? "")
        _format = State(initialValue: format)
        _name = State(initialValue: startName)
        var startImage: Data?
        var startRich = NSAttributedString()
        var startFiles: [URL] = []
        switch content {
        case .image(let data): startImage = data
        case .richText(let rtf): startRich = NSAttributedString(rtf: rtf, documentAttributes: nil) ?? NSAttributedString()
        case .files(let urls): startFiles = urls
        default: break
        }
        _imageData = State(initialValue: startImage)
        _image = State(initialValue: startImage.flatMap { NSImage(data: $0) })
        _rich = State(initialValue: startRich)
        _files = State(initialValue: startFiles)
    }

    private enum Kind { case image, rich, files, plain }

    private var kind: Kind {
        switch original {
        case .image: return .image
        case .richText: return .rich
        case .files: return .files
        default: return .plain
        }
    }

    private var lossy: Bool { kind == .image && (format == "jpg" || format == "heic") }

    /// The content to save: the edited version, or the untouched original when nothing changed.
    private var current: ClipboardContent {
        switch kind {
        case .image:
            guard let imageData, !undoStack.isEmpty else { return original }
            return .image(imageData)
        case .rich:
            guard richChanged,
                  let data = rich.rtf(from: NSRange(location: 0, length: rich.length)) else { return original }
            return .richText(data)
        case .files:
            return .files(files)
        case .plain:
            return text == original.plainText ? original : .text(text)
        }
    }

    private var formats: [String] { SmartFormat.formats(for: current) }

    /// Something was edited or renamed, so closing without saving loses work.
    private var dirty: Bool {
        if name != startName { return true }
        switch kind {
        case .image: return !undoStack.isEmpty
        case .rich: return richChanged
        case .files:
            if case .files(let urls) = original { return files.count != urls.count }
            return false
        case .plain: return text != (original.plainText ?? "")
        }
    }

    private var options: FileSaver.Options {
        FileSaver.Options(quality: quality, maxDimension: Prefs.imageMaxDimension)
    }

    private var canSave: Bool {
        switch kind {
        case .image: return imageData != nil
        case .rich: return rich.length > 0
        case .files: return !files.isEmpty
        case .plain: return !text.isEmpty
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            tools
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            Divider()
            editor
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            controls
                .padding(16)
        }
        .onAppear {
            withAnimation(Motion.resolve(Motion.gentle, reduceMotion: reduceMotion)) { appeared = true }
        }
        .task(id: "\(format)-\(quality)-\(undoStack.count)") { await measure() }
        .onChangeCompat(of: dirty) { host.dirty = $0 }
    }

    // MARK: Tools

    @ViewBuilder private var tools: some View {
        HStack(spacing: 6) {
            switch kind {
            case .image:
                Group {
                    toolButton("Rotate Left", "rotate.left") { apply(.rotateLeft) }
                    toolButton("Rotate Right", "rotate.right") { apply(.rotateRight) }
                    toolButton("Flip Horizontally", "arrow.left.and.right.righttriangle.left.righttriangle.right") { apply(.flipHorizontal) }
                    toolButton("Flip Vertically", "arrow.up.and.down.righttriangle.up.righttriangle.down") { apply(.flipVertical) }
                }
                Divider().frame(height: 18)
                Toggle(isOn: $cropping) { Label("Crop", systemImage: "crop") }
                    .toggleStyle(.button)
                    .help("Drag on the image to choose the part to keep")
                    // Starts with a frame just inside the edges, so Apply Crop works without a mouse.
                    .onChangeCompat(of: cropping) { on in
                        selection = on ? CGRect(x: 0.1, y: 0.1, width: 0.8, height: 0.8) : nil
                    }
                if cropping {
                    Button("Apply Crop") { if let selection { apply(.crop(selection)) } }
                        .disabled((selection?.width ?? 0) < 0.01 || (selection?.height ?? 0) < 0.01)
                }
                Menu {
                    Button("75%") { apply(.scale(0.75)) }
                    Button("50%") { apply(.scale(0.5)) }
                    Button("25%") { apply(.scale(0.25)) }
                } label: {
                    Label("Resize", systemImage: "arrow.down.right.and.arrow.up.left")
                }
                .fixedSize()
                Spacer()
                Button("Undo") { undo() }.disabled(undoStack.isEmpty)
                Button("Reset") { reset() }.disabled(undoStack.isEmpty)
            case .rich:
                toolButton("Bold", "bold") { richBox.toggle(.boldFontMask) }
                toolButton("Italic", "italic") { richBox.toggle(.italicFontMask) }
                toolButton("Underline", "underline") { richBox.toggleUnderline() }
                Divider().frame(height: 18)
                toolButton("Smaller", "textformat.size.smaller") { richBox.changeSize(by: -1) }
                toolButton("Larger", "textformat.size.larger") { richBox.changeSize(by: 1) }
                Spacer()
                Text("Formatting is kept for RTF, HTML and PDF.")
                    .font(.callout).foregroundStyle(.secondary)
            case .files:
                Text(files.count == 1 ? String(localized: "1 item") : String(localized: "\(files.count) items"))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("Remove what you don’t want to save.")
                    .font(.callout).foregroundStyle(.secondary)
            case .plain:
                Menu {
                    Button("Trim Spaces at Line Ends") { text = TextTools.trimLineEnds(text) }
                    Button("Remove Empty Lines") { text = TextTools.removeEmptyLines(text) }
                    Button("Remove Duplicate Lines") { text = TextTools.removeDuplicateLines(text) }
                    Button("Sort Lines") { text = TextTools.sortLines(text) }
                    Divider()
                    Button("UPPERCASE") { text = text.uppercased() }
                    Button("lowercase") { text = text.lowercased() }
                } label: {
                    Label("Clean Up", systemImage: "wand.and.stars")
                }
                .fixedSize()
                Spacer()
                Button("Revert") { text = original.plainText ?? "" }
                    .disabled(text == original.plainText)
            }
        }
        .controlSize(.regular)
    }

    private func toolButton(_ title: LocalizedStringKey, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).frame(width: 18, height: 16) }
            .help(title)
            .accessibilityLabel(title)
    }

    // MARK: Editor

    @ViewBuilder private var editor: some View {
        switch kind {
        case .image:
            ZStack {
                Color(nsColor: .underPageBackgroundColor)
                if let image {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFit()
                        .overlay { if cropping { CropOverlay(selection: $selection) } }
                        .padding(20)
                        .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
                        .scaleEffect(appeared || reduceMotion ? 1 : 0.97)
                        .opacity(appeared ? 1 : 0)
                        .accessibilityLabel("Image from the clipboard")
                }
            }
        case .rich:
            RichTextEditor(text: $rich, changed: $richChanged, box: richBox)
                .opacity(appeared ? 1 : 0)
                .accessibilityLabel("Text to save")
        case .files:
            List {
                ForEach(files, id: \.self) { url in
                    HStack(spacing: 10) {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                            .resizable().frame(width: 28, height: 28)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                            Text(SaveLocation.displayPath(url.deletingLastPathComponent()))
                                .font(.callout).foregroundStyle(.secondary)
                                .lineLimit(1).truncationMode(.head)
                        }
                        Spacer()
                        Button {
                            remove(url)
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                        .help("Don’t save this item")
                        .accessibilityLabel("Remove \(url.lastPathComponent)")
                    }
                    .padding(.vertical, 2)
                }
            }
            .opacity(appeared ? 1 : 0)
        case .plain:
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
                dragHandle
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
                Button("Cancel", role: .cancel) { host.cancel() }
                    .keyboardShortcut(.cancelAction)
                Button("Save As…") {
                    let content = current
                    noteFormat(for: content)
                    host.saveAs(content, format: format, name: name, in: destination, options: options)
                }
                .disabled(!canSave)
                Button("Save") { save() }
                    .buttonStyle(.borderedProminent)
                    // Return belongs to the text while typing, so text saves with ⌘S.
                    .keyboardShortcut(kind == .image || kind == .files
                                      ? KeyboardShortcut.defaultAction
                                      : KeyboardShortcut("s", modifiers: .command))
                    .disabled(!canSave)
            }
        }
        // The Quality row fades while the rows around it glide to their new place.
        .animation(Motion.resolve(Motion.standard, reduceMotion: reduceMotion), value: lossy)
    }

    private var detail: String {
        var parts: [String] = []
        switch kind {
        case .image:
            if let imageData, let size = ImageCodec.pixelSize(of: imageData) {
                parts.append("\(size.width) × \(size.height)")
            }
        case .files:
            parts.append(files.count == 1 ? String(localized: "1 item") : String(localized: "\(files.count) items"))
        case .rich, .plain:
            let body = kind == .rich ? rich.string : text
            let lines = body.split(whereSeparator: \.isNewline).count
            parts.append(lines == 1 ? String(localized: "1 line") : String(localized: "\(lines) lines"))
        }
        if let encodedSize {
            parts.append(ByteCountFormatter.string(fromByteCount: Int64(encodedSize), countStyle: .file))
        }
        parts.append(String(localized: "to \(SaveLocation.displayPath(destination))"))
        return parts.joined(separator: " · ")
    }

    /// The file as it would be saved, as an icon to drag into Finder, onto the Desktop or into another app.
    private var dragHandle: some View {
        let ext = FileSaver.fileExtension(for: format, content: current)
        let type = format == "folder" ? UTType.folder : (UTType(filenameExtension: ext) ?? .data)
        return Image(nsImage: NSWorkspace.shared.icon(for: type))
            .resizable()
            .frame(width: 28, height: 28)
            .opacity(canSave ? 1 : 0.4)
            .onDrag { dragItem() }
            .help("Drag the file to a Finder window, the Desktop or another app")
            .accessibilityLabel("File to drag")
    }

    /// Writes the file to a temporary folder as the drag starts; where it is dropped gets a copy.
    private func dragItem() -> NSItemProvider {
        guard canSave else { return NSItemProvider() }
        let content = current
        let ext = FileSaver.fileExtension(for: format, content: content)
        do {
            let drags = FileManager.default.temporaryDirectory.appendingPathComponent("Drag", isDirectory: true)
            // The last drag's copy has been dropped by now, so it can go.
            try? FileManager.default.removeItem(at: drags)
            let folder = drags.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            var target = folder.appendingPathComponent(FileNamer.sanitize(name))
            if !ext.isEmpty { target = target.appendingPathExtension(ext) }
            let url = try FileSaver.write(content, format: format, to: target, options: options)
            let provider = NSItemProvider(object: url as NSURL)
            provider.suggestedName = url.lastPathComponent
            return provider
        } catch {
            NSSound.beep()
            return NSItemProvider()
        }
    }

    // MARK: Actions

    private func apply(_ edit: ImageEdit) {
        guard let data = imageData, let edited = ImageCodec.apply(edit, to: data) else {
            NSSound.beep()
            return
        }
        undoStack.append(data)
        show(edited)
    }

    private func undo() {
        guard let previous = undoStack.popLast() else { return }
        show(previous)
    }

    private func reset() {
        guard let first = undoStack.first else { return }
        undoStack.removeAll()
        show(first)
    }

    private func show(_ data: Data) {
        imageData = data
        image = NSImage(data: data)
        selection = nil
        cropping = false
    }

    private func remove(_ url: URL) {
        files.removeAll { $0 == url }
        let available = SmartFormat.formats(for: .files(files))
        if !available.contains(format), let first = available.first {
            format = first
            name = FileSaver.suggestedName(for: .files(files), format: first)
        }
    }

    private func measure() async {
        guard kind == .image, let data = imageData else {
            encodedSize = nil
            return
        }
        let format = format, quality = quality, maxDimension = Prefs.imageMaxDimension
        let size = await Task.detached(priority: .utility) {
            try? ImageCodec.encode(data, as: format, quality: quality, maxDimension: maxDimension).count
        }.value
        encodedSize = size
    }

    private func noteFormat(for content: ClipboardContent) {
        if format != SmartFormat.defaultFormat(for: original) { SmartFormat.noteChosen(format, for: content) }
    }

    /// Closes the window only once the file is written, so a failed save keeps the edits.
    private func save() {
        let content = current
        noteFormat(for: content)
        let saved: URL?
        if lossy {
            do {
                let url = try SaveLocation.withAccess(to: SaveLocation.folder()) { () -> URL in
                    try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
                    let target = destination.appendingPathComponent(FileNamer.sanitize(name)).appendingPathExtension(FileSaver.fileExtension(for: format, content: content))
                    return try FileSaver.write(content, format: format, to: FileNamer.unique(target), options: options)
                }
                SaveCoordinator.shared.didSave(url)
                saved = url
            } catch {
                HUD.shared.error(String(localized: "Couldn’t save the image"), hint: String(localized: "Check the save folder in Settings."))
                saved = nil
            }
        } else {
            saved = SaveCoordinator.shared.saveDirectly(content, format: format, name: name, folder: destination)
        }
        if saved != nil { host.close() }
    }
}

/// Drag on the image to mark the part to keep. `selection` is in unit coordinates, origin top-left.
private struct CropOverlay: View {
    @Binding var selection: CGRect?

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack(alignment: .topLeading) {
                if let unit = selection {
                    let rect = CGRect(x: unit.minX * size.width, y: unit.minY * size.height,
                                      width: unit.width * size.width, height: unit.height * size.height)
                    Path { path in
                        path.addRect(CGRect(origin: .zero, size: size))
                        path.addRect(rect)
                    }
                    .fill(Color.black.opacity(0.5), style: FillStyle(eoFill: true))
                    Rectangle()
                        .strokeBorder(Color.white, lineWidth: 1.5)
                        .frame(width: rect.width, height: rect.height)
                        .offset(x: rect.minX, y: rect.minY)
                } else {
                    Color.black.opacity(0.25)
                    Text("Drag to choose the part to keep")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(.black.opacity(0.55), in: Capsule())
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(width: size.width, height: size.height)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 2)
                    .onChanged { value in
                        let width = max(size.width, 1), height = max(size.height, 1)
                        let x0 = min(max(value.startLocation.x / width, 0), 1)
                        let y0 = min(max(value.startLocation.y / height, 0), 1)
                        let x1 = min(max(value.location.x / width, 0), 1)
                        let y1 = min(max(value.location.y / height, 0), 1)
                        selection = CGRect(x: min(x0, x1), y: min(y0, y1), width: abs(x1 - x0), height: abs(y1 - y0))
                    }
            )
        }
    }
}

/// Lets the toolbar buttons act on the rich-text view's selection.
@MainActor
private final class RichTextBox: ObservableObject {
    weak var view: NSTextView?

    private var range: NSRange? {
        guard let view else { return nil }
        let selected = view.selectedRange()
        return selected.length > 0 ? selected : NSRange(location: 0, length: view.string.utf16.count)
    }

    private func edit(_ body: (NSTextStorage, NSRange) -> Void) {
        guard let view, let storage = view.textStorage, let range, range.length > 0,
              view.shouldChangeText(in: range, replacementString: nil) else { return }
        storage.beginEditing()
        body(storage, range)
        storage.endEditing()
        view.didChangeText()
    }

    func toggle(_ trait: NSFontTraitMask) {
        edit { storage, range in
            let manager = NSFontManager.shared
            var allHave = true
            storage.enumerateAttribute(.font, in: range) { value, _, _ in
                let font = (value as? NSFont) ?? NSFont.systemFont(ofSize: 13)
                if !manager.traits(of: font).contains(trait) { allHave = false }
            }
            storage.enumerateAttribute(.font, in: range) { value, sub, _ in
                let font = (value as? NSFont) ?? NSFont.systemFont(ofSize: 13)
                let changed = allHave ? manager.convert(font, toNotHaveTrait: trait)
                                      : manager.convert(font, toHaveTrait: trait)
                storage.addAttribute(.font, value: changed, range: sub)
            }
        }
    }

    func toggleUnderline() {
        edit { storage, range in
            var allHave = true
            storage.enumerateAttribute(.underlineStyle, in: range) { value, _, _ in
                if ((value as? Int) ?? 0) == 0 { allHave = false }
            }
            if allHave {
                storage.removeAttribute(.underlineStyle, range: range)
            } else {
                storage.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: range)
            }
        }
    }

    func changeSize(by delta: CGFloat) {
        edit { storage, range in
            storage.enumerateAttribute(.font, in: range) { value, sub, _ in
                let font = (value as? NSFont) ?? NSFont.systemFont(ofSize: 13)
                let size = min(max(font.pointSize + delta, 6), 144)
                storage.addAttribute(.font, value: NSFontManager.shared.convert(font, toSize: size), range: sub)
            }
        }
    }
}

/// An editable rich-text view, drawn as a page so copied colours look as they will in the file.
private struct RichTextEditor: NSViewRepresentable {
    @Binding var text: NSAttributedString
    @Binding var changed: Bool
    let box: RichTextBox

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.appearance = NSAppearance(named: .aqua)
        guard let view = scroll.documentView as? NSTextView else { return scroll }
        view.isRichText = true
        view.isEditable = true
        view.allowsUndo = true
        view.usesFindBar = true
        view.isAutomaticQuoteSubstitutionEnabled = false
        view.isAutomaticDashSubstitutionEnabled = false
        view.drawsBackground = true
        view.backgroundColor = .white
        view.textContainerInset = NSSize(width: 12, height: 12)
        view.textStorage?.setAttributedString(text)
        view.delegate = context.coordinator
        box.view = view
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.parent = self
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: RichTextEditor
        init(_ parent: RichTextEditor) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            guard let view = notification.object as? NSTextView else { return }
            parent.text = NSAttributedString(attributedString: view.attributedString())
            parent.changed = true
        }
    }
}

/// Small clean-ups offered for plain text in the Review window.
enum TextTools {
    private static func lines(_ text: String) -> [String] {
        text.components(separatedBy: "\n")
    }

    static func trimLineEnds(_ text: String) -> String {
        lines(text).map { line in
            var end = line.endIndex
            while end > line.startIndex, line[line.index(before: end)] == " " || line[line.index(before: end)] == "\t" {
                end = line.index(before: end)
            }
            return String(line[..<end])
        }.joined(separator: "\n")
    }

    static func removeEmptyLines(_ text: String) -> String {
        lines(text).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.joined(separator: "\n")
    }

    static func removeDuplicateLines(_ text: String) -> String {
        var seen = Set<String>()
        return lines(text).filter { seen.insert($0).inserted }.joined(separator: "\n")
    }

    static func sortLines(_ text: String) -> String {
        lines(text).sorted { $0.localizedStandardCompare($1) == .orderedAscending }.joined(separator: "\n")
    }
}

#if !APPSTORE
/// Shown when an update is available: what changed, grouped and readable, and one button to install it.
struct WhatsNewView: View {
    let close: () -> Void
    @ObservedObject private var updater = Updater.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            if let release = updater.available {
                header(release)
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        ForEach(ReleaseNotes.sections(of: release.notes)) { section in
                            ReleaseSectionView(section: section)
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 16)
                }
                Divider()
                footer(release)
            } else {
                status
            }
        }
        // Fills the window, title-bar strip included; a fixed height would leave a gap below.
        .frame(minWidth: 540, maxWidth: .infinity, minHeight: 600, maxHeight: .infinity)
        .ignoresSafeArea(.container, edges: .top)
        .animation(Motion.resolve(Motion.standard, reduceMotion: reduceMotion), value: isDownloading)
    }

    private func header(_ release: ReleaseInfo) -> some View {
        HStack(spacing: 14) {
            LogoView(size: 58)
            VStack(alignment: .leading, spacing: 4) {
                Text("NeoPaste \(release.version)").font(.system(size: 22, weight: .bold))
                HStack(spacing: 6) {
                    Text("New version")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7).padding(.vertical, 2)
                        .background(Color.accentColor, in: Capsule())
                    Text("You have \(AppInfo.version)").foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 22)
        .padding(.top, 44)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [Color.accentColor.opacity(0.16), Color.accentColor.opacity(0.02)],
                           startPoint: .top, endPoint: .bottom)
        )
        .overlay(alignment: .bottom) { Divider() }
        .accessibilityElement(children: .combine)
    }

    private func footer(_ release: ReleaseInfo) -> some View {
        HStack(spacing: 10) {
            if isDownloading {
                ProgressView().controlSize(.small)
                Text("Downloading and verifying… NeoPaste will reopen by itself.")
                    .font(.callout).foregroundStyle(.secondary)
                    .transition(.opacity)
            } else {
                Button("All release notes") { Windows.showReleaseHistory() }
                    .buttonStyle(.link)
            }
            Spacer()
            Button("Skip This Version") {
                updater.skip(release)
                close()
            }
            .disabled(isDownloading)
            Button("Later", action: close).keyboardShortcut(.cancelAction)
            Button(release.dmg == nil ? String(localized: "Open Download Page") : String(localized: "Install and Relaunch")) {
                Task { await updater.install(release) }
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
            .disabled(isDownloading)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
    }

    private var status: some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: failed == nil ? "checkmark.circle" : "exclamationmark.triangle")
                .font(.system(size: 40)).foregroundStyle(.secondary)
            Text(failed ?? String(localized: "NeoPaste is up to date."))
                .multilineTextAlignment(.center)
            Spacer()
            HStack {
                Spacer()
                if failed != nil {
                    Button("Open Release Page") {
                        NSWorkspace.shared.open(AppInfo.repoURL.appendingPathComponent("releases/latest"))
                        close()
                    }
                }
                Button("Close", action: close).keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .padding(.top, 20)
    }

    private var isDownloading: Bool {
        if case .downloading = updater.state { return true }
        return false
    }

    private var failed: String? {
        if case .failed(let message) = updater.state { return message }
        return nil
    }
}
#endif

/// One group of release notes ("Added", "Fixed"…) as a card of short rows.
struct ReleaseSectionView: View {
    let section: ReleaseNotes.Section

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title = section.title {
                Label(title, systemImage: section.symbol)
                    .font(.system(size: 12, weight: .semibold))
                    .textCase(.uppercase)
                    .foregroundStyle(section.tint)
            }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(section.items.enumerated()), id: \.offset) { index, item in
                    if index > 0 { Divider().padding(.leading, 34) }
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Image(systemName: "circle.fill")
                            .font(.system(size: 6))
                            .foregroundStyle(section.tint)
                            .frame(width: 14)
                        VStack(alignment: .leading, spacing: 2) {
                            if let title = item.title {
                                Text(title).font(.system(size: 13, weight: .semibold))
                            }
                            Text(ReleaseNotes.inline(item.text))
                                .font(.system(size: 13))
                                .foregroundStyle(item.title == nil ? .primary : .secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 9)
                }
            }
            .background(.quaternary.opacity(0.45), in: .squircle(Radius.card))
        }
        .textSelection(.enabled)
    }
}

/// Splits release notes (Markdown from CHANGELOG.md) into titled groups of short items.
enum ReleaseNotes {
    struct Item: Equatable {
        var title: String?
        var text: String
    }

    struct Section: Identifiable, Equatable {
        var title: String?
        var items: [Item]
        var id: String { (title ?? "") + "\(items.count)" }

        var symbol: String {
            switch title?.lowercased() {
            case "added": return "sparkles"
            case "changed": return "arrow.triangle.2.circlepath"
            case "fixed": return "wrench.and.screwdriver"
            case "removed": return "minus.circle"
            case "security": return "lock.shield"
            default: return "list.bullet"
            }
        }

        var tint: Color {
            switch title?.lowercased() {
            case "added": return .green
            case "fixed": return .orange
            case "removed": return .red
            case "security": return .purple
            default: return .accentColor
            }
        }
    }

    static func sections(of notes: String) -> [Section] {
        var sections: [Section] = []
        var current = Section(title: nil, items: [])
        func flush() {
            if !current.items.isEmpty { sections.append(current) }
        }
        for raw in notes.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            // The checksum and install notes the release adds come after a rule.
            if line == "---" { break }
            if line.isEmpty || line.hasPrefix(">") { continue }
            if line.hasPrefix("#") {
                flush()
                current = Section(title: String(line.drop { $0 == "#" || $0 == " " }), items: [])
            } else if line.hasPrefix("- ") || line.hasPrefix("* ") {
                current.items.append(item(from: String(line.dropFirst(2))))
            } else if !current.items.isEmpty {
                current.items[current.items.count - 1].text += " " + line
            } else {
                current.items.append(Item(title: nil, text: line))
            }
        }
        flush()
        return sections
    }

    /// "**Name**: what it does" becomes a title and a description.
    static func item(from text: String) -> Item {
        guard text.hasPrefix("**"), let end = text.range(of: "**", range: text.index(text.startIndex, offsetBy: 2)..<text.endIndex) else {
            return Item(title: nil, text: text)
        }
        let title = String(text[text.index(text.startIndex, offsetBy: 2)..<end.lowerBound])
        var rest = text[end.upperBound...].drop { $0 == ":" || $0 == " " || $0 == "—" || $0 == "-" }
        if let first = rest.first { rest = Substring(String(first).uppercased()) + rest.dropFirst() }
        return rest.isEmpty ? Item(title: nil, text: title) : Item(title: title, text: String(rest))
    }

    static func inline(_ markdown: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: markdown, options: options)) ?? AttributedString(markdown)
    }
}
