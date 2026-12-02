import Foundation

// The message list's reply, reactions and thread strings — Android's keys and translations
// (chatuikit-compose `values*/strings.xml` at ff3d94b42). "1 Reply" / "N Replies" is not here:
// it is the mapper's `MessageText.replyCount`, Compose's hardcoded English on the SwiftUI side
// (android-bugs.md L19).

extension CometChatStrings {
    /// The reactions footer's add-reaction button — `cometchat_a11y_add_reaction`
    /// (Compose `InternalContentRenderer.kt:2312`).
    public static var addReaction: String { s("cometchat_a11y_add_reaction", "Add reaction") }
    /// The thread indicator's icon — `cometchat_a11y_thread_replies`
    /// (Compose `InternalContentRenderer.kt:1991`).
    public static var threadReplies: String { s("cometchat_a11y_thread_replies", "Thread replies") }
}
