import UIKit
import AppConnect

// AppConnect requires the app to run under its UIApplication subclass. The SwiftUI `@main`
// lifecycle can't set a principal class, so we use an explicit UIApplicationMain here.
UIApplicationMain(
    CommandLine.argc,
    CommandLine.unsafeArgv,
    ACUIApplicationClassName,                       // -> "AppConnectUIApplication"
    NSStringFromClass(AppDelegate.self)
)
