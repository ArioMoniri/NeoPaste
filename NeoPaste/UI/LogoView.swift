//
// NeoPaste — Copyright © 2025-2026 Ariorad Moniri
// Licensed under the PolyForm Noncommercial License 1.0.0. See LICENSE.
//

import SwiftUI

/// The NeoPaste mark as shown inside the app: the bare artwork, no plate or outline,
/// resting on a soft halo in its own colours. The halo drifts slowly and brightens,
/// and the mark lifts a little, while the pointer is over it.
struct LogoView: View {
    var size: CGFloat = 84

    @State private var hovering = false
    @State private var drift = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let haloColors: [Color] = [
        Color(red: 0.16, green: 0.78, blue: 0.86),
        Color(red: 0.22, green: 0.86, blue: 0.62),
        Color(red: 0.30, green: 0.80, blue: 0.36),
        Color(red: 0.20, green: 0.52, blue: 0.92),
        Color(red: 0.16, green: 0.78, blue: 0.86),
    ]

    var body: some View {
        ZStack {
            halo
            Image("Logo")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: size, height: size)
                .shadow(color: .black.opacity(hovering ? 0.22 : 0.14), radius: hovering ? 10 : 6, y: hovering ? 7 : 4)
                .scaleEffect(hovering && !reduceMotion ? 1.06 : 1)
                .offset(y: hovering && !reduceMotion ? -2 : 0)
        }
        // Lays out at the mark's size; the halo is allowed to spill past it.
        .frame(width: size, height: size)
        .contentShape(Rectangle())
        .onHover { inside in
            withAnimation(Motion.resolve(Motion.standard, reduceMotion: reduceMotion)) { hovering = inside }
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 14).repeatForever(autoreverses: false)) { drift = true }
        }
        .accessibilityElement()
        .accessibilityLabel("NeoPaste")
        .accessibilityAddTraits(.isImage)
    }

    private var halo: some View {
        Circle()
            .fill(AngularGradient(colors: Self.haloColors, center: .center))
            .frame(width: size * 0.92, height: size * 0.92)
            .rotationEffect(.degrees(drift ? 360 : 0))
            .blur(radius: size * (hovering ? 0.26 : 0.22))
            .opacity(hovering ? 0.75 : 0.42)
            .scaleEffect(hovering ? 1.16 : 1)
            .allowsHitTesting(false)
    }
}
