import Foundation
import CometChatSDK

/// The meeting a `meeting` message is about, read the way the Kit writes it —
/// `customData["sessionID"]` (`CallButtonsStore.meetingMessage`). Not through the bubble's
/// `MeetCall.sessionID`, which reads Compose's `sessionId` and so hands Join an empty id
/// (android-bugs.md L155, ruled "Leave"). Both toolkits' default Join and group call read it.
package struct MeetingSession: Equatable {
    package static let sessionIDKey = "sessionID"

    package let sessionID: String
    package let kind: CallKind

    package init(sessionID: String, kind: CallKind) {
        self.sessionID = sessionID
        self.kind = kind
    }
}

extension MeetingSession {
    /// From the SDK message the call buttons sent.
    package init?(_ message: BaseMessage) {
        guard let data = (message as? CustomMessage)?.customData,
              let sessionID = data[Self.sessionIDKey] as? String, !sessionID.isEmpty else { return nil }
        self.sessionID = sessionID
        self.kind = (data[MeetCall.callTypeKey] as? String) == "video" ? .video : .voice
    }

    /// From a row of the message list.
    package init?(_ payload: CustomPayload?) {
        guard case .string(let sessionID)? = payload?.data[Self.sessionIDKey], !sessionID.isEmpty else {
            return nil
        }
        self.sessionID = sessionID
        self.kind = MeetCall.isVideo(payload) ? .video : .voice
    }
}
