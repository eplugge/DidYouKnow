import SwiftUI

/// App root hosted by `AppDelegate`. Shows the welcome screen, waits for the managed name to
/// resolve (or a short timeout), holds briefly, then cross-fades to the existing fact feed.
struct RootView: View {
    @EnvironmentObject private var appConfig: AppConfigModel
    @StateObject private var store = FactStore()

    @State private var phase: Phase = .welcome

    private enum Phase { case welcome, feed }

    /// Max time to wait for AppConnect to become ready before showing the feed anyway.
    private let resolveTimeout: TimeInterval = 2.5
    /// How long to hold the resolved greeting before advancing.
    private let holdDuration: TimeInterval = 1.5

    var body: some View {
        ZStack {
            switch phase {
            case .welcome:
                WelcomeView(name: appConfig.welcomeName)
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
        let deadline = Date().addingTimeInterval(resolveTimeout)
        while !appConfig.isResolved && Date() < deadline {
            try? await Task.sleep(nanoseconds: 100_000_000) // 0.1s poll
        }
        try? await Task.sleep(nanoseconds: UInt64(holdDuration * 1_000_000_000))
        phase = .feed
    }
}
