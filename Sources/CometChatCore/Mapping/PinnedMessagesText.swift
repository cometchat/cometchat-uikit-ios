import Foundation

/// What a pinned row says, decided once for both toolkits — the Kit's text chokepoint.
///
/// A row is the message's bubble under a "name • date" header, on the leading side whoever sent
/// it (`PinnedMessagesAdapter.kt:146-214`).
public enum PinnedMessagesText {

    /// The logged-in user's own message.
    public static func isOwn(_ message: ChatMessage, currentUserID: String?) -> Bool {
        currentUserID != nil && message.sender.id == currentUserID
    }

    /// The colours a row takes: the sender's side, as in the message list. The row itself always
    /// sits on the leading side (KA `:146-151`).
    public static func colourAlignment(_ message: ChatMessage, currentUserID: String?) -> MessageAlignment {
        MessageAlignment.of(category: message.kind.category, senderUID: message.sender.id,
                            currentUserUID: currentUserID)
    }

    /// The header's name — "You" for an own message, else the sender's name, else their uid
    /// (KA `:211-213`).
    public static func senderName(_ message: ChatMessage, currentUserID: String?) -> String {
        if isOwn(message, currentUserID: currentUserID) { return CometChatStrings.pinnedMessageYou }
        return message.sender.name.isEmpty ? message.sender.id : message.sender.name
    }

    /// The header's date — the day the message was **sent**, as Android's (KA `:214`). Android's
    /// pattern is a fixed `dd/MM/yy`; here the integrator's `otherDays` answers first, then the
    /// locale's own order of two-digit day, month and year (plan D8; ledger PM8). Empty for a
    /// message with no send time, as Android's.
    public static func date(_ sentAt: Date, formatter: (any CometChatDateTimeFormatter)? = nil,
                            locale: Locale = .current, timeZone: TimeZone = .current) -> String {
        guard sentAt.timeIntervalSince1970 > 0 else { return "" }
        if let custom = formatter?.otherDays(sentAt) { return custom }
        var style = Date.FormatStyle(locale: locale, timeZone: timeZone)
            .day(.twoDigits).month(.twoDigits).year(.twoDigits)
        style.calendar = Calendar(identifier: .gregorian)
        return sentAt.formatted(style)
    }

    /// The bullet between the name and the date — `cometchat_middot`, not translated (KS `:252`).
    public static let separator = "•"
}
