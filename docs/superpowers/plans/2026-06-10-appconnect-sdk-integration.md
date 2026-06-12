# AppConnect SDK Integration Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Integrate the Ivanti AppConnect 5.6.0.3 iOS SDK into the DidYouKnow app so it reads the EPMM-managed config value `userName` and shows it on a launch/welcome screen before the fact feed.

**Architecture:** Switch the entry point from the SwiftUI `@main` lifecycle to a UIKit `main.swift` that sets AppConnect's `AppConnectUIApplication` as principal class. An `AppDelegate` starts the SDK and hosts the existing SwiftUI views via `UIHostingController`. An `AppConnectManager` (the `AppConnectDelegate`) pushes config into an `AppConfigModel`; a `RootView` shows a `WelcomeView` until the name resolves (or a timeout), then cross-fades to the existing `FeedView`.

**Tech Stack:** Swift 5 / SwiftUI + UIKit, xcodegen (`project.yml`), `AppConnect.xcframework`, xcodebuild + iOS Simulator.

**Testing note (deliberate deviation from strict TDD):** This integration is dominated by Xcode project configuration, a binary SDK whose callbacks only fire under the MobileIron runtime, and UIKit/SwiftUI wiring — none of which is unit-testable without standing up an XCTest target the app doesn't have. The one piece of pure logic (`AppConfigModel.resolveName`) is written as a static, side-effect-free function and is verified via the simulator's `-UserName` debug-override path. The verification gate for each task is **`xcodebuild` success**, and the final gate is **observed behaviour in the simulator** (Task 8). We are not adding an XCTest target for this demo; if you want one for `resolveName`, that's a follow-up.

---

## File structure

- `vendor/AppConnectSDK/AppConnect.xcframework` — vendored binary SDK (gitignored).
- `Sources/DidYouKnow/main.swift` — UIKit entry point (`UIApplicationMain` with principal class).
- `Sources/DidYouKnow/App/AppDelegate.swift` — starts AppConnect, builds the window, hosts `RootView`.
- `Sources/DidYouKnow/AppConnect/AppConfigModel.swift` — `ObservableObject` + pure `resolveName`.
- `Sources/DidYouKnow/AppConnect/AppConnectManager.swift` — `AppConnectDelegate`, bridges SDK → model.
- `Sources/DidYouKnow/Views/WelcomeView.swift` — logo + greeting on the accent gradient.
- `Sources/DidYouKnow/Views/RootView.swift` — welcome→feed phase machine, owns `FactStore`.
- `Sources/DidYouKnow/DidYouKnowApp.swift` — **deleted** (replaced by `main.swift` + `AppDelegate`).
- `project.yml` — framework dependency, `-ObjC`, custom Info.plist.
- `.gitignore` — add `vendor/`.

Unchanged and reused as-is: `FeedView`, `FactCardView`, `BackgroundView`, `FactStore`, `PreferenceModel`, `CategoryStyle`, `Color+Hex`, `Bundle+Decode`, `Persistence`, `Fact`.

---

## Task 1: Vendor the AppConnect xcframework

**Files:**
- Create: `vendor/AppConnectSDK/AppConnect.xcframework/` (extracted from the SDK zip)
- Modify: `.gitignore`

