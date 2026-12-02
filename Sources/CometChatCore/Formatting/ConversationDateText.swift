import Foundation

/// A conversation row's timestamp, with Android's precedence (G16).
///
/// Compose takes two parameters for this and says which wins: "`dateFormat` — Custom
/// SimpleDateFormat for date formatting (**takes precedence over** `dateTimeFormatter`)"
/// (`CometChatConversations.kt:104`). v6 had neither: one `(Date) -> String` closure, which
/// could not express "format every other day like this but leave today alone".
///
/// The buckets are the nine of `CometChatDateTimeFormatter`, asked in the order a list row
/// cares about — the newest answer that is not `nil` wins, and the Kit's relative default is
/// the last resort. The protocol already existed for the message header's "Last seen"; this is
/// the same protocol, asked different questions, exactly as Android reuses
/// `DateTimeFormatterCallback` for both.
public enum ConversationDateText {

    /// - Parameters:
    ///   - dateFormat: wins outright when set, as on Android.
    ///   - formatter: the nine buckets; each may answer `nil` for "use the default".
    ///   - now: injected so a test is not a clock.
    public static func string(for date: Date,
                              dateFormat: DateFormatter? = nil,
                              formatter: (any CometChatDateTimeFormatter)? = nil,
                              now: Date = Date()) -> String {
        if let dateFormat { return dateFormat.string(from: date) }
        if let formatter, let custom = bucket(for: date, formatter: formatter, now: now) {
            return custom
        }
        return RelativeDateFormatter.string(for: date)
    }

    /// Which bucket a row's timestamp falls in. A conversation list shows the time for today,
    /// "Yesterday" for yesterday, the weekday inside the last week and a date beyond it —
    /// which is v5's `.dayDate` pattern and what Compose's row renders.
    static func bucket(for date: Date, formatter: any CometChatDateTimeFormatter,
                       now: Date) -> String? {
        // Measured against `now`, not against the system clock: `isDateInToday` would ignore
        // the injected instant, which makes the bucket a test cannot pin.
        let calendar = Calendar.current
        if calendar.isDate(date, inSameDayAs: now) {
            // `time` is the narrower question and wins when the integrator answered it.
            return formatter.time(date) ?? formatter.today(date)
        }
        let startOfDate = calendar.startOfDay(for: date)
        let startOfNow = calendar.startOfDay(for: now)
        let days = calendar.dateComponents([.day], from: startOfDate, to: startOfNow).day ?? 0
        if days == 1 { return formatter.yesterday(date) }
        if days < 7 { return formatter.lastWeek(date) }
        return formatter.otherDays(date)
    }
}
