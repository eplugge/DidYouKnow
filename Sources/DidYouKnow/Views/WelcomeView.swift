import SwiftUI

/// Launch/welcome screen shown before the feed: app icon + wordmark on top, greeting below,
/// over the app's accent gradient (reuses `BackgroundView`).
struct WelcomeView: View {
    /// Resolved managed name, or `nil` for the generic greeting.
    let name: String?

    /// Whether to reveal the greeting yet. Stays `false` while AppConnect is still
    /// initializing (including the Mobile@Work auth flip), so the real name is never
    /// preceded by a generic "Welcome back!" flash. Until then we show branding + a spinner.
    let showGreeting: Bool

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

                if showGreeting {
                    Text(greeting)
                        .font(.system(size: 30, weight: .heavy))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.primary)
                        .padding(.top, 8)
                        .id(greeting)
                        .transition(.opacity)
                } else {
                    ProgressView()
                        .controlSize(.large)
                        .tint(accent)
                        .padding(.top, 12)
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, 32)
            .animation(.easeInOut(duration: 0.35), value: showGreeting)
            .animation(.easeInOut(duration: 0.35), value: greeting)
        }
    }

    private var greeting: String {
        if let name, !name.isEmpty { return "Welcome back,\n\(name)" }
        return "Welcome back!"
    }
}

#Preview("Resolving") { WelcomeView(name: nil, showGreeting: false) }
#Preview("Named") { WelcomeView(name: "Eelco", showGreeting: true) }
#Preview("Generic") { WelcomeView(name: nil, showGreeting: true) }
