import Foundation

// Call logs as the Kit sees them (plans/ios-uikit-v6-calls/CometChatCore.md §1).
//
// SDK-free on purpose. Both toolkits speak these types, so neither names a Calls SDK type
// (plan D12), and a build without the Calls SDK still compiles every call-log screen. The
// bridge that turns the Calls SDK's `CallLog` into a `ChatCallLog` arrives with the store
// (plan §6, step 6). Names avoid the Calls SDK's own: it has `CallLog`, `Participant`,
// `Recording`, `CallStatus`, `CallSession`.

/// Who placed or received a call: a user, or the group a group call went to.
public struct ChatCallParty: Equatable, Sendable {
    /// A uid, or a guid when `isGroup`.
    public let id: String
    public let name: String
    public let avatarURL: URL?
    public let isGroup: Bool

    public init(id: String, name: String, avatarURL: URL? = nil, isGroup: Bool = false) {
        self.id = id
        self.name = name
        self.avatarURL = avatarURL
        self.isGroup = isGroup
    }
}

/// The Calls SDK's eight call statuses (`CallStatus`), plus `unknown` for a value this Kit
/// does not know yet — mapped to, never thrown.
public enum ChatCallLogStatus: String, Sendable, CaseIterable {
    case initiated, ongoing, ended, unanswered, missed, rejected, busy, cancelled, unknown
}

/// The Calls SDK's call categories (`CallCategory`) the list can filter on. `call` is a
/// ringing call; `meet` is a group meeting.
public enum ChatCallCategory: String, Sendable, CaseIterable {
    case call, meet
}

/// Which way a call went, as the row's icon and title colour show it.
public enum ChatCallDirection: String, Sendable, CaseIterable {
    case incoming, outgoing, missed

    /// Android's rule (`CallLogsUtils.kt:21-52` at ff3d94b42), adopted as plan D7 and pinned
    /// by ledger row CA17:
    ///
    /// * **outgoing** if the logged-in user initiated the call — whatever happened to it, so
    ///   a call I cancelled or that went unanswered is still outgoing;
    /// * otherwise **missed** for `unanswered`, `missed` and `cancelled`;
    /// * otherwise **incoming** — including an incoming `rejected` or `busy` call.
    ///
    /// With nobody logged in, nothing is outgoing (CA18: Android's `null == null` makes
    /// every row outgoing, which is not copied).
    public static func of(initiatorUID: String?, status: ChatCallLogStatus,
                          loggedInUID: String?) -> ChatCallDirection {
        if let loggedInUID, let initiatorUID, initiatorUID == loggedInUID { return .outgoing }
        switch status {
        case .unanswered, .missed, .cancelled: return .missed
        case .initiated, .ongoing, .ended, .rejected, .busy, .unknown: return .incoming
        }
    }
}

/// One person in a call, for the details screen's Participants tab.
public struct ChatCallParticipant: Identifiable, Equatable, Sendable {
    /// The participant's uid.
    public let id: String
    public let name: String
    public let avatarURL: URL?
    public let joinedAt: Date?
    public let leftAt: Date?
    /// Time spent in the call. `nil` when the SDK reports none.
    public let durationSeconds: Int?

    public init(id: String, name: String, avatarURL: URL? = nil, joinedAt: Date? = nil,
                leftAt: Date? = nil, durationSeconds: Int? = nil) {
        self.id = id
        self.name = name
        self.avatarURL = avatarURL
        self.joinedAt = joinedAt
        self.leftAt = leftAt
        self.durationSeconds = durationSeconds
    }
}

/// One recording of a call, for the details screen's Recording tab.
public struct ChatCallRecording: Identifiable, Equatable, Sendable {
    /// The recording id (`rid`).
    public let id: String
    public let url: URL?
    public let startedAt: Date?
    public let durationSeconds: Int?

    public init(id: String, url: URL? = nil, startedAt: Date? = nil, durationSeconds: Int? = nil) {
        self.id = id
        self.url = url
        self.startedAt = startedAt
        self.durationSeconds = durationSeconds
    }
}

