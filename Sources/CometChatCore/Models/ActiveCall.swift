import Foundation

/// How a call screen treats a session — v5's `CallWorkFlow`, one Core type both toolkits use
/// (plans/ios-uikit-v6-calls/surface.md §7). Android's `CallWorkFlow` calls the second case
/// `MEETING`.
public enum CallWorkFlow: String, Sendable, CaseIterable {
    /// A ringing call: it ends for this device when the session ends.
    case defaultCalling
    /// A meeting joined directly (a group call, the meeting bubble's Join): it ends only from
    /// its own leave button.
    case directCalling
}

/// The call that is up, or coming up — what the call screens and the presenters render
/// (plans/ios-uikit-v6-calls/CometChatCore.md §3.5). No type here is called `CallSession`:
/// the Calls SDK has one.
public struct ActiveCall: Identifiable, Equatable, Sendable {
    public enum Origin: String, Sendable, CaseIterable {
        /// Placed by this device: a 1:1 ringing call.
        case outgoing
        /// Answered from CallKit after a VoIP push.
        case answeredPush
        /// A meeting joined directly.
        case meeting
    }

    public var id: String { sessionID }
    public let sessionID: String
    public let kind: CallKind
    public let origin: Origin
    public let workflow: CallWorkFlow
    /// The other party's name, or the group's.
    public let title: String
    public let avatarURL: URL?
    /// A 1:1 call: it ends for both sides when either leaves. `false` for a group call the Push
    /// SDK rang and the user answered from CallKit — the Kit itself never rings a group.
    public let isPeerCall: Bool

    /// `workflow` defaults from `origin`: a meeting is direct, everything else rings.
    public init(sessionID: String, kind: CallKind, origin: Origin, workflow: CallWorkFlow? = nil,
                title: String, avatarURL: URL? = nil, isPeerCall: Bool) {
        self.sessionID = sessionID
        self.kind = kind
        self.origin = origin
        self.workflow = workflow ?? (origin == .meeting ? .directCalling : .defaultCalling)
        self.title = title
        self.avatarURL = avatarURL
        self.isPeerCall = isPeerCall
    }
}
