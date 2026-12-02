import Foundation

// The pinned-messages screen's own strings (plans/ios-uikit-v6-pinnedmessages, gaps §F) —
// Android's Kotlin keys and translations (`chatuikit-kotlin` `values*/strings.xml` at
// ff3d94b42), imported with `scripts/import-android-strings.py --module chatuikit-kotlin`. The
// confirmation, the toasts and the error state reuse keys the message list and Conversations
// already imported.

extension CometChatStrings {

    /// `cometchat_pinned_messages` — the screen's title (`CometChatPinnedMessages.kt:84`). Not the
    /// header's menu row, which is `cometchat_pinned_messages_header`, "Pinned messages".
    public static var pinnedMessagesTitle: String { s("cometchat_pinned_messages", "Pinned Messages") }

    /// `cometchat_no_pinned_messages` — the empty state's title (`cometchat_pinned_messages.xml:38`).
    public static var noPinnedMessages: String { s("cometchat_no_pinned_messages", "No pinned messages yet") }

    /// `cometchat_no_pinned_messages_subtitle` — the empty state's subtitle (`:47`).
    public static var noPinnedMessagesSubtitle: String {
        s("cometchat_no_pinned_messages_subtitle", "Pin important messages to keep them easy to find.")
    }

    /// `cometchat_unpin_message` — the trailing swipe action's title (plan D6). Android draws no
    /// swipe; the key is the one its strings carry for this wording (`values/strings.xml:255`),
    /// and v5's swipe says the same.
    public static var unpinMessage: String { s("cometchat_unpin_message", "Unpin message") }

    /// `cometchat_you` — an own row's name (`PinnedMessagesAdapter.kt:212`).
    public static var pinnedMessageYou: String { s("cometchat_you", "You") }
}
