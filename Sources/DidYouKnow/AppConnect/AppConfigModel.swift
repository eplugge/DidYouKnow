import Foundation
import Combine

/// Holds the managed app-configuration value(s) the UI cares about. Updated by
/// `AppConnectManager` from the AppConnect SDK, or by a local debug override.
final class AppConfigModel: ObservableObject {
    /// AppConnect/EPMM config key holding the user's name. The EPMM admin enters this exact
    /// key in the app's AppConnect App Configuration and sets its value to a supported
    /// substitution variable (e.g. `$USERID$`). camelCase, no spaces — matches the SDK's own
    /// key examples (`userid`, `appURL`) and avoids admin typos from the space.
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
