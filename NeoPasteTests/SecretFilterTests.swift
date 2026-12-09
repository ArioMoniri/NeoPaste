//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import AppKit
import Testing
@testable import NeoPaste

struct SecretFilterTests {
    @Test func spotsOneTimeCodesFromMessagesAndMail() {
        let messages = "com.apple.MobileSMS"
        #expect(SecretFilter.looksSecret("123456", sourceApp: messages))
        #expect(SecretFilter.looksSecret("  12345678\n", sourceApp: "com.apple.mail"))
        #expect(SecretFilter.looksSecret("123 456", sourceApp: messages))
        #expect(SecretFilter.looksSecret("123-456", sourceApp: "com.apple.Passwords"))
        #expect(!SecretFilter.looksSecret("123456789", sourceApp: messages))
        #expect(!SecretFilter.looksSecret("12 34 56", sourceApp: messages))
        #expect(!SecretFilter.looksSecret("123--456", sourceApp: messages))
        // A phone number split unevenly is not a code, even in Messages.
        #expect(!SecretFilter.looksSecret("555-1234", sourceApp: messages))
    }

    @Test func keepsEverydayNumbers() {
        // Copied anywhere else, short runs of digits are ordinary values.
        for number in ["123456", "123 456", "1234567", "12345678", "555-1234", "20261209", "2026-12",
                       "100 000", "100000", "4111"] {
            #expect(!SecretFilter.looksSecret(number), "\(number)")
            #expect(!SecretFilter.looksSecret(number, sourceApp: "com.apple.Numbers"), "\(number)")
            #expect(!SecretFilter.looksSecret(number, sourceApp: nil), "\(number)")
        }
        // Long numbers that are not cards: EAN-13 / ISBN-13 codes, a 16-digit number that passes
        // the Luhn check but has no card prefix, and a 19-digit tracking number.
        #expect(!SecretFilter.looksSecret("9780306406157"))
        #expect(!SecretFilter.looksSecret("4006381333931"))
        #expect(!SecretFilter.looksSecret("1000000000000008"))
        #expect(!SecretFilter.looksSecret("9400111899223456789"))
        // A 15-digit number that does not start like an American Express card.
        #expect(!SecretFilter.looksSecret("123456789012346"))
    }

    @Test func spotsCardNumbers() {
        #expect(SecretFilter.looksSecret("4111 1111 1111 1111"))           // Visa
        #expect(SecretFilter.looksSecret("4111-1111-1111-1111"))
        #expect(SecretFilter.looksSecret("4111111111111111"))
        #expect(SecretFilter.looksSecret("5555 5555 5555 4444"))           // Mastercard
        #expect(SecretFilter.looksSecret("2223003122003222"))              // Mastercard 2-series
        #expect(SecretFilter.looksSecret("3782 822463 10005"))             // American Express
        #expect(SecretFilter.looksSecret("6011111111111117"))              // Discover
        #expect(!SecretFilter.looksSecret("4111 1111 1111 1112"))
        #expect(!SecretFilter.looksSecret("4111 1111 1111 1111 order"))
        // Right prefix and checksum, wrong length.
        #expect(!SecretFilter.looksSecret("4222222222222"))
    }

    @Test func spotsKnownKeys() {
        let tail = "aB3dE5gH7jK9mN1pQ3sT5vX7"
        #expect(SecretFilter.looksSecret("sk-" + tail))
        #expect(SecretFilter.looksSecret("sk_live_" + tail))
        #expect(SecretFilter.looksSecret("sk_test_" + tail))
        #expect(SecretFilter.looksSecret("rk_live_" + tail))
        #expect(SecretFilter.looksSecret("ghp_" + tail))
        #expect(SecretFilter.looksSecret("gho_" + tail))
        #expect(SecretFilter.looksSecret("ghu_" + tail))
        #expect(SecretFilter.looksSecret("ghs_" + tail))
        #expect(SecretFilter.looksSecret("github_pat_" + tail))
        #expect(SecretFilter.looksSecret("glpat-" + tail))
        #expect(SecretFilter.looksSecret("xoxb-1234-5678-abcdefghijkl"))
        #expect(SecretFilter.looksSecret("xoxp-1234-5678-abcdefghijkl"))
        #expect(SecretFilter.looksSecret("xoxa-1234-5678-abcdefghijkl"))
        #expect(SecretFilter.looksSecret("AIza" + String(repeating: "x", count: 35)))
        #expect(!SecretFilter.looksSecret("AIza" + String(repeating: "x", count: 30)))
        #expect(SecretFilter.looksSecret("AKIAIOSFODNN7EXAMPLE"))
        #expect(!SecretFilter.looksSecret("AKIAiosfodnn7example"))
        #expect(SecretFilter.looksSecret("eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.c2lnbmF0dXJl_-"))
        #expect(!SecretFilter.looksSecret("eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0"))
        #expect(!SecretFilter.looksSecret("sk-learn"))
        #expect(!SecretFilter.looksSecret("ghp_" + tail + " is my token"))
        // Dashed keys with the mixed case and digits of a generated key count; plain slugs do not.
        #expect(SecretFilter.looksSecret("sk-proj-" + tail))
        #expect(SecretFilter.looksSecret("sk-ant-api03-" + tail))
        #expect(!SecretFilter.looksSecret("sk-hynix-quarterly-report-2026"))
        #expect(!SecretFilter.looksSecret("sk-telecom-annual-results"))
    }

