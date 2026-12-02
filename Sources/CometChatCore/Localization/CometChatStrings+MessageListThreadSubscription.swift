import Foundation

// The thread-subscription option's toasts (plan D9, state 44) — Android's keys and translations
// (chatuikit-compose `values*/strings.xml` at ff3d94b42; chatuikit-kotlin carries the same five).
// Chosen by outcome in Compose `CometChatMessageList.kt:988-1004` and Kotlin
// `CometChatMessageList.kt:4030-4047`. The option's two titles are the menu's
// (`CometChatStrings+MessageListMenu.swift`).

extension CometChatStrings {
    /// "Subscribed. You'll be notified about new replies in this thread." —
    /// `cometchat_thread_subscribed_toast`: a reply's thread was followed.
    public static var threadSubscribedToast: String {
        s("cometchat_thread_subscribed_toast", "Subscribed. You'll be notified about new replies in this thread.")
    }
    /// "Subscribed. You'll be notified about new replies." —
    /// `cometchat_thread_subscribed_toast_no_replies`: a root's thread was followed.
    public static var threadSubscribedToastNoReplies: String {
        s("cometchat_thread_subscribed_toast_no_replies", "Subscribed. You'll be notified about new replies.")
    }
    /// "Unsubscribed. Notifications are off until you reply or are mentioned." —
    /// `cometchat_thread_unsubscribed_toast`: a reply's thread was unfollowed.
    public static var threadUnsubscribedToast: String {
        s("cometchat_thread_unsubscribed_toast", "Unsubscribed. Notifications are off until you reply or are mentioned.")
    }
    /// "Unsubscribed. Notifications are off until you reply or are mentioned." —
    /// `cometchat_thread_unsubscribed_toast_no_replies`: a root's thread was unfollowed. Android's
    /// English is the same as the reply's.
    public static var threadUnsubscribedToastNoReplies: String {
        s("cometchat_thread_unsubscribed_toast_no_replies",
          "Unsubscribed. Notifications are off until you reply or are mentioned.")
    }
    /// "Couldn't update. Please try again." — `cometchat_thread_subscription_failed`: the server
    /// refused the toggle.
    public static var threadSubscriptionFailed: String {
        s("cometchat_thread_subscription_failed", "Couldn't update. Please try again.")
    }
}
