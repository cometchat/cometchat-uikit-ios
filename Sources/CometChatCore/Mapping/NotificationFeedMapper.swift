import Foundation
import CometChatSDK

/// Every "what does the feed say" decision, in one place (notificationfeed/plan.md §7): the SDK's
/// items and categories as values, the timestamp groups and the filter chips. Both toolkits read
/// what this decides, so they cannot disagree.
public enum NotificationFeedMapper {

    // MARK: - SDK → values

    /// The SDK's item as a value. The iOS SDK's times are seconds with 0 for "unset" (plan §2), so
    /// 0 becomes `nil`.
    public static func item(_ item: NotificationFeedItem) -> ChatNotificationFeedItem {
        ChatNotificationFeedItem(
            id: item.id, category: item.category, categoryID: item.categoryId,
            cardJSON: cardJSON(item.content),
            sentAt: date(item.sentAt), deliveredAt: date(item.deliveredAt), readAt: date(item.readAt),
            sender: item.sender, receiver: item.receiver, receiverType: item.receiverType, tags: item.tags)
    }

    public static func category(_ category: NotificationCategory) -> ChatNotificationCategory {
        ChatNotificationCategory(id: category.id, label: category.label)
    }

    /// The item's `content` as the renderer's schema — Android's `item.content.toString()` (CI
    /// `:114`), keys sorted so the same content is the same string (the row re-renders only when the
    /// card changed; v5 sorts too, V5C `:83-89`). Empty content is `"{}"`, which the renderer
    /// answers for, as Android's `"{}"` is; `""` only when the dictionary is not JSON.
    public static func cardJSON(_ content: [String: Any]) -> String {
        guard JSONSerialization.isValidJSONObject(content),
              let data = try? JSONSerialization.data(withJSONObject: content, options: [.sortedKeys]),
              let json = String(data: data, encoding: .utf8) else { return "" }
        return json
    }

    static func date(_ seconds: Double) -> Date? {
        seconds > 0 ? Date(timeIntervalSince1970: seconds) : nil
    }

    // MARK: - Grouping (VM `groupByTimestamp`, `:466-523`)

    /// Groups by `sentAt`: today → "Today", yesterday → "Yesterday", this week → the weekday,
    /// older → the date. Groups keep the order their first item appears in; each group's items
    /// are newest first. Computed for Android's `Content(groupedItems)` — no toolkit draws the
    /// label (NF-B7).
    public static func groupByTimestamp(_ items: [ChatNotificationFeedItem], now: Date = Date(),
                                        calendar: Calendar = .current,
                                        locale: Locale = .current) -> [NotificationFeedTimestampGroup] {
        guard !items.isEmpty else { return [] }
        let today = calendar.startOfDay(for: now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        let startOfWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        let weekday = DateFormatter()
        weekday.locale = locale
        weekday.calendar = calendar
        weekday.setLocalizedDateFormatFromTemplate("EEEE")
        let older = DateFormatter()
        older.locale = locale
        older.calendar = calendar
        older.setLocalizedDateFormatFromTemplate("MMMdyyyy")

        var order: [String] = []
        var buckets: [String: [ChatNotificationFeedItem]] = [:]
        for item in items {
            let sent = item.sentAt ?? Date(timeIntervalSince1970: 0)
            let day = calendar.startOfDay(for: sent)
            let label: String
            if day >= today { label = CometChatStrings.today }
            else if day >= yesterday { label = CometChatStrings.yesterday }
            else if day >= startOfWeek { label = weekday.string(from: sent) }
            else { label = older.string(from: sent) }
            if buckets[label] == nil { order.append(label) }
            buckets[label, default: []].append(item)
        }
        return order.map { label in
            let sorted = (buckets[label] ?? []).sorted {
                ($0.sentAt ?? .distantPast) > ($1.sentAt ?? .distantPast)
            }
            return NotificationFeedTimestampGroup(label: label, items: sorted)
        }
    }

    // MARK: - Chips (VM `updateFilterChips`, `:609-637`)

    /// "All" first with the total, then one chip per category, by label (NF-D4), with its own
    /// count. A category with an empty label falls back to its id, as Android's `name ?: id`.
    public static func filterChips(categories: [ChatNotificationCategory], activeCategory: String?,
                                   unreadCounts: [String: Int],
                                   totalUnreadCount: Int) -> [NotificationFeedFilterChip] {
        var chips = [NotificationFeedFilterChip(id: NotificationFeedFilterChip.allID,
                                                label: CometChatStrings.notificationFeedAll,
                                                isActive: activeCategory == nil,
                                                unreadCount: totalUnreadCount)]
        for category in categories {
            let key = category.label.isEmpty ? category.id : category.label
            chips.append(NotificationFeedFilterChip(id: key, label: category.label,
                                                    isActive: activeCategory == key,
                                                    unreadCount: unreadCounts[key] ?? 0))
        }
        return chips
    }
}
