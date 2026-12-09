//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import SwiftUI

// MARK: - Shared pieces

/// In a window of its own a page keeps a usable size and runs under the title bar; as a pop-up
/// card it fills the card.
private struct WindowFrame: ViewModifier {
    let minHeight: CGFloat
    @Environment(\.sheetDismiss) private var dismiss

    func body(content: Content) -> some View {
        if dismiss == nil {
            content
                .frame(minWidth: 560, maxWidth: .infinity, minHeight: minHeight, maxHeight: .infinity)
                .ignoresSafeArea(.container, edges: .top)
        } else {
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private extension View {
    func windowFrame(minHeight: CGFloat) -> some View { modifier(WindowFrame(minHeight: minHeight)) }
}

/// The header every online window shares: logo, title and a line under it.
private struct OnlineHeader: View {
    let title: String
    let subtitle: String
    var symbol: String?
    @Environment(\.sheetDismiss) private var dismiss

    var body: some View {
        HStack(spacing: 14) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 52, height: 52)
                    .background(Color.accentColor.opacity(0.12), in: .squircle(Radius.card))
                    .overlay(RoundedRectangle.squircle(Radius.card).strokeBorder(Color.accentColor.opacity(0.3)))
            } else {
                LogoView(size: 52)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 20, weight: .bold))
                Text(subtitle).font(.callout).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if let dismiss {
                SheetCloseButton(action: dismiss)
                    .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 22)
        // In a window of its own, room for the window buttons.
        .padding(.top, dismiss == nil ? 40 : 18)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [Color.accentColor.opacity(0.14), Color.accentColor.opacity(0.02)],
                                   startPoint: .top, endPoint: .bottom))
        .overlay(alignment: .bottom) { Divider() }
    }
}

/// Loading, offline and retry states for content that comes from the network.
private struct LoadState: View {
    let error: String?
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            if let error {
                Image(systemName: "wifi.exclamationmark").font(.system(size: 34)).foregroundStyle(.secondary)
                Text(error).multilineTextAlignment(.center).foregroundStyle(.secondary)
                Button("Try Again", action: retry)
            } else {
                ProgressView()
                Text("Loading…").foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(30)
    }
}

/// Opens links from online pages inside NeoPaste when it can: another help page, the report
/// form, or the release history. Anything else opens normally.
@MainActor
enum OnlineLinks {
    static func handle(_ url: URL) -> OpenURLAction.Result {
        let path = url.path
        let name = url.lastPathComponent
        let ownRepo = url.host == nil || (url.host == "github.com" && path.lowercased().hasPrefix("/\(AppInfo.repo.lowercased())"))
        guard ownRepo else { return .systemAction }
        if let page = OnlineContent.Page(rawValue: name) {
            Windows.showPage(page)
            return .handled
        }
        if path.contains("/issues") || path.contains("/security/advisories") || name == "SECURITY" {
            if path.contains("/security") { Windows.showPage(.security) } else { Windows.showFeedback() }
            return .handled
        }
        if path.contains("/releases") || name == "CHANGELOG.md" {
            Windows.showReleaseHistory()
            return .handled
        }
        #if APPSTORE
        // The App Store build keeps people in the app; the rest of the repository isn't needed there.
        return .handled
        #else
        return .systemAction
        #endif
    }
}

// MARK: - Release history

/// Every release, newest first, read from GitHub's releases.
struct ReleaseHistoryView: View {
    @State private var releases: [OnlineContent.Release] = OnlineContent.cachedReleases() ?? []
    @State private var error: String?
    @State private var expanded: Set<String> = []

