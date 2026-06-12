import SwiftUI

/// App root hosted by `AppDelegate`. Shows the welcome screen, waits for the managed name to
/// resolve (or a short timeout), holds briefly, then cross-fades to the existing fact feed.
struct RootView: View {
    @EnvironmentObject private var appConfig: AppConfigModel
    @StateObject private var store = FactStore()

    @State private var phase: Phase = .welcome
    @State private var showGreeting = false

    private enum Phase { case welcome, feed }

    /// Max time to wait for AppConnect to become ready before revealing the greeting anyway.
    /// Generous because, on a managed device, `appConnectIsReady` only fires after the
    /// Mobile@Work auth flip (the app is backgrounded during it).
    private let resolveTimeout: TimeInterval = 8
    /// How long to hold the resolved greeting before advancing.
    private let holdDuration: TimeInterval = 1.5

    var body: some View {
        ZStack {
            switch phase {
            case .welcome:
                WelcomeView(name: appConfig.welcomeName, showGreeting: showGreeting)
                    .transition(.opacity)
                    .task { await runWelcomeThenAdvance() }
            case .feed:
                FeedView()
                    .environmentObject(store)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.5), value: phase)
    }

    @MainActor
    private func runWelcomeThenAdvance() async {
        // Wait until AppConnect resolves the name (it fires appConnectIsReady after the
        // Mobile@Work auth flip), or give up after the timeout. We keep the greeting hidden
        // until now so the user never sees a generic "Welcome back!" before the real name.
        let deadline = Date().addingTimeInterval(resolveTimeout)
        while !appConfig.isResolved && Date() < deadline {
            try? await Task.sleep(nanoseconds: 100_000_000) // 0.1s poll
        }
        showGreeting = true                                  // named if resolved, generic otherwise
        try? await Task.sleep(nanoseconds: UInt64(holdDuration * 1_000_000_000))
        phase = .feed
    }
}
