import Foundation
import CometChatSDK

/// The only place the chat history decides what a row says and which header it sits under
/// (aiassistantchathistory/plan.md §5, D3, D4). Both toolkits render what this returns.
public enum ChatHistoryMapper {

    /// One row. The text is **v5's** `previewText` (V5C `:53-72`; plan D3, Ashfaq 2026-10-29): a
    /// mention tag becomes `@Name` (the message's `mentionedUsers`, else the raw uid) or `@all`,
    /// then markdown markers are stripped. Android shows the raw text (H8, ruled "fix on iOS").
    /// Any other message is `""` (H9). `sentAt <= 0` is `nil` (H13).
    public static func entry(_ message: BaseMessage) -> ChatHistoryEntry {
        let text = (message as? TextMessage).map(previewText) ?? ""
        let sentAt = message.sentAt > 0 ? Date(timeIntervalSince1970: TimeInterval(message.sentAt)) : nil
        return ChatHistoryEntry(id: message.id, text: text, sentAt: sentAt)
    }

    /// v5's `previewText`: `<@uid:x>` → `@<name of x>` (`x` when unknown), `<@all:…>` → `@all`, then
    /// ``PlainTextStripper`` — the Kit's markdown flattener, which the conversation preview uses too.
    static func previewText(_ message: TextMessage) -> String {
        let names = Dictionary(message.mentionedUsers.compactMap { user in user.uid.map { ($0, user.name ?? $0) } },
                               uniquingKeysWith: { first, _ in first })
        return PlainTextStripper.strip(resolveMentions(message.text, names: names))
    }

    static func resolveMentions(_ text: String, names: [String: String]) -> String {
        guard let regex = try? NSRegularExpression(pattern: "<@(uid|all):([^>]+)>") else { return text }
        let ns = text as NSString
        var result = ""
        var cursor = 0
        for match in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            result += ns.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
            let kind = ns.substring(with: match.range(at: 1))
            let id = ns.substring(with: match.range(at: 2))
            result += kind == "all" ? "@all" : "@" + (names[id] ?? id)
            cursor = match.range.location + match.range.length
        }
        return result + ns.substring(from: cursor)
    }

    /// The rows in order, cut into a section wherever the calendar day changes from the row above
    /// — the Kotlin adapter's sticky-header rule (`getDateId` per row, KA `:152-186`). Grouping is
    /// by day, not by the formatted string, so two days that format alike stay apart (N4). Rows
    /// with no `sentAt` group under one "Updating" header per run (H13).
    public static func sections(_ entries: [ChatHistoryEntry], calendar: Calendar = .current) -> [ChatHistorySection] {
        var sections: [ChatHistorySection] = []
        var run: [ChatHistoryEntry] = []
        var runDay: Date?
        func close() {
            guard let first = run.first else { return }
            sections.append(ChatHistorySection(id: first.id, day: runDay, entries: run))
            run = []
        }
        for entry in entries {
            let day = entry.sentAt.map { calendar.startOfDay(for: $0) }
            if !run.isEmpty, day != runDay { close() }
            runDay = day
            run.append(entry)
        }
        close()
        return sections
    }

    /// The Kotlin date header's pattern for days before yesterday — `MMM dd, yyyy` (KA `:52`).
    public static let headerDateFormat = "MMM dd, yyyy"

    /// A header's words — the View toolkit's `CometChatDate` in `DAY_DATE` mode (KD `:329-357`):
    /// "Today", "Yesterday", else `MMM dd, yyyy`; each through `formatter` when it answers (the
    /// UIKit toolkit's v5 `dateTimeFormatter`). `nil` is "Updating" (H13). v5's weekday bucket is
    /// not carried (H18).
    public static func headerText(for day: Date?, now: Date = Date(), calendar: Calendar = .current,
                                  formatter: (any CometChatDateTimeFormatter)? = nil) -> String {
        guard let day else { return CometChatStrings.updating }
        return DateSeparatorLabels(now: now, dateTimeFormatter: formatter, dateFormat: headerDateFormat)
            .label(for: day, calendar: calendar)
    }
}
