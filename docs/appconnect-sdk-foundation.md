# AppConnect SDK integration — foundation & plan

> Status: **research complete, not yet implemented.** This doc is the hand-off after a
> `/clear`. It contains everything needed to start building the SDK integration in a fresh
> session. We are **not** continuing the app-wrapping route — this is the SDK route.

## 1. Goal

Integrate the **Ivanti AppConnect for iOS SDK** into the existing **DidYouKnow** SwiftUI app so
it reads **managed app configuration** (key–value pairs) pushed from **EPMM (MobileIron Core)**.

**Demo use case:** the launcher/first card shows **“Welcome back, `<first_name>`”**, where
`first_name` is *not* hard-coded — it comes from an app-config value the EPMM admin sets, using
EPMM's per-user substitution variable `$FIRST_NAME$`. The app just reads a string from the
AppConnect config dictionary; EPMM does the per-user substitution.

## 2. End-to-end flow

```
EPMM admin                          device                              DidYouKnow app
----------                          ------                              --------------
App Configuration for               Mobile@Work / Ivanti Go    push     AppConnect.framework
bundle id support.mobileiron.ios.dyk  ───────────────────────────────▶  delegate: appConnect:configChangedTo:
  key:   "welcomeName"                (the AppConnect client)            reads  config["welcomeName"]
  value: "$FIRST_NAME$"      ──EPMM substitutes per user──▶ "Eelco"      shows  "Welcome back, Eelco"
```

The app never sees `$FIRST_NAME$`; EPMM resolves it to the enrolled user's first name **before**
delivering the config. The app only ever reads the resolved string `"Eelco"`.

## 3. EPMM admin side (what the admin configures)

- **Policy & Configs ▸ Configurations ▸ Add New ▸ AppConnect ▸ App Configuration.**
- Bind it to the app by **bundle id** `support.mobileiron.ios.dyk`.
- Add a key–value pair:
  - **Key:** `welcomeName` (any string the app agrees on)
  - **Value:** `$FIRST_NAME$` (a substitution variable)
- Push to a label/device. EPMM substitutes per user at delivery time.

**Useful substitution variables** (verbatim from docs): `$FIRST_NAME$`, `$LAST_NAME$`,
`$DISPLAY_NAME$`, `$EMAIL$`, `$USERID$`, `$USER_DN$`, `$USER_UPN$`, `$USER_LOCALE$`,
`$USER_CUSTOM1..4$`, `$DEVICE_UDID$`, `$DEVICE_SN$`, `$REALM$`, `$RANDOM_16/32/64$`,
`$TIMESTAMP_MS$`, plus `$CUSTOM_USER_<attr>$` / `$CUSTOM_DEVICE_<attr>$`.

## 4. SDK config API (verified against the 5.6.0 AppConnect.framework binary)

These selectors were confirmed by inspecting `AppConnect.framework/AppConnect` (v5.6.0):

| What | Objective-C | Notes |
|---|---|---|
| Current config | `@property … config` (NSDictionary) | read **only after** `isReady` |
| Config changed | `-appConnect:configChangedTo:` (AppConnectDelegate) | called when server config changes |
| Acknowledge config | `-configApplied:message:` | **must** call after handling a config change |
| Ready flag | `isReady` | gate before reading any instance property |
| Ready callback | `-appConnectIsReady:` (delegate) | fires when init completes |
| Init (once) | `+initWithDelegate:` | call once per launch |
| Singleton | `+sharedInstance` | save after init |
| Start | `-startWithLaunchOptions:` | from `didFinishLaunching` |
| Scene start | `-sceneWillConnectToSessionWithOptions:` | if using UIScene |
| Auth/policy | `authState`, `managedPolicy`, `-appConnect:authStateChangedTo:withMessage:`, `-authStateApplied:message:` | DLP/auth, not needed for the welcome demo but part of a correct integration |

