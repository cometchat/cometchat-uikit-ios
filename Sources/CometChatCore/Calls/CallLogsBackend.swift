import Foundation

/// One call log as the Calls SDK reports it, copied field by field by the bridge — so turning
/// it into a ``ChatCallLog`` is pure and testable without the SDK
/// (plans/ios-uikit-v6-calls/CometChatCore.md §6).
struct RawCallLog: Sendable {
    struct Party: Sendable {
        var id: String
        var name: String
        var avatar: String?
        var isGroup: Bool
    }
    struct Participant: Sendable {
        var uid: String?
        var name: String?
        var avatar: String?
        var joinedAt: Int?
        var leftAt: Int?
        var minutes: Double?
    }
    struct Recording: Sendable {
        var rid: String?
        var url: String?
        var startTime: Int?
        var duration: Double?
    }

    var sessionID: String
    var initiator: Party
    var receiver: Party
    var kind: CallKind
    var status: ChatCallLogStatus
    var category: ChatCallCategory
    /// Seconds, or milliseconds for a 13-digit value (Android multiplies a 10-digit one).
    var initiatedAt: Int
    var endedAt: Int?
    var totalMinutes: Double
    var participants: [Participant] = []
    var recordings: [Recording] = []
}

/// The pure half of the bridge.
enum CallLogsMapper {

    static func map(_ raw: RawCallLog, loggedInUID: String?) -> ChatCallLog {
        ChatCallLog(
            sessionID: raw.sessionID,
            initiator: party(raw.initiator),
            receiver: party(raw.receiver),
            kind: raw.kind,
            status: raw.status,
            category: raw.category,
            direction: .of(initiatorUID: raw.initiator.isGroup ? nil : raw.initiator.id,
                           status: raw.status, loggedInUID: loggedInUID),
            initiatedAt: date(raw.initiatedAt) ?? Date(timeIntervalSince1970: 0),
            endedAt: raw.endedAt.flatMap(date),
            durationSeconds: seconds(minutes: raw.totalMinutes),
            participants: raw.participants.compactMap(participant),
            recordings: raw.recordings.compactMap(recording))
    }

    /// An instant the SDK reports as epoch seconds — or, if it is too large to be seconds,
    /// milliseconds. `nil` for 0 or less.
    static func date(_ value: Int) -> Date? {
        guard value > 0 else { return nil }
        let seconds = value > 99_999_999_999 ? Double(value) / 1000 : Double(value)
        return Date(timeIntervalSince1970: seconds)
    }

    /// Whole seconds from the SDK's minutes. `nil` for none.
    static func seconds(minutes: Double?) -> Int? {
        guard let minutes, minutes > 0 else { return nil }
        return Int((minutes * 60).rounded())
    }

    private static func party(_ raw: RawCallLog.Party) -> ChatCallParty {
        ChatCallParty(id: raw.id, name: raw.name, avatarURL: url(raw.avatar), isGroup: raw.isGroup)
    }

    private static func participant(_ raw: RawCallLog.Participant) -> ChatCallParticipant? {
        guard let uid = raw.uid, !uid.isEmpty else { return nil }
        return ChatCallParticipant(id: uid, name: raw.name ?? "", avatarURL: url(raw.avatar),
                                   joinedAt: raw.joinedAt.flatMap(date),
                                   leftAt: raw.leftAt.flatMap(date),
                                   durationSeconds: seconds(minutes: raw.minutes))
    }

    private static func recording(_ raw: RawCallLog.Recording) -> ChatCallRecording? {
        guard let rid = raw.rid, !rid.isEmpty else { return nil }
        return ChatCallRecording(id: rid, url: url(raw.url),
                                 startedAt: raw.startTime.flatMap(date),
                                 durationSeconds: raw.duration.map { Int($0.rounded()) })
    }

    private static func url(_ string: String?) -> URL? {
        guard let string, !string.isEmpty else { return nil }
        return URL(string: string)
    }
}

/// One fetched row and the SDK object behind it (for `CallLogsStore.sdkCallLog(for:)`).
struct CallLogsPageItem: Sendable {
    let raw: RawCallLog
    let sdk: SDKBox<AnyObject>?
}

/// One paging request. The Calls SDK's `CallLogsRequest` is stateful — each `fetchNext`
/// asks for the following page — and it advances its page **before** the network call and
/// not back on failure, so a failed request is never retried: the store starts a new one.
@MainActor
final class CallLogsCursor {
    let next: @MainActor () async -> Result<[CallLogsPageItem], CometChatError>
    init(next: @escaping @MainActor () async -> Result<[CallLogsPageItem], CometChatError>) {
        self.next = next
    }
}

/// The Calls SDK behind the call-log stores, injectable for tests.
@MainActor
struct CallLogsBackend {
    var isAvailable: Bool
    var makeCursor: @MainActor (_ query: CallLogsQuery) -> CallLogsCursor
    var loggedInUID: @MainActor () -> String?

    static var current: CallLogsBackend {
        #if canImport(CometChatCallsSDK)
        return .sdk
        #else
        return .unavailable
        #endif
    }

    static var unavailable: CallLogsBackend {
        CallLogsBackend(isAvailable: false,
                        makeCursor: { _ in CallLogsCursor { .failure(.callsUnavailable) } },
                        loggedInUID: { nil })
    }
}
