import Foundation

// The meeting bubble's strings — Android's keys and translations (chatuikit-compose
// `values*/strings.xml` at ff3d94b42). The title and date are the mapper's
// (`MessageText.meetingTitle` / `.meetingDate`, bubbles.md B9); Compose's English title and
// spoken description are `MeetCall` / `MeetCallType` values, not keys (android-bugs.md L156, L159).

extension CometChatStrings {
    /// The Join button — `cometchat_join` (Compose `CometChatMeetCallBubble.kt:293`; Kotlin
    /// `cometchat_meet_call_bubble.xml:97`).
    public static var meetingJoin: String { s("cometchat_join", "Join") }
    /// The UIKit mapper's title for a video meeting without one — `cometchat_video_call`
    /// (Kotlin `meetcallbubble/CometChatMeetCallBubble.kt:234`).
    public static var meetingVideoCallTitle: String { s("cometchat_video_call", "Video Call") }
    /// The UIKit mapper's title for a voice meeting without one — `cometchat_audio_call`
    /// (Kotlin `:234`, `:249`).
    public static var meetingAudioCallTitle: String { s("cometchat_audio_call", "Audio Call") }
}
