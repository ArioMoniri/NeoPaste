//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit

/// Release notes, help pages and report forms, read live from the NeoPaste repository and shown
/// inside the app. Each answer is cached, so a page opened once still shows when offline.
enum OnlineContent {
    static let api = URL(string: "https://api.github.com/repos/\(AppInfo.repo)")!
    static let raw = URL(string: "https://raw.githubusercontent.com/\(AppInfo.repo)/main/")!

    /// The repository's help pages that NeoPaste shows in its own window.
    enum Page: String, CaseIterable, Identifiable {
        case support = "SUPPORT.md"
        case privacy = "PRIVACY.md"
        case security = "SECURITY.md"
        case roadmap = "ROADMAP.md"
        var id: String { rawValue }
        var title: String {
            switch self {
            case .privacy: return String(localized: "Privacy Policy")
            case .support: return String(localized: "Help and Support")
            case .security: return String(localized: "Security")
            case .roadmap: return String(localized: "Roadmap")
            }
        }
        var symbol: String {
            switch self {
            case .privacy: return "hand.raised"
            case .support: return "questionmark.circle"
            case .security: return "lock.shield"
            case .roadmap: return "map"
            }
        }
    }

    struct Release: Identifiable, Equatable {
        let version: String
        let date: Date?
        let notes: String
        var id: String { version }
    }

    enum Failure: LocalizedError {
        case offline
        var errorDescription: String? {
            String(localized: "NeoPaste couldn’t reach GitHub. Check your connection and try again.")
        }
    }

    // MARK: Fetching

    static func releases() async throws -> [Release] {
        var request = URLRequest(url: api.appendingPathComponent("releases").appending(queryItems: [
            URLQueryItem(name: "per_page", value: "40")
        ]))
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        return try parseReleases(try await fetch(request, cache: "releases.json"))
    }

    static func page(_ page: Page) async throws -> String {
        let data = try await fetch(URLRequest(url: raw.appendingPathComponent(page.rawValue)), cache: page.rawValue)
        return String(decoding: data, as: UTF8.self)
    }

    /// The issue forms in .github/ISSUE_TEMPLATE, in the order GitHub shows them.
    static func issueForms() async throws -> [IssueForm] {
        var forms: [IssueForm] = []
        for name in ["bug_report", "feature_request"] {
            let url = raw.appendingPathComponent(".github/ISSUE_TEMPLATE/\(name).yml")
            let data = try await fetch(URLRequest(url: url), cache: "\(name).yml")
            if let form = IssueForm(id: name, yaml: String(decoding: data, as: UTF8.self)) { forms.append(form) }
        }
        return forms
    }

    /// What was fetched last time, to show straight away while a fresh copy loads.
    static func cachedReleases() -> [Release]? {
        cached("releases.json").flatMap { try? parseReleases($0) }
    }

    static func cachedPage(_ page: Page) -> String? {
        cached(page.rawValue).map { String(decoding: $0, as: UTF8.self) }
    }

    // MARK: Parsing

    static func parseReleases(_ data: Data) throws -> [Release] {
        struct Raw: Decodable {
            let tag_name: String
            let body: String?
            let published_at: String?
            let draft: Bool?
            let prerelease: Bool?
        }
        let formatter = ISO8601DateFormatter()
        return try JSONDecoder().decode([Raw].self, from: data)
            .filter { $0.draft != true && $0.prerelease != true }
            .map { raw in
                let version = raw.tag_name.hasPrefix("v") ? String(raw.tag_name.dropFirst()) : raw.tag_name
                return Release(version: version, date: raw.published_at.flatMap(formatter.date(from:)), notes: raw.body ?? "")
            }
    }

    // MARK: Cache

