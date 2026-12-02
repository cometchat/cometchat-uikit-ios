import Foundation

// The notification feed's values (notificationfeed/plan.md §7). Android's state names
// (`NotificationFeedState.kt`, "ST"), with the `Chat` prefix on the two that would otherwise
// collide with the SDK's `NotificationFeedItem` / `NotificationCategory` (NF-D1). Pure values, so
// the pure layer renders every state with no session.

/// One feed item as the feed shows it — the SDK's `NotificationFeedItem` read once by
/// ``NotificationFeedMapper``.
///
/// Identity is the server's id: a read flips `readAt` on the same identity, so a list re-renders
/// one row rather than the page.
public struct ChatNotificationFeedItem: Identifiable, Equatable, Hashable, Sendable {
    /// The server's id — the row's identity and the delivered / read bookkeeping's key.
    public let id: String
    /// The category's label as the server stamps it on the item; `""` when there is none.
    public let category: String
    public let categoryID: String
    /// The item's `content` as Card Schema JSON for the cards renderer — Android's
    /// `item.content.toString()` (CI `:114`). `""` only when the content cannot be serialised,
    /// which draws "Unable to display notification".
    public let cardJSON: String
    /// `nil` when the SDK's is 0 — the iOS SDK's "unset" (plan §2).
    public let sentAt: Date?
    public let deliveredAt: Date?
    public var readAt: Date?
    public let sender: String
    public let receiver: String
    public let receiverType: String
    public let tags: [String]

    public init(id: String, category: String = "", categoryID: String = "", cardJSON: String,
                sentAt: Date?, deliveredAt: Date? = nil, readAt: Date? = nil, sender: String = "",
                receiver: String = "", receiverType: String = "", tags: [String] = []) {
        self.id = id
        self.category = category
        self.categoryID = categoryID
        self.cardJSON = cardJSON
        self.sentAt = sentAt
        self.deliveredAt = deliveredAt
        self.readAt = readAt
        self.sender = sender
        self.receiver = receiver
        self.receiverType = receiverType
        self.tags = tags
    }

    /// The SDK's `isRead` — read once `readAt` is set.
    public var isRead: Bool { readAt != nil }

    /// Whether the row shows the category on its left (CL `:216-224`): only under "All", and
    /// never for an empty or literal `"null"` category (NF-B12 in plan §3).
    public func showsCategory(activeCategory: String?) -> Bool {
        activeCategory == nil && !category.isEmpty && category != "null"
    }
}

/// A server category — the SDK's `NotificationCategory`. iOS has `label` where Android has `name`
/// (plan §2), so the label is what a chip filters by (NF-D4).
public struct ChatNotificationCategory: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let label: String

    public init(id: String, label: String) {
        self.id = id
        self.label = label
    }
}

/// A run of items under one timestamp label — Android's `TimestampGroup` (ST `:42-45`), v5's
/// public name. Computed by ``NotificationFeedMapper/groupByTimestamp(_:now:calendar:locale:)``;
/// neither toolkit draws the label (NF-B7).
public struct NotificationFeedTimestampGroup: Equatable, Hashable, Sendable {
    /// "Today", "Yesterday", a weekday, or a date.
    public let label: String
    /// Newest first.
    public let items: [ChatNotificationFeedItem]

    public init(label: String, items: [ChatNotificationFeedItem]) {
        self.label = label
        self.items = items
    }
}

/// One filter chip — Android's `FilterChipState` (ST `:55-60`).
public struct NotificationFeedFilterChip: Identifiable, Equatable, Hashable, Sendable {
    /// The id of the hardcoded "All" chip (VM `:618`).
    public static let allID = "all"

    /// ``allID`` or the category's label.
    public let id: String
    public let label: String
    public let isActive: Bool
    /// 0 draws no badge.
    public let unreadCount: Int

    public init(id: String, label: String, isActive: Bool, unreadCount: Int) {
        self.id = id
        self.label = label
        self.isActive = isActive
        self.unreadCount = unreadCount
    }

    /// The category a tap selects — `nil` for "All" (CF `:158-160`).
    public var category: String? { id == Self.allID ? nil : id }

    /// The badge's text: the count, capped "99+" (CC `:148`); `nil` draws no badge.
    public var badgeText: String? {
        guard unreadCount > 0 else { return nil }
        return unreadCount > 99 ? "99+" : "\(unreadCount)"
    }
}

/// The feed's screen state — Android's `NotificationFeedUIState` (ST `:11-34`). `error` carries the
/// Kit's ``CometChatError`` so the pure layer can render it.
public enum NotificationFeedUIState: Equatable, Sendable {
    /// Initial, and on every first load (VM `:189`).
    case loading
    /// A load returned nothing.
    case empty
    /// The first load or a refresh failed. A pagination failure never enters it (VM `:237-240`).
    case error(CometChatError)
    /// Rows, as timestamp groups — drawn flattened (NF-B7).
    case content([NotificationFeedTimestampGroup])

    /// The rows in drawing order: the groups flattened (KA `:63-69`).
    public var items: [ChatNotificationFeedItem] {
        guard case .content(let groups) = self else { return [] }
        return groups.flatMap(\.items)
    }
}
