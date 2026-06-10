import UIKit
import AppConnect

/// Bridges AppConnect SDK delegate callbacks into `AppConfigModel`. Retained by
/// `AppDelegate` because the SDK holds its delegate weakly.
final class AppConnectManager: NSObject, AppConnectDelegate {
    private let model: AppConfigModel

    init(model: AppConfigModel) {
        self.model = model
        super.init()
    }

    /// Initialise and start the SDK. Call once from `didFinishLaunchingWithOptions`.
    /// AppConnect runs dual-mode, so this is safe (and inert) when unmanaged.
    func start(launchOptions: [UIApplication.LaunchOptionsKey: Any]?) {
        AppConnect.initWith(self)
        AppConnect.sharedInstance()?.start(launchOptions: launchOptions)
    }

    // MARK: - AppConnectDelegate (required)

    func appConnectIsReady(_ appConnect: AppConnect) {
        // `config` is only valid once ready; reading earlier throws ACPropertyAccessException.
        model.update(from: appConnect.config)
    }

    func appConnect(_ appConnect: AppConnect,
                    authStateChangedTo newAuthState: ACAuthState,
                    withMessage message: String?) {
        // Demo is config-read only; acknowledge so the auth policy isn't left unsupported.
        appConnect.authStateApplied(.applied, message: "")
    }

    // MARK: - AppConnectDelegate (optional)

    func appConnect(_ appConnect: AppConnect, configChangedTo newConfig: [AnyHashable: Any]) {
        model.update(from: newConfig)
        appConnect.configApplied(.applied, message: "")
    }
}
