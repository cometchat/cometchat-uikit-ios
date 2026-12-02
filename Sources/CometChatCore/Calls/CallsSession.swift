import Foundation

/// The Calls SDK's session, tied to the Kit's (plans/ios-uikit-v6-calls/CometChatCore.md §3.7).
///
/// SDK-free: the four SDK calls come in through `CallsSessionBackend`, whose real
/// implementation is the one guarded file `CallsSessionBackend+SDK.swift`. `CometChatSession`
/// drives this; nothing else should.
///
/// | Moment | What happens |
/// |---|---|
/// | `initialize(…enableCalling: true)` | the Calls SDK is initialised; a failure is logged and calling stays off — `initialize` itself does not fail (Android, `CometChatUIKit.kt:281-286`) |
/// | … with a chat user restored from a previous launch | the Calls SDK logs in with that user's token, even when it restored its own login; observers hear `callsSessionDidLogIn` |
/// | a chat login | the Calls SDK logs in with the new token, then observers hear `callsSessionDidLogIn`. A Calls login failure is logged and does **not** fail the chat login (ledger CA62) |
/// | `logout()` | observers' `callsSessionWillLogOut` first, **awaited**; then the Calls logout; then the chat logout (in `CometChatSession`) |
@MainActor
final class CallsSession {

    static let shared = CallsSession()

    private let backend: CallsSessionBackend
    private let coordinator: CallCoordinator

    /// Whether the Calls SDK initialised in this process. Logins and logouts are skipped
    /// without it.
    private(set) var isInitialized = false

    init(backend: CallsSessionBackend = .current, coordinator: CallCoordinator = .shared) {
        self.backend = backend
        self.coordinator = coordinator
    }

    /// From `CometChatSession.initialize`. `restoredAuthToken` is the chat user's token when a
    /// chat session survived from a previous launch, else `nil`. `hosts` are the host overrides,
    /// `nil` for the default environment.
    func start(enabled: Bool, appID: String, region: String, hosts: CallsHosts? = nil,
               restoredAuthToken: String?) async {
        guard enabled, backend.isAvailable else { return }
        switch await backend.initialize(appID, region, hosts) {
        case .success:
            isInitialized = true
            CometChatLog.emit(.info, .session, "calls init succeeded", [])
        case .failure(let error):
            isInitialized = false
            CometChatLog.emit(.error, .session, "calls init failed — calling stays off",
                              [.errorCode(error.code)])
            return
        }
        guard let restoredAuthToken else { return }
        // Logged in again even when the Calls SDK restored its own login in its initialiser:
        // listeners hear only a login, and the Push SDK learns who is signed in from it. It reads
        // the uid once, at its own `initialize` in `didFinishLaunching` — before the Calls SDK is
        // up — so without this login it never knows who is signed in, and cannot tell this user's
        // own calls from others' (seen on device, 2026-10-19). Android skips this whole path for a
        // restored chat user (UK:426, 460), which leaves calls logged out after a relaunch — not
        // copied (ledger CA63).
        await logIn(authToken: restoredAuthToken)
        await coordinator.sessionDidLogIn()
    }

    /// From both `CometChatSession.login`s, after the chat login succeeded.
    func chatDidLogIn(enabled: Bool, authToken: String?) async {
        guard enabled, backend.isAvailable else { return }
        if isInitialized {
            if let authToken {
                await logIn(authToken: authToken)
            } else {
                CometChatLog.emit(.error, .session, "calls login skipped — no chat auth token", [])
            }
        }
        await coordinator.sessionDidLogIn()
    }

    /// From `CometChatSession.logout`, before the chat logout.
    func chatWillLogOut(enabled: Bool) async {
        guard enabled, backend.isAvailable else { return }
        await coordinator.sessionWillLogOut()
        guard isInitialized else { return }
        await backend.logout()
        CometChatLog.emit(.info, .session, "calls logout finished", [])
    }

    private func logIn(authToken: String) async {
        switch await backend.login(authToken) {
        case .success:
            CometChatLog.emit(.info, .session, "calls login succeeded", [])
        case .failure(let error):
            CometChatLog.emit(.error, .session, "calls login failed — chat stays logged in",
                              [.errorCode(error.code)])
        }
    }
}

/// The four Calls SDK calls `CallsSession` makes, injectable for tests.
///
/// Each SDK callback here can fail to arrive: `CometChatCalls.logout` calls neither callback
/// with no stored token, and `login` drops a request while another is in flight. The real
/// backend therefore waits through ``awaitCallback(timeout:fallback:_:)``, never on a bare
/// continuation.
struct CallsSessionBackend: Sendable {
    /// `false` when the Kit is built without the Calls SDK.
    var isAvailable: Bool
    var initialize: @Sendable (_ appID: String, _ region: String, _ hosts: CallsHosts?) async -> Result<Void, CometChatError>
    var isLoggedIn: @Sendable () -> Bool
    var login: @Sendable (_ authToken: String) async -> Result<Void, CometChatError>
    var logout: @Sendable () async -> Void

    /// Without the Calls SDK nothing is called.
    static let unavailable = CallsSessionBackend(
        isAvailable: false,
        initialize: { _, _, _ in .failure(.callsUnavailable) },
        isLoggedIn: { false },
        login: { _ in .failure(.callsUnavailable) },
        logout: {})

    static var current: CallsSessionBackend {
        #if canImport(CometChatCallsSDK)
        return .sdk
        #else
        return .unavailable
        #endif
    }
}

extension CometChatError {
    static let callsUnavailable = CometChatError(code: "CALLS_SDK_UNAVAILABLE",
                                                 message: "The Kit was built without the Calls SDK")
    static func callsTimeout(_ what: String) -> CometChatError {
        CometChatError(code: "CALLS_TIMEOUT", message: "The Calls SDK did not answer: \(what)")
    }
}

/// Waits for a callback that may never come — or come twice.
///
/// `register` hands the SDK a `resume` function; the first of `resume` or the timeout wins
/// and every later call is ignored. A free function, so not main-actor isolated: the SDK's
/// callback queue never runs main-actor code (`CometChatSession.performInitialize`'s comment
/// explains the trap).
func awaitCallback<T: Sendable>(
    timeout: Duration, fallback: T,
    _ register: (_ resume: @escaping @Sendable (T) -> Void) -> Void
) async -> T {
    await withCheckedContinuation { (continuation: CheckedContinuation<T, Never>) in
        let resumed = ResumeOnce()
        let resume: @Sendable (T) -> Void = { value in
            resumed.once { continuation.resume(returning: value) }
        }
        Task {
            try? await Task.sleep(for: timeout)
            resume(fallback)
        }
        register(resume)
    }
}