    private static var cacheFolder: URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent(Bundle.main.bundleIdentifier ?? "NeoPaste").appendingPathComponent("Online")
    }

    private static func cached(_ name: String) -> Data? {
        try? Data(contentsOf: cacheFolder.appendingPathComponent(name))
    }

    private static func fetch(_ request: URLRequest, cache name: String) async throws -> Data {
        var request = request
        request.timeoutInterval = 15
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { throw Failure.offline }
            try? FileManager.default.createDirectory(at: cacheFolder, withIntermediateDirectories: true)
            try? data.write(to: cacheFolder.appendingPathComponent(name), options: .atomic)
            return data
        } catch {
            if let data = cached(name) { return data }
            throw Failure.offline
        }
    }
}

// MARK: - Issue forms

/// A GitHub issue form (.github/ISSUE_TEMPLATE/*.yml) that NeoPaste fills in natively.
struct IssueForm: Identifiable, Equatable {
    struct Field: Identifiable, Equatable {
        enum Kind: String { case markdown, input, textarea, dropdown, checkboxes }
        let id: String
        let kind: Kind
        let label: String
        let description: String
        let placeholder: String
        let options: [String]
        let required: Bool
        /// The text of a markdown block.
        let value: String
    }

    let id: String
    let name: String
    let about: String
    let labels: [String]
    let titlePrefix: String
    let fields: [Field]

    var symbol: String { id.contains("bug") ? "ladybug" : (id.contains("feature") ? "lightbulb" : "bubble.left") }

    init(id: String, name: String, about: String, labels: [String], titlePrefix: String = "", fields: [Field]) {
        self.id = id
        self.name = name
        self.about = about
        self.labels = labels
        self.titlePrefix = titlePrefix
        self.fields = fields
    }

    init?(id: String, yaml: String) {
        guard let root = MiniYAML.parse(yaml) as? [String: Any], let name = root["name"] as? String,
              let body = root["body"] as? [Any] else { return nil }
        self.id = id
        self.name = name
        about = root["description"] as? String ?? ""
        labels = (root["labels"] as? [Any])?.compactMap { $0 as? String } ?? []
        titlePrefix = root["title"] as? String ?? ""
        fields = body.enumerated().compactMap { index, item in
            guard let item = item as? [String: Any], let kind = (item["type"] as? String).flatMap(Field.Kind.init) else {
                return nil
            }
            let attributes = item["attributes"] as? [String: Any] ?? [:]
            let validations = item["validations"] as? [String: Any] ?? [:]
            let options = (attributes["options"] as? [Any])?.compactMap { option -> String? in
                if let text = option as? String { return text }
                return (option as? [String: Any])?["label"] as? String
            } ?? []
            return Field(id: item["id"] as? String ?? "field-\(index)", kind: kind,
                         label: attributes["label"] as? String ?? "",
                         description: attributes["description"] as? String ?? "",
                         placeholder: attributes["placeholder"] as? String ?? "",
                         options: options,
                         required: (validations["required"] as? Bool) ?? false,
                         value: attributes["value"] as? String ?? "")
        }
    }

    /// The issue text GitHub itself would write for these answers.
    func body(values: [String: String]) -> String {
        fields.filter { $0.kind != .markdown }.map { field in
            let answer = values[field.id]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return "### \(field.label)\n\n\(answer.isEmpty ? "_No response_" : answer)"
        }.joined(separator: "\n\n")
    }

