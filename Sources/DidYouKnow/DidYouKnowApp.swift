import SwiftUI

@main
struct DidYouKnowApp: App {
    @StateObject private var store = FactStore()

    var body: some Scene {
        WindowGroup {
            FeedView()
                .environmentObject(store)
        }
    }
}
