import Foundation

// Search fixtures (CometChatCore.md §4), under the same discipline as `Conversation+Samples` and
// `Message+Samples`.
//
// SEMANTIC VALUES ONLY. A conversation preview carries `senderPrefix: "Priya"`, never
// `"Priya: "` — the separator is `CometChatStrings.senderPrefix(_:)`'s, and a fixture that bakes
// it in cannot test it. Eighty-two pixel baselines once endorsed exactly that bug. The same rule
// forbids pre-highlighted titles (highlighting is the pure layer's, over `searchText`),
// pre-formatted dates, and pre-rendered markdown: a markdown fixture carries `**bold**`.
//
// TIMESTAMPS ARE PINNED to the shared `sampleEpoch`, so the attachment row's relative date
// ("Yesterday", a weekday, `dd/MM/yy`) is reproducible. Minute-boundary values get a margin —
// the SDK stores `lastActiveAt` in whole seconds, so "17 minutes ago" built from exactly
// `17 * 60` reads 16 once the fraction is dropped.
//
// Every list here is APPENDED TO, never reordered. Parallel branches append to the same arrays
// and an exact-index assertion breaks at the merge; assert that a prefix is unchanged and that
// your own entry is present.

extension SearchResults {

    /// 2025-10-09T07:33:20Z, the Kit's shared fixture epoch.
    public static var sampleEpoch: Date { ChatConversation.sampleEpoch }

    private static func day(_ offset: Double) -> Date {
        sampleEpoch.addingTimeInterval(offset * 86_400)
    }

    private static func user(_ id: String, _ name: String, _ online: Bool = false) -> ChatUser {
        ChatUser(id: id, name: name, avatarURL: URL(string: "poc://avatar/\(id)"), isOnline: online)
    }

    // MARK: Conversations — the Chats section

    /// Six conversation hits, chosen to exercise the rules rather than to look plausible.
    public static let sampleConversations: [ChatConversation] = [
        // A 1:1 hit with unread and a receipt — the row that draws a badge under its date.
        .init(id: "s-alice", kind: .user(user("alice", "Alice Nguyen", true)), title: "Alice Nguyen",
              avatarURL: URL(string: "poc://avatar/alice"),
              lastMessage: .init(text: "Found the design file, sending now"),
              unreadCount: 3, updatedAt: day(0), receipt: .read),
        // A group hit. The subtitle carries the sender as a SEMANTIC prefix, never "Priya: ".
        .init(id: "s-design", kind: .group(ChatGroup(id: "design", name: "Design Team")),
              title: "Design Team", avatarURL: URL(string: "poc://avatar/design"),
              lastMessage: .init(text: "Shipped the new header", senderPrefix: "Priya"),
              unreadCount: 0, updatedAt: day(-1), receipt: .delivered),
        // A hit whose last message is mine — the mapper turns this into the Kit's "You" key.
        .init(id: "s-kabir", kind: .user(user("kabir", "Kabir Rao")), title: "Kabir Rao",
              lastMessage: .init(text: "Sent the revised deck", senderPrefix: "You"),
              unreadCount: 0, updatedAt: day(-2), receipt: .sent),
        // NO LAST MESSAGE (register S14). The row draws no subtitle, and its date and badge still
        // come from `updatedAt` and `unreadCount` — as v5 does. Android's other half of S14 is a
        // `RecyclerView` stale-cell artifact and is unreachable in a value-rendered row.
        .init(id: "s-empty", kind: .user(user("mira", "Mira Patel")), title: "Mira Patel",
              lastMessage: nil, unreadCount: 1, updatedAt: day(-3)),
        // A private group, to prove the group-type indicator is read from the value.
        .init(id: "s-eng", kind: .group(ChatGroup(id: "eng", name: "Engineering",
                                                  type: ChatGroup.GroupType.private)),
              title: "Engineering",
              lastMessage: .init(text: "Standup moved to 09:30"),
              unreadCount: 0, updatedAt: day(-6)),
        // Old enough to fall outside the seven-day window, so the date renders `dd/MM/yy`.
        .init(id: "s-carla", kind: .user(user("carla", "Carla Souza")), title: "Carla Souza",
              lastMessage: .init(text: "Thanks — that worked"),
              unreadCount: 0, updatedAt: day(-30)),
    ]

    // MARK: Messages — the Messages section

    private static let conversationID = "search_fixtures"

    private static func message(_ id: MessageID, _ kind: MessageKind = .text,
                                from sender: ChatUser, at date: Date,
                                text: String? = nil,
                                mentions: [CometChatMention] = [],
                                attachments: [ChatAttachment] = [],
                                editedAt: Date? = nil,
                                isGroupMessage: Bool = false) -> ChatMessage {
        ChatMessage(id: id, kind: kind, conversationID: conversationID, sender: sender,
                    sentAt: date, editedAt: editedAt, text: text, mentions: mentions,
                    attachments: attachments, isGroupMessage: isGroupMessage)
    }

