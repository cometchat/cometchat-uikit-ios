import Foundation

/// The single chokepoint for what the message header's subtitle says.
public enum MessageHeaderText {

    /// Which Android toolkit's last-seen ladder to follow — the toolkit decides,
    /// never the integrator.
    public enum LastSeenLadder: Sendable { case compose, viewToolkit }

    /// `nil` for `.hidden`.
    public static func subtitle(_ subtitle: HeaderSubtitle, state: MessageHeaderState,
                                ladder: LastSeenLadder,
                                formatter: (any CometChatDateTimeFormatter)?,
                                lastSeenTextFormatter: ((ChatUser) -> String)?,
                                now: Date = Date(), calendar: Calendar = .current,
                                locale: Locale = .current) -> String? {
        switch subtitle {
        case .typing(let typing): return self.typing(typing, isGroup: state.group != nil)
        case .agent: return CometChatStrings.aiAssistant
        case .online: return CometChatStrings.online
        case .lastSeen, .offline:
            guard let user = state.user else { return nil }
            switch ladder {
            case .compose:
                return LastSeenText.composeParity(for: user, formatter: formatter,
                                                  lastSeenTextFormatter: lastSeenTextFormatter,
                                                  now: now, calendar: calendar, locale: locale)
            case .viewToolkit:
                return LastSeenText.viewToolkitParity(for: user, formatter: formatter,
                                                      lastSeenTextFormatter: lastSeenTextFormatter,
                                                      now: now, calendar: calendar, locale: locale)
            }
        case .members(let n): return members(n)
        case .hidden: return nil
        }
    }

    /// A 1:1 header says "typing…" — the title already names the only person it
    /// could be. A group names its one typist, as Android does.
    public static func typing(_ typing: TypingState, isGroup: Bool) -> String {
        guard isGroup, let typist = typing.users.last else { return CometChatStrings.typing }
        return CometChatStrings.typingOne(typist.name)
    }

    /// Plural only above one — Android's rule, so 0 reads "0 Member". The count and
    /// the word are joined with a space, as Android joins them.
    public static func members(_ n: Int) -> String {
        "\(n) \(n > 1 ? CometChatStrings.members : CometChatStrings.member)"
    }
}
