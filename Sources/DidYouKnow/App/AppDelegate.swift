import UIKit
import SwiftUI

final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    private let appConfig = AppConfigModel()
    private lazy var appConnectManager = AppConnectManager(model: appConfig)

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // Local demo without EPMM: seed the name from a `-UserName` override if present.
        appConfig.applyDebugOverrideIfPresent()

        // Start managed-config delivery (no-op when unmanaged).
        appConnectManager.start(launchOptions: launchOptions)

        let root = RootView().environmentObject(appConfig)
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = UIHostingController(rootView: root)
        window.makeKeyAndVisible()
        self.window = window
        return true
    }
}
