import Foundation

/// Every "what does this say" decision for calls — the single chokepoint, so both toolkits
/// render the same strings and no view formats a date (plans/ios-uikit-v6-calls/CometChatCore.md §2).
public enum CallLogsText {

    /// The row's date. The host's pattern wins, then the date-time formatter's buckets (most
    /// specific first, as the message header's View-toolkit ladder walks them), then the default:
    /// `d MMMM, h:mm a` this year and `d MMMM yyyy, h:mm a` otherwise, am/pm in lower case.
    ///
    /// Android's formatter is dead in both toolkits and its date always the default (ledger
    /// CA3); v5 honours a pattern and a formatter but never shows a year. This takes v5's
    /// precedence and Android's year rule.
    public static func date(for log: ChatCallLog,
                            pattern: ((ChatCallLog) -> String)? = nil,
                            formatter: (any CometChatDateTimeFormatter)? = nil,
                            now: Date = Date(), calendar: Calendar = .current,
                            locale: Locale = .current) -> String {
        if let pattern { return pattern(log) }
        if let formatter,
           let answer = LastSeenText.ladder(formatter, log.initiatedAt, now: now, calendar: calendar) {
            return answer
        }
        return defaultDate(log.initiatedAt, now: now, calendar: calendar, locale: locale)
    }

    static func defaultDate(_ date: Date, now: Date, calendar: Calendar, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: now)
        formatter.dateFormat = sameYear ? "d MMMM, h:mm a" : "d MMMM yyyy, h:mm a"
        formatter.amSymbol = formatter.amSymbol.lowercased()
        formatter.pmSymbol = formatter.pmSymbol.lowercased()
        return formatter.string(from: date)
    }

    /// A call's length the way v5's details screen writes it: `42s` under a minute,
    /// `1:05 m` from a minute up. `nil` for no duration.
    public static func duration(seconds: Int?) -> String? {
        guard let seconds, seconds > 0 else { return nil }
        if seconds < 60 { return "\(seconds)s" }
        return String(format: "%d:%02d m", seconds / 60, seconds % 60)
    }

    /// The details screen's info card and Participants rows: v5 writes "0s" where the Call Logs
    /// list writes nothing (`CallLogDetailsVC.swift`:331, `CallLogParticipantsVC.swift`:80).
    package static func detailsDuration(seconds: Int?) -> String {
        duration(seconds: seconds) ?? "0s"
    }

    /// The details screen's History rows: v5 writes "----" for a call that never connected
    /// (`CallLogHistoryVC.swift` `configureCell`).
    package static func historyDuration(seconds: Int?) -> String {
        duration(seconds: seconds) ?? "----"
    }

    /// Whether there is a duration to show. v5 draws the stand-ins above in `textTertiary`.
    package static func hasDuration(seconds: Int?) -> Bool {
        (seconds ?? 0) > 0
    }

    /// "Incoming", "Outgoing" or "Missed".
    public static func direction(_ direction: ChatCallDirection) -> String {
        switch direction {
        case .incoming: return CometChatStrings.callIncoming
        case .outgoing: return CometChatStrings.callOutgoing
        case .missed: return CometChatStrings.callMissed
        }
    }

    /// What VoiceOver reads for a row — Compose's "name, direction, type" (`CometChatCallLogsListItem.kt:291-303`).
    public static func accessibilityLabel(for log: ChatCallLog) -> String {
        let kind = log.kind == .video ? CometChatStrings.videoCallLabel : CometChatStrings.voiceCallLabel
        return "\(log.counterpart.name), \(direction(log.direction)), \(kind)"
    }

    /// The outgoing screen's status line. `nil` for nothing to say.
    public static func outgoingStatus(_ text: OutgoingCallStatusText) -> String? {
        switch text {
        case .calling: return CometChatStrings.outgoingCallCalling
        case .ringing: return CometChatStrings.outgoingCallRinging
        case .noAnswer: return CometChatStrings.outgoingCallNoAnswer
        case .failed: return CometChatStrings.outgoingCallFailed
        case .ended: return CometChatStrings.outgoingCallEnded
        case .none: return nil
        }
    }
}
