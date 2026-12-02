import Foundation

/// The "Last seen …" line for an offline user — two ladders, one per Android toolkit.
///
/// Both give the integrator's `lastSeenTextFormatter` the last word and say
/// "Offline" when the last-active time is unknown. They differ in how they use the
/// nine-bucket formatter, and each is copied from its Android counterpart:
///
/// - `composeParity` asks only `otherDays`, and prefixes "Last seen". With no
///   answer it falls back to `composeDefault`.
/// - `viewToolkitParity` walks every bucket, most specific first, and an answer
///   replaces the whole line. With no answer it falls back to `viewToolkitDefault`.
///
/// Pure, with an injected `now`: `RelativeDateFormatter` records why the system
/// clock makes such a function untestable.
public enum LastSeenText {

    public static func composeParity(for user: ChatUser,
                                     formatter: (any CometChatDateTimeFormatter)?,
                                     lastSeenTextFormatter: ((ChatUser) -> String)?,
                                     now: Date = Date(), calendar: Calendar = .current,
                                     locale: Locale = .current) -> String {
        if let lastSeenTextFormatter { return lastSeenTextFormatter(user) }
        guard let lastActive = user.lastActiveAt else { return CometChatStrings.offlineStatus }
        if let answer = formatter?.otherDays(lastActive) { return "\(CometChatStrings.lastSeen) \(answer)" }
        return composeDefault(lastActive, now: now)
    }

    public static func viewToolkitParity(for user: ChatUser,
                                         formatter: (any CometChatDateTimeFormatter)?,
                                         lastSeenTextFormatter: ((ChatUser) -> String)?,
                                         now: Date = Date(), calendar: Calendar = .current,
                                         locale: Locale = .current) -> String {
        if let lastSeenTextFormatter { return lastSeenTextFormatter(user) }
        guard let lastActive = user.lastActiveAt else { return CometChatStrings.offlineStatus }
        if let formatter,
           let answer = ladder(formatter, lastActive, now: now, calendar: calendar) {
            return answer
        }
        return viewToolkitDefault(lastActive, now: now, calendar: calendar, locale: locale)
    }

    /// The View toolkit's order (`getFormattedLastSeenTime`): whole minutes and hours
    /// elapsed, then calendar days. The first non-`nil` bucket wins.
    static func ladder(_ f: any CometChatDateTimeFormatter, _ date: Date,
                       now: Date, calendar: Calendar) -> String? {
        let elapsed = now.timeIntervalSince(date)
        let minutes = Int(elapsed / 60)
        let hours = Int(elapsed / 3600)
        if minutes == 1, let s = f.minute(date) { return s }
        if (2...59).contains(minutes), let s = f.minutes(minutes, date) { return s }
        if hours == 1, let s = f.hour(date) { return s }
        if (2...23).contains(hours), let s = f.hours(hours, date) { return s }
        if calendar.isDate(date, inSameDayAs: now), let s = f.today(date) { return s }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday), let s = f.yesterday(date) { return s }
        let days = Int(elapsed / 86_400)
        if (2...7).contains(days), let s = f.lastWeek(date) { return s }
        return f.otherDays(date)
    }

    /// Compose's `formatLastSeen`: whole days, else hours, else minutes, else
    /// "Just now" — never a date. Each unit truncates the one before it, as
    /// Android's integer division does, so a future time reads "Just now".
    public static func composeDefault(_ lastActive: Date, now: Date = Date()) -> String {
        let seconds = Int(now.timeIntervalSince(lastActive))
        let minutes = seconds / 60, hours = minutes / 60, days = hours / 24
        let ago: String
        if days > 0 { ago = CometChatStrings.headerDaysAgo(days) }
        else if hours > 0 { ago = CometChatStrings.headerHoursAgo(hours) }
        else if minutes > 0 { ago = CometChatStrings.headerMinutesAgo(minutes) }
        else { ago = CometChatStrings.justNow }
        return "\(CometChatStrings.lastSeen) \(ago)"
    }

    /// The View toolkit's `Utils.getLastSeenTime`: under a minute reads as one
    /// minute, then minutes, then hours, then Android's fixed date patterns —
    /// with the year only when it differs. The patterns are copied as they are,
    /// English "at" and 12-hour clock included.
    public static func viewToolkitDefault(_ lastActive: Date, now: Date = Date(),
                                          calendar: Calendar = .current,
                                          locale: Locale = .current) -> String {
        let elapsed = now.timeIntervalSince(lastActive)
        let minutes = Int(elapsed / 60), hours = Int(elapsed / 3600)
        let ago: String
        if minutes == 0 { ago = CometChatStrings.lastSeenMinutesAgo(1) }
        else if minutes < 60 { ago = CometChatStrings.lastSeenMinutesAgo(minutes) }
        else if hours < 24 { ago = CometChatStrings.lastSeenHoursAgo(hours) }
        else {
            let sameYear = calendar.component(.year, from: lastActive) == calendar.component(.year, from: now)
            let f = DateFormatter()
            f.calendar = calendar; f.timeZone = calendar.timeZone; f.locale = locale
            f.dateFormat = sameYear ? "dd MMM 'at' hh:mm a" : "dd MMM yyyy 'at' hh:mm a"
            ago = f.string(from: lastActive)
        }
        return "\(CometChatStrings.lastSeen) \(ago)"
    }
}
