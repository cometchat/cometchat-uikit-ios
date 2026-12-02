import Foundation

// The meeting (group call) message's reading (bubbles.md §4.9). A meeting is a `custom/meeting`
// message whose `customData` carries `callType` and the session id; the bubble draws a glyph by
// direction and kind, a title, a date and Join. Behaviour is Compose's `extractMeetCallData`
// (`CometChatMeetCallBubble.kt:317-362`) and, for the UIKit toolkit, Kotlin's `setMessage`
// (`meetcallbubble/CometChatMeetCallBubble.kt:205-255`). Pure values: the mapper builds the
// strings (B9) and the bubble reads the type, so the two toolkits read one decision.

/// Compose's four meeting types (`CometChatMeetCallBubble.kt:49-54`): the glyph follows it.
public enum MeetCallType: CaseIterable, Hashable, Sendable {
    case voiceIncoming, voiceOutgoing, videoIncoming, videoOutgoing

    /// Compose's `when` (`CometChatMeetCallBubble.kt:331-336`).
    public static func of(isVideo: Bool, isIncoming: Bool) -> MeetCallType {
        switch (isVideo, isIncoming) {
        case (true, true): .videoIncoming
        case (true, false): .videoOutgoing
        case (false, true): .voiceIncoming
        case (false, false): .voiceOutgoing
        }
    }

    /// `isVideoMeetCall` (`CometChatMeetCallBubble.kt:402-404`).
    public var isVideo: Bool { self == .videoIncoming || self == .videoOutgoing }
    /// `isIncomingMeetCall` (`CometChatMeetCallBubble.kt:412-414`).
    public var isIncoming: Bool { self == .voiceIncoming || self == .videoIncoming }

    /// The bubble's spoken description — Compose's hardcoded English
    /// (`CometChatMeetCallBubble.kt:178-183`; android-bugs.md L159). The Kotlin bubble has none.
    public func composeAccessibilityDescription(title: String) -> String {
        switch self {
        case .voiceIncoming: "Incoming voice call: \(title)"
        case .voiceOutgoing: "Outgoing voice call: \(title)"
        case .videoIncoming: "Incoming video call: \(title)"
        case .videoOutgoing: "Outgoing video call: \(title)"
        }
    }
}

/// How both Android toolkits read a meeting's `customData`.
public enum MeetCall {
    /// `callType` — `"video"` is a video meeting, anything else (absent included) a voice one
    /// (`optString("callType", CALL_TYPE_AUDIO)`, `CometChatMeetCallBubble.kt:322-324`).
    public static let callTypeKey = "callType"
    /// The key the bubble reads its session id from: `"sessionId"` (`CometChatMeetCallBubble.kt:339`;
    /// Kotlin `:229`). The Kit **writes** `"sessionID"` (`UIKitConstants.CALL_SESSION_ID`,
    /// `CallButtonsDataSourceImpl.kt:78`; `CallButtonsStore.meetingMessage`), so a Kit-sent meeting
    /// hands Join an empty id (android-bugs.md L155).
    public static let sessionIDKey = "sessionId"
    /// An optional title in `customData`.
    public static let titleKey = "title"

    /// Whether `payload` is a video meeting.
    public static func isVideo(_ payload: CustomPayload?) -> Bool {
        (payload?.optString(callTypeKey) ?? "audio") == "video"
    }

    /// The id Join raises: `optString("sessionId", "")` — empty for every meeting the Kit sends
    /// (L155).
    public static func sessionID(_ payload: CustomPayload?) -> String {
        payload?.optString(sessionIDKey) ?? ""
    }

    /// The SwiftUI mapper's title — Compose's `optString("title", null) ?: <English>`: the
    /// `title` whenever the key is there, even empty, else ``composeDefaultTitle(isVideo:)``
    /// (`CometChatMeetCallBubble.kt:342-343`; L156).
    public static func composeTitle(_ payload: CustomPayload?, isVideo: Bool) -> String {
        payload?.optString(titleKey) ?? composeDefaultTitle(isVideo: isVideo)
    }

    /// The title Compose falls back to when `customData` has no `title` — hardcoded English in
    /// every locale (`CometChatMeetCallBubble.kt:342-343`; android-bugs.md L156). The Kotlin
    /// toolkit localises "Video Call" / "Audio Call" instead (``viewTitle(_:isVideo:)``).
    public static func composeDefaultTitle(isVideo: Bool) -> String { isVideo ? "Video Call" : "Voice Call" }

    /// The UIKit mapper's title — Kotlin's: a non-empty `title`, else the localised "Video Call" /
    /// "Audio Call" (`meetcallbubble/CometChatMeetCallBubble.kt:232-237`).
    public static func viewTitle(_ payload: CustomPayload?, isVideo: Bool) -> String {
        if let title = payload?.optString(titleKey), !title.isEmpty { return title }
        return isVideo ? CometChatStrings.meetingVideoCallTitle : CometChatStrings.meetingAudioCallTitle
    }

    /// The pattern both toolkits format the date with (`CometChatMeetCallBubble.kt:374`; Kotlin
    /// `:293`) — fixed: always 12-hour, whatever the device's setting, and never the list's
    /// `timeFormat` / `dateTimeFormatter` (android-bugs.md L157). v5 draws the same pattern
    /// (`CallingExtensionDecorator.swift:274`).
    public static let datePattern = "dd MMM, hh:mm a"

    /// The subtitle — `sentAt` in ``datePattern``, in the device's locale and time zone as
    /// `SimpleDateFormat(…, Locale.getDefault())` formats it.
    public static func dateText(_ sentAt: Date, locale: Locale = .current, timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = timeZone
        formatter.dateFormat = datePattern
        return formatter.string(from: sentAt)
    }
}

extension ChatMessage {
    /// Compose's meeting type for a meeting message — `nil` on every other kind. Video when
    /// `callType == "video"`; incoming unless the logged-in user sent it, which the mapper records
    /// as ``ChatCall/initiatedByMe`` on ``call`` (`CometChatMeetCallBubble.kt:327-336`). A meeting
    /// the mapper sent without facts reads as incoming.
    ///
    /// The direction is the **sender's**, not the row's alignment: the glyph points out for my own
    /// meeting even where the row is drawn incoming (android-bugs.md L158).
    public var meetCallType: MeetCallType? {
        guard kind == .meeting else { return nil }
        return MeetCallType.of(isVideo: MeetCall.isVideo(custom), isIncoming: !(call?.initiatedByMe ?? false))
    }
}
