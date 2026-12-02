#if canImport(CometChatCallsSDK)
import Foundation
import CometChatSDK
import CometChatCallsSDK

/// The Calls SDK's call logs — one of the few files that import it
/// (plans/ios-uikit-v6-calls/CometChatCore.md §6). The SDK calls are in `CallLogsSDK`, whose
/// functions are not actor-isolated, so their callbacks are not either.
extension CallLogsBackend {
    static var sdk: CallLogsBackend {
        CallLogsBackend(
            isAvailable: true,
            makeCursor: { query in
                // Held by the cursor for the store's life: the SDK drops a response whose
                // request object has gone (`guard let strongSelf = self`).
                let request = SDKBox(CallLogsSDK.request(for: query))
                return CallLogsCursor { await CallLogsSDK.fetchNext(request) }
            },
            loggedInUID: { CometChat.getLoggedInUser()?.uid })
    }
}

enum CallLogsSDK {

    /// The Kit's query as the SDK's builder. The default category is `call`, and the caller's
    /// value is never changed (ledger CA2). The SDK has no "missed" direction: a missed filter
    /// is incoming calls with the `missed` status, unless a status was given.
    static func request(for query: CallLogsQuery) -> CallLogsRequest {
        var builder = CallLogsRequest.CallLogsBuilder()
            .set(limit: query.limit)
            .set(callCategory: query.category == .meet ? .meet : .call)
        if let kind = query.kind { builder = builder.set(callType: kind == .video ? .video : .voice) }
        if let status = query.status.flatMap(sdkStatus) { builder = builder.set(callStatus: status) }
        switch query.direction {
        case .outgoing: builder = builder.set(callDirection: .outgoing)
        case .incoming: builder = builder.set(callDirection: .incoming)
        case .missed:
            builder = builder.set(callDirection: .incoming)
            if query.status == nil { builder = builder.set(callStatus: .missed) }
        case nil: break
        }
        if let hasRecording = query.hasRecording { builder = builder.set(hasRecording: hasRecording) }
        if let uid = query.uid { builder = builder.set(uid: uid) }
        if let guid = query.guid { builder = builder.set(guid: guid) }
        return builder.build()
    }

    static func fetchNext(_ request: SDKBox<CallLogsRequest>) async
        -> Result<[CallLogsPageItem], CometChatError> {
        await awaitCallback(timeout: .seconds(30), fallback: .failure(.callsTimeout("call logs"))) { resume in
            request.value.fetchNext(onSuccess: { logs in
                resume(.success(logs.map { CallLogsPageItem(raw: raw($0), sdk: SDKBox($0)) }))
            }, onError: { error in
                resume(.failure(CometChatError(callsException: error)))
            })
        }
    }

    static func raw(_ log: CallLog) -> RawCallLog {
        RawCallLog(
            sessionID: log.sessionID,
            initiator: party(log.initiator),
            receiver: party(log.receiver),
            kind: log.type == .video ? .video : .voice,
            status: status(log.status),
            category: log.mode == .meet ? .meet : .call,
            initiatedAt: log.initiatedAt,
            endedAt: log.endedAt,
            totalMinutes: log.totalDurationInMinutes,
            participants: log.participants.map {
                RawCallLog.Participant(uid: $0.uid, name: $0.name, avatar: $0.avatar,
                                       joinedAt: $0.joinedAt, leftAt: $0.leftAt,
                                       minutes: $0.totalDurationInMinutes)
            },
            recordings: log.recordings.map {
                RawCallLog.Recording(rid: $0.rid, url: $0.recordingURL, startTime: $0.startTime,
                                     duration: $0.duration)
            })
    }

    private static func party(_ entity: CallEntity) -> RawCallLog.Party {
        if let group = entity as? CallGroup {
            return RawCallLog.Party(id: group.guid, name: group.name, avatar: group.icon, isGroup: true)
        }
        if let user = entity as? CallUser {
            return RawCallLog.Party(id: user.uid, name: user.name, avatar: user.avatar, isGroup: false)
        }
        return RawCallLog.Party(id: "", name: entity.name, avatar: nil, isGroup: false)
    }

    private static func status(_ status: CallStatus) -> ChatCallLogStatus {
        switch status {
        case .ongoing: return .ongoing
        case .busy: return .busy
        case .rejected: return .rejected
        case .cancelled: return .cancelled
        case .ended: return .ended
        case .unanswered: return .unanswered
        case .initiated: return .initiated
        case .missed: return .missed
        @unknown default: return .unknown
        }
    }

    private static func sdkStatus(_ status: ChatCallLogStatus) -> CallStatus? {
        switch status {
        case .ongoing: return .ongoing
        case .busy: return .busy
        case .rejected: return .rejected
        case .cancelled: return .cancelled
        case .ended: return .ended
        case .unanswered: return .unanswered
        case .initiated: return .initiated
        case .missed: return .missed
        case .unknown: return nil
        }
    }
}
#endif
