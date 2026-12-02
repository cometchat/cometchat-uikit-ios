import Foundation

/// How a date separator's label is resolved — Compose's `resolveDateSeparatorText`
/// (`MessageListHelpers.kt:600-611`), the same for the inline separator and the sticky date
/// (`CometChatMessageList.kt:1881`, `:2032`):
///
/// | Day | Label |
/// |---|---|
/// | today | `dateTimeFormatter.today` → "Today" |
/// | yesterday | `dateTimeFormatter.yesterday` → "Yesterday" |
/// | older | `dateTimeFormatter.otherDays` → `dateFormat` → `"MMMM d, yyyy"` in the default locale |
///
/// `dateFormat` never changes Today or Yesterday.
public struct DateSeparatorLabels: Sendable {
    public let now: Date
    public let dateTimeFormatter: (any CometChatDateTimeFormatter)?
    /// A date pattern for days older than yesterday (Android's `dateFormat`).
    public let dateFormat: String?

    public init(now: Date = Date(), dateTimeFormatter: (any CometChatDateTimeFormatter)? = nil,
                dateFormat: String? = nil) {
        self.now = now
        self.dateTimeFormatter = dateTimeFormatter
        self.dateFormat = dateFormat
    }

    /// The label for the day containing `date`.
    public func label(for date: Date, calendar: Calendar) -> String {
        if calendar.isDate(date, inSameDayAs: now) {
            return dateTimeFormatter?.today(date) ?? CometChatStrings.today
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) {
            return dateTimeFormatter?.yesterday(date) ?? CometChatStrings.yesterday
        }
        if let other = dateTimeFormatter?.otherDays(date) { return other }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = .current
        formatter.dateFormat = dateFormat ?? "MMMM d, yyyy"
        return formatter.string(from: date)
    }
}

/// The only place separators are decided (plan §3.2). Pure and total: the store calls it
/// after every merge, and fixtures call the same function, so a fixture can never carry a
/// separator the store would not produce.
public enum MessageListEntries {

    /// The rows for `messages` (chronological, oldest first): a date separator before the
    /// first message of each calendar day, and the unread separator before the anchor.
    ///
    /// - Parameters:
    ///   - unreadAnchorID: the first unread message (``firstUnread(in:lastReadMessageID:currentUserUID:)``);
    ///     no separator when it is `nil` or not in `messages`.
    ///   - inThread: a thread shows no unread separator.
    public static func build(_ messages: [ChatMessage], unreadAnchorID: MessageID?,
                             inThread: Bool = false, calendar: Calendar,
                             labels: DateSeparatorLabels) -> [MessageListEntry] {
        var entries: [MessageListEntry] = []
        entries.reserveCapacity(messages.count + messages.count / 8 + 1)
        var previous: ChatMessage?
        for message in messages {
            if shouldShowDateSeparator(message, previous: previous, calendar: calendar) {
                entries.append(.dateSeparator(DateSeparator(
                    day: calendar.startOfDay(for: message.sentAt),
                    label: labels.label(for: message.sentAt, calendar: calendar))))
            }
            if !inThread, let anchor = unreadAnchorID, message.id == anchor, anchor != 0 {
                entries.append(.unreadSeparator)
            }
            entries.append(.message(message))
            previous = message
        }
        return entries
    }

    /// `entries` with every date separator's label resolved again through `labels`, from the
    /// message it sits over — the timestamp the builder labelled it from, and the one Compose
    /// hands its formatter (`DateSeparator(timestamp = message.sentAt, …)`, ML `:1881-1888`).
    /// Placement and ids are untouched.
    ///
    /// The pure list calls this when it is given its own `dateFormat` or `dateTimeFormatter`:
    /// Compose resolves the text at render with the list's parameters (`MessageListHelpers.kt:578-611`),
    /// so the list's parameters win over the labels the entries arrived with.
    public static func relabel(_ entries: [MessageListEntry], labels: DateSeparatorLabels,
                               calendar: Calendar) -> [MessageListEntry] {
        var result = entries
        var next: ChatMessage?
        for i in result.indices.reversed() {
            switch result[i] {
            case .message(let m): next = m
            case .dateSeparator(let d):
                guard let owner = next else { continue }
                result[i] = .dateSeparator(DateSeparator(day: d.day,
                                                         label: labels.label(for: owner.sentAt, calendar: calendar)))
            case .unreadSeparator: continue
            }
        }
        return result
    }

    /// Android's `shouldShowDateSeparator` (`MessageListUtils.kt:51-63`): the first message,
    /// or a different day of the year or a different year from the previous one.
    public static func shouldShowDateSeparator(_ message: ChatMessage, previous: ChatMessage?,
                                               calendar: Calendar) -> Bool {
        guard let previous else { return true }
        let a = calendar.dateComponents([.year, .dayOfYear], from: message.sentAt)
        let b = calendar.dateComponents([.year, .dayOfYear], from: previous.sentAt)
        return a.dayOfYear != b.dayOfYear || a.year != b.year
    }

    /// Android's `getFirstUnreadMessage` (VM `:3659-3672`): the first message after the last
    /// read one that is not ours and not deleted. `nil` when nothing was read yet
    /// (`lastReadMessageId < 0`).
    public static func firstUnread(in messages: [ChatMessage], lastReadMessageID: MessageID?,
                                   currentUserUID: String?) -> MessageID? {
        guard let lastRead = lastReadMessageID, lastRead >= 0 else { return nil }
        return messages.first {
            $0.id > lastRead && $0.sender.id != currentUserUID && !$0.isDeleted
        }?.id
    }
}