    var body: some View {
        VStack(spacing: 0) {
            OnlineHeader(title: String(localized: "What’s New in NeoPaste"),
                         subtitle: String(localized: "You have version \(AppInfo.version)."))
            if releases.isEmpty {
                LoadState(error: error) { Task { await load() } }
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        ForEach(releases) { release in
                            ReleaseCard(release: release, isOpen: isOpen(release)) { toggle(release) }
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 16)
                }
            }
        }
        .windowFrame(minHeight: 620)
        .environment(\.openURL, OpenURLAction(handler: OnlineLinks.handle))
        .task { await load() }
    }

    /// The installed version and anything newer start open; older ones start folded.
    private func isOpen(_ release: OnlineContent.Release) -> Bool {
        expanded.contains(release.version) || release.version == releases.first?.version
            || release.version == AppInfo.version
    }

    private func toggle(_ release: OnlineContent.Release) {
        if expanded.contains(release.version) { expanded.remove(release.version) } else { expanded.insert(release.version) }
    }

    private func load() async {
        error = nil
        do {
            releases = try await OnlineContent.releases()
        } catch {
            self.error = error.localizedDescription
        }
    }

    private struct ReleaseCard: View {
        let release: OnlineContent.Release
        let isOpen: Bool
        let toggle: () -> Void

        var body: some View {
            VStack(alignment: .leading, spacing: 12) {
                Button(action: toggle) {
                    HStack(spacing: 8) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .rotationEffect(.degrees(isOpen ? 90 : 0))
                            .foregroundStyle(.secondary)
                        Text("NeoPaste \(release.version)").font(.system(size: 16, weight: .semibold))
                        if release.version == AppInfo.version {
                            badge(String(localized: "Installed"), color: .green)
                        } else if Version.isNewer(release.version, than: AppInfo.version) {
                            badge(String(localized: "New"), color: .accentColor)
                        }
                        Spacer()
                        if let date = release.date {
                            Text(date.formatted(date: .abbreviated, time: .omitted)).foregroundStyle(.secondary)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if isOpen {
                    ForEach(ReleaseNotes.sections(of: release.notes)) { section in
                        ReleaseSectionView(section: section)
                    }
                }
            }
            .padding(14)
            .background(.quaternary.opacity(0.25), in: .squircle(Radius.card))
            .overlay(RoundedRectangle.squircle(Radius.card).strokeBorder(.primary.opacity(0.08)))
        }

        private func badge(_ text: String, color: Color) -> some View {
            Text(text)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 7).padding(.vertical, 2)
                .background(color, in: Capsule())
        }
    }
}

// MARK: - Help pages

/// A Markdown page from the repository (privacy policy, help, security), drawn natively.
struct OnlinePageView: View {
    let page: OnlineContent.Page
    @State private var text: String?
    @State private var error: String?

    init(page: OnlineContent.Page) {
        self.page = page
        _text = State(initialValue: OnlineContent.cachedPage(page))
    }

    var body: some View {
        VStack(spacing: 0) {
            OnlineHeader(title: page.title, subtitle: String(localized: "From the NeoPaste project"), symbol: page.symbol)
            if let text {
                ScrollView {
                    MarkdownBlocksView(blocks: MarkdownBlocks.parse(text, dropTitle: true))
                        .padding(.horizontal, 24)
                        .padding(.vertical, 18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                LoadState(error: error) { Task { await load() } }
            }
        }
        .windowFrame(minHeight: 560)
        .environment(\.openURL, OpenURLAction(handler: OnlineLinks.handle))
        .task { await load() }
    }

    private func load() async {
        error = nil
        do {
            text = try await OnlineContent.page(page)
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// Markdown split into the blocks a help page uses.
enum MarkdownBlocks {
    enum Block: Equatable {
        case heading(Int, String)
        case paragraph(String)
        case bullet(String)
        case numbered(String, String)
        case code(String)
        case table([[String]])
        case rule
    }

    static func parse(_ markdown: String, dropTitle: Bool = false) -> [Block] {
        var blocks: [Block] = []
        var paragraph: [String] = []
        var table: [[String]] = []
        var code: [String]?
        func flushParagraph() {
            if !paragraph.isEmpty { blocks.append(.paragraph(paragraph.joined(separator: " "))) }
            paragraph = []
        }
        func flushTable() {
            if !table.isEmpty { blocks.append(.table(table)) }
            table = []
        }
        for raw in markdown.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("```") {
                if let lines = code {
                    blocks.append(.code(lines.joined(separator: "\n")))
                    code = nil
                } else {
                    flushParagraph(); flushTable()
                    code = []
                }
                continue
            }
            if code != nil { code?.append(raw); continue }
            if line.hasPrefix("|") {
                flushParagraph()
                let cells = line.trimmingCharacters(in: CharacterSet(charactersIn: "|"))
                    .components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
                // The "| --- | --- |" line only separates the header.
                if !cells.allSatisfy({ !$0.isEmpty && $0.allSatisfy { "-: ".contains($0) } }) { table.append(cells) }
                continue
            }
            flushTable()
            if line.isEmpty || line.hasPrefix("<!--") { flushParagraph(); continue }
            if line.hasPrefix("#") {
                flushParagraph()
                let level = line.prefix { $0 == "#" }.count
                blocks.append(.heading(level, line.dropFirst(level).trimmingCharacters(in: .whitespaces)))
            } else if line == "---" || line == "***" {
                flushParagraph(); blocks.append(.rule)
            } else if line.hasPrefix("- ") || line.hasPrefix("* ") {
                flushParagraph(); blocks.append(.bullet(String(line.dropFirst(2))))
            } else if let dot = line.firstIndex(of: "."), line[..<dot].allSatisfy(\.isNumber), !line[..<dot].isEmpty,
                      line[line.index(after: dot)...].hasPrefix(" ") {
                flushParagraph()
                blocks.append(.numbered(String(line[..<dot]), line[line.index(after: dot)...].trimmingCharacters(in: .whitespaces)))
            } else if line.hasPrefix(">") {
                paragraph.append(line.drop { $0 == ">" || $0 == " " }.description)
            } else {
                paragraph.append(line)
            }
        }
        flushParagraph(); flushTable()
        if dropTitle, case .heading(1, _) = blocks.first { blocks.removeFirst() }
        return blocks
    }
}

private struct MarkdownBlocksView: View {
    let blocks: [MarkdownBlocks.Block]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                view(for: block)
            }
        }
        .textSelection(.enabled)
    }

    @ViewBuilder
    private func view(for block: MarkdownBlocks.Block) -> some View {
        switch block {
        case .heading(let level, let text):
            Text(ReleaseNotes.inline(text))
                .font(level <= 2 ? .title3.bold() : .headline)
                .padding(.top, level <= 2 ? 10 : 4)
        case .paragraph(let text):
            Text(ReleaseNotes.inline(text)).fixedSize(horizontal: false, vertical: true)
        case .bullet(let text):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: "•").foregroundStyle(.secondary)
                Text(ReleaseNotes.inline(text)).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.leading, 4)
        case .numbered(let number, let text):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: "\(number).").foregroundStyle(.secondary).monospacedDigit()
                Text(ReleaseNotes.inline(text)).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.leading, 4)
        case .code(let text):
            Text(text)
                .font(.system(.callout, design: .monospaced))
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.quaternary.opacity(0.5), in: .squircle(Radius.control))
                .overlay(RoundedRectangle.squircle(Radius.control).strokeBorder(.primary.opacity(0.08)))
        case .table(let rows):
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 8) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    GridRow {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                            Text(ReleaseNotes.inline(cell))
                                .font(index == 0 ? .callout.weight(.semibold) : .callout)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if index == 0 { Divider() }
                }
            }
            .padding(12)
            .background(.quaternary.opacity(0.35), in: .squircle(Radius.control))
            .overlay(RoundedRectangle.squircle(Radius.control).strokeBorder(.primary.opacity(0.08)))
        case .rule:
            Divider()
        }
    }
}

