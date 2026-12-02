import Foundation

// Saved Messages fixtures (savedmessages/CometChatCore.md §6) — for the storybook, previews,
// the parity harness and tests. Values live with the value types (Conversation+Samples.swift).
//
// SEMANTIC VALUES ONLY: a prefix is the name ("Priya", "You"), never "Priya: "; a mention is the
// raw `<@uid:…>` token; a markdown message carries `**bold**` on its `ChatMessage` and the preview
// the mapper's flattened text. TIMESTAMPS ARE PINNED to `ChatMessage.sampleNow`.

extension SavedMessageItem {

    /// "Now" for the Saved Messages samples — the message samples' `sampleNow`.
    public static let sampleNow = ChatMessage.sampleNow

    static let sampleMe = ChatMessage.sampleMe
    static let samplePriya = ChatUser(id: "priya", name: "Priya Shah")
    static let sampleMarcus = ChatUser(id: "marcus", name: "Marcus Lee")

    /// One row. `sourceGroup` makes it a group source; `prefix` is the name the mapper would
    /// produce for it.
    static func sample(_ id: MessageID, _ kind: MessageKind = .text, from sender: ChatUser,
                       source: String, sourceAvatar: String? = nil, group: Bool = false,
                       text: String, previewText: String? = nil, glyph: MessageTypeIcon? = nil,
                       prefix: String? = nil, deleted: Bool = false, parent: MessageID? = nil,
                       minutesAgo: Double? = 60) -> SavedMessageItem {
        let sentAt = minutesAgo.map { sampleNow.addingTimeInterval(-$0 * 60) }
        let message = ChatMessage(
            id: id, kind: kind, conversationID: group ? "group_\(source)" : source, parentMessageID: parent,
            sender: sender, sentAt: sentAt ?? Date(timeIntervalSince1970: 0),
            deletedAt: deleted ? sentAt : nil, text: text,
            savedAt: sentAt.map { $0.addingTimeInterval(120) }, isGroupMessage: group)
        return SavedMessageItem(
            id: id, message: message, sourceTitle: source,
            sourceAvatarURL: sourceAvatar.flatMap { URL(string: $0) }, isGroupSource: group,
            preview: LastMessagePreview(text: previewText ?? text, messageType: glyph,
                                        senderPrefix: prefix, isDeleted: deleted),
            sentAt: sentAt)
    }

    // MARK: - States 2–4: received 1-1, own 1-1, group

    /// State 2 — received 1-1 rows: the title is the peer, no prefix.
    public static let sampleReceived: [SavedMessageItem] = [
        sample(9_001, from: ChatMessage.sampleAlice, source: "Alice Nguyen", sourceAvatar: "poc://avatar/alice",
               text: "The venue confirmed — 10:00 on Friday, room 4B.", minutesAgo: 35),
        sample(9_002, from: sampleMarcus, source: "Marcus Lee",
               text: "Here's the recipe I promised you", minutesAgo: 3 * 60),
    ]

    /// State 3 — my own 1-1 row: the title is the receiver, the prefix "You" (the saved-only rule).
    public static let sampleOwn: [SavedMessageItem] = [
        sample(9_011, from: sampleMe, source: "Alice Nguyen", sourceAvatar: "poc://avatar/alice",
               text: "Remember to bring the signed contract", prefix: CometChatCoreStrings.youTitle,
               minutesAgo: 5 * 60),
    ]

    /// State 4 — group rows: the group's name and avatar, the sender's name or "You".
    public static let sampleGroup: [SavedMessageItem] = [
        sample(9_021, from: samplePriya, source: "Design Team", sourceAvatar: "poc://avatar/design", group: true,
               text: "Final logo files are in the shared drive", prefix: "Priya Shah", minutesAgo: 8 * 60),
        sample(9_022, from: sampleMe, source: "Engineering", group: true,
               text: "Release checklist for 6.2", prefix: CometChatCoreStrings.youTitle, minutesAgo: 9 * 60),
    ]

    /// The default list: received, own and group rows together.
    public static var samples: [SavedMessageItem] { sampleReceived + sampleOwn + sampleGroup }

    // MARK: - State 5: the glyph matrix

