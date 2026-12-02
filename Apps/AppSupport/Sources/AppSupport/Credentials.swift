import Foundation

/// The app's credentials, read from its Info.plist at runtime.
///
/// The values are injected by `Secrets.xcconfig`, which is **gitignored** — no
/// app id, auth key or uid is ever committed. Copy `Secrets.example.xcconfig`
/// to `Secrets.xcconfig` and fill it in.
///
/// The auth key is a shared secret and is fine here only because this is a
/// development sample. A production app mints an auth *token* server-side.
public struct Credentials: Sendable {
    public let appID: String
    public let region: String
    public let authKey: String
    /// `CC_UID`, optional: for automation only. A launch with a `--` argument (the UI tests, the
    /// harness) signs in as that user by itself; a person's launch never uses it and shows the
    /// sign-in screen, or keeps the session it restored.
    public let uid: String?

    public struct Missing: LocalizedError {
        public let keys: [String]
        public init(keys: [String]) { self.keys = keys }
        public var errorDescription: String? {
            """
            Missing \(keys.joined(separator: ", ")) in Info.plist.

            Copy Apps/Secrets.example.xcconfig to Apps/Secrets.xcconfig \
            and fill in your app's values, then rebuild.
            """
        }
    }

    /// `CC_VOIP_PROVIDER_ID`: the dashboard's APNs VoIP provider for this app's bundle id. Each app's
    /// target fills it from its own Secrets.xcconfig key (`CC_VOIP_PROVIDER_ID_MASTER_SWIFTUI`, …).
    /// Optional, unlike the app id, region and auth key — without it the app does not ring, and CI
    /// has none.
    public static var voipProviderID: String? { value("CC_VOIP_PROVIDER_ID") }

    /// `CC_ADMIN_HOST` / `CC_CLIENT_HOST`: the hosts of an app outside the default environment,
    /// such as staging — Android's `overrideAdminHost` / `overrideClientHost`. Optional; `nil`
    /// keeps the default hosts. They name the build's own app, so they go with its credentials only.
    public static var adminHost: String? { value("CC_ADMIN_HOST") }
    public static var clientHost: String? { value("CC_CLIENT_HOST") }

    private static func value(_ key: String) -> String? {
        guard let s = Bundle.main.object(forInfoDictionaryKey: key) as? String,
              !s.isEmpty, !s.hasPrefix("$(") else { return nil }
        return s
    }

    public static func load() throws -> Credentials {
        let keys = ["CC_APP_ID", "CC_REGION", "CC_AUTH_KEY"]
        let missing = keys.filter { value($0) == nil }
        guard missing.isEmpty else { throw Missing(keys: missing) }

        return Credentials(appID: value("CC_APP_ID")!,
                           region: value("CC_REGION")!,
                           authKey: value("CC_AUTH_KEY")!,
                           uid: value("CC_UID"))
    }
}
