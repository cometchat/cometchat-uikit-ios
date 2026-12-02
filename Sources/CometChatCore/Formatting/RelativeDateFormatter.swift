import Foundation

// ChatConversation lists don't show a clock — they show "now-ness". Today is a time,
// yesterday is a word, this week is a weekday, older is a date.
//
// A pure function, so it is fully testable without a view. The previous stub
// returned HH:mm for everything, which is why every row read 08:53 and looked
// deliberate — a defect no visual review would catch.

public enum RelativeDateFormatter {

    public static func string(for date: Date,
                              relativeTo now: Date = Date(),
                              calendar: Calendar = .current,
                              locale: Locale = .current) -> String {
        var cal = calendar
        cal.locale = locale

        // Compare against the injected `now`, NOT the system clock.
        // `isDateInToday`/`isDateInYesterday` silently use `Date()`, which made
        // this untestable and non-deterministic — caught by the tests below.
        if cal.isDate(date, inSameDayAs: now) { return time(date, locale) }
        if let yesterday = cal.date(byAdding: .day, value: -1, to: now),
           cal.isDate(date, inSameDayAs: yesterday) { return CometChatStrings.yesterday }

        // Within the last 7 days → weekday name.
        if let days = cal.dateComponents([.day], from: cal.startOfDay(for: date),
                                         to: cal.startOfDay(for: now)).day,
           days > 0, days < 7 {
            let f = DateFormatter(); f.locale = locale; f.calendar = cal
            f.setLocalizedDateFormatFromTemplate("EEEE")
            return f.string(from: date)
        }

        let f = DateFormatter(); f.locale = locale; f.calendar = cal
        // Same year → drop the year; otherwise include it.
        let sameYear = cal.component(.year, from: date) == cal.component(.year, from: now)
        f.setLocalizedDateFormatFromTemplate(sameYear ? "dMMM" : "dMMMyy")
        return f.string(from: date)
    }

    private static func time(_ date: Date, _ locale: Locale) -> String {
        let f = DateFormatter(); f.locale = locale
        f.setLocalizedDateFormatFromTemplate("jm")   // respects 12/24h preference
        return f.string(from: date)
    }
}
