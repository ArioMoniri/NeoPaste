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
    /// A floating surface: Liquid Glass where the system has it, a material with a hairline otherwise,
    /// and a solid background with Reduce Transparency on.
    func glassSurface(cornerRadius: CGFloat = Radius.card, interactive: Bool = false) -> some View {
        modifier(GlassSurface(cornerRadius: cornerRadius, interactive: interactive))
    }

    /// A quiet grouped card inside a window (not floating, so no glass).
    func card(padding: CGFloat = 14) -> some View {
        modifier(Card(padding: padding))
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

private struct GlassSurface: ViewModifier {
    let cornerRadius: CGFloat
    let interactive: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        surface(content)
            .overlay {
                if let opacity = outlineOpacity {
                    RoundedRectangle.squircle(cornerRadius).strokeBorder(.primary.opacity(opacity), lineWidth: 1)
                }
            }
    }

    private var hasLiquidGlass: Bool {
        if #available(macOS 26.0, *) { return true }
        return false
    }

    /// A single outline: stronger with Increase Contrast; Liquid Glass otherwise draws its own edge.
    private var outlineOpacity: Double? {
        if contrast == .increased { return 0.35 }
        if hasLiquidGlass { return nil }
        return reduceTransparency ? 0.15 : 0.08
    }

    @ViewBuilder
    private func surface(_ content: Content) -> some View {
        if #available(macOS 26.0, *) {
            // Liquid Glass turns opaque by itself with Reduce Transparency.
            content.glassEffect(interactive ? .regular.interactive() : .regular, in: .squircle(cornerRadius))
        } else if reduceTransparency {
            // A solid colour that still stands apart from the window behind it.
            content.background(Color(nsColor: .controlBackgroundColor), in: .squircle(cornerRadius))
        } else {
            content.background(.regularMaterial, in: .squircle(cornerRadius))
        }
    }
}

private struct Card: ViewModifier {
    let padding: CGFloat
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        content.padding(padding)
            .background(.quaternary.opacity(0.5), in: .squircle(Radius.card))
            .overlay(RoundedRectangle.squircle(Radius.card)
                .strokeBorder(.primary.opacity(contrast == .increased ? 0.35 : 0.07)))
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
    let isPresented: Bool
    let dismiss: () -> Void
    @ViewBuilder let content: () -> Content
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                // The dimming fades on its own, so it never scales with the card.
                if isPresented {
                    Rectangle()
                        .fill(.black.opacity(colorScheme == .dark ? 0.45 : 0.25))
                        .contentShape(Rectangle())
                        .onTapGesture(perform: dismiss)
                        .accessibilityHidden(true)
                        .transition(.opacity)
                }
                if isPresented {
                    content()
                        .environment(\.sheetDismiss, dismiss)
                        // Starts below the title bar, so the close, minimise and zoom buttons stay clear.
                        .frame(width: min(640, proxy.size.width - 56), height: max(320, proxy.size.height - 64))
                        .modifier(PopupSurface())
                        .offset(y: 12)
                        .shadow(color: .black.opacity(0.35), radius: 30, y: 14)
                        .accessibilityAddTraits(.isModal)
                        .transition(cardTransition)
                    Button("Close", action: dismiss)
                        .keyboardShortcut(.cancelAction)
                        .opacity(0)
                        .frame(width: 0, height: 0)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        // Arrives with a soft spring, leaves with a short ease so closing feels immediate.
        .animation(isPresented ? Motion.resolve(Motion.standard, reduceMotion: reduceMotion)
                               : Motion.resolve(.easeOut(duration: 0.16), reduceMotion: reduceMotion),
                   value: isPresented)
    }

    /// Grows in from slightly smaller and lower; shrinks a little less on the way out. The card fades
    /// as one layer, so its text never shows through its background mid-fade.
    private var cardTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .modifier(active: PopupMotion(scale: 0.95, y: 10, opacity: 0),
                                 identity: PopupMotion(scale: 1, y: 0, opacity: 1)),
            removal: .modifier(active: PopupMotion(scale: 0.97, y: 6, opacity: 0),
                               identity: PopupMotion(scale: 1, y: 0, opacity: 1)))
    }
}

private struct PopupMotion: ViewModifier {
    let scale: CGFloat
    let y: CGFloat
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .compositingGroup()
            .scaleEffect(scale)
            .offset(y: y)
            .opacity(opacity)
    }
}

/// The pop-up card's background and edge: a material over a tint of the window colour, solid with
/// Reduce Transparency, and a single stronger outline with Increase Contrast.
private struct PopupSurface: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        fill(content)
            .clipShape(.squircle(Radius.panel))
            .overlay(outline)
    }

    @ViewBuilder
    private func fill(_ content: Content) -> some View {
        if reduceTransparency {
            content.background(Color(nsColor: .windowBackgroundColor))
        } else {
            content
                .background(.regularMaterial)
                .background(Color(nsColor: .windowBackgroundColor).opacity(0.6))
        }
    }

    @ViewBuilder
    private var outline: some View {
        if contrast == .increased {
            RoundedRectangle.squircle(Radius.panel).strokeBorder(.primary.opacity(0.35), lineWidth: 1)
        } else {
            RoundedRectangle.squircle(Radius.panel)
                .strokeBorder(LinearGradient(colors: [.white.opacity(colorScheme == .dark ? 0.22 : 0.6),
                                                      .primary.opacity(0.08)],
                                             startPoint: .top, endPoint: .bottom), lineWidth: 1)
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
