import Foundation

// The thread header's bell, read by VoiceOver — Android's keys and translations
// (`chatuikit-compose` / `chatuikit-kotlin` `values*/strings.xml` at fd4ae7b16), imported with
// `scripts/import-android-strings.py`. **Action-labelled**: the label says what a tap does, as
// Compose's (`CometChatThreadHeader.kt:503-506`) and Kotlin's (`:433-436`) do — not v5's
// state-labelled "Following" (threadheader plan TH-Q2). Public because a host's own top-bar bell
// reads them too, as the Kotlin apps read the Kit's resources (batch plan §6.1 A7).
//
// The bar's count is ``threadReplyCount(_:)`` (`cometchat_reply` / `cometchat_replies`), and the
// toggle's toasts are the thread-subscription option's (`CometChatStrings+MessageListThreadSubscription.swift`).

extension CometChatStrings {
    /// "Unsubscribe from thread" — `cometchat_thread_mute`: the bell's label while the thread is
    /// followed.
    public static var threadMute: String { s("cometchat_thread_mute", "Unsubscribe from thread") }

    /// "Subscribe to thread" — `cometchat_thread_unmute`: the bell's label while the thread is not
    /// followed.
    public static var threadUnmute: String { s("cometchat_thread_unmute", "Subscribe to thread") }
}
