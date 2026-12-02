import Foundation

/// The thread header's one text decision — the bar's count (CometChatCore.md §4). Compose's
/// `formatReplyCount` (`CometChatThreadHeader.kt:528-532`) and Kotlin's `updateReplyCount`
/// (`:364-372`): the number, a space, then `cometchat_reply` for one and `cometchat_replies`
/// otherwise — "0 Replies" included (android-bugs.md TH-A15). Both toolkits read it through
/// ``ThreadHeaderState/replyCountText``, so neither pluralises.
enum ThreadHeaderText {
    static func replyCount(_ count: Int) -> String {
        CometChatStrings.threadReplyCount(count)
    }
}