/// One row of the call log.
///
/// Identity is the **session**, not the instance (ledger CA19: the Calls SDK's `CallLog` has
/// no equality, so Android's diffing treats every refreshed row as new).
public struct ChatCallLog: Identifiable, Equatable, Sendable {
    public var id: String { sessionID }
    public let sessionID: String
    public let initiator: ChatCallParty
    /// A user for a 1:1 call, the group for a group call.
    public let receiver: ChatCallParty
    public let kind: CallKind
    public let status: ChatCallLogStatus
    public let category: ChatCallCategory
    /// Decided once, when the log is made, with ``ChatCallDirection/of(initiatorUID:status:loggedInUID:)``
    /// — so a fixture and the mapper cannot disagree about it.
    public let direction: ChatCallDirection
    public let initiatedAt: Date
    public let endedAt: Date?
    public let durationSeconds: Int?
    public let participants: [ChatCallParticipant]
    public let recordings: [ChatCallRecording]

    public init(sessionID: String, initiator: ChatCallParty, receiver: ChatCallParty,
                kind: CallKind, status: ChatCallLogStatus, category: ChatCallCategory = .call,
                direction: ChatCallDirection, initiatedAt: Date, endedAt: Date? = nil,
                durationSeconds: Int? = nil, participants: [ChatCallParticipant] = [],
                recordings: [ChatCallRecording] = []) {
        self.sessionID = sessionID
        self.initiator = initiator
        self.receiver = receiver
        self.kind = kind
        self.status = status
        self.category = category
        self.direction = direction
        self.initiatedAt = initiatedAt
        self.endedAt = endedAt
        self.durationSeconds = durationSeconds
        self.participants = participants
        self.recordings = recordings
    }

    public var isGroupCall: Bool { receiver.isGroup }

    /// The party the row is about: the group for a group call; otherwise whoever is not the
    /// logged-in user — the receiver of my own call, the initiator of anyone else's. v5
    /// (`CometChatCallLogs.swift:256-262` on master-v5) and Android (`CallLogsUtils.kt:84-128`)
    /// agree on this.
    public var counterpart: ChatCallParty {
        if isGroupCall { return receiver }
        return direction == .outgoing ? receiver : initiator
    }
}

public struct CallLogsError: Equatable, Sendable {
    public let message: String
    public init(_ message: String) { self.message = message }
}

/// One value, not `isLoading` / `items` / `error` flags — the Groups shape
/// (`Models/Group.swift`).
///
/// Android's `CallLogsUIState` has four cases; `.paginating` is the 44 pt footer spinner iOS
/// shows while the next page loads, as v5 does (ledger CA22).
public enum CallLogsState: Equatable, Sendable {
    case loading
    case populated([ChatCallLog], hasMore: Bool)
    case paginating([ChatCallLog])
    case empty
    case error(CallLogsError)

    public var logs: [ChatCallLog] {
        switch self {
        case .populated(let logs, _), .paginating(let logs): return logs
        case .loading, .empty, .error: return []
        }
    }
}

/// What the call log asks for — the Kit's request builder (plan D12), mapped onto the Calls
/// SDK's `CallLogsRequest.CallLogsBuilder` by the bridge.
///
/// A value, so the caller's copy is never changed by the Kit (ledger CA2: Android forces
/// `callCategory = call` onto the integrator's own builder). `category` defaults to `call`;
/// a caller who wants meetings says so.
public struct CallLogsQuery: Equatable, Sendable {
    /// Rows per page. The Calls SDK's default is 30.
    public var limit: Int
    public var kind: CallKind?
    public var status: ChatCallLogStatus?
    public var direction: ChatCallDirection?
    public var hasRecording: Bool?
    /// Only calls with this user (the details screen's History tab).
    public var uid: String?
    /// Only calls in this group.
    public var guid: String?
    public var category: ChatCallCategory

    public init(limit: Int = 30, kind: CallKind? = nil, status: ChatCallLogStatus? = nil,
                direction: ChatCallDirection? = nil, hasRecording: Bool? = nil,
                uid: String? = nil, guid: String? = nil, category: ChatCallCategory = .call) {
        self.limit = limit
        self.kind = kind
        self.status = status
        self.direction = direction
        self.hasRecording = hasRecording
        self.uid = uid
        self.guid = guid
        self.category = category
    }
}
