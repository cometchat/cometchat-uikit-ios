import Foundation

// The notification feed's strings (notificationfeed/plan.md §5 NF-D16). Android hardcodes every
// one of its feed strings (NF-A1); where an Android key with the same English exists it is reused,
// the title is v5's `notifications`, and the four with no key anywhere are new
// `cometchat_notification_feed_*` keys carrying Android's English, in all 19 locales.

extension CometChatStrings {

    /// The header — "Notifications" (v5's `notifications`, V5F `:83`; Android's literal, CF `:62`).
    public static var notifications: String { s("notifications", "Notifications") }

    /// The first chip — "All" (`cometchat_all`; Android's literal, VM `:618`).
    public static var notificationFeedAll: String { s("cometchat_all", "All") }

    /// The empty state's title (CS `:68`; KF `:173`).
    public static var notificationFeedEmptyTitle: String {
        s("cometchat_notification_feed_empty_title", "Nothing here yet")
    }

    /// The empty state's subtitle (CS `:69`; KF `:181`).
    public static var notificationFeedEmptySubtitle: String {
        s("cometchat_notification_feed_empty_subtitle", "New activity will appear here when available.")
    }

    /// The pagination footer's error line (CL `:128`; KA `:425`).
    public static var notificationFeedLoadMoreFailed: String {
        s("cometchat_notification_feed_load_more_failed", "Couldn't load more")
    }

    /// The pagination footer's retry line (CL `:134`; KA `:434`) — `cometchat_attachment_tap_to_retry`.
    public static var notificationFeedTapToRetry: String { attachmentTapToRetry }

    /// An item with no card (CI `:131`; KA `:183`).
    public static var notificationFeedUnableToDisplay: String {
        s("cometchat_notification_feed_unable_to_display", "Unable to display notification")
    }

    /// The loading state's accessibility label (`cometchat_a11y_loading_notifications`, CS `:27`).
    public static var a11yLoadingNotifications: String {
        s("cometchat_a11y_loading_notifications", "Loading notifications")
    }

    /// A row's accessibility label (`cometchat_a11y_notification_from`, CI `:44`).
    public static func a11yNotificationFrom(_ category: String) -> String {
        String(format: s("cometchat_a11y_notification_from", "Notification from %@"), category)
    }
}
