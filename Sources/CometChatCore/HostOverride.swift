import Foundation

/// A host override, in the shape the iOS SDKs want it.
///
/// Android hands one string to its Chat and Calls SDKs (`UIKitSettings.overrideClientHost`,
/// `CometChatUIKit.kt:109-110, 299-310`), in the form `{appId}.apiclient-us.cometchat-staging.com/v3`.
/// The iOS Chat SDK, the Calls SDK and the Push SDK all put `https://` in front of the override
/// themselves and use it as the whole base, so they take `{host}/v3.0` — no scheme, their own
/// API version.
///
/// Measured against a staging app on 2026-10-16 (simulator network log):
///
/// * `https://{host}` — the Chat SDK asked for `https://https://{host}/v3.0/…`; the lookup of the
///   host `https` failed and the request timed out ("request timed out" in the app).
/// * `https://{host}` with no version — the server answers 404 "The API endpoint is invalid"
///   (`error_json_exception`).
/// * `{host}/v3` — "URL not found" in the Chat SDK.
///
/// So the Kit takes any of the forms in use — Android's, the bare host, or `https://{host}` as the
/// Flutter master app passes it — reduces it to the bare host, and hands the SDKs `{host}/v3.0`.
/// Blank counts as none, as on Android.
enum HostOverride {

    /// The API version the iOS SDKs put after the host.
    static let apiVersion = "v3.0"

    /// `{appId}.apiclient-us.cometchat-staging.com`: no scheme, no trailing API version, no
    /// trailing slash. `nil` when blank.
    static func bare(_ host: String?) -> String? {
        guard var value = host?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else {
            return nil
        }
        for scheme in ["https://", "http://"] where value.lowercased().hasPrefix(scheme) {
            value = String(value.dropFirst(scheme.count))
        }
        while value.hasSuffix("/") { value.removeLast() }
        if let range = value.range(of: #"/v[0-9]+(\.[0-9]+)?$"#, options: .regularExpression) {
            value.removeSubrange(range)
        }
        while value.hasSuffix("/") { value.removeLast() }
        return value.isEmpty ? nil : value
    }

    /// For the Chat SDK's `AppSettingsBuilder.overrideAdminHost` / `overrideClientHost`, the Calls
    /// SDK's `set(adminHost:)` / `set(clientHost:)` and the Push SDK's `overrideClientHost`.
    static func sdkHost(_ host: String?) -> String? {
        bare(host).map { "\($0)/\(apiVersion)" }
    }

    /// The Calls SDK's calls host, `{appId}.call-{region}.{domain}/v3.0`, from the client host
    /// `{appId}.apiclient-{region}.{domain}` — CometChat's own scheme. `nil` when the client host
    /// does not follow it; the Calls SDK then keeps its default.
    ///
    /// Not Android's single `setHost(clientHost)`: on iOS that one value overrides **every** Calls
    /// SDK base, and `call_tokens` — a calls-API route — then goes to the chat API, which answers
    /// 404 "The route v3.0/call_tokens could not be found" (measured on staging, 2026-10-19: no
    /// call or meeting could join). The iOS Calls SDK takes the three hosts apart.
    static func callsHost(fromClientHost host: String?) -> String? {
        guard let bare = bare(host), let dot = bare.firstIndex(of: ".") else { return nil }
        let appID = bare[..<dot], service = bare[bare.index(after: dot)...]
        guard !appID.isEmpty, service.hasPrefix("apiclient-") else { return nil }
        return "\(appID).call-\(service.dropFirst("apiclient-".count))/\(apiVersion)"
    }
}

/// The Calls SDK's hosts for an app outside the default environment: the admin and client hosts
/// as the Kit was given them, and the calls host derived from the client host.
struct CallsHosts: Sendable, Equatable {
    var admin: String?
    var client: String?
    var calls: String?

    /// `nil` when neither override is given: the Calls SDK keeps all its defaults.
    static func from(adminHost: String?, clientHost: String?) -> CallsHosts? {
        let hosts = CallsHosts(admin: HostOverride.sdkHost(adminHost), client: HostOverride.sdkHost(clientHost),
                               calls: HostOverride.callsHost(fromClientHost: clientHost))
        return hosts.admin == nil && hosts.client == nil && hosts.calls == nil ? nil : hosts
    }
}
