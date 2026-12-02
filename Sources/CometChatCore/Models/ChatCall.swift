import Foundation

// A call message's facts, and Compose's reading of them (bubbles.md §4.8). The mapper fills
// `ChatMessage.call` from the SDK's `Call`; the call bubble picks its glyph and colour from
// those facts, by v5's rule, and never parses its label (B9; L311). Kept as facts rather than as Compose's
// answer so the UIKit toolkit can read the same value the Kotlin way.

/// What the SDK says about a call message: its status and whether the logged-in user placed it.
public struct ChatCall: Hashable, Sendable {

    /// The SDK's call status — `CometChatConstants.CALL_STATUS_*` on Android, `CometChat.callStatus`
    /// on iOS. The raw values are the wire names.
    public enum Status: String, CaseIterable, Hashable, Sendable {
        case initiated, ongoing, unanswered, rejected, busy, cancelled, ended
    }

    /// `nil` when the SDK sends a status this list does not know.
    public let status: Status?
    /// The call's initiator is the logged-in user.
    public let initiatedByMe: Bool

    public init(status: Status?, initiatedByMe: Bool) {
        self.status = status
        self.initiatedByMe = initiatedByMe
    }

    /// From the initiator's uid, compared as Kotlin compares it — `initiatorUid == loggedInUserId`,
    /// so two `nil`s are equal (`CallTypeUtils.kt:28-30`, `:59`).
    public init(status: Status?, initiatorUID: String?, currentUserUID: String?) {
        self.init(status: status, initiatedByMe: initiatorUID == currentUserUID)
    }

    // iOS v5's call row (`CallingExtensionDecorator.getCallActionBubble`, 5.2.3 = `master-v5`):
    // the glyph and the missed colour follow the status, as the label does (ENG-40715;
    // android-bugs.md L311). `package` so both toolkits draw one rule without widening the API.

    /// v5's SF Symbol: by who placed the call while `initiated`; down-left for `unanswered` and
    /// `busy` on both sides; plain `phone` / `video` otherwise. v5 draws no glyph for an unknown
    /// status; here it is plain, as its "Call Cancelled" label is.
    package func symbolName(isVideo: Bool) -> String {
        let incoming = isVideo ? "arrow.down.left.video" : "phone.arrow.down.left"
        switch status {
        case .initiated?: return initiatedByMe ? (isVideo ? "arrow.up.right.video" : "phone.arrow.up.right") : incoming
        case .unanswered?, .busy?: return incoming
        default: return isVideo ? "video" : "phone"
        }
    }

    /// v5 draws an `unanswered` call in the missed colours on both sides.
    package var isMissed: Bool { status == .unanswered }
}

/// Compose's six call-row types (`CallTypeUtils.kt:12-19`). Compose's reading only: both toolkits'
/// call rows take their glyph and colour from `ChatCall` (v5's rule, L311).
public enum CallActionType: CaseIterable, Hashable, Sendable {
    case audioIncoming, audioOutgoing, videoIncoming, videoOutgoing, audioMissed, videoMissed

    /// Compose's `getCallType` (`CallTypeUtils.kt:49-85`), total: missed is `unanswered` where we
    /// did not place the call; every other status — ongoing, rejected, busy, cancelled, ended,
    /// unknown — is read as incoming or outgoing by who placed it (android-bugs.md L150).
    public static func of(isVideo: Bool, status: ChatCall.Status?, initiatedByMe: Bool) -> CallActionType {
        if status == .unanswered && !initiatedByMe { return isVideo ? .videoMissed : .audioMissed }
        if initiatedByMe { return isVideo ? .videoOutgoing : .audioOutgoing }
        return isVideo ? .videoIncoming : .audioIncoming
    }

    /// `isMissedCall` (`CallTypeUtils.kt:93-95`) — the error colour's switch.
    public var isMissed: Bool { self == .audioMissed || self == .videoMissed }
    /// `isVideoCall` (`CallTypeUtils.kt:103-107`).
    public var isVideo: Bool { self == .videoIncoming || self == .videoOutgoing || self == .videoMissed }
    /// `isIncomingCall` (`CallTypeUtils.kt:115-117`) — a missed call is not "incoming".
    public var isIncoming: Bool { self == .audioIncoming || self == .videoIncoming }

    /// The row's label as Compose shows it — hardcoded English in every locale
    /// (`CometChatCallActionBubble.kt:187-195`; android-bugs.md L151). Compose's reading only: both
    /// toolkits' `MessageText.action` for a call follows Kotlin's status rule instead (L311).
    public var composeStatusText: String {
        switch self {
        case .audioIncoming: "Incoming voice call"
        case .audioOutgoing: "Outgoing voice call"
        case .videoIncoming: "Incoming video call"
        case .videoOutgoing: "Outgoing video call"
        case .audioMissed: "Missed voice call"
        case .videoMissed: "Missed video call"
        }
    }
}
