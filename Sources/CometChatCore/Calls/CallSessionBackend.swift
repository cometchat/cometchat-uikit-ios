import Foundation
import UIKit
import CometChatSDK

/// What the Calls SDK reports about the session it is in, mapped by the bridge from its
/// `SessionStatusListener`, `ParticipantEventListener` and `ButtonClickListener`, and
/// delivered **on the main actor, in order**.
///
/// The Calls SDK has one session at a time (`CallSession.shared`), so every event is about
/// the current session; a store decides whether that session is its own.
enum CallSessionEvent: Equatable, Sendable {
    /// `onSessionJoined` — the join really finished. `joinSession`'s own success is not this.
    case sessionJoined
    case sessionLeft
    case connectionClosed
    case sessionTimedOut
    /// The other device prepared the session: the caller's "Ringing…".
    case participantConnected(uid: String?)
    /// Someone joined: for a caller, the callee answering.
    case participantJoined(uid: String?)
    case participantLeft(uid: String?)
    /// The Calls SDK's own leave button.
    case leaveButtonPressed
}

/// The Chat SDK's word on an outgoing call, for the sessions placed through the Calls SDK
/// (plan D5: the second acceptance signal, fed into the same idempotent machine).
enum ChatCallSignal: Equatable, Sendable {
    case accepted(sessionID: String)
    case rejected(sessionID: String)
}

/// What a placed 1:1 call comes back with.
struct PlacedCall: Equatable, Sendable {
    let sessionID: String
    /// When the call was placed, in **seconds** — the Calls SDK's `InitiatedCall.initiatedAt`
    /// ("When the call was placed, in seconds", `CallLifecycleModels.swift:117` at 5.1.3-team).
    let initiatedAtSeconds: Int64
    /// The call message's id on the chat side, when the SDK reports one.
    let messageID: String?
}

/// A listener registration. `cancel()` removes it; dropping the subscription releases the
/// listener object, which the SDKs hold weakly, so a forgotten one cannot outlive its store.
@MainActor
final class CallSessionSubscription {
    private var onCancel: (() -> Void)?
    private let retained: AnyObject?

    init(retaining object: AnyObject? = nil, onCancel: @escaping () -> Void) {
        self.retained = object
        self.onCancel = onCancel
    }

    func cancel() {
        onCancel?()
        onCancel = nil
    }
}

/// Every Calls SDK and Chat SDK call the call stores make, injectable for tests — the
/// `fetchPage` seam of `GroupsStore`, for calls (plans/ios-uikit-v6-calls/CometChatCore.md §6).
///
/// Every closure is `@MainActor`: the stores call them on the main actor. The real ones hand
/// over to non-isolated helpers that create the SDK's callbacks, so no SDK callback is ever
/// main-actor isolated — Swift 6 traps when the SDK runs one on its own queue
/// (`CometChatSession.performInitialize` explains it).
@MainActor
struct CallSessionBackend {
    /// `false` when the Kit is built without the Calls SDK.
    var isAvailable: Bool
    /// `true` when `settings` is something the Calls SDK can use (its `SessionSettingsBuilder`).
    var acceptsSettings: @MainActor (_ settings: Any) -> Bool
    /// Places a 1:1 call; the Calls SDK prepares the session as part of it, and freezes the
    /// settings it was given (plan §8).
    var place: @MainActor (_ uid: String, _ kind: CallKind, _ settings: Any?) async
        -> Result<PlacedCall, CometChatError>
    /// The caller withdrawing a call that still rings: its prepared session is left and the
    /// call is set `cancelled` — Android's `CometChat.rejectCall(sessionId, CANCELLED)`
    /// (`CometChatOutgoingCallViewModel.cancelCall`). Returns the server's `Call` for it, a new
    /// call message; `nil` when the withdrawal failed.
    var withdraw: @MainActor (_ sessionID: String) async -> SDKBox<Call>?
    /// `joinSession(sessionID:)`, which takes over a prepared session when there is one.
    /// `completion` is the SDK's `onSuccess` / `onError`, not the join itself.
    var join: @MainActor (_ sessionID: String, _ kind: CallKind, _ isPeerCall: Bool, _ settings: Any?,
                          _ container: UIView,
                          _ completion: @escaping @Sendable (Result<Void, CometChatError>) -> Void) -> Void
    /// `CallSession.shared.leave()`.
    var leave: @MainActor () -> Void
    var subscribe: @MainActor (_ handler: @escaping @MainActor (CallSessionEvent) -> Void)
        -> CallSessionSubscription
    var chatSignals: @MainActor (_ handler: @escaping @MainActor (ChatCallSignal) -> Void)
        -> CallSessionSubscription
    /// `CometChat.getLoggedInUser()` — the caller of a call this store places.
    var loggedInUser: @MainActor () -> User? = { CometChat.getLoggedInUser() }

    static var current: CallSessionBackend {
        #if canImport(CometChatCallsSDK)
        return .sdk
        #else
        return .unavailable
        #endif
    }

    static var unavailable: CallSessionBackend {
        CallSessionBackend(
            isAvailable: false,
            acceptsSettings: { _ in false },
            place: { _, _, _ in .failure(.callsUnavailable) },
            withdraw: { _ in nil },
            join: { _, _, _, _, _, completion in completion(.failure(.callsUnavailable)) },
            leave: {},
            subscribe: { _ in CallSessionSubscription(onCancel: {}) },
            chatSignals: { _ in CallSessionSubscription(onCancel: {}) })
    }
}

extension CometChatError {
    /// A settings builder that is not the Calls SDK's `SessionSettingsBuilder` (ledger CA35:
    /// Android ignores it silently). Reported, and the Kit's defaults are used.
    static let invalidCallSettings = CometChatError(
        code: "INVALID_CALL_SETTINGS",
        message: "callSettingsBuilder must be the Calls SDK's SessionSettingsBuilder; the defaults were used")

    /// A settings builder handed to a call screen whose session is already fixed: a ringing
    /// call keeps what it was placed or prepared with (plans/ios-uikit-v6-calls/surface.md §6).
    /// Reported once, as CA35 asks, instead of being ignored.
    package static let callSettingsTooLate = CometChatError(
        code: "CALL_SETTINGS_TOO_LATE",
        message: "callSettingsBuilder applies only to a meeting this screen joins; "
            + "this call's settings are already fixed")

    /// A call screen opened with nothing to show — no session id, no call, no store, no user to
    /// ring (ledger CA41: Android returns silently). Both toolkits' (WS-07 OG-4).
    package static let missingCallSession = CometChatError(
        code: "MISSING_SESSION_ID",
        message: "The call screen has nothing to show: set a session id, a call or a user")
}
