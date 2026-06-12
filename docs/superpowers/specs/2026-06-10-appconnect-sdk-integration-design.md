# AppConnect SDK integration — design spec

> Date: 2026-06-10
> Status: **approved, ready for implementation planning**
> Supersedes the open questions in `docs/appconnect-sdk-foundation.md` §6/§10 and corrects
> several API details against the real 5.6.0 SDK headers (see "Corrections" below).

## 1. Goal

Integrate the **Ivanti AppConnect for iOS SDK (v5.6.0.3)** into the existing **DidYouKnow**
SwiftUI app so it reads **managed app configuration** pushed from **EPMM (MobileIron Core)**, and
surface one config value — the user's name — on a **launch/welcome screen** shown before the fact
feed.

**Demo payload:** the EPMM admin sets config key **`userName`** (exact, case-sensitive) to
the substitution variable `$FIRST_NAME$`. EPMM resolves it per-user at delivery. The app reads the
resolved string from the AppConnect config dictionary and shows **"Welcome back, `<name>`"** on the
welcome screen; with no managed name it shows a generic **"Welcome back!"**.

## 2. SDK packaging (verified)

The SDK ships as `AppConnectiOSSDK_V5_6_0_3.zip` at
`mockup/resource/AppConnectiOSSDK_V5_6_0_3.zip`. Relevant contents:

- **`AppConnect.xcframework`** — modern xcframework with `ios-arm64` (device) and
  `ios-arm64_x86_64-simulator` slices, **full `Headers/`**, and a **Clang/Swift module**
  (`module.modulemap`, `.swiftinterface`, `AppConnect-Swift.h`). Importable from Swift as
  `import AppConnect`.
- `Documentation/AppConnectiOSSDK.pdf` — the developer guide.
- `plugins/cordova/…`, `plugins/NET.MAUI/…`, `SDK_without_UIWebView/…` — not used. There is **no
  native Swift/ObjC sample app**.

There is **no `AppConnectResources.bundle` and no `post_embed_actions.sh`** — those belonged to the
old fat-`framework` distribution. With the xcframework, Xcode selects the correct slice
automatically; none of that lipo/strip tooling is needed.

### Corrections to `docs/appconnect-sdk-foundation.md`

Verified against `AppConnectInterface.h`, `AppConnectUIApplication.h`, `ACTypes.h`:

| Foundation doc said | Actual (5.6.0.3) |
|---|---|
| principal class const `kACUIApplicationClassName` | `ACUIApplicationClassName` (`extern NSString * const`); literal class name is `"AppConnectUIApplication"` |
| ack values `ACPOLICY_APPLIED` / `ACPOLICY_UNSUPPORTED` | enum `ACPolicyState` → `.applied` / `.unsupported` / `.error` (Swift) |
| ack call `configApplied:message:` | confirmed: `-configApplied:message:` (Swift `configApplied(_:message:)`) |
| fat framework + resources bundle + embed script | xcframework only; no bundle, no script |

Required delegate methods are `appConnectIsReady:` and `appConnect:authStateChangedTo:withMessage:`.
`appConnect:configChangedTo:` is **optional** (we implement it). `config` must only be read after
`isReady` — reading earlier throws `ACPropertyAccessException`.

## 3. Architecture

### 3.1 Entry point (Approach A — UIKit `main.swift`)

The SDK requires the app to run under `AppConnectUIApplication` as principal class. We set it via
the explicit `UIApplicationMain` principal-class argument:

- Delete `DidYouKnowApp.swift` (the `@main struct … : App`).
- Add `main.swift`:
  ```swift
  import UIKit
  import AppConnect
  UIApplicationMain(
      CommandLine.argc, CommandLine.unsafeArgv,
      ACUIApplicationClassName,                       // AppConnect's UIApplication subclass
      NSStringFromClass(AppDelegate.self))
  ```
- No UIScene / scene manifest → use the SDK's non-scene `startWithLaunchOptions:`.

Rejected alternative (Approach B): keep the SwiftUI `@main` lifecycle with `NSPrincipalClass` in
Info.plist + `@UIApplicationDelegateAdaptor`. The SwiftUI lifecycle is UIScene-based, forcing the
`sceneWillConnectToSessionWithOptions:` path and unverified interplay with `AppConnectUIApplication`
on an SDK that predates the SwiftUI lifecycle. Higher risk, no benefit for this demo.

All existing SwiftUI views and state (`FactStore`, `FeedView`, `FactCardView`, `BackgroundView`,
etc.) are reused **unchanged**, hosted via `UIHostingController`.

### 3.2 Components

- **`AppDelegate`** — `UIResponder, UIApplicationDelegate`. In
  `application(_:didFinishLaunchingWithOptions:)`: create the model objects, create
  `AppConnectManager`, call `AppConnect.initWithDelegate(manager)` then
  `AppConnect.sharedInstance()?.start(withLaunchOptions:)`, build the `UIWindow` with
  `UIHostingController(rootView: RootView().environmentObject(appConfig))`, make it key and
  visible. Owns `AppConfigModel` and `AppConnectManager` (`FactStore` is owned by `RootView`).

