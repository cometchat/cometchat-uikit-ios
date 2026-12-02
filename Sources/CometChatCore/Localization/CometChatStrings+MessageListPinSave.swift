import Foundation

// Pin and save's strings (plan D10; states 43, 44) — Android's keys and translations
// (chatuikit-compose `values*/strings.xml` at ff3d94b42), imported with
// `scripts/import-android-strings.py`. A file of its own so the list's parallel branches do not
// collide. The confirm buttons reuse the options' titles (`optionUnpin`, `optionUnsave`) and
// `cancel`, as Compose does (`CometChatMessageList.kt:2215-2235`).

extension CometChatStrings {

    // MARK: Confirmation (`CometChatMessageList.kt:2206-2248`)

    /// `cometchat_unpin_message_confirm_title`.
    public static var unpinMessageConfirmTitle: String { s("cometchat_unpin_message_confirm_title", "Unpin Message") }
    /// `cometchat_unpin_message_confirm_body`.
    public static var unpinMessageConfirmBody: String {
        s("cometchat_unpin_message_confirm_body", "Do you want to unpin this message?")
    }
    /// `cometchat_unsave_message_confirm_title`.
    public static var unsaveMessageConfirmTitle: String { s("cometchat_unsave_message_confirm_title", "Unsave Message") }
    /// `cometchat_unsave_message_confirm_body`.
    public static var unsaveMessageConfirmBody: String {
        s("cometchat_unsave_message_confirm_body", "Do you want to unsave this message?")
    }

    // MARK: Success toasts (`:2519-2524`)

    /// `cometchat_message_pinned`.
    public static var messagePinned: String { s("cometchat_message_pinned", "Message pinned") }
    /// `cometchat_message_unpinned`.
    public static var messageUnpinned: String { s("cometchat_message_unpinned", "Message unpinned") }
    /// `cometchat_message_saved`.
    public static var messageSaved: String { s("cometchat_message_saved", "Message saved") }
    /// `cometchat_message_unsaved`.
    public static var messageUnsaved: String { s("cometchat_message_unsaved", "Message unsaved") }

    // MARK: Failure toasts (`:2545-2561`)

    /// `cometchat_pin_limit_reached` with the cap.
    public static func pinLimitReached(_ limit: Int) -> String {
        String(format: s("cometchat_pin_limit_reached", "You can only pin %1$d messages. Unpin one to pin another."),
               locale: .current, Int32(truncatingIfNeeded: limit))
    }
    /// `cometchat_pin_limit_reached_unknown` — the cap could not be resolved.
    public static var pinLimitReachedUnknown: String {
        s("cometchat_pin_limit_reached_unknown", "Pinned message limit reached. Unpin one to pin another.")
    }
    /// `cometchat_save_limit_reached` with the cap.
    public static func saveLimitReached(_ limit: Int) -> String {
        String(format: s("cometchat_save_limit_reached", "You can save up to %1$d messages."),
               locale: .current, Int32(truncatingIfNeeded: limit))
    }
    /// `cometchat_save_limit_reached_unknown`.
    public static var saveLimitReachedUnknown: String {
        s("cometchat_save_limit_reached_unknown", "Saved message limit reached. Unsave one to save another.")
    }
    /// `cometchat_action_permission_denied`.
    public static var actionPermissionDenied: String {
        s("cometchat_action_permission_denied", "You don't have permission to perform this action.")
    }
    /// `cometchat_pin_save_generic_error`.
    public static var pinSaveGenericError: String {
        s("cometchat_pin_save_generic_error", "Something went wrong. Please try again.")
    }
}
