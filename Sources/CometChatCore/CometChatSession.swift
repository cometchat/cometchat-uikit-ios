import Foundation
import CometChatSDK

/// Session entry point for the Kit.
///
/// A thin, `async` front for `CometChat`'s callback API. It exists so an
/// integrator's first contact with v6 is two `await`s rather than nested
/// closures, and so presence subscription — which the conversations list needs
/// in order to show online dots at all — is on by default instead of being a
/// footgun everyone hits once.
public enum CometChatSession {

    /// `init` + region + presence, in one call.
    ///
    /// - Parameters:
    ///   - appID: your app's identifier, from the CometChat dashboard under
    ///     Credentials. Not a secret — it is safe in a client binary.
    ///   - region: the region the app was created in, such as `"us"`, `"eu"` or
    ///     `"in"`. It must match the dashboard exactly; a mismatch fails at login
    ///     rather than here, which makes it look like an auth problem.
    ///   - subscribePresenceForAllUsers: on by default because the
    ///     conversations list renders presence. Turn it off only if you know your
    ///     app does not show online state anywhere.
    ///   - overrideAdminHost / overrideClientHost: the hosts of an app outside the
    ///     default environment, such as staging — Android's `UIKitSettings.overrideAdminHost`
    ///     / `overrideClientHost` (`UIKitSettings.kt:145-157`). Android's form,
    ///     `"{appId}.apiclient-us.cometchat-staging.com/v3"`, and the bare or `https://` host
    ///     all work: each SDK gets the shape it needs (``HostOverride``). `nil` or blank keeps
    ///     the default.
    @MainActor
    public static func initialize(appID: String,
                                  region: String,
                                  subscribePresenceForAllUsers: Bool = true,
                                  overrideAdminHost: String? = nil,
                                  overrideClientHost: String? = nil) async throws {
        try await performInitialize(appID: appID, region: region,
                                    subscribePresenceForAllUsers: subscribePresenceForAllUsers,
                                    adminHost: overrideAdminHost, clientHost: overrideClientHost)
    }

    /// `initialize`, with the global opt-out from thread subscription.
    ///
    /// Android's `UIKitSettings.setEnableThreadSubscription`, deprecated there in
    /// the same words: the feature is on by default, so passing `true` does
    /// nothing.
    @available(*, deprecated, message: "Thread subscription is on by default now, so passing true is a no-op. Kept only as a global opt-out; prefer hiding the surfaces per screen with hideThreadSubscriptionOption / hideThreadSubscription.")
    @MainActor
    public static func initialize(appID: String,
                                  region: String,
                                  subscribePresenceForAllUsers: Bool = true,
                                  enableThreadSubscription: Bool) async throws {
        threadSubscriptionEnabled = enableThreadSubscription
        try await performInitialize(appID: appID, region: region,
                                    subscribePresenceForAllUsers: subscribePresenceForAllUsers,
                                    adminHost: nil, clientHost: nil)
    }

    /// `initialize`, with calling turned on — Android's `UIKitSettings.enableCalling`
    /// (off by default, as on Android: `CometChatUIKit.kt:203`).
    ///
    /// Calling also needs the Calls SDK linked (`CallingAvailability.isCallsSDKPresent`).
    /// With both, the message header shows its call buttons, and the Calls SDK is
    /// initialised here, after the Chat SDK — as Android does (`CometChatUIKit.kt:122-130`).
    /// A Calls SDK failure is logged and leaves calling off; it does not fail this call. A
    /// chat session restored from a previous launch also logs the Calls SDK in
    /// (plans/ios-uikit-v6-calls/CometChatCore.md §3.7).
    ///
    /// The host overrides go to the Chat SDK, and to the Calls SDK too — as its admin and client
    /// hosts, with its calls host derived from the client host (``HostOverride``). Android hands
    /// the client host alone to `CallAppSettingBuilder.setHost` (`CometChatUIKit.kt:299-310`); on
    /// iOS that single host would send the calls API to the chat API.
    @MainActor
    public static func initialize(appID: String,
                                  region: String,
                                  subscribePresenceForAllUsers: Bool = true,
                                  overrideAdminHost: String? = nil,
                                  overrideClientHost: String? = nil,
                                  enableCalling: Bool) async throws {
        CallingAvailability.enableCalling = enableCalling
        try await performInitialize(appID: appID, region: region,
                                    subscribePresenceForAllUsers: subscribePresenceForAllUsers,
                                    adminHost: overrideAdminHost, clientHost: overrideClientHost)
        let restoredToken = CometChat.getLoggedInUser() != nil ? CometChat.getUserAuthToken() : nil
        await CallsSession.shared.start(enabled: enableCalling, appID: appID, region: region,
                                        hosts: CallsHosts.from(adminHost: overrideAdminHost,
                                                               clientHost: overrideClientHost),
                                        restoredAuthToken: restoredToken)
    }

    /// Whether thread subscription is on — Android's
    /// `CometChatUIKit.isThreadSubscriptionEnabled()`. On unless the app opted out
    /// at initialisation, and on before initialisation too, as Android's is.
    @MainActor
    public static func isThreadSubscriptionEnabled() -> Bool {
        threadSubscriptionEnabled
    }

    @MainActor
    static var threadSubscriptionEnabled = true

