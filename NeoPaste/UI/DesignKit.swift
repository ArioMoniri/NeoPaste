//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import SwiftUI

/// Shared look and motion. Everything here degrades gracefully: Liquid Glass on macOS 26,
/// system materials on macOS 13–15. Views should use these helpers instead of calling
/// newer APIs directly, so the app keeps building for macOS 13.
enum Radius {
    static let control: CGFloat = 9
    static let card: CGFloat = 14
    static let panel: CGFloat = 22
}

enum Motion {
    /// Small state changes: hover, selection, a label swapping.
    static let quick = Animation.easeOut(duration: 0.18)
    /// Content moving between places: tabs, steps, rows appearing.
    static let standard = Animation.spring(response: 0.36, dampingFraction: 0.86)
    /// Large surfaces arriving or leaving: HUD, windows' main content.
    static let gentle = Animation.spring(response: 0.5, dampingFraction: 0.9)

    /// With Reduce Motion on, movement becomes a short cross-fade.
    static func resolve(_ animation: Animation, reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeInOut(duration: 0.15) : animation
    }
}

extension Shape where Self == RoundedRectangle {
    /// The continuous-corner rounded rectangle Apple uses everywhere.
    static func squircle(_ radius: CGFloat = Radius.card) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
    }
}

extension View {
    /// A floating surface: Liquid Glass where the system has it, a material with a hairline otherwise.
    @ViewBuilder
    func glassSurface(cornerRadius: CGFloat = Radius.card, interactive: Bool = false) -> some View {
        if #available(macOS 26.0, *) {
            glassEffect(interactive ? .regular.interactive() : .regular, in: .squircle(cornerRadius))
        } else {
            background(.regularMaterial, in: .squircle(cornerRadius))
                .overlay(RoundedRectangle.squircle(cornerRadius).strokeBorder(.primary.opacity(0.08)))
        }
    }

    /// A quiet grouped card inside a window (not floating, so no glass).
    func card(padding: CGFloat = 14) -> some View {
        self.padding(padding)
            .background(.quaternary.opacity(0.5), in: .squircle(Radius.card))
    }

    /// No focus ring on a control whose selection or hover state already shows where it is
    /// (macOS 14+; macOS 13 keeps the ring).
    @ViewBuilder
    func noFocusRing() -> some View {
        if #available(macOS 14.0, *) {
            focusEffectDisabled()
        } else {
            self
        }
    }

    /// `onChange` that works on macOS 13 and avoids the deprecated form on 14+.
    @ViewBuilder
    func onChangeCompat<Value: Equatable>(of value: Value, _ action: @escaping (Value) -> Void) -> some View {
        if #available(macOS 14.0, *) {
            onChange(of: value) { _, new in action(new) }
        } else {
            onChange(of: value, perform: action)
        }
    }

    /// SF Symbol swaps animate with the replace effect on macOS 14+, and cross-fade before that.
    @ViewBuilder
    func symbolSwapTransition() -> some View {
        if #available(macOS 14.0, *) {
            contentTransition(.symbolEffect(.replace))
        } else {
            contentTransition(.opacity)
        }
    }

    /// A single bounce of a symbol when `value` changes (macOS 14+; no-op earlier).
    @ViewBuilder
    func symbolBounce<Value: Equatable>(on value: Value) -> some View {
        if #available(macOS 14.0, *) {
            symbolEffect(.bounce, value: value)
        } else {
            self
        }
    }
}
