import Foundation

/// Why an outgoing call stopped before it was joined.
public enum OutgoingCallEndReason: String, Sendable, CaseIterable {
    /// The caller pressed the end button, or the screen went away while ringing.
    case cancelled
    /// Nobody answered within the ring window.
    case timeout
    /// The call could not be placed.
    case failed
    /// The prepared session closed while ringing: the far side rejected, was busy, or rang out.
    case closed
}

/// What the outgoing screen's status line says. Copy is the text mapper's; this only names it.
public enum OutgoingCallStatusText: Sendable, CaseIterable {
    case calling, ringing, noAnswer, failed, ended, none
}

/// One outgoing 1:1 call, from the tap until it is joined or over — the Calls team's
/// `OutgoingCall` state machine (`ios-sdk/cometchatconnect/CometChatConnect/OutgoingCall.swift`
/// on `calls-core` `prepare-session-flow`), as a value.
///
/// ```
/// initiating ──initiated(id)──▶ ringing ──participantJoined──▶ joined
///     │                           │
///     └──initiateFailed──▶ ended(.failed)
///                                 ├──cancel──────────▶ ended(.cancelled)
///                                 ├──timeout─────────▶ ended(.timeout)
///                                 └──connectionClosed▶ ended(.closed)
/// ```
///
/// **Every input is idempotent and returns `true` only when it moved the state**, so a
/// duplicate SDK event or a double-tapped button changes nothing, and the store hangs its side
/// effects — arming the ring timer, sending `endCall`, dismissing — on the return value
/// instead of guarding each call site. `initiating` has no session id yet, so nothing can be
/// cancelled from it: the store withdraws a call that arrives after its screen has gone.
public enum OutgoingCallState: Equatable, Sendable {
    /// `initiateCall` is in flight.
    case initiating
    /// The call exists and the callee's device is ringing; `remoteConnected` turns on when
    /// that device has prepared the session.
    case ringing(sessionID: String, remoteConnected: Bool)
    /// The callee answered and the session was taken over by the call screen.
    case joined(sessionID: String)
    /// Terminal. `sessionID` is `nil` when the call never got past `initiating`.
    case ended(sessionID: String?, reason: OutgoingCallEndReason)

    public var sessionID: String? {
        switch self {
        case .initiating: return nil
        case .ringing(let id, _), .joined(let id): return id
        case .ended(let id, _): return id
        }
    }

    public var isEnded: Bool {
        if case .ended = self { return true }
        return false
    }

    /// The end button is live only while the callee rings: before that there is no session to
    /// withdraw, after a join the call screen owns the call.
    /// Placed or ringing: the outgoing screen keeps the display on (OC-6, Android's
    /// `keepScreenOn`). Not once answered — calls-core keeps it on in the call — nor once ended.
    package var keepsScreenOn: Bool {
        switch self {
        case .initiating, .ringing: return true
        case .joined, .ended: return false
        }
    }

    /// The callee answered: the keep-awake hands off to calls-core (OC-6).
    package var isAnswered: Bool {
        if case .joined = self { return true }
        return false
    }

    public var canCancel: Bool {
        if case .ringing = self { return true }
        return false
    }

    public var statusText: OutgoingCallStatusText {
        switch self {
        case .initiating: return .calling
        case .ringing(_, let remoteConnected): return remoteConnected ? .ringing : .calling
        case .joined: return .none
        case .ended(_, .timeout): return .noAnswer
        case .ended(_, .failed): return .failed
        case .ended(_, .closed): return .ended
        case .ended(_, .cancelled): return .none
        }
    }

    // MARK: - Inputs

    /// `initiateCall` succeeded.
    @discardableResult
    public mutating func initiated(sessionID: String) -> Bool {
        guard case .initiating = self else { return false }
        self = .ringing(sessionID: sessionID, remoteConnected: false)
        return true
    }

    /// `initiateCall` failed: nothing exists on the server.
    @discardableResult
    public mutating func initiateFailed() -> Bool {
        guard case .initiating = self else { return false }
        self = .ended(sessionID: nil, reason: .failed)
        return true
    }

    /// The callee's device prepared the session: "Calling…" becomes "Ringing…".
    @discardableResult
    public mutating func participantConnected() -> Bool {
        guard case .ringing(let id, false) = self else { return false }
        self = .ringing(sessionID: id, remoteConnected: true)
        return true
    }

    /// The callee answered — the only acceptance there is. A second one, or one after a
    /// cancel or timeout, changes nothing.
    @discardableResult
    public mutating func participantJoined() -> Bool {
        guard case .ringing(let id, _) = self else { return false }
        self = .joined(sessionID: id)
        return true
    }

    @discardableResult
    public mutating func cancel() -> Bool { end(.cancelled) }

    @discardableResult
    public mutating func timeout() -> Bool { end(.timeout) }

    /// The prepared session went away while ringing.
    @discardableResult
    public mutating func connectionClosed() -> Bool { end(.closed) }

    private mutating func end(_ reason: OutgoingCallEndReason) -> Bool {
        guard case .ringing(let id, _) = self else { return false }
        self = .ended(sessionID: id, reason: reason)
        return true
    }
}