    /// `nonisolated` is load-bearing, not tidiness.
    ///
    /// The SDK invokes these callbacks on a background queue. If the enclosing
    /// function is `@MainActor`, the continuation closure inherits that
    /// isolation, Swift 6 emits an executor check, and the process **traps**:
    ///
    ///     BUG IN CLIENT OF LIBDISPATCH: Block was expected to execute on
    ///     queue [com.apple.main-thread]
    ///
    /// Keeping the bridge non-isolated and returning a `Sendable` box lets the
    /// caller hop back to the main actor safely. Any new SDK bridge added here
    /// must follow the same shape.
    nonisolated private static func performInitialize(
        appID: String, region: String, subscribePresenceForAllUsers: Bool,
        adminHost: String?, clientHost: String?) async throws {
        var builder = AppSettings.AppSettingsBuilder()
            .setRegion(region: region)
            // Explicit, not inherited. Without a socket there are no delegate
            // callbacks at all — the list fetches once and then never updates,
            // which looks like "the listeners are broken" rather than "there is
            // no connection". Never leave this to the SDK's default.
            .autoEstablishSocketConnection(true)
        if subscribePresenceForAllUsers {
            builder = builder.subscribePresenceForAllUsers()
        }
        if let adminHost = HostOverride.sdkHost(adminHost) { builder = builder.overrideAdminHost(adminHost) }
        if let clientHost = HostOverride.sdkHost(clientHost) { builder = builder.overrideClientHost(clientHost) }
        let settings = builder.build()

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let resumed = ResumeOnce()
            _ = CometChat(appId: appID, appSettings: settings) { _ in
                resumed.once { continuation.resume() }
            } onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            }
        }
    }

    /// The signed-in user, or `nil`.
    ///
    /// Check this before calling `login` — the SDK persists sessions across
    /// launches, and logging in again when already signed in is wasted work.
    @MainActor
    public static var loggedInUser: CometChatSDK.User? {
        CometChat.getLoggedInUser()
    }

    /// Auth-key login. Fine for development and samples.
    ///
    /// **Not for production**: the auth key is a shared secret, and shipping it
    /// inside an app binary hands it to anyone who unzips the IPA. Production
    /// apps mint an auth *token* server-side and call ``login(authToken:)``.
    @MainActor
    @discardableResult
    public static func login(uid: String, authKey: String) async throws -> CometChatSDK.User {
        // The uid is hashed and the authKey never appears — a support log that
        // carries a credential is a leak, not a diagnostic.
        CometChatLog.emit(.info, .session, "login started", [.id(uid), .flag("auth_key", true)])
        let user: CometChatSDK.User
        do {
            user = try await performLogin(uid: uid, authKey: authKey).value
        } catch {
            CometChatLog.emit(.error, .session, "login failed",
                              [.id(uid), .errorCode((error as? CometChatError)?.code ?? "ERR_UNKNOWN")])
            throw error
        }
        CometChatLog.emit(.info, .session, "login succeeded", [.id(uid)])
        connectSocket()
        await CallsSession.shared.chatDidLogIn(enabled: CallingAvailability.enableCalling,
                                               authToken: CometChat.getUserAuthToken())
        return user
    }

    /// Idempotent when the socket is already up. Cheap insurance: a Kit whose
    /// real-time layer silently does nothing is worse than a redundant call.
    /// Fire-and-forget, as before; the no-argument `connect()` is deprecated in SDK 4.1.9,
    /// and a failure is now reported rather than lost.
    nonisolated private static func connectSocket() {
        CometChat.connect(onSuccess: {}, onError: { error in
            CometChatLog.emit(.warning, .session, "socket connect failed",
                              [.errorCode(error.errorCode)])
        })
    }

    nonisolated private static func performLogin(
        uid: String, authKey: String) async throws -> SDKBox<CometChatSDK.User> {
        try await withCheckedThrowingContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.login(UID: uid, authKey: authKey) { user in
                resumed.once { continuation.resume(returning: SDKBox(user)) }
            } onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            }
        }
    }

    /// Token login — the production path.
    @MainActor
    @discardableResult
    public static func login(authToken: String) async throws -> CometChatSDK.User {
        // The token itself is never logged, not even hashed.
        CometChatLog.emit(.info, .session, "login started", [.flag("auth_token", true)])
        let user: CometChatSDK.User
        do {
            user = try await performLogin(authToken: authToken).value
        } catch {
            CometChatLog.emit(.error, .session, "login failed",
                              [.errorCode((error as? CometChatError)?.code ?? "ERR_UNKNOWN")])
            throw error
        }
        CometChatLog.emit(.info, .session, "login succeeded", [])
        connectSocket()
        await CallsSession.shared.chatDidLogIn(enabled: CallingAvailability.enableCalling,
                                               authToken: CometChat.getUserAuthToken())
        return user
    }

    nonisolated private static func performLogin(
        authToken: String) async throws -> SDKBox<CometChatSDK.User> {
        try await withCheckedThrowingContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.login(authToken: authToken) { user in
                resumed.once { continuation.resume(returning: SDKBox(user)) }
            } onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            }
        }
    }

    /// With calling on, the push adapter unregisters its tokens and the Calls SDK logs out
    /// first, **before** the chat logout: the unregister requests are authenticated by the
    /// session being torn down.
    @MainActor
    public static func logout() async throws {
        CometChatLog.emit(.info, .session, "logout started", [])
        await CallsSession.shared.chatWillLogOut(enabled: CallingAvailability.enableCalling)
        try await performLogout()
        CometChatLog.emit(.info, .session, "logout succeeded", [])
    }

    nonisolated private static func performLogout() async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let resumed = ResumeOnce()
            CometChat.logout { _ in
                resumed.once { continuation.resume() }
            } onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            }
        }
    }
}
