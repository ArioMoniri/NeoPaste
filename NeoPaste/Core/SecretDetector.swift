//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import Foundation

/// Recognises copied text that is most likely a secret: a one-time code, a card number, an API key or token,
/// or a private key. Used by "Skip codes, keys and card numbers" to keep such copies out of Recent Copies
/// and Batch Mode. Everything is checked on this Mac; nothing is sent anywhere.
///
/// Only text that is nothing but the code or key counts, so a sentence that mentions a number stays.
enum SecretDetector {
    static func isLikelySecret(_ raw: String) -> Bool {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.count <= 16_384 else { return false }
        if isPrivateKey(text) { return true }
        // A code or a key is copied on its own: one line, no longer than a long token.
        guard text.count <= 4096, !text.contains(where: \.isNewline) else { return false }
        return isOneTimeCode(text) || isCardNumber(text) || hasKeyPrefix(text) || isRandomToken(text)
    }

    /// A PEM block such as "-----BEGIN OPENSSH PRIVATE KEY-----".
    static func isPrivateKey(_ text: String) -> Bool {
        text.hasPrefix("-----BEGIN ") && text.contains("PRIVATE KEY-----")
    }

    /// 6 to 8 digits, as sent by text message or shown by an authenticator app.
    /// One space or hyphen in between is allowed ("123 456", "123-456").
    /// Shorter numbers are left alone: they are far more often a year, a PIN-sized amount or a quantity.
    static func isOneTimeCode(_ text: String) -> Bool {
        let groups = text.split(omittingEmptySubsequences: false, whereSeparator: { $0 == " " || $0 == "-" })
        guard groups.count <= 2, groups.allSatisfy({ !$0.isEmpty && $0.allSatisfy(isDigit) }) else { return false }
        return (6...8).contains(groups.reduce(0) { $0 + $1.count })
    }

    /// 13 to 19 digits, optionally grouped with spaces or hyphens, that pass the Luhn check cards use.
    static func isCardNumber(_ text: String) -> Bool {
        guard text.allSatisfy({ isDigit($0) || $0 == " " || $0 == "-" }) else { return false }
        let digits = text.compactMap(\.wholeNumberValue)
        guard (13...19).contains(digits.count), digits.first != 0 else { return false }
        return luhnValid(digits)
    }

    static func luhnValid(_ digits: [Int]) -> Bool {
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

    /// Prefixes that well-known services put in front of their secret keys and tokens.
    private static let keyPrefixes = [
        "sk-", "sk_live_", "sk_test_", "rk_live_", "rk_test_",        // OpenAI, Anthropic, Stripe
        "ghp_", "gho_", "ghu_", "ghs_", "ghr_", "github_pat_",       // GitHub
        "glpat-", "xoxb-", "xoxp-", "xoxa-", "xoxs-", "xapp-",        // GitLab, Slack
        "AIza", "ya29.", "SG.", "npm_", "pypi-", "hf_", "shpat_", "dop_v1_"
    ]

    /// A token that starts with a known key prefix, such as `sk-…`, `ghp_…` or `xoxb-…`, or an AWS access key ID.
    static func hasKeyPrefix(_ text: String) -> Bool {
        guard text.allSatisfy(isTokenCharacter) else { return false }
        // AWS access key IDs: AKIA or ASIA and 16 more capital letters or digits.
        if text.count == 20, text.hasPrefix("AKIA") || text.hasPrefix("ASIA"),
           text.allSatisfy({ isDigit($0) || ($0.isASCII && $0.isUppercase) }) {
            return true
        }
        // Long enough to be a key, and with a digit, so that a word like "sk-learn-tutorial" stays.
        guard text.count >= 20, text.contains(where: isDigit) else { return false }
        return keyPrefixes.contains(where: text.hasPrefix)
    }

    /// A long random-looking token: base64 or base62 with capitals, small letters and digits mixed through it.
    /// Names, paths and identifiers switch between those only at word boundaries, so they stay.
    /// Hexadecimal hashes and UUIDs have no capitals and stay too.
    static func isRandomToken(_ text: String) -> Bool {
        guard text.count >= 32, text.allSatisfy(isTokenCharacter) else { return false }
        let classes: [Int] = text.compactMap { character in
            guard character.isASCII else { return nil }
            if character.isUppercase { return 0 }
            if character.isLowercase { return 1 }
            if character.isNumber { return 2 }
            return nil
        }
        guard Set(classes).count == 3, classes.count >= 24 else { return false }
        let switches = zip(classes, classes.dropFirst()).filter { pair in pair.0 != pair.1 }.count
        return Double(switches) / Double(classes.count - 1) >= 0.45
    }

    private static func isDigit(_ character: Character) -> Bool {
        character.isASCII && character.isNumber
    }

    /// Letters, digits and the punctuation keys and base64 use. No spaces, colons or other text.
    private static func isTokenCharacter(_ character: Character) -> Bool {
        guard character.isASCII else { return false }
        return character.isLetter || character.isNumber || "-_.+/=".contains(character)
    }
}