// MARK: - Report a problem or suggest a feature

/// Answers to put in the report form before it opens, keyed by the form's field ids.
struct FeedbackDraft {
    let form: String
    let title: String
    let values: [String: String]
}

/// The repository's issue forms, filled in here and sent without leaving NeoPaste.
struct FeedbackView: View {
    let close: () -> Void
    @State private var forms: [IssueForm] = []
    @State private var selected = ""
    @State private var title = ""
    @State private var values: [String: String] = [:]
    @State private var loading = true
    @State private var sending = false
    @State private var outcome: Feedback.Outcome?
    @State private var showMissing = false

    private var form: IssueForm? { forms.first { $0.id == selected } ?? forms.first }

    var body: some View {
        VStack(spacing: 0) {
            OnlineHeader(title: String(localized: "Report a Problem or Suggest a Feature"),
                         subtitle: String(localized: "It goes straight to the developer."), symbol: "bubble.left.and.bubble.right")
            if let outcome {
                done(outcome)
            } else if loading {
                LoadState(error: nil) {}
            } else if let form {
                content(form)
                Divider()
                footer(form)
            }
        }
        .windowFrame(minHeight: 640)
        .environment(\.openURL, OpenURLAction(handler: OnlineLinks.handle))
        .task { await load() }
    }