    /// Labels of required fields left empty.
    func missing(values: [String: String]) -> [String] {
        fields.filter { $0.required && $0.kind != .markdown }
            .filter { (values[$0.id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .map(\.label)
    }

    /// Used when the forms can't be loaded at all.
    static var fallback: IssueForm {
        IssueForm(id: "feedback", name: String(localized: "Feedback"),
                  about: String(localized: "A problem, an idea or a question."), labels: [],
                  fields: [Field(id: "message", kind: .textarea, label: String(localized: "Message"), description: "",
                                 placeholder: "", options: [], required: true, value: "")])
    }
}

/// Just enough YAML for GitHub issue forms: nested mappings and lists, block scalars (`|`, `>`),
/// flow lists (`[a, b]`), quoted strings, booleans and comments.
enum MiniYAML {
    static func parse(_ text: String) -> Any? {
        var lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var index = 0
        return block(&lines, &index, minimum: 0)
    }

    private static func indent(of line: String) -> Int { line.prefix { $0 == " " }.count }

    private static func isBlank(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty || trimmed.hasPrefix("#")
    }

    private static func skipBlank(_ lines: [String], _ index: inout Int) {
        while index < lines.count, isBlank(lines[index]) { index += 1 }
    }

    private static func isListItem(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        return trimmed.hasPrefix("- ") || trimmed == "-"
    }

    /// A mapping or list whose first line is indented at least `minimum`.
    private static func block(_ lines: inout [String], _ index: inout Int, minimum: Int) -> Any? {
        skipBlank(lines, &index)
        guard index < lines.count else { return nil }
        let level = indent(of: lines[index])
        guard level >= minimum else { return nil }
        if isListItem(lines[index]) { return list(&lines, &index, level: level) }
        return mapping(&lines, &index, level: level)
    }

    private static func list(_ lines: inout [String], _ index: inout Int, level: Int) -> [Any] {
        var result: [Any] = []
        while true {
            skipBlank(lines, &index)
            guard index < lines.count, indent(of: lines[index]) == level, isListItem(lines[index]) else { break }
            let trimmed = lines[index].trimmingCharacters(in: .whitespaces)
            let rest = trimmed == "-" ? "" : String(trimmed.dropFirst(2))
            if rest.isEmpty {
                index += 1
                result.append(block(&lines, &index, minimum: level + 1) ?? "")
            } else if keyValue(rest) != nil {
                // "- key: value" opens a mapping whose other keys line up under "key".
                lines[index] = String(repeating: " ", count: level + 2) + rest
                result.append(mapping(&lines, &index, level: level + 2))
            } else {
                result.append(scalar(rest))
                index += 1
            }
        }
        return result
    }

    private static func mapping(_ lines: inout [String], _ index: inout Int, level: Int) -> [String: Any] {
        var result: [String: Any] = [:]
        while true {
            skipBlank(lines, &index)
            guard index < lines.count, indent(of: lines[index]) == level, !isListItem(lines[index]),
                  let (key, value) = keyValue(lines[index].trimmingCharacters(in: .whitespaces)) else { break }
            index += 1
            if ["|", "|-", "|+", ">", ">-", ">+"].contains(value) {
                result[key] = blockScalar(lines, &index, parent: level, folded: value.hasPrefix(">"))
            } else if value.isEmpty {
                skipBlank(lines, &index)
                // A list may sit at the same indent as its key.
                if index < lines.count, indent(of: lines[index]) == level, isListItem(lines[index]) {
                    result[key] = list(&lines, &index, level: level)
                } else {
                    result[key] = block(&lines, &index, minimum: level + 1) ?? ""
                }
            } else {
                result[key] = scalar(value)
            }
        }
        return result
    }

    private static func blockScalar(_ lines: [String], _ index: inout Int, parent: Int, folded: Bool) -> String {
        var collected: [String] = []
        var bodyIndent: Int?
        while index < lines.count {
            let line = lines[index]
            if line.trimmingCharacters(in: .whitespaces).isEmpty {
                collected.append("")
                index += 1
                continue
            }
            let level = indent(of: line)
            guard level > parent else { break }
            if bodyIndent == nil { bodyIndent = level }
            collected.append(String(line.dropFirst(min(level, bodyIndent ?? level))))
            index += 1
        }
        while collected.last == "" { collected.removeLast() }
        return folded ? collected.joined(separator: " ") : collected.joined(separator: "\n")
    }

    static func keyValue(_ text: String) -> (String, String)? {
        guard !text.hasPrefix("\""), !text.hasPrefix("'"), let colon = text.range(of: ":") else { return nil }
        let key = String(text[..<colon.lowerBound])
        let after = text[colon.upperBound...]
        guard !key.isEmpty, key.allSatisfy({ $0.isLetter || $0.isNumber || "_- ".contains($0) }),
              after.isEmpty || after.first == " " else { return nil }
        return (key, stripComment(after.trimmingCharacters(in: .whitespaces)))
    }

    private static func stripComment(_ value: String) -> String {
        // In a quoted value, a comment can only start after the closing quote.
        var start = value.startIndex
        if let quote = value.first, quote == "\"" || quote == "'" {
            guard let close = value.dropFirst().firstIndex(of: quote) else { return value }
            start = close
        }
        guard let hash = value[start...].range(of: " #") else { return value }
        return value[..<hash.lowerBound].trimmingCharacters(in: .whitespaces)
    }

    private static func scalar(_ text: String) -> Any {
        let value = stripComment(text)
        if value.hasPrefix("["), value.hasSuffix("]") {
            return value.dropFirst().dropLast().split(separator: ",")
                .map { scalar(String($0).trimmingCharacters(in: .whitespaces)) }
        }
        if value.count >= 2, let first = value.first, first == "\"" || first == "'", value.last == first {
            return String(value.dropFirst().dropLast())
        }
        switch value {
        case "true": return true
        case "false": return false
        default: return value
        }
    }
}

// MARK: - Sending reports

/// Sends a report through NeoPaste's relay, which files it as a GitHub issue, or else as an email.
enum Feedback {
    enum Outcome: Equatable {
        case filed(Int)
        case emailed
        case copied
    }

    /// Info.plist "NeoPasteFeedbackRelay": the relay's https address. Empty means email only.
    static var relay: URL? {
        guard let text = info("NeoPasteFeedbackRelay"), let url = URL(string: text), url.scheme == "https" else { return nil }
        return url
    }

    /// Info.plist "NeoPasteFeedbackEmail": where a report goes when the relay can't be reached.
    static var email: String? { info("NeoPasteFeedbackEmail") }

    private static func info(_ key: String) -> String? {
        let text = (Bundle.main.object(forInfoDictionaryKey: key) as? String)?.trimmingCharacters(in: .whitespaces)
        return text?.isEmpty == false ? text : nil
    }

    static var environment: String {
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let build = AppInfo.isAppStore ? "Mac App Store" : "Direct download"
        return "NeoPaste \(AppInfo.version) (\(AppInfo.build)), \(build), macOS \(os.majorVersion).\(os.minorVersion).\(os.patchVersion)"
    }

    @MainActor
    static func send(form: IssueForm, title: String, body: String) async -> Outcome {
        let fullTitle = form.titlePrefix + title
        let text = body + "\n\n---\n_Sent from \(environment)_"
        if let relay, let number = try? await file(relay: relay, form: form, title: fullTitle, body: text) {
            return .filed(number)
        }
        return compose(subject: "[NeoPaste] \(form.name): \(fullTitle)", body: text)
    }

    private static func file(relay: URL, form: IssueForm, title: String, body: String) async throws -> Int {
        var request = URLRequest(url: relay.appendingPathComponent("issue"))
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload: [String: Any] = ["form": form.id, "title": title, "body": body, "labels": form.labels,
                                      "version": AppInfo.version]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let number = json["number"] as? Int else { throw OnlineContent.Failure.offline }
        return number
    }

    /// A ready-to-send message in Mail; with no mail account, or no address set, the report goes on the clipboard.
    @MainActor
    private static func compose(subject: String, body: String) -> Outcome {
        if let email, let service = NSSharingService(named: .composeEmail), service.canPerform(withItems: [body]) {
            service.recipients = [email]
            service.subject = subject
            service.perform(withItems: [body])
            return .emailed
        }
        let to = email.map { "To: \($0)\n" } ?? ""
        ClipboardMonitor.shared.place(.text("\(to)Subject: \(subject)\n\n\(body)"))
        return .copied
    }
}