    @Test func spotsPrivateKeys() {
        #expect(SecretFilter.looksSecret("-----BEGIN RSA PRIVATE KEY-----\nMIIEowIBAAKCAQEA\n-----END RSA PRIVATE KEY-----"))
        #expect(SecretFilter.looksSecret("-----BEGIN OPENSSH PRIVATE KEY-----\nb3BlbnNzaC1rZXk=\n-----END OPENSSH PRIVATE KEY-----"))
        #expect(!SecretFilter.looksSecret("-----BEGIN PUBLIC KEY-----\nMIIBIjANBgkq\n-----END PUBLIC KEY-----"))
        // A document that quotes a key is a document, not a key.
        #expect(!SecretFilter.looksSecret("""
            # Setting up SSH
            Paste your key so it looks like this:
            -----BEGIN OPENSSH PRIVATE KEY-----
            b3BlbnNzaC1rZXk=
            -----END OPENSSH PRIVATE KEY-----
            Then run ssh-add.
            """))
    }

    @Test func spotsRandomTokens() {
        #expect(SecretFilter.looksSecret("Q9x2Lm7Pz4Rt8Wv1Ks6Nb3Hd5Fg0Jy2Ac"))
        #expect(SecretFilter.looksSecret("q9x2-Lm7Pz4_Rt8Wv1Ks6Nb3Hd5Fg0Jy2Ac"))
        // Too short, or missing a capital letter or a digit.
        #expect(!SecretFilter.looksSecret("Q9x2Lm7Pz4Rt8Wv1"))
        #expect(!SecretFilter.looksSecret("q9x2lm7pz4rt8wv1ks6nb3hd5fg0jy2ac"))
        #expect(!SecretFilter.looksSecret("QxLmPzRtWvKsNbHdFgJyAcQxLmPzRtWv"))
        // Long identifiers with a digit or two, and base64 data, are not keys.
        #expect(!SecretFilter.looksSecret("fetchUserAccountsForOrganization2"))
        #expect(!SecretFilter.looksSecret("SGVsbG8gV29ybGQhIFRoaXMgaXMgYmFzZTY0IGRhdGE="))
        #expect(!SecretFilter.looksSecret(String(repeating: "Q9x2Lm7Pz4", count: 12)))
        // Paths, URLs and domains are not tokens.
        #expect(!SecretFilter.looksSecret("/Users/Q9x2Lm7Pz4Rt8Wv1Ks6Nb3Hd5Fg0Jy2Ac"))
        #expect(!SecretFilter.looksSecret("Q9x2Lm7Pz4Rt8Wv1Ks6Nb3Hd5Fg0Jy2Ac.example"))
    }

    @Test func ignoresOrdinaryText() {
        #expect(!SecretFilter.looksSecret(""))
        #expect(!SecretFilter.looksSecret(" \n\t"))
        #expect(!SecretFilter.looksSecret("Let me know when you are free on Friday."))
        #expect(!SecretFilter.looksSecret("https://example.com/a?b=1&Token=Q9x2Lm7Pz4Rt8Wv1Ks6Nb3Hd5Fg0Jy2Ac"))
        #expect(!SecretFilter.looksSecret("someone@example.com"))
        #expect(!SecretFilter.looksSecret("2026"))
        #expect(!SecretFilter.looksSecret("12345"))
        #expect(!SecretFilter.looksSecret("e83c5163316f89bfbde7d9ab23ca2e25604af290"))
        #expect(!SecretFilter.looksSecret("123e4567-e89b-12d3-a456-426614174000"))
        #expect(!SecretFilter.looksSecret("123E4567-E89B-12D3-A456-426614174000"))
        // Very long copies are not looked at.
        #expect(!SecretFilter.looksSecret(String(repeating: "x", count: SecretFilter.maxLength) + " 4111111111111111"))
    }
}

@MainActor
struct CopyingAppTests {
    @Test func universalClipboardCopiesHaveNoCopyingApp() {
        let remote = NSPasteboard.PasteboardType("com.apple.is-remote-clipboard")
        #expect(ClipboardMonitor.copyingApp(types: [.string], frontApp: "com.bank.app") == "com.bank.app")
        #expect(ClipboardMonitor.copyingApp(types: [.string, remote], frontApp: "com.bank.app") == nil)
        #expect(ClipboardMonitor.copyingApp(types: [.string], frontApp: nil) == nil)
        #expect(ClipboardMonitor.keeps(types: [.string, remote],
                                       frontApp: ClipboardMonitor.copyingApp(types: [.string, remote], frontApp: "com.bank.app"),
                                       excluded: ["com.bank.app"], paused: false))
    }
}
