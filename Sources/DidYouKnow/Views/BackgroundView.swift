import SwiftUI

/// Adaptive full-screen backdrop: a soft base color with two accent-tinted radial glows,
/// matching the current fact's category. Crossfades when the accent changes.
struct BackgroundView: View {
    let accent: Color
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let base = scheme == .dark ? Color(hex: 0x0C0D12) : Color(hex: 0xFBFBFD)
        ZStack {
            base
            RadialGradient(
                colors: [accent.opacity(scheme == .dark ? 0.30 : 0.18), .clear],
                center: .init(x: 0.5, y: -0.05),
                startRadius: 0,
                endRadius: 540
            )
            RadialGradient(
                colors: [accent.opacity(scheme == .dark ? 0.12 : 0.07), .clear],
                center: .init(x: 0.5, y: 1.05),
                startRadius: 0,
                endRadius: 430
            )
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.55), value: accent)
    }
}