    private static func attachment(_ name: String, _ ext: String, _ mime: String,
                                   size: Int = 240_000) -> ChatAttachment {
        ChatAttachment(url: URL(string: "poc://file/\(name).\(ext)"), fileName: "\(name).\(ext)",
                       fileExtension: ext, mimeType: mime, size: size)
    }

    private static let alice = user("alice", "Alice Nguyen", true)
    private static let kabir = user("kabir", "Kabir Rao")
    private static let me = ChatUser(id: "me", name: "You")

    /// A row's text as the mapper would have produced it. The fixtures carry it because the row
    /// renders it rather than deciding it (plan §7a D27) — and they still carry SEMANTIC values:
    /// `senderPrefix` is the bare name, so the `": "` separator is still the row's to compose and
    /// still testable.
    ///
    /// The subtitle is written as the wire text — `**bold**`, not pre-rendered — and goes through
    /// `SearchMarkdown.line`, the presentation the mapper itself applies, so a markdown fixture
    /// renders as the shipped row does (ENG-40701). Mention tokens stay as written: resolving
    /// them takes the SDK message the formatter chain is defined over.
    private static func rowText(_ title: String, _ subtitle: String = "",
                                from sender: String? = nil, _ date: String = "12:40",
                                link: String? = nil) -> SearchRowText {
        SearchRowText(title: title, subtitle: SearchMarkdown.line(AttributedString(subtitle)),
                      senderPrefix: sender, date: date, linkTarget: link)
    }

    /// Eleven message hits, one per rule the mapper and the rows have to get right.
    public static let sampleMessages: [SearchMessageEntry] = [
        // 1 — a plain text hit in a group, so the row prefixes the sender. The prefix is the
        //     mapper's; nothing here carries a colon.
        .text(message(9001, from: alice, at: day(0),
                      text: "The chip rail wraps to three rows on a 390 pt screen",
                      isGroupMessage: true),
              rowText("Design Team", "The chip rail wraps to three rows on a 390 pt screen",
                      from: "Alice Nguyen", "09 Oct, 2025")),

        // 2 — THE D7 PIN: a message that is both mention-bearing AND markdown-formatted. Android
        //     renders one or the other and never both — Compose wipes every span, the View toolkit
        //     wipes them on exactly this branch. iOS renders both, because formatters run first
        //     and markdown is parsed from their output. The uid carries an underscore on purpose:
        //     Android's inverted order italicises `john_doe_1` into `johndoe1` before its mention
        //     formatter sees it, so the mention silently fails to resolve. Unreachable here.
        .text(message(9002, from: kabir, at: day(0).addingTimeInterval(-3_600),
                      text: "<@uid:john_doe_1> can you review the **release notes** before _Friday_?",
                      mentions: [CometChatMention(target: .user(uid: "john_doe_1"),
                                                  underlyingText: "<@uid:john_doe_1>",
                                                  sourceRange: 0..<17)]),
              rowText("Kabir Rao",
                      "<@uid:john_doe_1> can you review the **release notes** before _Friday_?",
                      "09 Oct, 2025")),

        // 3 — THE D15 PIN: both a URL and markdown in one hit. Both render — the markdown
        //     formatted, the link as PLAIN, UNTAPPABLE text (D8), because the row's job is
        //     go-to-message and a tappable link would give one row two destinations.
        .link(message(9003, from: alice, at: day(-1),
                      text: "The **spike report** is at https://example.com/spike — _read §3 first_"),
              rowText("Alice Nguyen",
                      "The **spike report** is at https://example.com/spike — _read §3 first_",
                      "Yesterday", link: "https://example.com/spike")),

        // 4 — a link hit with no markdown at all, so the link row is exercised on its own.
        .link(message(9004, from: kabir, at: day(-1).addingTimeInterval(-7_200),
                      text: "https://cometchat.com/docs/ios-uikit"),
              rowText("Kabir Rao", "https://cometchat.com/docs/ios-uikit", "Yesterday",
                      link: "https://cometchat.com/docs/ios-uikit")),

        // 5 — a single image with a caption. Caption wins over the count label.
        .image(message(9005, .image, from: alice, at: day(-1),
                       text: "Offsite photos",
                       attachments: [attachment("offsite-01", "jpg", "image/jpeg")]),
               // A caption wins over the count label.
               rowText("Alice Nguyen", "Offsite photos", from: "Alice Nguyen", "Yesterday")),

        // 6 — THREE images and no caption, so the row shows the count label and a `+2` badge.
        //     The label is the mapper's ("1 Image" / "%@ Images"); the fixture carries only the
        //     attachments.
        .image(message(9006, .image, from: kabir, at: day(-2),
                       attachments: [attachment("shot-01", "png", "image/png"),
                                     attachment("shot-02", "png", "image/png"),
                                     attachment("shot-03", "png", "image/png")]),
               // No caption, so the count label — and the row draws a +2 badge from the
               // attachments themselves, which is geometry rather than text.
               rowText("Kabir Rao", "3 Images", from: "Kabir Rao", "07 Oct, 2025")),

        // 7 — a single video, no caption: the thumbnail takes a play glyph.
        .video(message(9007, .video, from: alice, at: day(-2),
                       attachments: [attachment("demo", "mp4", "video/mp4", size: 8_400_000)]),
               rowText("Alice Nguyen", "1 Video", from: "Alice Nguyen", "07 Oct, 2025")),

        // 8 — two audio files WITH a caption, which is the only shape that produces the
        //     `· N Audio` suffix: both a caption and more than one attachment.
        .audio(message(9008, .audio, from: me, at: day(-3),
                       text: "Voice notes from the call",
                       attachments: [attachment("note-01", "m4a", "audio/mp4"),
                                     attachment("note-02", "m4a", "audio/mp4")]),
               // Both a caption AND more than one attachment — the only shape with the suffix.
               rowText("Kabir Rao", "Voice notes from the call · 2 Audios", "06 Oct, 2025")),

        // 9 — a single document, no caption, so the row falls back to the file's own name.
        .document(message(9009, .file, from: kabir, at: day(-4),
                          attachments: [attachment("Q4-roadmap", "pdf", "application/pdf",
                                                   size: 1_200_000)]),
                  // One file, no caption: the row falls back to the file's own name.
                  rowText("Kabir Rao", "Q4-roadmap.pdf", "05 Oct, 2025")),

        // 10 — two documents with a caption: the `· N Files` suffix's other half.
        .document(message(9010, .file, from: alice, at: day(-5),
                          text: "Signed contracts",
                          attachments: [attachment("msa", "pdf", "application/pdf"),
                                        attachment("sow", "pdf", "application/pdf")]),
                  rowText("Alice Nguyen", "Signed contracts · 2 Files", "04 Oct, 2025")),

        // 11 — EDITED ACROSS A DAY BOUNDARY (register S10). The sticky date header groups by
        //      `sentAt` while the row renders `updatedAt`, so this hit sits under a header from
        //      another day. Copied from Android deliberately; both halves are pinned.
        .text(message(9011, from: alice, at: day(-8), text: "Moved to the new doc",
                      editedAt: day(-7)),
              // The row renders `updatedAt` while the sticky header groups by `sentAt`, so this
              // date is the EDIT's day and the header above it will say the day before.
              rowText("Alice Nguyen", "Moved to the new doc", "02 Oct, 2025")),
    ]