    private func content(_ form: IssueForm) -> some View {
        Form {
            if forms.count > 1 {
                Picker("Kind", selection: $selected) {
                    ForEach(forms) { Label($0.name, systemImage: $0.symbol).tag($0.id) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            if !form.about.isEmpty {
                Text(form.about).foregroundStyle(.secondary)
            }
            Section {
                TextField("Title", text: $title, prompt: Text("A short summary"))
            } footer: {
                missingNote(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            ForEach(form.fields) { field in
                fieldView(field)
            }
            Section {
                Text("Sent with: \(Feedback.environment)").font(.caption).foregroundStyle(.secondary)
                Text("Reports are public on GitHub. Don’t include private clipboard content.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onChange(of: selected) { _ in showMissing = false }
    }

    @ViewBuilder
    private func fieldView(_ field: IssueForm.Field) -> some View {
        switch field.kind {
        case .markdown:
            Section {
                Text(ReleaseNotes.inline(field.value.replacingOccurrences(of: "\n", with: " ")))
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .input:
            Section {
                TextField(field.label, text: binding(field), prompt: Text(field.placeholder))
            } footer: { note(field) }
        case .textarea:
            Section {
                ZStack(alignment: .topLeading) {
                    if (values[field.id] ?? "").isEmpty, !field.placeholder.isEmpty {
                        Text(field.placeholder).foregroundStyle(.tertiary).padding(.top, 1).padding(.leading, 5)
                    }
                    TextEditor(text: binding(field))
                        .font(.body)
                        .frame(minHeight: 70)
                        .scrollContentBackground(.hidden)
                }
            } header: {
                Text(field.label + (field.required ? " *" : ""))
            } footer: { note(field) }
        case .dropdown:
            Section {
                Picker(field.label + (field.required ? " *" : ""), selection: binding(field)) {
                    Text("Choose…").tag("")
                    ForEach(field.options, id: \.self) { Text($0).tag($0) }
                }
            } footer: { note(field) }
        case .checkboxes:
            Section(field.label) {
                ForEach(field.options, id: \.self) { option in
                    Toggle(option, isOn: Binding(
                        get: { (values[field.id] ?? "").contains("- [x] \(option)") },
                        set: { on in
                            var lines = field.options.filter { (values[field.id] ?? "").contains("- [x] \($0)") }
                            if on { lines.append(option) } else { lines.removeAll { $0 == option } }
                            values[field.id] = field.options.filter(lines.contains).map { "- [x] \($0)" }.joined(separator: "\n")
                        }))
                }
            }
        }
    }

    @ViewBuilder
    private func note(_ field: IssueForm.Field) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if !field.description.isEmpty {
                Text(field.description).font(.caption).foregroundStyle(.secondary)
            }
            missingNote(field.required && (values[field.id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    @ViewBuilder
    private func missingNote(_ isMissing: Bool) -> some View {
        if showMissing && isMissing {
            Text("Required").font(.caption).foregroundStyle(.red)
        }
    }

    private func footer(_ form: IssueForm) -> some View {
        HStack(spacing: 10) {
            if sending {
                ProgressView().controlSize(.small)
                Text("Sending…").foregroundStyle(.secondary)
            }
            Spacer()
            Button("Cancel", action: close).keyboardShortcut(.cancelAction)
            Button("Send") { Task { await send(form) } }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(sending)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
    }

    private func done(_ outcome: Feedback.Outcome) -> some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: outcome == .copied ? "doc.on.clipboard" : "checkmark.circle.fill")
                .font(.system(size: 44)).foregroundStyle(outcome == .copied ? Color.accentColor : .green)
            Group {
                switch outcome {
                case .filed(let number):
                    Text("Thank you. Your report was filed as number \(number).")
                case .emailed:
                    Text("Thank you. Mail has your report ready: press Send there.")
                case .copied:
                    Text("NeoPaste couldn’t send it, so the report is on the clipboard. Paste it into an email to the developer.")
                }
            }
            .multilineTextAlignment(.center)
            Spacer()
            HStack {
                Spacer()
                Button("Done", action: close).keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
    }

    private func binding(_ field: IssueForm.Field) -> Binding<String> {
        Binding(get: { values[field.id] ?? "" }, set: { values[field.id] = $0 })
    }

    private func load() async {
        loading = true
        let loaded = (try? await OnlineContent.issueForms()) ?? []
        forms = loaded.isEmpty ? [IssueForm.fallback] : loaded
        selected = forms.first?.id ?? ""
        prefill()
        if let draft = Windows.feedbackDraft {
            Windows.feedbackDraft = nil
            if forms.contains(where: { $0.id == draft.form }) { selected = draft.form }
            title = draft.title
            for (key, value) in draft.values {
                // A field the form doesn't have goes into the first long text field instead.
                let target = form?.fields.contains { $0.id == key } == true ? key
                    : form?.fields.first { $0.kind == .textarea }?.id
                if let target { values[target] = [values[target], value].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n\n") }
            }
        }
        loading = false
    }

    /// Answers NeoPaste already knows: its version, the Mac's version and where it came from.
    private func prefill() {
        let os = ProcessInfo.processInfo.operatingSystemVersion
        for form in forms {
            for field in form.fields {
                let key = field.id.lowercased()
                if key.contains("neopaste") && key.contains("version") { values[field.id] = AppInfo.version }
                if key.contains("macos") { values[field.id] = "\(os.majorVersion).\(os.minorVersion).\(os.patchVersion)" }
                if key == "build", field.kind == .dropdown {
                    values[field.id] = field.options.first { AppInfo.isAppStore ? $0.contains("App Store") : $0.contains("Direct") } ?? ""
                }
            }
        }
    }

    private func send(_ form: IssueForm) async {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty, form.missing(values: values).isEmpty else {
            showMissing = true
            return
        }
        sending = true
        outcome = await Feedback.send(form: form, title: cleanTitle, body: form.body(values: values))
        sending = false
    }
}
