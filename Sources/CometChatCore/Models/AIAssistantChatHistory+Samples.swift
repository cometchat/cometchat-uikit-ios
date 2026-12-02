import Foundation

// AI assistant chat history fixtures (aiassistantchathistory/plan.md §4) — for the storybook, previews,
// the parity harness and tests.
//
// SEMANTIC VALUES ONLY: a row carries its text as sent and its `sentAt`, never "Today" or a
// formatted date — the headers are the mapper's. TIMESTAMPS ARE PINNED to `ChatMessage.sampleNow`.

extension ChatHistoryEntry {

    /// "Now" for the chat history samples — the message samples' `sampleNow`.
    public static let sampleNow = ChatMessage.sampleNow

    static func sample(_ id: MessageID, _ text: String, hoursAgo: Double?) -> ChatHistoryEntry {
        ChatHistoryEntry(id: id, text: text, sentAt: hoursAgo.map { sampleNow.addingTimeInterval(-$0 * 3600) })
    }

    /// State 2 — three day groups, newest first: today, yesterday, an older date.
    public static let samples: [ChatHistoryEntry] = [
        sample(7_001, "Plan a three-day trip to Lisbon", hoursAgo: 1),
        sample(7_002, "Summarise this week's release notes", hoursAgo: 3),
        sample(7_003, "What's a good name for a coffee shop?", hoursAgo: 26),
        sample(7_004, "Explain the difference between TCP and UDP", hoursAgo: 30),
        sample(7_005, "Draft a polite follow-up email", hoursAgo: 24 * 9),
        sample(7_006, "How do I reverse a linked list?", hoursAgo: 24 * 9 + 2),
    ]

    /// State 3 — a full first page (20 rows), so the list has more to load.
    public static let samplePage: [ChatHistoryEntry] = (0..<20).map { i in
        sample(7_100 + i, "Conversation \(i + 1)", hoursAgo: Double(i) * 7 + 1)
    }

    /// State 6 — the row extremes: a long message wrapping to v5's two lines, a mention and bold as
    /// the mapper leaves them (D3), a non-text message as a blank row (H9), no `sentAt` (H13).
    public static let sampleExtremes: [ChatHistoryEntry] = [
        sample(7_201, "Can you help me compare three mortgage offers? The first has a fixed rate for five years, the second tracks the base rate and the third is an offset deal with a lower rate but a higher fee.", hoursAgo: 1),
        sample(7_202, "Ask @Priya Shah about the launch date", hoursAgo: 2),
        sample(7_203, "", hoursAgo: 4),
        sample(7_204, "Message waiting for its timestamp", hoursAgo: nil),
    ]
}