- **`AppConnectManager`** — `NSObject, AppConnectDelegate`. Holds a reference to `AppConfigModel`.
  - `appConnectIsReady(_:)` → read `config["userName"]`, set `appConfig.welcomeName`, mark resolved.
  - `appConnect(_:configChangedTo:)` → update `appConfig.welcomeName`; call
    `appConnect.configApplied(.applied, message: "")`.
  - `appConnect(_:authStateChangedTo:withMessage:)` → call
    `appConnect.authStateApplied(.applied, message: "")` (required; no DLP behaviour needed for the
    demo).

- **`AppConfigModel`** — `ObservableObject`:
  - `@Published var welcomeName: String?` — `nil` ⇒ generic greeting.
  - `@Published var isResolved: Bool` — set true once AppConnect is ready (or a debug override is
    present). The welcome screen waits on this.

- **`WelcomeView`** — app icon/wordmark on top, greeting below, on the accent gradient (reuses
  `BackgroundView`/accent). Shows "Welcome back, `<name>`" when `welcomeName != nil`, else
  "Welcome back!".

- **`RootView`** — owns `FactStore` (`@StateObject`), reads `AppConfigModel` from the environment.
  Phase machine `enum Phase { case welcome, feed }`. A `.task` waits for
  *`isResolved` OR a ~2.5 s timeout*, then holds ~1.5 s, then cross-fades to `FeedView`.

### 3.3 Launch flow

```
launch
  └─ AppDelegate: init+start AppConnect, show RootView(.welcome)
       ├─ debug override present?  → welcomeName set immediately, isResolved = true
       └─ else wait for appConnectIsReady (≤ ~2.5 s timeout) → read "userName"
  RootView .task: await (isResolved || timeout) → hold ~1.5 s → cross-fade → .feed (FeedView)
```

On the simulator with no EPMM/managed config, AppConnect runs unmanaged (dual-mode); `config` is
empty so `welcomeName` stays nil and the generic "Welcome back!" shows. The timeout guarantees the
app always reaches the feed even if readiness never fires (e.g. no MobileIron client installed).

### 3.4 Debug name override

A `UserDefaults` key (and/or `-UserName <value>` launch argument) seeds the greeting on the
simulator without EPMM. When present it sets `welcomeName` and `isResolved` immediately, bypassing
the SDK read (and the `isReady` gate). Used only to demo/verify the UI wiring locally; real devices
get the value from EPMM.

## 4. Build / project changes (xcodegen `project.yml`)

- Copy `AppConnect.xcframework` into `vendor/AppConnectSDK/` and **gitignore** `vendor/`.
- Add target dependency: `framework: vendor/AppConnectSDK/AppConnect.xcframework`, `embed: true`,
  `codeSign: true`.
- `OTHER_LDFLAGS = -ObjC`.
- Replace the generated Info.plist (`GENERATE_INFOPLIST_FILE: YES` + `INFOPLIST_KEY_*`) with a
  custom plist via xcodegen `info.properties`, carrying:
  - `CFBundleURLTypes`: one entry, `CFBundleURLName = $(PRODUCT_BUNDLE_IDENTIFIER)`,
    `CFBundleURLSchemes = ["ac$(PRODUCT_BUNDLE_IDENTIFIER)"]`.
  - `LSApplicationQueriesSchemes = ["appconnect", "alt-appconnect"]`.
  - `MI_AC_PROVIDE_SCREEN_BLUR = YES` (Bool).
  - `NSFaceIDUsageDescription = "AppConnect"`.
  - keep `UILaunchScreen`, portrait-only `UISupportedInterfaceOrientations`, display name, etc.
  - **no** `UIApplicationSceneManifest`, **no** `NSPrincipalClass` (set via `UIApplicationMain`).
- Delete `DidYouKnowApp.swift`; add `main.swift`, `AppDelegate.swift`, `AppConnectManager.swift`,
  `AppConfigModel.swift`, `WelcomeView.swift`, `RootView.swift`.
- Regenerate the project (`xcodegen`).

## 5. Testing / verification

- **Simulator (no EPMM):** build + run; confirm the app launches under `AppConnectUIApplication`
  (no crash from the principal-class swap), the welcome screen renders, the timeout path reaches
  the feed, and the debug override renders "Welcome back, `<name>`". The existing swipe feed still
  works.
- **EPMM (full test, owner: user):** admin sets `userName = <substitution variable>` (see §note on
  supported variables — `$USERID$`/`$EMAIL$`/`$USER_CUSTOM1..4$`), pushes to the enrolled
  device; the app shows the real first name and updates live via `configChangedTo:`.

## 6. Out of scope

DLP policies (pasteboard/open-in/print/secure file IO), tunneling, derived credentials, secure
file storage. We acknowledge auth-state changes minimally (required) but implement no DLP
behaviour — the demo is config-read only.

## 7. Files (anticipated)

- `Sources/DidYouKnow/main.swift` (new)
- `Sources/DidYouKnow/App/AppDelegate.swift` (new)
- `Sources/DidYouKnow/AppConnect/AppConnectManager.swift` (new)
- `Sources/DidYouKnow/AppConnect/AppConfigModel.swift` (new)
- `Sources/DidYouKnow/Views/WelcomeView.swift` (new)
- `Sources/DidYouKnow/Views/RootView.swift` (new)
- `Sources/DidYouKnow/DidYouKnowApp.swift` (deleted)
- `project.yml` (modified)
- `vendor/AppConnectSDK/AppConnect.xcframework` (vendored, gitignored)
- `.gitignore` (add `vendor/`)
