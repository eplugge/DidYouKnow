import SwiftUI

/// Launch/welcome screen shown before the feed: app icon + wordmark on top, greeting below,
/// over the app's accent gradient (reuses `BackgroundView`).
struct WelcomeView: View {
    /// Resolved managed name, or `nil` for the generic greeting.
    let name: String?

    /// App default accent (the "Space" category color), so the welcome matches the feed's palette.
    private let accent = Color(hex: 0x6D5EFC)

    var body: some View {
        ZStack {
            BackgroundView(accent: accent)

            VStack(spacing: 20) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 64, weight: .semibold))
                    .foregroundStyle(accent)
                    .shadow(color: accent.opacity(0.4), radius: 16, y: 8)

                Text("Did You Know")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.secondary)

                Text(greeting)
                    .font(.system(size: 30, weight: .heavy))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.primary)
                    .padding(.top, 8)
                    .id(greeting) // re-triggers the transition when the name resolves
                    .transition(.opacity)
            }
            .padding(.horizontal, 32)
            .animation(.easeInOut(duration: 0.35), value: greeting)
        }
    }

    private var greeting: String {
        if let name, !name.isEmpty { return "Welcome back,\n\(name)" }
        return "Welcome back!"
    }
}

#Preview("Named") { WelcomeView(name: "Eelco") }
#Preview("Generic") { WelcomeView(name: nil) }
