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
            .overlay(RoundedRectangle.squircle(Radius.card).strokeBorder(.primary.opacity(0.07)))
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

// MARK: - Pop-up sheet

private struct SheetDismissKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    /// Set while a view is shown as a pop-up card inside a window; calling it closes the card.
    /// `nil` when the view has a window of its own.
    var sheetDismiss: (() -> Void)? {
        get { self[SheetDismissKey.self] }
        set { self[SheetDismissKey.self] = newValue }
    }
}

/// A card that rises over a window's content, which dims behind it, as in System Settings.
/// Esc, the close button or a click outside closes it.
struct PopupSheet<Content: View>: View {
    let dismiss: () -> Void
    @ViewBuilder let content: () -> Content
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Rectangle()
                    .fill(.black.opacity(colorScheme == .dark ? 0.45 : 0.25))
                    .contentShape(Rectangle())
                    .onTapGesture(perform: dismiss)
                    .accessibilityHidden(true)
                content()
                    .environment(\.sheetDismiss, dismiss)
                    .frame(width: min(640, proxy.size.width - 56), height: max(320, proxy.size.height - 56))
                    .background(.regularMaterial)
                    .background(Color(nsColor: .windowBackgroundColor).opacity(0.6))
                    .clipShape(.squircle(Radius.panel))
                    .overlay(
                        RoundedRectangle.squircle(Radius.panel)
                            .strokeBorder(LinearGradient(colors: [.white.opacity(colorScheme == .dark ? 0.22 : 0.6),
                                                                  .primary.opacity(0.08)],
                                                         startPoint: .top, endPoint: .bottom), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.35), radius: 30, y: 14)
                    .accessibilityAddTraits(.isModal)
                Button("Close", action: dismiss)
                    .keyboardShortcut(.cancelAction)
                    .opacity(0)
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// The round close button a pop-up card shows in its corner.
struct SheetCloseButton: View {
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(hovering ? .primary : .secondary)
                .frame(width: 26, height: 26)
                .background(.primary.opacity(hovering ? 0.14 : 0.07), in: Circle())
                .overlay(Circle().strokeBorder(.primary.opacity(0.08)))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(Motion.quick, value: hovering)
        .help(String(localized: "Close"))
        .accessibilityLabel(Text("Close"))
    }
}
