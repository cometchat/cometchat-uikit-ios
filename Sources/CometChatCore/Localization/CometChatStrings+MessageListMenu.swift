import Foundation

// The message list's option menu (plan D11, state 41) — Android's keys and translations
// (chatuikit-compose `values*/strings.xml` at ff3d94b42; `cometchat_mark_unread` is
// chatuikit-core's, the only module that defines it). The titles are the ones
// `MessageOptionsUtils` gives each option (`MessageOptionsUtils.kt:394-598`).
//
// Edit, Delete, Share and Save reuse the existing `cometchat_edit`, `cometchat_delete`,
// `cometchat_share` and `cometchat_save` keys.

extension CometChatStrings {
    /// "Reply" — `cometchat_reply` (`MessageOptionsUtils.kt:514`).
    public static var optionReply: String { s("cometchat_reply", "Reply") }
    /// "Reply In Thread" — `cometchat_reply_uppercase` (`MessageOptionsUtils.kt:398`).
    public static var optionReplyInThread: String { s("cometchat_reply_uppercase", "Reply In Thread") }
    /// "Subscribe to thread" — `cometchat_thread_subscription_subscribe` (`MessageOptionsUtils.kt:426`).
    public static var optionSubscribeToThread: String {
        s("cometchat_thread_subscription_subscribe", "Subscribe to thread")
    }
    /// "Unsubscribe from thread" — `cometchat_thread_subscription_unsubscribe` (`MessageOptionsUtils.kt:425`).
    public static var optionUnsubscribeFromThread: String {
        s("cometchat_thread_subscription_unsubscribe", "Unsubscribe from thread")
    }
    /// "Copy" — `cometchat_copy` (`MessageOptionsUtils.kt:523`).
    public static var optionCopy: String { s("cometchat_copy", "Copy") }
    /// "Edit" — `cometchat_edit` (`MessageOptionsUtils.kt:532`).
    public static var optionEdit: String { s("cometchat_edit", "Edit") }
    /// "Delete" — `cometchat_delete` (`MessageOptionsUtils.kt:541`).
    public static var optionDelete: String { s("cometchat_delete", "Delete") }
    /// "Share" — `cometchat_share` (`MessageOptionsUtils.kt:550`).
    public static var optionShare: String { s("cometchat_share", "Share") }
    /// "Translate" — `cometchat_translate` (`MessageOptionsUtils.kt:559`).
    public static var optionTranslate: String { s("cometchat_translate", "Translate") }
    /// "Info" — `cometchat_info` (`MessageOptionsUtils.kt:568`). Android quotes the value in its
    /// XML (`"Info"`), which Android's resource compiler strips; so is it here.
    public static var optionInfo: String { s("cometchat_info", "Info") }
    /// "Report" — `cometchat_report` (`MessageOptionsUtils.kt:577`).
    public static var optionReport: String { s("cometchat_report", "Report") }
    /// "Message Privately" — `cometchat_message_privately` (`MessageOptionsUtils.kt:586`).
    public static var optionMessagePrivately: String { s("cometchat_message_privately", "Message Privately") }
    /// "Mark Unread" — `cometchat_mark_unread` (`MessageOptionsUtils.kt:595`).
    public static var optionMarkUnread: String { s("cometchat_mark_unread", "Mark Unread") }
    /// "Pin" — `cometchat_pin` (`MessageOptionsUtils.kt:478`).
    public static var optionPin: String { s("cometchat_pin", "Pin") }
    /// "Unpin" — `cometchat_unpin` (`MessageOptionsUtils.kt:487`).
    public static var optionUnpin: String { s("cometchat_unpin", "Unpin") }
    /// "Save" — `cometchat_save` (`MessageOptionsUtils.kt:496`).
    public static var optionSave: String { s("cometchat_save", "Save") }
    /// "Unsave" — `cometchat_unsave` (`MessageOptionsUtils.kt:505`).
    public static var optionUnsave: String { s("cometchat_unsave", "Unsave") }
    /// The paged menu's "More" row — `cometchat_message_option_more`
    /// (`CometChatMessagePopupMenu.kt:526`).
    public static var optionMore: String { s("cometchat_message_option_more", "More") }
    /// The paged menu's "Back" row — `cometchat_message_option_back`
    /// (`CometChatMessagePopupMenu.kt:527`).
    public static var optionBack: String { s("cometchat_message_option_back", "Back") }
    /// A message row's accessibility action that opens the menu — `cometchat_a11y_more_options`.
    /// Compose's long click is TalkBack's own "long press" action; VoiceOver has none for a
    /// custom gesture, so the row names one.
    public static var messageOptionsAction: String { s("cometchat_a11y_more_options", "More options") }
}