    // MARK: Whole-screen fixtures

    /// Both sections populated — plan §3 state 9, the default shape.
    public static let samplePopulated = SearchResults(
        conversations: sampleConversations, messages: sampleMessages,
        hasMoreConversations: true, hasMoreMessages: true)

    /// The preview shape: three rows a section, which is what the store's page size produces when
    /// text is present with no chip selected. The view never caps — these are three because three
    /// is what was fetched (plan §3 state 10).
    public static let samplePreview = SearchResults(
        conversations: Array(sampleConversations.prefix(3)),
        messages: Array(sampleMessages.prefix(3)),
        hasMoreConversations: true, hasMoreMessages: true)

    /// Chats only — state 7. Also how a `[.conversations]` scope renders.
    public static let sampleConversationsOnly = SearchResults(
        conversations: sampleConversations, messages: [],
        hasMoreConversations: false, hasMoreMessages: false)

    /// Messages only — state 8, and the shape a `uid`/`guid` scope forces.
    public static let sampleMessagesOnly = SearchResults(
        conversations: [], messages: sampleMessages,
        hasMoreConversations: false, hasMoreMessages: false)

    /// One half failed — state 6. The surviving section renders and the other is simply absent,
    /// which is `.content`, not `.error`.
    public static let sampleOneHalfFailed = sampleConversationsOnly

    /// Nothing found — state 4.
    public static let sampleEmpty = SearchResults(
        conversations: [], messages: [], hasMoreConversations: false, hasMoreMessages: false)
}

// MARK: - Chip fixtures

extension SearchChipState {

    /// All seven, nothing selected — state 12, the rail at three rows and 142 pt.
    public static let sampleAll = SearchChipState()

    /// One chosen, the rail collapsed to its family — state 13, one row and 60 pt.
    public static let samplePhotosSelected = SearchChipState(
        visible: SearchFilter.filters(in: .media), selected: [.photos])

    /// Two of a family — state 14. The three combinable pairs are exactly Unread+Groups,
    /// Photos+Videos and Documents+Audio.
    public static let sampleMediaPairSelected = SearchChipState(
        visible: SearchFilter.filters(in: .media), selected: [.photos, .videos])

    /// The conversation family's pair, which ANDs into one request rather than ORing.
    public static let sampleConversationPairSelected = SearchChipState(
        visible: SearchFilter.filters(in: .conversation), selected: [.unread, .groups])

    /// Links, which combines with nothing — state 15, a rail of one chip.
    public static let sampleLinksSelected = SearchChipState(
        visible: SearchFilter.filters(in: .link), selected: [.links])

    /// Scoped to a user or group — state 17. The conversation chips are stripped and the search
    /// is forced to messages.
    public static let sampleScoped = SearchChipState(
        visible: SearchFilter.defaultOrder.filter(\.isMessageFilter), selected: [])
}
