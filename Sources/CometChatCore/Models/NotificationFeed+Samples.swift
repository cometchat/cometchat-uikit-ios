import Foundation

// Notification feed fixtures (notificationfeed/plan.md §6) — for the storybook, previews, the
// parity harness and tests. SEMANTIC VALUES ONLY: times are dates pinned to `sampleNow`, never
// formatted text; a card is Card Schema JSON, never rendered output.

extension ChatNotificationFeedItem {

    /// "Now" for the feed samples — the message samples' `sampleNow`.
    public static let sampleNow = ChatMessage.sampleNow

    /// A Card Schema the cards renderer draws: a title, a body, and up to two buttons.
    public static func sampleCardJSON(title: String, body: String, buttons: [String] = []) -> String {
        var elements: [[String: Any]] = [
            ["id": "title", "type": "text", "content": title, "variant": "heading3"],
            ["id": "body", "type": "text", "content": body, "variant": "body"],
        ]
        for (index, label) in buttons.enumerated() {
            elements.append(["id": "button\(index)", "type": "button", "label": label,
                             "action": ["type": "openUrl", "url": "https://www.cometchat.com"]])
        }
        return NotificationFeedMapper.cardJSON(["version": "1.0", "body": elements])
    }

    static func sample(_ id: String, category: String, title: String, body: String,
                       buttons: [String] = ["View"], minutesAgo: Double, read: Bool = false,
                       cardJSON: String? = nil) -> ChatNotificationFeedItem {
        let sent = sampleNow.addingTimeInterval(-minutesAgo * 60)
        return ChatNotificationFeedItem(
            id: id, category: category, categoryID: category.lowercased(),
            cardJSON: cardJSON ?? sampleCardJSON(title: title, body: body, buttons: buttons),
            sentAt: sent, deliveredAt: sent, readAt: read ? sent.addingTimeInterval(30) : nil,
            sender: "app_system", receiver: "superhero1", receiverType: "user")
    }

    /// State 2 — three categories, newest first.
    public static let samples: [ChatNotificationFeedItem] = [
        sample("nf-1", category: "Promotions", title: "Weekend sale — 30% off",
               body: "Every plan, this weekend only.", buttons: ["Shop now", "Later"], minutesAgo: 12),
        sample("nf-2", category: "Updates", title: "Version 6 is here",
               body: "Liquid Glass, faster lists and a new feed.", minutesAgo: 95),
        sample("nf-3", category: "Reminders", title: "Your trial ends Friday",
               body: "Pick a plan to keep your history.", buttons: ["Choose a plan"], minutesAgo: 60 * 20,
               read: true),
        sample("nf-4", category: "Promotions", title: "Invite a friend",
               body: "You both get a month free.", minutesAgo: 60 * 24 * 3, read: true),
    ]

    /// State 6 — an item whose content could not be serialised: the fallback text.
    public static let sampleNoCard = sample("nf-nocard", category: "Updates", title: "", body: "",
                                            minutesAgo: 30, cardJSON: "")

    /// State 7 — a card the renderer cannot parse: the renderer's own fallback.
    public static let sampleUnparseable = sample("nf-bad", category: "Updates", title: "", body: "",
                                                 minutesAgo: 40, cardJSON: #"{"body":5}"#)

    /// State 10 — today, yesterday, earlier this week, older.
    public static let sampleTimes: [ChatNotificationFeedItem] = [
        sample("nf-t1", category: "Updates", title: "Today", body: "Sent this morning.", minutesAgo: 45),
        sample("nf-t2", category: "Updates", title: "Yesterday", body: "Sent yesterday.", minutesAgo: 60 * 26),
        sample("nf-t3", category: "Updates", title: "This week", body: "Sent three days ago.", minutesAgo: 60 * 24 * 3),
        sample("nf-t4", category: "Updates", title: "Older", body: "Sent last month.", minutesAgo: 60 * 24 * 40),
    ]
}

extension ChatNotificationCategory {
    /// The server's categories in the samples.
    public static let samples: [ChatNotificationCategory] = [
        ChatNotificationCategory(id: "promotions", label: "Promotions"),
        ChatNotificationCategory(id: "updates", label: "Updates"),
        ChatNotificationCategory(id: "reminders", label: "Reminders"),
    ]
}

extension NotificationFeedUIState {
    /// `.content` over `items`, grouped as the store groups them, against the samples' clock.
    public static func sampleContent(_ items: [ChatNotificationFeedItem] = ChatNotificationFeedItem.samples)
        -> NotificationFeedUIState {
        .content(NotificationFeedMapper.groupByTimestamp(items, now: ChatNotificationFeedItem.sampleNow))
    }
}

extension NotificationFeedFilterChip {
    /// State 4 — "All" active with 3 unread, one inactive badge, one 99+.
    public static let sampleBadges: [NotificationFeedFilterChip] = NotificationFeedMapper.filterChips(
        categories: ChatNotificationCategory.samples, activeCategory: nil,
        unreadCounts: ["Promotions": 2, "Updates": 120], totalUnreadCount: 3)

    /// State 3 — "Promotions" active.
    public static let samplePromotionsActive: [NotificationFeedFilterChip] = NotificationFeedMapper.filterChips(
        categories: ChatNotificationCategory.samples, activeCategory: "Promotions",
        unreadCounts: ["Promotions": 2], totalUnreadCount: 3)

    /// The chips with no unread counts.
    public static let samples: [NotificationFeedFilterChip] = NotificationFeedMapper.filterChips(
        categories: ChatNotificationCategory.samples, activeCategory: nil, unreadCounts: [:], totalUnreadCount: 0)

    /// State 5 — no categories: "All" only.
    public static let sampleAllOnly: [NotificationFeedFilterChip] = NotificationFeedMapper.filterChips(
        categories: [], activeCategory: nil, unreadCounts: [:], totalUnreadCount: 0)
}
