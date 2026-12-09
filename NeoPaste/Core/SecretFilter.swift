//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import Foundation

/// Spots copied text that is probably a secret: one-time codes, card numbers, API keys,
/// private keys and long random tokens. Such copies stay off the recent list and out of Batch Mode.
///
/// Ordinary numbers are copied all the time (phone numbers, dates, amounts, order numbers), so the
/// checks are kept narrow: a short run of digits counts as a code only when it was copied in an app
/// that receives codes, and a long one counts as a card only with a card's length, prefix and checksum.
enum SecretFilter {
    /// Longer copies are documents, not secrets, and are not looked at.
    static let maxLength = 10_000

    /// Apps whose short numbers are, in practice, one-time codes: Messages, Mail and Passwords.
    static let codeSources: Set<String> = ["com.apple.MobileSMS", "com.apple.mail", "com.apple.Passwords"]

    /// Prefixes of well-known API keys and tokens.
    private static let keyPrefixes = ["sk-", "sk_live_", "sk_test_", "rk_live_", "ghp_", "gho_", "ghu_", "ghs_",
                                      "github_pat_", "glpat-", "xoxb-", "xoxp-", "xoxa-"]

    /// Whether `raw` looks like a secret. `sourceApp` is the bundle identifier of the app that made
    /// the copy, when known; only copies from `codeSources` are checked for one-time codes.
    static func looksSecret(_ raw: String, sourceApp: String? = nil) -> Bool {
        guard raw.utf16.count <= maxLength else { return false }
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return false }
        if isPrivateKey(text) || isCardNumber(text) { return true }
        if let sourceApp, codeSources.contains(sourceApp), isOneTimeCode(text) { return true }
        guard !text.contains(where: \.isWhitespace) else { return false }
        return isKnownKey(text) || isRandomToken(text)
    }

    /// A PEM private key and nothing else: a README that quotes one is not itself a key.
    private static func isPrivateKey(_ text: String) -> Bool {
        guard text.hasPrefix("-----BEGIN"), text.hasSuffix("KEY-----") else { return false }
        return text.prefix(while: { !$0.isNewline }).contains("PRIVATE KEY-----")
    }

    /// 6–8 digits, or two equal halves split by a space or hyphen: "123456", "123 456", "1234-5678".
    private static func isOneTimeCode(_ text: String) -> Bool {
        let groups = text.split(omittingEmptySubsequences: false, whereSeparator: { $0 == " " || $0 == "-" })
        guard groups.count <= 2, groups.allSatisfy({ !$0.isEmpty && $0.allSatisfy(\.isASCIIDigit) }) else { return false }
        if groups.count == 2, groups[0].count != groups[1].count { return false }
        return (6...8).contains(groups.reduce(0) { $0 + $1.count })
    }

    /// A payment card number, perhaps grouped by spaces or hyphens: the length and prefix of a
    /// Visa, Mastercard, American Express or Discover card, and a valid Luhn check digit.
    private static func isCardNumber(_ text: String) -> Bool {
        guard text.allSatisfy({ $0.isASCIIDigit || $0 == " " || $0 == "-" }) else { return false }
        let digits = text.compactMap(\.wholeNumberValue)
        guard hasCardPrefix(digits) else { return false }
        var sum = 0
        for (index, digit) in digits.reversed().enumerated() {
            if index % 2 == 1 {
                let doubled = digit * 2
                sum += doubled > 9 ? doubled - 9 : doubled
            } else {
                sum += digit
            }
        }
        return sum % 10 == 0
    }

    private static func hasCardPrefix(_ digits: [Int]) -> Bool {
        func lead(_ count: Int) -> Int { digits.prefix(count).reduce(0) { $0 * 10 + $1 } }
        switch digits.count {
        case 15:
            return [34, 37].contains(lead(2))                       // American Express
        case 16:
            return digits[0] == 4                                   // Visa
                || (51...55).contains(lead(2))                      // Mastercard
                || (2221...2720).contains(lead(4))                  // Mastercard 2-series
                || lead(4) == 6011 || lead(2) == 65                 // Discover
        default:
            return false
        }
    }

    /// A single token in a known key format.
    private static func isKnownKey(_ token: String) -> Bool {
        for keyPrefix in keyPrefixes where token.hasPrefix(keyPrefix) {
            // Real keys are long; requiring some length after the prefix keeps words like "sk-learn" out.
            let tail = token.dropFirst(keyPrefix.count)
            guard tail.count >= 16,
                  tail.allSatisfy({ $0.isASCIIAlphanumeric || $0 == "-" || $0 == "_" }) else { continue }
            // "sk-" also starts ordinary slugs such as "sk-hynix-quarterly-report-2026": a dashed
            // tail counts only when it has the mixed case and digits of a generated key.
            if keyPrefix == "sk-", tail.contains("-"), !isMixedWithDigits(tail) { continue }
            return true
        }
        if token.hasPrefix("AIza") && token.count == 39 { return true }
        if token.hasPrefix("AKIA") && token.count == 20
            && token.dropFirst(4).allSatisfy({ $0.isASCIIDigit || ($0.isASCII && $0.isUppercase) }) {
            return true
        }
        // A JSON Web Token: three base64url parts, the header starting with `{"`.
        let parts = token.split(separator: ".", omittingEmptySubsequences: false)
        return parts.count == 3 && parts[0].hasPrefix("eyJ")
            && parts.allSatisfy { part in
                !part.isEmpty && part.allSatisfy { $0.isASCIIAlphanumeric || $0 == "-" || $0 == "_" }
            }
    }

    /// A long random-looking token: mixed case and several digits, no path, URL, domain or base64
    /// padding punctuation, and not so long that it is more likely encoded data than a key.
    /// Lowercase hex, such as git hashes and UUIDs, and identifiers like "fetchUserAccounts2" do not count.
    private static func isRandomToken(_ token: String) -> Bool {
        guard (32...100).contains(token.count), !token.contains(where: { "/:.+=".contains($0) }) else { return false }
        return isMixedWithDigits(token) && token.filter(\.isASCIIDigit).count >= 3
    }

    private static func isMixedWithDigits<S: StringProtocol>(_ text: S) -> Bool {
        text.contains(where: \.isUppercase) && text.contains(where: \.isLowercase) && text.contains(where: \.isASCIIDigit)
    }
}

private extension Character {
    var isASCIIDigit: Bool { isASCII && isNumber }
    var isASCIIAlphanumeric: Bool { isASCII && (isLetter || isNumber) }
}