    /// One row per glyph the preview can carry, plus the action row with no glyph and no prefix.
    /// Every row has a distinct title (an audit finding otherwise).
    public static let sampleGlyphMatrix: [SavedMessageItem] = [
        sample(9_101, .image, from: samplePriya, source: "Photo — Priya", text: "", previewText: CometChatCoreStrings.messageImage, glyph: .image),
        sample(9_102, .image, from: samplePriya, source: "GIF — Priya", text: "", previewText: CometChatCoreStrings.messageGif, glyph: .gif),
        sample(9_103, .video, from: samplePriya, source: "Video — Priya", text: "", previewText: CometChatCoreStrings.messageVideo, glyph: .video),
        sample(9_104, .audio, from: samplePriya, source: "Audio — Priya", text: "", previewText: CometChatCoreStrings.messageAudio, glyph: .audio),
        sample(9_105, .file, from: samplePriya, source: "File — Priya", text: "", previewText: CometChatCoreStrings.messageDocument, glyph: .file),
        sample(9_106, from: samplePriya, source: "Deleted — Priya", text: "",
               previewText: CometChatCoreStrings.thisMessageDeleted, glyph: .deleted, deleted: true),
        sample(9_107, from: samplePriya, source: "Thread reply — Priya", text: "Replying in the thread",
               glyph: .thread, parent: 9_000),
        sample(9_108, .poll, from: samplePriya, source: "Poll — Priya", text: "", previewText: CometChatCoreStrings.messagePoll, glyph: .poll),
        sample(9_109, .sticker, from: samplePriya, source: "Sticker — Priya", text: "", previewText: CometChatCoreStrings.messageSticker, glyph: .sticker),
        sample(9_110, .document, from: samplePriya, source: "Document — Priya", text: "",
               previewText: CometChatCoreStrings.messageCollaborativeDocument, glyph: .collaborativeDocument),
        sample(9_111, .whiteboard, from: samplePriya, source: "Whiteboard — Priya", text: "",
               previewText: CometChatCoreStrings.messageCollaborativeWhiteboard, glyph: .collaborativeWhiteboard),
        sample(9_112, .audioCall, from: samplePriya, source: "Call — Priya", text: "",
               previewText: "\(CometChatCoreStrings.callMissed) \(CometChatCoreStrings.call)", glyph: .callMissedVoice),
        sample(9_113, .card, from: samplePriya, source: "Card — Priya", text: "", previewText: CometChatCoreStrings.messageCard),
        sample(9_114, MessageKind(category: "interactive", type: "form"), from: samplePriya, source: "Form — Priya",
               text: "", previewText: CometChatCoreStrings.messageTypeNotSupported, glyph: .deleted),
        sample(9_115, .groupAction, from: samplePriya, source: "Design Team (action)", group: true, text: "",
               previewText: "Priya Shah \(CometChatCoreStrings.actionJoined)"),
    ]

    // MARK: - State 6: long title, long preview, a mention, markdown

    public static let sampleLongAndFormatted: [SavedMessageItem] = [
        sample(9_201, from: samplePriya,
               source: "Priya Shah — Product Design, Growth & Onboarding (Bengaluru office)",
               text: "This is a deliberately long saved message whose preview has to truncate on one line with an ellipsis at the trailing edge",
               minutesAgo: 20),
        sample(9_202, from: samplePriya, source: "Mentions — Design Team", group: true,
               text: "<@uid:marcus> can you review the header spec?", prefix: "Priya Shah", minutesAgo: 25),
        sample(9_203, from: sampleMarcus, source: "Markdown — Marcus",
               text: "**Ship it** — the _final_ build is green",
               previewText: PlainTextStripper.strip("**Ship it** — the _final_ build is green"), minutesAgo: 30),
    ]

    // MARK: - State 7: an unresolved source (SM-SV11)

    /// The receiver was not a `User` / `Group`: the raw id is the title, no avatar — initials.
    public static let sampleUnresolved: [SavedMessageItem] = [
        sample(9_301, from: sampleMe, source: "user_7f3a9c21", text: "Saved before the account was removed",
               prefix: CometChatCoreStrings.youTitle, minutesAgo: 40),
        sample(9_302, from: samplePriya, source: "grp_ops_2024", group: true, text: "Rota for next week",
               prefix: "Priya Shah", minutesAgo: 45),
    ]

    // MARK: - State 8: dates — today, this week, older, hidden

    public static let sampleDates: [SavedMessageItem] = [
        sample(9_401, from: ChatMessage.sampleAlice, source: "Today — Alice", text: "Lunch at 1?", minutesAgo: 90),
        sample(9_402, from: sampleMarcus, source: "This week — Marcus", text: "Notes from Monday", minutesAgo: 3 * 1440 + 30),
        sample(9_403, from: samplePriya, source: "Older — Priya", text: "Onboarding checklist", minutesAgo: 40 * 1440),
        sample(9_404, from: samplePriya, source: "No date — Priya", text: "Sent with no timestamp", minutesAgo: nil),
    ]

    // MARK: - State 9: the SV4 edge

    /// `n` rows, one a minute — 120 is the most a fetch-all of 30-row pages can hold (SM-SV4).
    public static func sampleMany(_ n: Int) -> [SavedMessageItem] {
        (0..<n).map { i in
            let senders = [ChatMessage.sampleAlice, sampleMarcus, samplePriya]
            let sender = senders[i % senders.count]
            return sample(10_000 + i, from: sender, source: "\(sender.name) #\(i + 1)",
                          text: "Saved message number \(i + 1)", minutesAgo: Double(i + 1))
        }
    }
}
