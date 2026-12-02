import Foundation

/// The call screen's session, from the join until it is over
/// (plans/ios-uikit-v6-calls/CometChatCore.md §3.4).
///
/// Inputs are idempotent and return `true` only when they moved the state, as
/// ``OutgoingCallState``'s do: a session that ends twice reports its end once (ledger CA43 —
/// Android can emit `CallEnded` twice on a local hang-up).
public enum OngoingCallState: Equatable, Sendable {
    /// `joinSession` was asked for; the Calls SDK has not reported the join yet. Its
    /// `onSuccess` is not the join — `onSessionJoined` is.
    case connecting
    case joined
    /// Terminal.
    case ended
    /// Terminal: the join failed (ledger CA40 — never an endless spinner).
    case failed(CometChatError)

    public var isOver: Bool {
        switch self {
        case .ended, .failed: return true
        case .connecting, .joined: return false
        }
    }

    /// `onSessionJoined`.
    @discardableResult
    public mutating func sessionJoined() -> Bool {
        guard case .connecting = self else { return false }
        self = .joined
        return true
    }

    /// The session left, closed or timed out, or the local user hung up.
    @discardableResult
    public mutating func sessionEnded() -> Bool {
        guard !isOver else { return false }
        self = .ended
        return true
    }

    /// The join failed before the session was ever joined.
    @discardableResult
    public mutating func joinFailed(_ error: CometChatError) -> Bool {
        guard case .connecting = self else { return false }
        self = .failed(error)
        return true
    }
}