- [ ] **Step 1: Extract the xcframework into vendor/**

Run:
```bash
cd /Users/eelco/dev/support.mobileiron.ios.dyk
mkdir -p vendor/AppConnectSDK
unzip -q -o mockup/resource/AppConnectiOSSDK_V5_6_0_3.zip \
  "AppConnect.xcframework/*" -d vendor/AppConnectSDK
```

- [ ] **Step 2: Verify the framework layout**

Run:
```bash
ls vendor/AppConnectSDK/AppConnect.xcframework
```
Expected: `Info.plist  ios-arm64  ios-arm64_x86_64-simulator`

- [ ] **Step 3: Gitignore the vendored SDK**

Append to `.gitignore`:
```
# Vendored binary SDKs (download separately)
vendor/
```

- [ ] **Step 4: Commit**

```bash
git add .gitignore
git commit -m "build: gitignore vendored AppConnect SDK"
```
(The `vendor/` tree itself is intentionally not committed.)

---

## Task 2: Wire the SDK into the Xcode project

**Files:**
- Modify: `project.yml`

- [ ] **Step 1: Replace the `targets:` block in `project.yml`**

Replace the entire existing `targets:` section with:

```yaml
targets:
  DidYouKnow:
    type: application
    platform: iOS
    sources:
      - path: Sources/DidYouKnow
    dependencies:
      - framework: vendor/AppConnectSDK/AppConnect.xcframework
        embed: true
        codeSign: true
    info:
      path: Sources/DidYouKnow/Info.plist
      properties:
        CFBundleDisplayName: Did You Know
        LSApplicationCategoryType: "public.app-category.education"
        UILaunchScreen: {}
        UISupportedInterfaceOrientations:
          - UIInterfaceOrientationPortrait
        UIUserInterfaceStyle: Automatic
        CFBundleURLTypes:
          - CFBundleURLName: $(PRODUCT_BUNDLE_IDENTIFIER)
            CFBundleURLSchemes:
              - ac$(PRODUCT_BUNDLE_IDENTIFIER)
        LSApplicationQueriesSchemes:
          - appconnect
          - alt-appconnect
        MI_AC_PROVIDE_SCREEN_BLUR: true
        NSFaceIDUsageDescription: AppConnect
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: support.mobileiron.ios.dyk
        TARGETED_DEVICE_FAMILY: "1"
        ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon
        OTHER_LDFLAGS: -ObjC
        ENABLE_BITCODE: NO
```

This removes `GENERATE_INFOPLIST_FILE` and all `INFOPLIST_KEY_*` settings (they conflict with a custom `INFOPLIST_FILE`), adds the embedded+signed framework, `-ObjC`, and the AppConnect Info.plist keys. No `UIApplicationSceneManifest` and no `NSPrincipalClass` (principal class is set by `UIApplicationMain` in Task 5).

- [ ] **Step 2: Regenerate the Xcode project**

Run:
```bash
xcodegen generate
```
Expected: `Created project at .../DidYouKnow.xcodeproj` with no errors. A `Sources/DidYouKnow/Info.plist` is generated.

- [ ] **Step 3: Confirm the scheme name**

Run:
```bash
xcodebuild -project DidYouKnow.xcodeproj -list
```
Expected: a scheme named `DidYouKnow` under "Schemes". Use that name in build commands below.

- [ ] **Step 4: Build to confirm the framework links (app still on SwiftUI `@main` at this point)**

Run:
```bash
xcodebuild -project DidYouKnow.xcodeproj -scheme DidYouKnow \
  -destination 'generic/platform=iOS Simulator' build
```
Expected: `** BUILD SUCCEEDED **`. (The app still uses the old `@main`; we only added the linked framework and plist keys.)

- [ ] **Step 5: Commit**

```bash
git add project.yml Sources/DidYouKnow/Info.plist DidYouKnow.xcodeproj
git commit -m "build: link AppConnect.xcframework and add AppConnect Info.plist keys"
```

---

## Task 3: AppConfigModel (config state + pure name resolution)

**Files:**
- Create: `Sources/DidYouKnow/AppConnect/AppConfigModel.swift`

- [ ] **Step 1: Create `AppConfigModel.swift`**

```swift
import Foundation
import Combine

/// Holds the managed app-configuration value(s) the UI cares about. Updated by
/// `AppConnectManager` from the AppConnect SDK, or by a local debug override.
final class AppConfigModel: ObservableObject {
    /// AppConnect/EPMM config key holding the user's name. The EPMM admin sets this key's
    /// value to the substitution variable `$FIRST_NAME$`; EPMM resolves it per user.
    static let userNameKey = "userName"

    /// Resolved display name, or `nil` when no managed name is available (generic greeting).
    @Published var welcomeName: String?

    /// True once AppConnect is ready (or a debug override resolved a value). The welcome
    /// screen waits on this before deciding what greeting to show.
    @Published var isResolved = false

    /// Picks the welcome name, preferring a debug override, then the config dictionary.
    /// Returns `nil` for a missing or blank value so the UI falls back to the generic greeting.
    static func resolveName(config: [AnyHashable: Any], override: String?) -> String? {
        if let override, !override.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return override.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard let raw = config[userNameKey] as? String else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Debug override from UserDefaults / the `-UserName <value>` launch argument
    /// (launch args land in `UserDefaults.standard` via the NSArgumentDomain).
    static var debugOverride: String? {
        UserDefaults.standard.string(forKey: "UserName")
    }

    /// Apply the debug override immediately, if present (no SDK / `isReady` gate needed).
    func applyDebugOverrideIfPresent() {
        if let name = AppConfigModel.resolveName(config: [:], override: AppConfigModel.debugOverride) {
            welcomeName = name
            isResolved = true
        }
    }

    /// Update from a fresh AppConnect config dictionary (debug override still wins if set).
    func update(from config: [AnyHashable: Any]) {
        welcomeName = AppConfigModel.resolveName(config: config, override: AppConfigModel.debugOverride)
        isResolved = true
    }
}
```

- [ ] **Step 2: Regenerate and build**

Run:
```bash
xcodegen generate && xcodebuild -project DidYouKnow.xcodeproj -scheme DidYouKnow \
  -destination 'generic/platform=iOS Simulator' build
```
Expected: `** BUILD SUCCEEDED **`.

- [ ] **Step 3: Commit**

```bash
git add Sources/DidYouKnow/AppConnect/AppConfigModel.swift DidYouKnow.xcodeproj
git commit -m "feat: add AppConfigModel with pure name resolution"
```

---

## Task 4: AppConnectManager (the SDK delegate)

**Files:**
- Create: `Sources/DidYouKnow/AppConnect/AppConnectManager.swift`

- [ ] **Step 1: Create `AppConnectManager.swift`**

```swift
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
        AppConnect.initWithDelegate(self)
        AppConnect.sharedInstance()?.start(withLaunchOptions: launchOptions)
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
```

Note on the init call: the ObjC class method `+initWithDelegate:` imports into Swift as `AppConnect.initWithDelegate(_:)`. If the compiler instead surfaces it as `AppConnect.init(withDelegate:)`, use that spelling — the build error will say which.

- [ ] **Step 2: Regenerate and build**

Run:
```bash
xcodegen generate && xcodebuild -project DidYouKnow.xcodeproj -scheme DidYouKnow \
  -destination 'generic/platform=iOS Simulator' build
```
Expected: `** BUILD SUCCEEDED **`. (Confirms `import AppConnect` and the delegate signatures resolve against the real module.)

- [ ] **Step 3: Commit**

```bash
git add Sources/DidYouKnow/AppConnect/AppConnectManager.swift DidYouKnow.xcodeproj
git commit -m "feat: add AppConnectManager bridging the SDK delegate to AppConfigModel"
```

---

## Task 5: Entry point — main.swift + AppDelegate, delete DidYouKnowApp

**Files:**
- Create: `Sources/DidYouKnow/main.swift`
- Create: `Sources/DidYouKnow/App/AppDelegate.swift`
- Delete: `Sources/DidYouKnow/DidYouKnowApp.swift`

- [ ] **Step 1: Create `App/AppDelegate.swift`**

```swift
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
```

- [ ] **Step 2: Create `main.swift`**

```swift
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
```

- [ ] **Step 3: Delete the old SwiftUI entry point**

Run:
```bash
git rm Sources/DidYouKnow/DidYouKnowApp.swift
```
(There must be exactly one entry point. `main.swift` is special-cased as the executable's top-level entry, so it coexists with — and replaces — `@main`. Leaving `DidYouKnowApp.swift` in place would cause a duplicate-entry-point error.)

- [ ] **Step 4: Regenerate (build is only fully green after Task 7 adds RootView)**

Run:
```bash
xcodegen generate
```
Expected: success. A `build` now would fail with "cannot find 'RootView' in scope" — that's expected; `RootView` is created in Task 7. Do not build yet.

- [ ] **Step 5: Commit**

```bash
git add Sources/DidYouKnow/main.swift Sources/DidYouKnow/App/AppDelegate.swift DidYouKnow.xcodeproj
git rm --cached Sources/DidYouKnow/DidYouKnowApp.swift 2>/dev/null; true
git commit -m "feat: switch to UIKit entry point under AppConnectUIApplication"
```

---

## Task 6: WelcomeView

**Files:**
- Create: `Sources/DidYouKnow/Views/WelcomeView.swift`

- [ ] **Step 1: Create `WelcomeView.swift`**

```swift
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
```

- [ ] **Step 2: Regenerate (full build still pending RootView in Task 7)**

Run:
```bash
xcodegen generate
```
Expected: success. (`WelcomeView` compiles, but the target still can't link without `RootView`; defer the build to Task 7.)

- [ ] **Step 3: Commit**

```bash
git add Sources/DidYouKnow/Views/WelcomeView.swift DidYouKnow.xcodeproj
git commit -m "feat: add WelcomeView launch screen"
```

---

## Task 7: RootView (welcome → feed phase machine)

**Files:**
- Create: `Sources/DidYouKnow/Views/RootView.swift`

- [ ] **Step 1: Create `RootView.swift`**

```swift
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
```

- [ ] **Step 2: Regenerate and build (now fully green)**

Run:
```bash
xcodegen generate && xcodebuild -project DidYouKnow.xcodeproj -scheme DidYouKnow \
  -destination 'generic/platform=iOS Simulator' build
```
Expected: `** BUILD SUCCEEDED **`. (The entry-point swap from Task 5 is now complete and the whole app compiles + links.)

- [ ] **Step 3: Commit**

```bash
git add Sources/DidYouKnow/Views/RootView.swift DidYouKnow.xcodeproj
git commit -m "feat: add RootView welcome-to-feed phase machine"
```

---

## Task 8: Run in the simulator and verify behaviour

**Files:** none (verification only)

- [ ] **Step 1: Pick an available simulator and boot it**

Run:
```bash
xcrun simctl list devices available | grep -i iphone | head
```
Pick a device name (e.g. `iPhone 16`). Then:
```bash
xcrun simctl boot "iPhone 16" 2>/dev/null; open -a Simulator
```

- [ ] **Step 2: Build for that simulator and install**

Run:
```bash
xcodebuild -project DidYouKnow.xcodeproj -scheme DidYouKnow \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -derivedDataPath build/dd build
APP=$(find build/dd/Build/Products -name 'DidYouKnow.app' -maxdepth 3 | head -1)
xcrun simctl install booted "$APP"
```
Expected: `** BUILD SUCCEEDED **` and a silent install.

- [ ] **Step 3: Verify the generic path (no managed name)**

Run:
```bash
xcrun simctl launch booted support.mobileiron.ios.dyk
```
Expected: the app launches (under `AppConnectUIApplication`, no principal-class crash), the welcome screen shows **"Welcome back!"**, and within ~2.5–4s it cross-fades to the fact feed. The existing swipe gestures still work.

- [ ] **Step 4: Verify the named path (debug override)**

Run:
```bash
xcrun simctl terminate booted support.mobileiron.ios.dyk 2>/dev/null; true
xcrun simctl launch booted support.mobileiron.ios.dyk -UserName Eelco
```
Expected: the welcome screen shows **"Welcome back, Eelco"** (resolves immediately via the override, minimal wait), holds ~1.5s, then cross-fades to the feed.

- [ ] **Step 5: Capture a screenshot for the record**

Run:
```bash
xcrun simctl io booted screenshot build/welcome-verify.png
```
Expected: a PNG showing the welcome screen. Review it to confirm the layout matches the intended logo-over-greeting design.

- [ ] **Step 6: Final commit (if any uncommitted project changes remain)**

```bash
git add -A
git commit -m "chore: AppConnect integration verified in simulator" || echo "nothing to commit"
```

---

## Done criteria

- App builds and links against `AppConnect.xcframework` and launches under `AppConnectUIApplication` without crashing.
- Welcome screen shows the generic greeting unmanaged, and the per-name greeting via the `-UserName` override.
- Cross-fade to the existing `FeedView` works; the feed is otherwise unchanged.
- Real per-user substitution-variable → `userName` push is verified separately by the user on an EPMM-enrolled device (out of scope here).