**Acknowledgement rule:** after `appConnect:configChangedTo:`, the app must call
`configApplied:message:` with a policy state (`ACPOLICY_APPLIED` on success, `ACPOLICY_UNSUPPORTED`
if it can't honour it). If you don't implement the delegate at all, AppConnect treats it as
`ACPOLICY_UNSUPPORTED`. (Same pattern as `authStateApplied:message:`.)

Indicative Swift (verify exact bridging against the real SDK headers when we have them):

```swift
// read on demand (after isReady)
let cfg = AppConnect.sharedInstance().config            // [AnyHashable: Any]
let name = (cfg["welcomeName"] as? String) ?? "there"   // -> "Welcome back, <name>"

// react to live changes
func appConnect(_ ac: AppConnect, configChangedTo config: [AnyHashable: Any]) {
    self.welcomeName = (config["welcomeName"] as? String) ?? "there"
    ac.configApplied(.applied, message: "")             // ACPOLICY_APPLIED
}
```

## 5. SDK integration requirements (the checklist)

From the AppConnect for iOS SDK *Getting started tasks*:

1. **Get the SDK** zip from Ivanti (help.mobileiron.com / Ivanti support). It contains the
   `AppConnect.framework` **with headers + module**, `AppConnectResources.bundle`,
   `post_embed_actions.sh`, and a Swift sample. ⚠️ *We do not have this yet — see §7.*
2. **Embed** `AppConnect.framework` (Embedded Binaries / “Embed & Sign”).
3. **Other Linker Flags:** add `-ObjC` (it's an Objective-C framework).
4. **Copy Bundle Resources:** add `AppConnectResources.bundle`.
5. **Enable Bitcode = No.**
6. **Run Script** build phase: add `post_embed_actions.sh`.
7. **Info.plist:**
   - `CFBundleURLTypes` → one entry with `CFBundleURLName = $(PRODUCT_BUNDLE_IDENTIFIER)` and
     `CFBundleURLSchemes = ["ac$(PRODUCT_BUNDLE_IDENTIFIER)"]`
   - `LSApplicationQueriesSchemes = ["appconnect", "alt-appconnect"]`
   - `MI_AC_PROVIDE_SCREEN_BLUR = YES` (Bool)
   - `NSFaceIDUsageDescription = "AppConnect"`
   - remove `UIApplicationExitsOnSuspend` if present (must support fast app switching)
8. **Principal UIApplication class:** the app must run under AppConnect's `UIApplication`
   subclass — pass `kACUIApplicationClassName` as the 3rd arg to `UIApplicationMain()`.
9. **AppConnectDelegate:** implement it (init/start/ready + the change callbacks).

## 6. The SwiftUI wrinkle (important — this is our main architectural change)

DidYouKnow currently uses the **SwiftUI app lifecycle** (`@main struct DidYouKnowApp: App`).
That lifecycle never calls `UIApplicationMain`, so we **cannot** set the required
`kACUIApplicationClassName` principal class (step 8) the normal way.

**Plan:** convert the entry point to a **UIKit lifecycle** while keeping every existing SwiftUI
view/state unchanged:

- Replace `DidYouKnowApp.swift`'s `@main` with a `main.swift` that calls:
  ```swift
  UIApplicationMain(CommandLine.argc, CommandLine.unsafeArgv,
                    kACUIApplicationClassName,                       // AppConnect's UIApplication
                    NSStringFromClass(AppConnectAppDelegate.self))   // our delegate
  ```
- `AppConnectAppDelegate: UIResponder, UIApplicationDelegate, AppConnectDelegate`:
  - `application(_:didFinishLaunchingWithOptions:)` → `AppConnect.initWithDelegate(self)`,
    save `AppConnect.sharedInstance()`, `start(withLaunchOptions:)`.
  - implement `appConnectIsReady(_:)` and `appConnect(_:configChangedTo:)`.
  - host the existing UI: `window.rootViewController = UIHostingController(rootView: FeedView().environmentObject(store))`.
- The existing `FactStore`/`FeedView`/`FactCardView` etc. are **reused as-is**. Only the entry
  point and a new app-config model change.

Expose the welcome name to SwiftUI via an `ObservableObject` (e.g. `AppConfigModel` with
`@Published var welcomeName: String`), updated from the delegate, injected as an
`environmentObject`. `FactCardView` (or a header above it) shows “Welcome back, \(welcomeName)”.

*(Alternative to verify when we have the SDK: whether 5.6.0 supports the SwiftUI lifecycle via
`@UIApplicationDelegateAdaptor` without the principal-class swap. The header inspection didn't
confirm this, so the UIKit-main approach above is the safe default.)*

## 7. Prerequisites we still need

1. **The real AppConnect iOS SDK zip** (with headers/module + `AppConnectResources.bundle` +
   `post_embed_actions.sh`). We only have the **runtime** `AppConnect.framework` extracted from
   the wrapper tool — no headers/module, so we can't `import`/compile against it. Download the
   SDK from Ivanti. Drop it in `vendor/AppConnectSDK/` (gitignored).
2. **EPMM tenant + enrolled iOS device + Mobile@Work/Ivanti Go** to actually push config and see
   the real per-user `$FIRST_NAME$`. Without it we can still build and verify the read path with
   a default/local value (see §8).

## 8. Testing strategy

- **No EPMM (local dev):** AppConnect runs **dual-mode** (works unmanaged too). When unmanaged,
  `config` is empty, so the app falls back to a default (`"there"` / a debug-overridable value).
  We verify: app builds, launches under the AppConnect UIApplication, `isReady` fires, the
  read-config path runs, and the welcome string renders. We can fake a value by seeding a default
  or a debug `UserDefaults` override to prove the UI wiring.
- **With EPMM (full test):** admin sets `welcomeName = $FIRST_NAME$`, pushes to the device; the
  app shows the real first name and updates live via `configChangedTo:`.

## 9. Build plan for the next session (post-/clear)

1. Obtain + unzip the AppConnect iOS SDK into `vendor/AppConnectSDK/` (gitignored).
2. Add the framework + build settings + Info.plist keys (§5) to `project.yml`, regenerate.
3. Add `main.swift` + `AppConnectAppDelegate` (UIKit entry, §6); remove `@main` from the App type.
4. Add `AppConfigModel` (ObservableObject) and wire the delegate → `welcomeName`.
5. Add the “Welcome back, \(welcomeName)” line to the card/header (only when non-default).
6. Build + run in the simulator; verify ready + default-value path (§8).
7. (If EPMM available) push `welcomeName = $FIRST_NAME$` and verify the live per-user value.

## 10. Open questions for the user

- Do we have access to an **EPMM tenant + test device** for the full push test, or build the
  read path against a default value for now?
- Where will the welcome line live — a transient banner on first launch, or a persistent header
  above “Did you know”?
- Confirm the agreed config **key name** (`welcomeName`) — it must match what the admin enters.

## 11. References

- AppConnect iOS SDK — Getting started tasks: https://help.ivanti.com/mi/help/en_us/APCT/4.7.0/devi/Content/AppConnectiOSSDK/Getting_started_tasks.htm
- Using the AppConnect framework in a Swift app: https://help.ivanti.com/mi/help/en_us/APCT/4.7.0/devi/Content/AppConnectiOSSDK/Using_the_AppConnect_fra.htm
- AppConnect app configuration (EPMM admin + substitution variables): https://help.ivanti.com/mi/help/en_us/APCT/10.7.0.0/gdco/Content/AppConnectAppTunnel/AppConfig.htm
- Best practices for the AppConnect iOS SDK: https://help.ivanti.com/mi/help/en_us/APCT/5.x/devi/AppConnectiOSSDK/AppConnectiOSBestPractices.htm
- SDK App Developers Guide (5.x landing): https://help.ivanti.com/mi/help/en_us/APCT/5.x/devi/LandingPage.htm
