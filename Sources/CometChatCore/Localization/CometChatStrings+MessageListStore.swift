import Foundation

// The UIKit mapper's localised bubble strings — Android's keys and translations at ff3d94b42.
// The Kotlin toolkit takes these from its string resources; Compose hardcodes English for the
// same places, which the SwiftUI mapper copies as values, not keys (android-bugs.md L19, L151).
// `cometchat_edited`, `cometchat_replies` and `cometchat_text_translated` come from
// chatuikit-compose's resources; the call labels exist only in chatuikit-kotlin's, which is the
// toolkit that shows them.

extension CometChatStrings {
    /// "Edited" — `cometchat_edited` (Kotlin `multiattachment/MultiAttachmentUtils.kt:261`,
    /// `textbubble/CometChatTextBubble.kt:241` through its layout).
    public static var edited: String { s("cometchat_edited", "Edited") }

    /// The thread row's "N replies" for the UIKit toolkit — Kotlin's
    /// `"${replyCount} ${getString(cometchat_reply | cometchat_replies)}"`
    /// (`InternalContentRenderer.kt:1236-1238`): the number, a space, then "Reply" for one and
    /// "Replies" otherwise.
    public static func threadReplyCount(_ count: Int) -> String {
        "\(count) " + (count == 1 ? s("cometchat_reply", "Reply") : s("cometchat_replies", "Replies"))
    }

    /// The label over a translation — `cometchat_text_translated` (Kotlin
    /// `res/layout/cometchat_text_bubble.xml:150`).
    public static var textTranslated: String { s("cometchat_text_translated", "Text Translated") }

    /// Kotlin's call row labels (`callactionbubble/CometChatCallActionBubble.kt:200-218`).
    public static var missedVideoCall: String { s("cometchat_missed_video_call", "Missed Video Call") }
    public static var missedVoiceCall: String { s("cometchat_missed_voice_call", "Missed Voice Call") }
    public static var incomingVideoCall: String { s("cometchat_incoming_video_call", "Incoming Video Call") }
    public static var incomingVoiceCall: String { s("cometchat_incoming_voice_call", "Incoming Voice Call") }
    public static var outgoingVideoCall: String { s("cometchat_outgoing_video_call", "Outgoing Video Call") }
    public static var outgoingVoiceCall: String { s("cometchat_outgoing_voice_call", "Outgoing Voice Call") }
    public static var videoCallLabel: String { s("cometchat_video_call", "Video Call") }
    public static var voiceCallLabel: String { s("cometchat_voice_call", "Voice Call") }
}
