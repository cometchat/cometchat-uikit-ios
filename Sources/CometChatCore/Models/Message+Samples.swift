import Foundation

// Sample messages for the storybook, previews and tests. Values live with the value types
// (see Conversation+Samples.swift for why).
//
// TIMESTAMPS ARE PINNED — a fixture stamped with the current time moves every date-rendering
// baseline on every run. Fixtures carry semantic values only; entries are built with
// `MessageListEntries.build`, never written by hand, so a fixture cannot hold a separator the
// store would not produce.

extension ChatMessage {
    /// 2026-06-16T14:30:00Z, the header samples' "now". Fixed forever.
    public static let sampleNow = Date(timeIntervalSince1970: 1_781_620_200)

    /// The logged-in user in every sample.
    public static let sampleMe = ChatUser(id: "me", name: "You")
    public static let sampleAlice = ChatUser(id: "alice", name: "Alice Nguyen",
                                             avatarURL: URL(string: "poc://avatar/alice"), isOnline: true)
    public static let sampleKabir = ChatUser(id: "kabir", name: "Kabir Rao")
    public static let sampleConversationID = "alice_user_me"

    /// A calendar pinned to UTC, so separators fall on the same days on every machine.
    public static var sampleCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    static func sample(_ id: MessageID, _ kind: MessageKind = .text, from sender: ChatUser,
                       minutesAgo: Double, text: String? = nil) -> ChatMessage {
        ChatMessage(id: id, kind: kind, conversationID: sampleConversationID, sender: sender,
                    sentAt: sampleNow.addingTimeInterval(-minutesAgo * 60),
                    receipt: sender == sampleMe ? .read : nil, text: text)
    }

    /// A conversation over three days: incoming and outgoing text, an image, a group action,
    /// a call, a reply with a quote, reactions, an edit, a deletion, a failed send and a
    /// pinned message.
    public static let samples: [ChatMessage] = [
        sample(101, from: sampleAlice, minutesAgo: 2 * 1440 + 30, text: "Morning! Are we still on for Friday?"),
        sample(102, from: sampleMe, minutesAgo: 2 * 1440 + 25, text: "Yes — 10 at the usual place."),
        ChatMessage(id: 103, kind: .groupAction, conversationID: sampleConversationID,
                    sender: sampleAlice, sentAt: sampleNow.addingTimeInterval(-(1440 + 300) * 60),
                    strings: MessageText(action: "Alice Nguyen added Kabir Rao")),
        ChatMessage(id: 104, kind: .image, conversationID: sampleConversationID, sender: sampleAlice,
                    sentAt: sampleNow.addingTimeInterval(-(1440 + 200) * 60), text: "From the trip",
                    attachments: [ChatAttachment(url: URL(string: "poc://image/beach.jpg"),
                                                 fileName: "beach.jpg", fileExtension: "jpg",
                                                 mimeType: "image/jpeg", size: 482_113)],
                    reactions: [ChatReaction(emoji: "😍", count: 2, reactedByMe: true),
                                ChatReaction(emoji: "🔥", count: 1, reactedByMe: false)]),
        ChatMessage(id: 105, kind: .text, conversationID: sampleConversationID, sender: sampleMe,
                    sentAt: sampleNow.addingTimeInterval(-(1440 + 190) * 60), receipt: .read,
                    readAt: sampleNow.addingTimeInterval(-(1440 + 180) * 60), text: "That view!",
                    replyCount: 3,
                    quoted: QuotedMessage(messageID: 104, title: "Alice Nguyen",
                                          subtitle: AttributedString("From the trip"), glyph: .image),
                    strings: MessageText(replyCount: "3 Replies")),
        ChatMessage(id: 106, kind: .audioCall, conversationID: sampleConversationID, sender: sampleAlice,
                    sentAt: sampleNow.addingTimeInterval(-90 * 60),
                    strings: MessageText(action: MessageMapper.callStatusText(isVideo: false, status: .unanswered,
                                                                            initiatedByMe: false)),
                    call: ChatCall(status: .unanswered, initiatedByMe: false)),
        ChatMessage(id: 107, kind: .text, conversationID: sampleConversationID, sender: sampleAlice,
                    sentAt: sampleNow.addingTimeInterval(-60 * 60), editedAt: sampleNow.addingTimeInterval(-58 * 60),
                    text: "Running 10 minutes late", strings: MessageText(edited: "Edited")),
        ChatMessage(id: 108, kind: .text, conversationID: sampleConversationID, sender: sampleAlice,
                    sentAt: sampleNow.addingTimeInterval(-45 * 60), deletedAt: sampleNow.addingTimeInterval(-44 * 60),
                    strings: MessageText(tombstone: CometChatStrings.messageDeleted)),
        ChatMessage(id: 109, kind: .text, conversationID: sampleConversationID, sender: sampleMe,
                    sentAt: sampleNow.addingTimeInterval(-20 * 60), receipt: .delivered,
                    deliveredAt: sampleNow.addingTimeInterval(-19 * 60), text: "No worries, see you soon",
                    pinnedAt: sampleNow.addingTimeInterval(-10 * 60), pinnedBy: "me"),
        ChatMessage(id: 0, muid: "muid-110", kind: .text, conversationID: sampleConversationID,
                    sender: sampleMe, sentAt: sampleNow.addingTimeInterval(-5 * 60), receipt: .failed,
                    sendFailure: CometChatError(code: "ERR_NETWORK", message: "No connection."),
                    text: "Sent from the train"),
    ]

    /// Content extremes (state 26): very long text, CJK, emoji only, right-to-left.
    public static let sampleExtremes: [ChatMessage] = [
        sample(201, from: sampleAlice, minutesAgo: 40, text: String(repeating: "A very long message that wraps across many lines to test the bubble's width and wrapping. ", count: 6)),
        sample(202, from: sampleMe, minutesAgo: 30, text: "明天下午三点在会议室见面，记得带上季度报告。"),
        sample(203, from: sampleAlice, minutesAgo: 20, text: "🎉🎉🎉"),
        sample(204, from: sampleMe, minutesAgo: 10, text: "أراك غدًا في الساعة العاشرة"),
    ]

    /// A message of a kind no bubble draws (state 25): it falls to the unsupported fallback.
    public static let sampleUnsupported: [ChatMessage] = [
        sample(301, from: sampleAlice, minutesAgo: 12, text: "Before the unknown one"),
        ChatMessage(id: 302, kind: MessageKind(category: "interactive", type: "form"),
                    conversationID: sampleConversationID, sender: sampleAlice,
                    sentAt: sampleNow.addingTimeInterval(-10 * 60)),
    ]

    /// Rows for `messages`, as the store would build them (no unread separator).
    public static func sampleRows(_ messages: [ChatMessage]) -> [MessageListEntry] {
        MessageListEntries.build(messages, unreadAnchorID: nil, calendar: sampleCalendar,
                                 labels: DateSeparatorLabels(now: sampleNow))
    }

    /// `n` alternating text messages, one a minute, ending at `sampleNow` — the performance
    /// story's list (state 39).
    public static func sampleMany(_ n: Int) -> [ChatMessage] {
        (0..<n).map { i in
            let lines = ["Sounds good", "On my way — traffic is lighter than I expected",
                         "Did you see the notes from yesterday's review? The second half has the new numbers."]
            return sample(1_000 + i, from: i.isMultiple(of: 3) ? sampleMe : sampleAlice,
                          minutesAgo: Double(n - i), text: lines[i % lines.count])
        }
    }

    /// The samples as list rows, with the unread separator before Alice's edited message.
    public static var sampleEntries: [MessageListEntry] {
        MessageListEntries.build(samples, unreadAnchorID: 107, calendar: sampleCalendar,
                                 labels: DateSeparatorLabels(now: sampleNow))
    }

    // MARK: Reply, reactions and thread (states 18, 19, 20, 45)

    /// The "N replies" text the mapper gives the SwiftUI toolkit: Compose's hardcoded English
    /// (`InternalContentRenderer.kt:1976-1980`; android-bugs.md L19).
    static func sampleReplyCountText(_ n: Int) -> String { n == 1 ? "1 Reply" : "\(n) Replies" }

    /// Replies with a quote (state 18): other people's and my own, quoting text, an image, a
    /// poll and a deleted message; and a deleted reply, which shows no quote.
    public static let sampleReplies: [ChatMessage] = [
        sample(401, from: sampleAlice, minutesAgo: 50, text: "Can someone send the deck?"),
        ChatMessage(id: 402, kind: .text, conversationID: sampleConversationID, sender: sampleMe,
                    sentAt: sampleNow.addingTimeInterval(-48 * 60), receipt: .read, text: "Sent it just now",
                    quoted: QuotedMessage(messageID: 401, title: "Alice Nguyen",
                                          subtitle: AttributedString("Can someone send the deck?"))),
        ChatMessage(id: 403, kind: .text, conversationID: sampleConversationID, sender: sampleAlice,
                    sentAt: sampleNow.addingTimeInterval(-40 * 60), text: "Thanks! Looks great",
                    quoted: QuotedMessage(messageID: 402, title: "You", subtitle: AttributedString("Sent it just now"))),
        ChatMessage(id: 404, kind: .text, conversationID: sampleConversationID, sender: sampleAlice,
                    sentAt: sampleNow.addingTimeInterval(-30 * 60), text: "Is this the final cut?",
                    quoted: QuotedMessage(messageID: 104, title: "You", subtitle: AttributedString("beach.jpg"),
                                          glyph: .image)),
        ChatMessage(id: 405, kind: .text, conversationID: sampleConversationID, sender: sampleMe,
                    sentAt: sampleNow.addingTimeInterval(-20 * 60), receipt: .read, text: "Voted for Friday",
                    quoted: QuotedMessage(messageID: 390, title: "Kabir Rao",
                                          subtitle: AttributedString("Which day works for the offsite?"), glyph: .poll)),
        ChatMessage(id: 406, kind: .text, conversationID: sampleConversationID, sender: sampleMe,
                    sentAt: sampleNow.addingTimeInterval(-10 * 60), receipt: .read, text: "What did it say?",
                    quoted: QuotedMessage(messageID: 108, title: "Alice Nguyen",
                                          subtitle: AttributedString(CometChatStrings.messageDeleted),
                                          glyph: .deleted, isDeleted: true)),
        ChatMessage(id: 407, kind: .text, conversationID: sampleConversationID, sender: sampleAlice,
                    sentAt: sampleNow.addingTimeInterval(-5 * 60), deletedAt: sampleNow.addingTimeInterval(-4 * 60),
                    quoted: QuotedMessage(messageID: 406, title: "You", subtitle: AttributedString("What did it say?")),
                    strings: MessageText(tombstone: CometChatStrings.messageDeleted)),
    ]

    /// Thread roots (state 19): one reply, many replies, and a deleted root with replies, which
    /// shows no indicator.
    public static let sampleThreads: [ChatMessage] = [
        ChatMessage(id: 501, kind: .text, conversationID: sampleConversationID, sender: sampleAlice,
                    sentAt: sampleNow.addingTimeInterval(-30 * 60), text: "Agenda for Friday?",
                    replyCount: 1, strings: MessageText(replyCount: sampleReplyCountText(1))),
        ChatMessage(id: 502, kind: .text, conversationID: sampleConversationID, sender: sampleMe,
                    sentAt: sampleNow.addingTimeInterval(-20 * 60), receipt: .read, text: "Draft is in the doc",
                    replyCount: 12, strings: MessageText(replyCount: sampleReplyCountText(12))),
        ChatMessage(id: 503, kind: .text, conversationID: sampleConversationID, sender: sampleAlice,
                    sentAt: sampleNow.addingTimeInterval(-10 * 60), deletedAt: sampleNow.addingTimeInterval(-9 * 60),
                    replyCount: 4, strings: MessageText(tombstone: CometChatStrings.messageDeleted,
                                                        replyCount: sampleReplyCountText(4))),
    ]

    /// Reactions (state 20): up to four distinct reactions, some mine; and a deleted message
    /// that keeps its reactions (android-bugs.md L16).
    public static let sampleReactions: [ChatMessage] = [
        ChatMessage(id: 601, kind: .text, conversationID: sampleConversationID, sender: sampleAlice,
                    sentAt: sampleNow.addingTimeInterval(-30 * 60), text: "We shipped it 🎉",
                    reactions: [ChatReaction(emoji: "🎉", count: 5, reactedByMe: true),
                                ChatReaction(emoji: "🚀", count: 2, reactedByMe: false),
                                ChatReaction(emoji: "❤️", count: 1, reactedByMe: false)]),
        ChatMessage(id: 602, kind: .text, conversationID: sampleConversationID, sender: sampleMe,
                    sentAt: sampleNow.addingTimeInterval(-20 * 60), receipt: .read, text: "Thanks, team",
                    reactions: [ChatReaction(emoji: "👍", count: 3, reactedByMe: false),
                                ChatReaction(emoji: "🙏", count: 1, reactedByMe: true),
                                ChatReaction(emoji: "😂", count: 1, reactedByMe: false),
                                ChatReaction(emoji: "🔥", count: 2, reactedByMe: false)]),
        ChatMessage(id: 603, kind: .text, conversationID: sampleConversationID, sender: sampleAlice,
                    sentAt: sampleNow.addingTimeInterval(-10 * 60), deletedAt: sampleNow.addingTimeInterval(-9 * 60),
                    reactions: [ChatReaction(emoji: "😮", count: 1, reactedByMe: false)],
                    strings: MessageText(tombstone: CometChatStrings.messageDeleted)),
    ]

    /// More than four distinct reactions (state 45): six with a hidden one mine ("+2",
    /// highlighted), and five with none of the hidden mine ("+1", plain).
    public static let sampleReactionsOverflow: [ChatMessage] = [
        ChatMessage(id: 701, kind: .text, conversationID: sampleConversationID, sender: sampleAlice,
                    sentAt: sampleNow.addingTimeInterval(-20 * 60), text: "Offsite is confirmed for Friday",
                    reactions: [ChatReaction(emoji: "🎉", count: 4, reactedByMe: false),
                                ChatReaction(emoji: "👍", count: 3, reactedByMe: false),
                                ChatReaction(emoji: "🔥", count: 2, reactedByMe: false),
                                ChatReaction(emoji: "🙌", count: 2, reactedByMe: false),
                                ChatReaction(emoji: "😍", count: 1, reactedByMe: false),
                                ChatReaction(emoji: "🥳", count: 1, reactedByMe: true)]),
        ChatMessage(id: 702, kind: .text, conversationID: sampleConversationID, sender: sampleMe,
                    sentAt: sampleNow.addingTimeInterval(-10 * 60), receipt: .read, text: "Booking the venue now",
                    reactions: [ChatReaction(emoji: "👏", count: 2, reactedByMe: true),
                                ChatReaction(emoji: "💯", count: 1, reactedByMe: false),
                                ChatReaction(emoji: "🙏", count: 1, reactedByMe: false),
                                ChatReaction(emoji: "✅", count: 1, reactedByMe: false),
                                ChatReaction(emoji: "🎯", count: 1, reactedByMe: false)]),
    ]
}

// MARK: - Status line (message-list/receipts — states 11–14, 40)

extension ChatMessage {
    private static func receiptSample(_ id: MessageID, muid: String? = nil, minutesAgo: Double, _ text: String,
                            receipt: ReceiptState, deliveredAgo: Double? = nil, readAgo: Double? = nil,
                            failure: CometChatError? = nil) -> ChatMessage {
        ChatMessage(id: id, muid: muid, kind: .text, conversationID: sampleConversationID, sender: sampleMe,
                    sentAt: sampleNow.addingTimeInterval(-minutesAgo * 60), receipt: receipt,
                    sendFailure: failure,
                    deliveredAt: deliveredAgo.map { sampleNow.addingTimeInterval(-$0 * 60) },
                    readAt: readAgo.map { sampleNow.addingTimeInterval(-$0 * 60) }, text: text)
    }

    /// State 11: an optimistic send — no server id yet, identified by its `muid`.
    public static let sampleSending: [ChatMessage] = [
        sample(401, from: sampleAlice, minutesAgo: 6, text: "Send me the address?"),
        receiptSample(0, muid: "muid-402", minutesAgo: 1, "12 Harbour Street", receipt: .sending),
    ]

    /// State 12: sent, delivered and read, oldest first.
    public static let sampleReceipts: [ChatMessage] = [
        receiptSample(411, minutesAgo: 30, "Booked the table", receipt: .read, deliveredAgo: 29, readAgo: 28),
        receiptSample(412, minutesAgo: 20, "For four people", receipt: .delivered, deliveredAgo: 19),
        receiptSample(413, minutesAgo: 10, "At eight", receipt: .sent),
    ]

    /// State 13: a send that failed.
    public static let sampleFailed: [ChatMessage] = [
        sample(421, from: sampleAlice, minutesAgo: 8, text: "Are you on the train?"),
        receiptSample(0, muid: "muid-422", minutesAgo: 5, "Sent from the train", receipt: .failed,
            failure: CometChatError(code: "ERR_NETWORK", message: "No connection.")),
    ]

    /// State 14: an edited message each way. "Edited" is Compose's hardcoded English, as the
    /// SwiftUI mapper returns it (android-bugs.md L19).
    public static let sampleEdited: [ChatMessage] = [
        ChatMessage(id: 431, kind: .text, conversationID: sampleConversationID, sender: sampleAlice,
                    sentAt: sampleNow.addingTimeInterval(-12 * 60), editedAt: sampleNow.addingTimeInterval(-11 * 60),
                    text: "Running 10 minutes late", strings: MessageText(edited: "Edited")),
        ChatMessage(id: 432, kind: .text, conversationID: sampleConversationID, sender: sampleMe,
                    sentAt: sampleNow.addingTimeInterval(-9 * 60), editedAt: sampleNow.addingTimeInterval(-8 * 60),
                    receipt: .read, deliveredAt: sampleNow.addingTimeInterval(-9 * 60),
                    readAt: sampleNow.addingTimeInterval(-8 * 60), text: "No problem, see you at 8:10",
                    strings: MessageText(edited: "Edited")),
    ]

    /// State 40, the status-line half: pinned, saved and both, each way; the deleted one shows
    /// neither indicator.
    public static let samplePinSave: [ChatMessage] = {
        let pinned = sampleNow.addingTimeInterval(-3 * 60), saved = sampleNow.addingTimeInterval(-2 * 60)
        func m(_ id: MessageID, _ from: ChatUser, _ ago: Double, _ text: String, pin: Bool, save: Bool) -> ChatMessage {
            ChatMessage(id: id, kind: .text, conversationID: sampleConversationID, sender: from,
                        sentAt: sampleNow.addingTimeInterval(-ago * 60), receipt: from == sampleMe ? .read : nil,
                        readAt: from == sampleMe ? sampleNow.addingTimeInterval(-(ago - 1) * 60) : nil, text: text,
                        pinnedAt: pin ? pinned : nil, pinnedBy: pin ? from.id : nil, savedAt: save ? saved : nil)
        }
        return [
            m(441, sampleAlice, 40, "Gate code is 4417", pin: true, save: false),
            m(442, sampleMe, 35, "Saving that one", pin: false, save: true),
            m(443, sampleAlice, 30, "Parking is on level 2", pin: true, save: true),
            m(444, sampleMe, 25, "Pinned for everyone", pin: true, save: false),
            m(445, sampleAlice, 20, "Bring the blue folder", pin: false, save: true),
            m(446, sampleMe, 15, "Both on mine too", pin: true, save: true),
        ]
    }()

    /// State 40: a pinned and saved message that was then deleted — no indicator shows.
    public static let samplePinSaveDeleted: [ChatMessage] = [
        ChatMessage(id: 451, kind: .text, conversationID: sampleConversationID, sender: sampleAlice,
                    sentAt: sampleNow.addingTimeInterval(-10 * 60), deletedAt: sampleNow.addingTimeInterval(-4 * 60),
                    pinnedAt: sampleNow.addingTimeInterval(-8 * 60), pinnedBy: "alice",
                    savedAt: sampleNow.addingTimeInterval(-7 * 60),
                    strings: MessageText(tombstone: CometChatStrings.messageDeleted)),
        ChatMessage(id: 452, kind: .text, conversationID: sampleConversationID, sender: sampleMe,
                    sentAt: sampleNow.addingTimeInterval(-6 * 60), deletedAt: sampleNow.addingTimeInterval(-3 * 60),
                    receipt: .read, pinnedAt: sampleNow.addingTimeInterval(-5 * 60), pinnedBy: "me",
                    savedAt: sampleNow.addingTimeInterval(-5 * 60),
                    strings: MessageText(tombstone: CometChatStrings.messageDeleted)),
    ]
}

// MARK: - Text bubble (bubbles.md §4.1)

extension ChatMessage {

    /// A mention of `user` at the first `<@uid:…>` token for it in `text`, as the mapper
    /// resolves it — the token's UTF-16 range and the user's JSON (uid, name).
    public static func sampleMention(_ user: ChatUser, in text: String) -> CometChatMention {
        let token = "<@uid:\(user.id)>"
        let range = (text as NSString).range(of: token)
        return CometChatMention(target: .user(uid: user.id), underlyingText: token,
                                data: ["uid": .string(user.id), "name": .string(user.name)],
                                sourceRange: range.location..<(range.location + range.length))
    }

    /// Mention-all at the first `<@all:all>` in `text`.
    public static func sampleMentionAll(in text: String) -> CometChatMention {
        let token = "<@all:all>"
        let range = (text as NSString).range(of: token)
        return CometChatMention(target: .all(id: "all"), underlyingText: token,
                                sourceRange: range.location..<(range.location + range.length))
    }

    private static func textSample(_ id: MessageID, from sender: ChatUser, minutesAgo: Double, _ text: String,
                                   mentions: (String) -> [CometChatMention] = { _ in [] },
                                   edited: Bool = false, translated: String? = nil) -> ChatMessage {
        let sentAt = sampleNow.addingTimeInterval(-minutesAgo * 60)
        return ChatMessage(id: id, kind: .text, conversationID: sampleConversationID, sender: sender,
                           sentAt: sentAt, editedAt: edited ? sentAt.addingTimeInterval(60) : nil,
                           receipt: sender == sampleMe ? .read : nil, text: text, mentions: mentions(text),
                           strings: MessageText(edited: edited ? "Edited" : nil,
                                                translated: translated == nil ? nil : MessageMapper.composeTranslated),
                           translatedText: translated)
    }

    /// One incoming and one outgoing message per text-bubble state (bubbles.md §4.1 States):
    /// plain, mentions, markdown, code, block-quote, edited, long, RTL, emoji-only; and translated
    /// (§4.14), as the Translate option leaves the row — the translation and the SwiftUI mapper's
    /// caption.
    public static let sampleTextBubbles: [String: [ChatMessage]] = [
        "plain": [
            textSample(601, from: sampleAlice, minutesAgo: 20, "Morning! Are we still on for Friday?"),
            textSample(602, from: sampleMe, minutesAgo: 19, "Yes — 10 at the usual place."),
        ],
        "mentions": [
            textSample(611, from: sampleAlice, minutesAgo: 20,
                       "Hey <@uid:me>, can you loop in <@uid:kabir>? <@all:all> please read.",
                       mentions: { [sampleMention(sampleMe, in: $0), sampleMention(sampleKabir, in: $0),
                                    sampleMentionAll(in: $0)] }),
            textSample(612, from: sampleMe, minutesAgo: 19,
                       "Done — **<@uid:kabir>** is on it, thanks <@uid:alice>!",
                       mentions: { [sampleMention(sampleKabir, in: $0), sampleMention(sampleAlice, in: $0)] }),
        ],
        "markdown": [
            textSample(621, from: sampleAlice, minutesAgo: 20,
                       "**Bold**, _italic_, ~~struck~~, <u>underlined</u>, `inline code` and a [link](cometchat.com)\n- first item\n- second item\n1. step one\nBare text stays plain: https://example.com, +1 555 0100, a@b.co"),
            textSample(622, from: sampleMe, minutesAgo: 19,
                       "**Bold**, _italic_, `inline code` and a [link](https://www.cometchat.com)\n- first item\n2. step two"),
        ],
        "code": [
            textSample(631, from: sampleAlice, minutesAgo: 20,
                       "Try this:\n```swift\nlet greeting = \"Hello\"\nprint(greeting)\n```\nWorks?"),
            textSample(632, from: sampleMe, minutesAgo: 19, "```\nnpm install\n```"),
        ],
        "quote": [
            textSample(641, from: sampleAlice, minutesAgo: 20,
                       "> Are we still on for Friday?\n> 10 at the usual place\nYes, see you there"),
            textSample(642, from: sampleMe, minutesAgo: 19, "> Sent by <@uid:alice>\nOn my way",
                       mentions: { [sampleMention(sampleAlice, in: $0)] }),
        ],
        "edited": [
            textSample(651, from: sampleAlice, minutesAgo: 20, "Running 10 minutes late", edited: true),
            textSample(652, from: sampleMe, minutesAgo: 19, "No worries, see you soon", edited: true),
        ],
        "long": [
            textSample(661, from: sampleAlice, minutesAgo: 20, String(repeating: "A very long message that wraps across many lines to test the bubble's width and wrapping. ", count: 5)),
            textSample(662, from: sampleMe, minutesAgo: 19, String(repeating: "Supercalifragilisticexpialidocious ", count: 8)),
        ],
        "rtl": [
            textSample(671, from: sampleAlice, minutesAgo: 20, "أراك غدًا في الساعة العاشرة"),
            textSample(672, from: sampleMe, minutesAgo: 19, "שלום, נתראה מחר בעשר"),
        ],
        "emoji": [
            textSample(681, from: sampleAlice, minutesAgo: 20, "🎉🎉🎉"),
            textSample(682, from: sampleMe, minutesAgo: 19, "👍"),
        ],
        "translated": [
            textSample(691, from: sampleAlice, minutesAgo: 20, "¿Seguimos el viernes a las diez?",
                       translated: "Are we still on for Friday at ten?"),
            textSample(692, from: sampleMe, minutesAgo: 19, "Oui, à vendredi !", translated: "Yes, see you on Friday!"),
        ],
    ]
}

// MARK: - Deleted and unsupported (message-list/bubble-deleted — states 15, 25)

extension ChatMessage {
    /// A deleted `kind` from `sender`, carrying the mapper's tombstone and whatever `extra` adds.
    private static func deletedSample(_ id: MessageID, _ kind: MessageKind, from sender: ChatUser, minutesAgo: Double,
                                      text: String? = nil, attachments: [ChatAttachment] = [],
                                      replyCount: Int = 0, quoted: QuotedMessage? = nil, edited: Bool = false,
                                      pinned: Bool = false, saved: Bool = false,
                                      reactions: [ChatReaction] = []) -> ChatMessage {
        let sent = sampleNow.addingTimeInterval(-minutesAgo * 60)
        return ChatMessage(id: id, kind: kind, conversationID: sampleConversationID, sender: sender, sentAt: sent,
                           editedAt: edited ? sent.addingTimeInterval(30) : nil, deletedAt: sent.addingTimeInterval(60),
                           receipt: sender == sampleMe ? .read : nil, text: text, attachments: attachments,
                           replyCount: replyCount, quoted: quoted,
                           pinnedAt: pinned ? sent.addingTimeInterval(40) : nil, pinnedBy: pinned ? sender.id : nil,
                           savedAt: saved ? sent.addingTimeInterval(45) : nil, reactions: reactions,
                           strings: MessageText(tombstone: CometChatStrings.tombstone,
                                                edited: edited ? "Edited" : nil,
                                                replyCount: replyCount > 0 ? sampleReplyCountText(replyCount) : nil))
    }

    /// State 15: a deleted text message each way, between two live ones.
    public static let sampleDeleted: [ChatMessage] = [
        sample(701, from: sampleAlice, minutesAgo: 20, text: "Did you get the tickets?"),
        deletedSample(702, .text, from: sampleAlice, minutesAgo: 18, text: "Wrong chat, sorry"),
        deletedSample(703, .text, from: sampleMe, minutesAgo: 15, text: "Here's the booking code"),
        sample(704, from: sampleMe, minutesAgo: 12, text: "Sent them by e-mail instead"),
    ]

    /// State 15 over every kind: the tombstone replaces what the kind draws (B1). A deleted
    /// sticker keeps its transparent container (L145); a deleted meeting has no status line (L146).
    public static let sampleDeletedKinds: [ChatMessage] = [
        deletedSample(711, .image, from: sampleAlice, minutesAgo: 40, text: "From the trip",
                      attachments: [ChatAttachment(url: URL(string: "poc://image/beach.jpg"), fileName: "beach.jpg",
                                                   fileExtension: "jpg", mimeType: "image/jpeg", size: 482_113)]),
        deletedSample(712, .file, from: sampleMe, minutesAgo: 36,
                      attachments: [ChatAttachment(url: URL(string: "poc://file/agenda.pdf"), fileName: "agenda.pdf",
                                                   fileExtension: "pdf", mimeType: "application/pdf", size: 88_000)]),
        deletedSample(713, .voiceNote, from: sampleAlice, minutesAgo: 32),
        deletedSample(714, .poll, from: sampleMe, minutesAgo: 28),
        deletedSample(715, .sticker, from: sampleAlice, minutesAgo: 24),
        deletedSample(716, .sticker, from: sampleMe, minutesAgo: 20),
        deletedSample(717, .meeting, from: sampleAlice, minutesAgo: 16),
        deletedSample(718, MessageKind(category: "custom", type: "location"), from: sampleMe, minutesAgo: 12),
    ]

    /// State 15 with everything a live message could carry around it: the reactions footer
    /// stays (L16); the quote, the thread row, the receipt, the pinned / saved glyphs and
    /// "edited" do not.
    public static let sampleDeletedSocial: [ChatMessage] = [
        deletedSample(721, .text, from: sampleAlice, minutesAgo: 20, text: "See the thread",
                      replyCount: 4, quoted: QuotedMessage(messageID: 701, title: "You",
                                                           subtitle: AttributedString("Did you get the tickets?")),
                      edited: true, pinned: true, saved: true,
                      reactions: [ChatReaction(emoji: "😮", count: 2, reactedByMe: true),
                                  ChatReaction(emoji: "👍", count: 1, reactedByMe: false)]),
        deletedSample(722, .text, from: sampleMe, minutesAgo: 10, text: "Never mind",
                      replyCount: 2, quoted: QuotedMessage(messageID: 721, title: "Alice Nguyen",
                                                           subtitle: AttributedString("See the thread")),
                      edited: true, pinned: true,
                      reactions: [ChatReaction(emoji: "😂", count: 3, reactedByMe: false)]),
    ]

    /// State 25 on every side: an unknown kind from each sender, and an unknown action type,
    /// which is centred and chrome-less as every action is (bubbles.md B2).
    public static let sampleUnsupportedSides: [ChatMessage] = [
        ChatMessage(id: 731, kind: MessageKind(category: "interactive", type: "scheduler"),
                    conversationID: sampleConversationID, sender: sampleAlice,
                    sentAt: sampleNow.addingTimeInterval(-15 * 60)),
        ChatMessage(id: 732, kind: MessageKind(category: "custom", type: "acme_order"),
                    conversationID: sampleConversationID, sender: sampleMe,
                    sentAt: sampleNow.addingTimeInterval(-12 * 60), receipt: .read),
        ChatMessage(id: 733, kind: MessageKind(category: "action", type: "message"),
                    conversationID: sampleConversationID, sender: sampleAlice,
                    sentAt: sampleNow.addingTimeInterval(-9 * 60)),
    ]
}

// MARK: - Group-action and call rows (message-list/bubble-action — states 16, 17)

extension ChatMessage {
    private static func actionSample(_ id: MessageID, minutesAgo: Double, _ sentence: String,
                                     by sender: ChatUser = sampleAlice) -> ChatMessage {
        ChatMessage(id: id, kind: .groupAction, conversationID: sampleConversationID, sender: sender,
                    sentAt: sampleNow.addingTimeInterval(-minutesAgo * 60), strings: MessageText(action: sentence))
    }

    /// A call row as the mapper builds it: the facts, and the shared label for them (L311).
    private static func callSample(_ id: MessageID, _ kind: MessageKind, _ status: ChatCall.Status,
                                   byMe: Bool, minutesAgo: Double) -> ChatMessage {
        let call = ChatCall(status: status, initiatedByMe: byMe)
        let label = MessageMapper.callStatusText(isVideo: kind == .videoCall, status: status, initiatedByMe: byMe)
        return ChatMessage(id: id, kind: kind, conversationID: sampleConversationID,
                           sender: byMe ? sampleMe : sampleAlice,
                           sentAt: sampleNow.addingTimeInterval(-minutesAgo * 60),
                           strings: MessageText(action: label), call: call)
    }

    /// State 16: a member joins, leaves, is kicked and has their scope changed — the SDK's
    /// sentences, carried by the mapper.
    public static let sampleGroupActions: [ChatMessage] = [
        actionSample(1601, minutesAgo: 40, "Kabir Rao joined", by: sampleKabir),
        sample(1602, from: sampleKabir, minutesAgo: 38, text: "Hi everyone!"),
        actionSample(1603, minutesAgo: 30, "Alice Nguyen made Kabir Rao admin"),
        actionSample(1604, minutesAgo: 20, "Alice Nguyen kicked Kabir Rao"),
        actionSample(1605, minutesAgo: 10, "Kabir Rao left", by: sampleKabir),
    ]

    /// State 16: a sentence wider than the row — one line, truncated, as v5's label.
    public static let sampleGroupActionLong: [ChatMessage] = [
        actionSample(1611, minutesAgo: 5,
                     "Maximiliana Featherstonehaugh-Worthington made Bartholomew Wolstenholme-Kensington moderator"),
    ]

    /// State 16 with `hideGroupActionMessages`: the actions go, the call and the texts stay.
    public static let sampleActionsAndCall: [ChatMessage] = [
        sample(1621, from: sampleAlice, minutesAgo: 30, text: "Adding Kabir to the group"),
        actionSample(1622, minutesAgo: 29, "Alice Nguyen added Kabir Rao"),
        callSample(1623, .audioCall, .ended, byMe: false, minutesAgo: 20),
        actionSample(1624, minutesAgo: 10, "Kabir Rao left", by: sampleKabir),
        sample(1625, from: sampleMe, minutesAgo: 5, text: "See you all tomorrow"),
    ]

    /// State 17: a call placed and received, audio and video.
    public static let sampleCallActions: [ChatMessage] = [
        callSample(1701, .audioCall, .initiated, byMe: false, minutesAgo: 40),
        callSample(1702, .audioCall, .initiated, byMe: true, minutesAgo: 30),
        callSample(1703, .videoCall, .initiated, byMe: false, minutesAgo: 20),
        callSample(1704, .videoCall, .initiated, byMe: true, minutesAgo: 10),
    ]

    /// State 17: missed calls — unanswered, on either side — in the error colour (v5's rule, L311).
    public static let sampleCallActionsMissed: [ChatMessage] = [
        callSample(1711, .audioCall, .unanswered, byMe: false, minutesAgo: 20),
        callSample(1712, .videoCall, .unanswered, byMe: false, minutesAgo: 10),
        callSample(1726, .videoCall, .unanswered, byMe: true, minutesAgo: 5),
    ]

    /// State 17: every other settled status — ended, rejected, busy, cancelled — with v5's label
    /// and glyph (L311).
    public static let sampleCallActionsEnded: [ChatMessage] = [
        callSample(1721, .audioCall, .ended, byMe: true, minutesAgo: 50),
        callSample(1722, .videoCall, .ended, byMe: false, minutesAgo: 40),
        callSample(1723, .audioCall, .rejected, byMe: false, minutesAgo: 30),
        callSample(1724, .videoCall, .busy, byMe: true, minutesAgo: 20),
        callSample(1725, .audioCall, .cancelled, byMe: true, minutesAgo: 15),
    ]
}

// MARK: - Separators (states 6–8)

extension ChatMessage {
    /// A message or two on each of four days (state 6) — two older days, yesterday and today —
    /// few enough that the list fits and every separator is on screen.
    public static let sampleDays: [ChatMessage] = [
        sample(401, from: sampleAlice, minutesAgo: 13 * 1440 + 120, text: "Booked the tickets 🎟️"),
        sample(402, from: sampleMe, minutesAgo: 13 * 1440 + 100, text: "Amazing, thank you!"),
        sample(403, from: sampleAlice, minutesAgo: 4 * 1440 + 60, text: "The packing list is in the shared doc"),
        sample(404, from: sampleMe, minutesAgo: 1440 + 30, text: "Leaving at 8 tomorrow"),
        sample(405, from: sampleAlice, minutesAgo: 15, text: "At the gate"),
        sample(406, from: sampleMe, minutesAgo: 5, text: "Right behind you"),
    ]

    /// Eight messages on each of four days (state 7) — long enough to scroll on any phone, so
    /// the list opens scrollable and the sticky date shows the day of its top row.
    public static let sampleDaysLong: [ChatMessage] = (0..<32).map { i in
        let daysAgo = 3 - i / 8
        let lines = ["Did you get the photos?", "Yes — the one from the ridge is my favourite",
                     "We should print a few of them for the wall in the hallway", "Agreed 👍"]
        return sample(500 + i, from: i.isMultiple(of: 2) ? sampleAlice : sampleMe,
                      minutesAgo: Double(daysAgo * 1440 + (8 - i % 8) * 10), text: lines[i % lines.count])
    }

    /// Today's conversation read up to 603 (state 8): the "New" separator sits before Alice's
    /// first unread message, 605 — 604 is ours, so it is never the anchor.
    public static let sampleUnread: [ChatMessage] = [
        sample(601, from: sampleAlice, minutesAgo: 50, text: "Are you coming tonight?"),
        sample(602, from: sampleMe, minutesAgo: 45, text: "Yes, after work"),
        sample(603, from: sampleAlice, minutesAgo: 40, text: "Great, I'll save you a seat"),
        sample(604, from: sampleMe, minutesAgo: 20, text: "Running a little late"),
        sample(605, from: sampleAlice, minutesAgo: 12, text: "No problem"),
        sample(606, from: sampleAlice, minutesAgo: 8, text: "The first set starts at 9"),
        sample(607, from: sampleAlice, minutesAgo: 3, text: "Doors are open now"),
    ]

    /// ``sampleUnread`` as list rows, the unread anchor found as the store finds it.
    public static var sampleUnreadEntries: [MessageListEntry] {
        let anchor = MessageListEntries.firstUnread(in: sampleUnread, lastReadMessageID: 603,
                                                    currentUserUID: sampleMe.id)
        return MessageListEntries.build(sampleUnread, unreadAnchorID: anchor, calendar: sampleCalendar,
                                        labels: DateSeparatorLabels(now: sampleNow))
    }
}

// MARK: - Image and video bubbles (bubbles.md §4.2, §4.3, §5)

extension ChatMessage {

    /// A fixture attachment: `poc://<kind>/<name>`, its MIME by kind. A name holding `portrait`
    /// or `landscape` decodes to that shape in the fixture image source.
    public static func sampleAttachment(_ name: String, mime: String) -> ChatAttachment {
        let ext = (name as NSString).pathExtension
        let folder = mime.split(separator: "/").first.map(String.init) ?? "file"
        return ChatAttachment(url: URL(string: "poc://\(folder)/\(name)"), fileName: name, fileExtension: ext,
                              mimeType: mime, size: 1_200_000)
    }

    public static func sampleImages(_ names: [String]) -> [ChatAttachment] {
        names.map { sampleAttachment($0, mime: "image/jpeg") }
    }

    public static func sampleVideos(_ names: [String]) -> [ChatAttachment] {
        names.map { sampleAttachment($0, mime: "video/mp4") }
    }

    private static func mediaSample(_ id: MessageID, _ kind: MessageKind, from sender: ChatUser, minutesAgo: Double,
                                    _ attachments: [ChatAttachment], caption: String? = nil, edited: Bool = false,
                                    batch: BatchMembership? = nil, pinned: Bool = false,
                                    media: MessageMedia? = nil) -> ChatMessage {
        let sentAt = sampleNow.addingTimeInterval(-minutesAgo * 60)
        return ChatMessage(id: id, kind: kind, conversationID: sampleConversationID, sender: sender,
                           sentAt: sentAt, editedAt: edited ? sentAt.addingTimeInterval(60) : nil,
                           receipt: sender == sampleMe ? .read : nil, text: caption, attachments: attachments,
                           pinnedAt: pinned ? sentAt.addingTimeInterval(120) : nil, batch: batch,
                           strings: MessageText(edited: edited ? "Edited" : nil, mediaLoadFailed: "Failed to load"),
                           media: media ?? MessageMedia(attachments: attachments, attachment: attachments.first))
    }

    /// One incoming and one outgoing message per media-bubble state (bubbles.md §4.2, §4.3
    /// States). Loading, loaded and failed are the image source's, not the message's: the same
    /// messages render each under a fixture source that waits, answers or fails (B6).
    public static let sampleMediaBubbles: [String: [ChatMessage]] = [
        "image1": [
            mediaSample(1101, .image, from: sampleAlice, minutesAgo: 20, sampleImages(["harbour.jpg"])),
            mediaSample(1102, .image, from: sampleMe, minutesAgo: 19, sampleImages(["market.jpg"])),
        ],
        "image2": [
            mediaSample(1111, .image, from: sampleAlice, minutesAgo: 20, sampleImages(["pier.jpg", "gulls.jpg"])),
            mediaSample(1112, .image, from: sampleMe, minutesAgo: 19, sampleImages(["tram.jpg", "bridge.jpg"])),
        ],
        "image3Portrait": [
            mediaSample(1121, .image, from: sampleAlice, minutesAgo: 20,
                        sampleImages(["tower-portrait.jpg", "cafe.jpg", "steps.jpg"])),
            mediaSample(1122, .image, from: sampleMe, minutesAgo: 19,
                        sampleImages(["door-portrait.jpg", "lamp.jpg", "tiles.jpg"])),
        ],
        "image3Landscape": [
            mediaSample(1131, .image, from: sampleAlice, minutesAgo: 20,
                        sampleImages(["bay-landscape.jpg", "boat.jpg", "net.jpg"])),
            mediaSample(1132, .image, from: sampleMe, minutesAgo: 19,
                        sampleImages(["ridge-landscape.jpg", "trail.jpg", "hut.jpg"])),
        ],
        "image4": [
            mediaSample(1141, .image, from: sampleAlice, minutesAgo: 20,
                        sampleImages(["a.jpg", "b.jpg", "c.jpg", "d.jpg"])),
            mediaSample(1142, .image, from: sampleMe, minutesAgo: 19,
                        sampleImages(["e.jpg", "f.jpg", "g.jpg", "h.jpg"])),
        ],
        "imageOverflow": [
            mediaSample(1151, .image, from: sampleAlice, minutesAgo: 20,
                        sampleImages(["1.jpg", "2.jpg", "3.jpg", "4.jpg", "5.jpg", "6.jpg", "7.jpg"])),
            mediaSample(1152, .image, from: sampleMe, minutesAgo: 19,
                        sampleImages(["8.jpg", "9.jpg", "10.jpg", "11.jpg", "12.jpg"])),
        ],
        // A server-sent message mixing kinds: the mismatched attachments stay as broken tiles.
        "imageBroken": [
            mediaSample(1161, .image, from: sampleAlice, minutesAgo: 20,
                        [sampleAttachment("song.mp3", mime: "audio/mpeg")] + sampleImages(["kite.jpg"])
                        + [sampleAttachment("notes.pdf", mime: "application/pdf")] + sampleImages(["sand.jpg"])),
            mediaSample(1162, .image, from: sampleMe, minutesAgo: 19,
                        sampleImages(["shell.jpg"]) + [sampleAttachment("clip.mov", mime: "video/quicktime")]),
        ],
        "imageCaption": [
            mediaSample(1171, .image, from: sampleAlice, minutesAgo: 20, sampleImages(["menu.jpg", "dessert.jpg"]),
                        caption: "The **dessert** was the best part — `tiramisu` again?"),
            mediaSample(1172, .image, from: sampleMe, minutesAgo: 19, sampleImages(["receipt.jpg"]),
                        caption: "Split it _three_ ways:\n```\n42.60 / 3 = 14.20\n```"),
        ],
        "imageCaptionEdited": [
            mediaSample(1181, .image, from: sampleAlice, minutesAgo: 20, sampleImages(["poster.jpg"]),
                        caption: "Doors open at 7, not 8", edited: true),
            mediaSample(1182, .image, from: sampleMe, minutesAgo: 19, sampleImages(["ticket.jpg"]),
                        caption: "Row F, seats 11–12", edited: true),
        ],
        "video1": [
            mediaSample(1201, .video, from: sampleAlice, minutesAgo: 20, sampleVideos(["waves.mp4"])),
            mediaSample(1202, .video, from: sampleMe, minutesAgo: 19, sampleVideos(["street.mp4"])),
        ],
        "video3": [
            mediaSample(1211, .video, from: sampleAlice, minutesAgo: 20,
                        sampleVideos(["dance-portrait.mp4", "crowd.mp4", "stage.mp4"])),
            mediaSample(1212, .video, from: sampleMe, minutesAgo: 19,
                        sampleVideos(["drive-landscape.mp4", "road.mp4", "sky.mp4"])),
        ],
        "videoOverflow": [
            mediaSample(1221, .video, from: sampleAlice, minutesAgo: 20,
                        sampleVideos(["v1.mp4", "v2.mp4", "v3.mp4", "v4.mp4", "v5.mp4", "v6.mp4"]),
                        caption: "Highlights from the match"),
            mediaSample(1222, .video, from: sampleMe, minutesAgo: 19,
                        sampleVideos(["v7.mp4", "v8.mp4"]) + [sampleAttachment("cover.jpg", mime: "image/jpeg")]),
        ],
        // The thumbnail extension's image stands in for tile 0 only.
        "videoThumbnail": [
            mediaSample(1231, .video, from: sampleAlice, minutesAgo: 20, sampleVideos(["talk.mp4", "q-and-a.mp4"]),
                        media: MessageMedia(attachments: sampleVideos(["talk.mp4", "q-and-a.mp4"]),
                                            thumbnailURL: URL(string: "poc://image/talk-thumbnail.jpg"))),
            mediaSample(1232, .video, from: sampleMe, minutesAgo: 19, sampleVideos(["demo.mp4"]),
                        media: MessageMedia(attachments: sampleVideos(["demo.mp4"]),
                                            thumbnailURL: URL(string: "poc://image/demo-thumbnail.jpg"))),
        ],
    ]

    /// `enableMultipleAttachments` off (B3, L22): the legacy bubbles never read the SDK's list —
    /// each message's SDK list differs from what it draws.
    public static let sampleLegacyMedia: [ChatMessage] = [
        // The metadata list wins (Compose, non-empty): three tiles, not the SDK's two.
        mediaSample(1301, .image, from: sampleAlice, minutesAgo: 30, sampleImages(["sdk-1.jpg", "sdk-2.jpg"]),
                    media: MessageMedia(attachments: sampleImages(["sdk-1.jpg", "sdk-2.jpg"]),
                                        metadataAttachments: sampleImages(["meta-1.jpg", "meta-2.jpg", "meta-3.jpg"]),
                                        attachment: sampleAttachment("single.jpg", mime: "image/jpeg"))),
        // No metadata list: the single attachment, at v5's classic size.
        mediaSample(1302, .image, from: sampleMe, minutesAgo: 28, sampleImages(["sdk-3.jpg", "sdk-4.jpg"]),
                    caption: "Just the one",
                    media: MessageMedia(attachments: sampleImages(["sdk-3.jpg", "sdk-4.jpg"]),
                                        attachment: sampleAttachment("single-2.jpg", mime: "image/jpeg"))),
        // Five in the metadata: 2 × 2 and a "+1" that opens nothing (L130).
        mediaSample(1303, .image, from: sampleAlice, minutesAgo: 26, [],
                    media: MessageMedia(metadataAttachments: sampleImages(["m1.jpg", "m2.jpg", "m3.jpg", "m4.jpg", "m5.jpg"]))),
        // A video with no thumbnail: its file goes to the image source, which cannot decode it (L22).
        mediaSample(1304, .video, from: sampleMe, minutesAgo: 24, sampleVideos(["sdk.mp4"]),
                    media: MessageMedia(attachments: sampleVideos(["sdk.mp4"]),
                                        attachment: sampleAttachment("single.mp4", mime: "video/mp4"))),
        // With a thumbnail: the image source draws it.
        mediaSample(1305, .video, from: sampleAlice, minutesAgo: 22, sampleVideos(["sdk-2.mp4"]),
                    media: MessageMedia(attachments: sampleVideos(["sdk-2.mp4"]),
                                        attachment: sampleAttachment("single-2.mp4", mime: "video/mp4"),
                                        thumbnailURL: URL(string: "poc://image/single-2-thumbnail.jpg"))),
    ]

    /// State 27: two multi-attachment batches in a group — Alice's three rows (images, a video,
    /// images with the caption, the middle one pinned) and my two (images, a video with the
    /// caption). The avatar and name show on the first row, the status line under the last only —
    /// a pinned middle row included (L4).
    public static let sampleMediaBatch: [ChatMessage] = [
        mediaSample(1401, .image, from: sampleAlice, minutesAgo: 30, sampleImages(["b1.jpg", "b2.jpg"]),
                    batch: BatchMembership(id: "batch-alice", index: 0, size: 3)),
        mediaSample(1402, .video, from: sampleAlice, minutesAgo: 30, sampleVideos(["b3.mp4"]),
                    batch: BatchMembership(id: "batch-alice", index: 1, size: 3), pinned: true),
        mediaSample(1403, .image, from: sampleAlice, minutesAgo: 30, sampleImages(["b4.jpg", "b5.jpg", "b6.jpg", "b7.jpg"]),
                    caption: "Everything from Saturday",
                    batch: BatchMembership(id: "batch-alice", index: 2, size: 3)),
        mediaSample(1404, .image, from: sampleMe, minutesAgo: 20, sampleImages(["c1.jpg"]),
                    batch: BatchMembership(id: "batch-me", index: 0, size: 2)),
        mediaSample(1405, .video, from: sampleMe, minutesAgo: 20, sampleVideos(["c2.mp4", "c3.mp4"]),
                    caption: "And the two clips",
                    batch: BatchMembership(id: "batch-me", index: 1, size: 2)),
    ]
}

// MARK: - File bubble (message-list/bubble-file — bubbles.md §4.5)

extension ChatMessage {
    /// A remote file, as the SDK hands it over; `remote: false` is one still uploading (no URL).
    public static func sampleFile(_ name: String, _ mimeType: String, size: Int, remote: Bool = true) -> ChatAttachment {
        ChatAttachment(url: remote ? URL(string: "https://files.example.invalid/\(name)") : nil, fileName: name,
                       fileExtension: (name as NSString).pathExtension, mimeType: mimeType, size: size)
    }

    private static func fileSample(_ id: MessageID, from sender: ChatUser, minutesAgo: Double,
                                   _ files: [ChatAttachment], caption: String? = nil,
                                   media: MessageMedia? = nil) -> ChatMessage {
        ChatMessage(id: id, kind: .file, conversationID: sampleConversationID, sender: sender,
                    sentAt: sampleNow.addingTimeInterval(-minutesAgo * 60),
                    receipt: sender == sampleMe ? .read : nil, text: caption, attachments: files,
                    media: media ?? MessageMedia(attachments: files, attachment: files.first))
    }

    private static let sampleFileSet: [ChatAttachment] = [
        sampleFile("Q3-report.pdf", "application/pdf", size: 1_572_864),
        sampleFile("Minutes.docx", "application/vnd.openxmlformats-officedocument.wordprocessingml.document", size: 245_760),
        sampleFile("Budget.xlsx", "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", size: 88_064),
        sampleFile("Roadmap.pptx", "application/vnd.openxmlformats-officedocument.presentationml.presentation", size: 12_582_912),
        sampleFile("Assets.zip", "application/zip", size: 48_234_496),
    ]

    /// One incoming and one outgoing message per file-bubble state (bubbles.md §4.5 States) —
    /// types: one file of each glyph type, the link glyph for an unmatched remote file and the
    /// unknown one for a file still uploading (L135); single; long name; 2–3; 4+ collapsed;
    /// caption; legacy (`enableMultipleAttachments` off — the metadata list, "Download All").
    public static let sampleFileBubbles: [String: [ChatMessage]] = [
        "types": [
            fileSample(4501, from: sampleAlice, minutesAgo: 60, [sampleFile("Contract.pdf", "application/pdf", size: 204_800)]),
            fileSample(4502, from: sampleMe, minutesAgo: 59, [sampleFile("Letter.doc", "application/msword", size: 30_720)]),
            fileSample(4503, from: sampleAlice, minutesAgo: 58, [sampleFile("Leads.csv", "text/csv", size: 1_280)]),
            fileSample(4504, from: sampleMe, minutesAgo: 57, [sampleFile("Pitch.ppt", "application/vnd.ms-powerpoint", size: 3_145_728)]),
            fileSample(4505, from: sampleAlice, minutesAgo: 56, [sampleFile("Backup.tar.gz", "application/gzip", size: 734_003_200)]),
            fileSample(4506, from: sampleMe, minutesAgo: 55, [sampleFile("Interview.m4a", "audio/mp4", size: 5_452_595)]),
            fileSample(4507, from: sampleAlice, minutesAgo: 54, [sampleFile("Walkthrough.mov", "video/quicktime", size: 88_080_384)]),
            fileSample(4508, from: sampleMe, minutesAgo: 53, [sampleFile("Logo.svg", "image/svg+xml", size: 4_300)]),
            fileSample(4509, from: sampleAlice, minutesAgo: 52, [sampleFile("README.md", "text/markdown", size: 532)]),
            fileSample(4510, from: sampleMe, minutesAgo: 51, [sampleFile("firmware.bin", "application/octet-stream", size: 2_097_152)]),
            fileSample(4511, from: sampleAlice, minutesAgo: 50,
                       [sampleFile("firmware.bin", "application/octet-stream", size: 2_097_152, remote: false)]),
        ],
        "single": [
            fileSample(4521, from: sampleAlice, minutesAgo: 20, [sampleFileSet[0]]),
            fileSample(4522, from: sampleMe, minutesAgo: 19, [sampleFileSet[1]]),
        ],
        "long": [
            fileSample(4531, from: sampleAlice, minutesAgo: 20,
                       [sampleFile("Quarterly-business-review-final-v7-approved-by-finance-and-legal.pdf", "application/pdf", size: 9_961_472)]),
            fileSample(4532, from: sampleMe, minutesAgo: 19,
                       [sampleFile("Customer-onboarding-checklist-for-enterprise-accounts-2026.docx",
                                   "application/vnd.openxmlformats-officedocument.wordprocessingml.document", size: 61_440)]),
        ],
        "multiple": [
            fileSample(4541, from: sampleAlice, minutesAgo: 20, Array(sampleFileSet.prefix(2))),
            fileSample(4542, from: sampleMe, minutesAgo: 19, Array(sampleFileSet.prefix(3))),
        ],
        "collapsed": [
            fileSample(4551, from: sampleAlice, minutesAgo: 20, sampleFileSet),
            fileSample(4552, from: sampleMe, minutesAgo: 19, Array(sampleFileSet.prefix(4))),
        ],
        "caption": [
            fileSample(4561, from: sampleAlice, minutesAgo: 20, Array(sampleFileSet.prefix(2)),
                       caption: "The **final** numbers are in the report — see page 4"),
            fileSample(4562, from: sampleMe, minutesAgo: 19, [sampleFileSet[2]], caption: "Updated with `Q4` targets"),
        ],
        "legacy": [
            fileSample(4571, from: sampleAlice, minutesAgo: 20, [sampleFileSet[0]]),
            fileSample(4572, from: sampleMe, minutesAgo: 19, [sampleFileSet[1]]),
            fileSample(4573, from: sampleAlice, minutesAgo: 18, Array(sampleFileSet.prefix(3)), caption: "Not shown (L139)",
                       media: MessageMedia(metadataAttachments: Array(sampleFileSet.prefix(3)), attachment: sampleFileSet[0])),
            fileSample(4574, from: sampleMe, minutesAgo: 17, Array(sampleFileSet.prefix(2)),
                       media: MessageMedia(metadataAttachments: Array(sampleFileSet.prefix(2)), attachment: sampleFileSet[0])),
        ],
    ]
}

// MARK: - Moderation (message-list/states — state 21)

extension ChatMessage {
    /// One of ours with a moderation `verdict`, carrying the mapper's notice when it is disapproved.
    private static func moderatedSample(_ id: MessageID, minutesAgo: Double, _ text: String,
                                        _ verdict: ModerationVerdict, deleted: Bool = false) -> ChatMessage {
        let sent = sampleNow.addingTimeInterval(-minutesAgo * 60)
        return ChatMessage(id: id, kind: .text, conversationID: sampleConversationID, sender: sampleMe, sentAt: sent,
                           deletedAt: deleted ? sent.addingTimeInterval(60) : nil, receipt: .read, text: text,
                           moderation: verdict,
                           strings: MessageText(tombstone: deleted ? CometChatStrings.tombstone : nil,
                                                moderationNotice: verdict == .disapproved
                                                    ? CometChatStrings.moderationBlockMessage : nil))
    }

    /// State 21: two disapproved messages of ours — a short one, which the warning widens, and a
    /// long one — then a pending and an approved one, which draw no warning.
    public static let sampleModerated: [ChatMessage] = [
        sample(9101, from: sampleAlice, minutesAgo: 14, text: "Can you share the invite link?"),
        moderatedSample(9102, minutesAgo: 12, "Sure", .disapproved),
        moderatedSample(9103, minutesAgo: 10, "Here it is, and my number too so you can reach me after nine tonight",
                        .disapproved),
        moderatedSample(9104, minutesAgo: 6, "Did that come through?", .pending),
        moderatedSample(9105, minutesAgo: 4, "Let me know", .approved),
    ]

    /// State 21 after a deletion: the disapproved message deleted keeps the warning under its
    /// tombstone, as on Android (android-bugs.md L110).
    public static let sampleModeratedDeleted: [ChatMessage] = [
        sample(9111, from: sampleAlice, minutesAgo: 14, text: "Can you share the invite link?"),
        moderatedSample(9112, minutesAgo: 12, "Here it is", .disapproved, deleted: true),
        moderatedSample(9113, minutesAgo: 8, "Sent it by email instead", .approved),
    ]
}

// MARK: - Audio bubble (message-list/bubble-audio — bubbles.md §4.4)

extension ChatMessage {
    private static func audioSample(_ id: MessageID, _ kind: MessageKind = .audio, from sender: ChatUser,
                                    minutesAgo: Double, _ files: [ChatAttachment], caption: String? = nil,
                                    media: MessageMedia? = nil) -> ChatMessage {
        ChatMessage(id: id, kind: kind, conversationID: sampleConversationID, sender: sender,
                    sentAt: sampleNow.addingTimeInterval(-minutesAgo * 60),
                    receipt: sender == sampleMe ? .read : nil, text: caption, attachments: files,
                    media: media ?? MessageMedia(attachments: files, attachment: files.first))
    }

    private static let sampleAudioSet: [ChatAttachment] = [
        sampleFile("Morning-standup.m4a", "audio/mp4", size: 1_153_434),
        sampleFile("Interview-part-2.mp3", "audio/mpeg", size: 5_452_595),
        sampleFile("Field-recording.wav", "audio/wav", size: 10_485_760),
        sampleFile("Podcast-intro.aac", "audio/aac", size: 734_003),
        sampleFile("Voice-memo.m4a", "audio/x-m4a", size: 245_760),
    ]

    /// One incoming and one outgoing message per audio-bubble state (bubbles.md §4.4 States) —
    /// states: a voice note and a single audio card each way, for the playback states; voiceNote: a
    /// size on the time line and, with no size, zeros (L143); single; multiple: two and three cards,
    /// one broken; collapsed: 4+; caption; legacy (`enableMultipleAttachments` off — the single
    /// attachment of a multi-audio message, a voice note, and one with no URL).
    public static let sampleAudioBubbles: [String: [ChatMessage]] = [
        "states": [
            audioSample(4601, .voiceNote, from: sampleAlice, minutesAgo: 30,
                        [sampleFile("voice-note-alice.m4a", "audio/mp4", size: 45_056)]),
            audioSample(4602, .voiceNote, from: sampleMe, minutesAgo: 29,
                        [sampleFile("voice-note-me.m4a", "audio/mp4", size: 31_744)]),
            audioSample(4603, from: sampleAlice, minutesAgo: 28, [sampleAudioSet[0]]),
            audioSample(4604, from: sampleMe, minutesAgo: 27, [sampleAudioSet[1]]),
        ],
        "voiceNote": [
            audioSample(4611, .voiceNote, from: sampleAlice, minutesAgo: 20,
                        [sampleFile("voice-note-1.m4a", "audio/mp4", size: 1_572_864)]),
            audioSample(4612, .voiceNote, from: sampleMe, minutesAgo: 19,
                        [sampleFile("voice-note-2.m4a", "audio/mp4", size: 0)]),
        ],
        "multiple": [
            audioSample(4621, from: sampleAlice, minutesAgo: 20, Array(sampleAudioSet.prefix(2))),
            audioSample(4622, from: sampleMe, minutesAgo: 19,
                        [sampleAudioSet[2], sampleFile("Cover-art.png", "image/png", size: 88_064), sampleAudioSet[3]]),
        ],
        "collapsed": [
            audioSample(4631, from: sampleAlice, minutesAgo: 20, sampleAudioSet),
            audioSample(4632, from: sampleMe, minutesAgo: 19, Array(sampleAudioSet.prefix(4))),
        ],
        "caption": [
            audioSample(4641, from: sampleAlice, minutesAgo: 20, Array(sampleAudioSet.prefix(2)),
                        caption: "Both **takes** from today — the second is cleaner"),
            audioSample(4642, from: sampleMe, minutesAgo: 19, [sampleAudioSet[4]], caption: "Updated `v2` mix"),
        ],
        "legacy": [
            audioSample(4651, from: sampleAlice, minutesAgo: 20, Array(sampleAudioSet.prefix(3)), caption: "Not shown (B3)"),
            audioSample(4652, .voiceNote, from: sampleMe, minutesAgo: 19,
                        [sampleFile("voice-note-3.m4a", "audio/mp4", size: 22_528)]),
            audioSample(4653, from: sampleAlice, minutesAgo: 18,
                        [sampleFile("Uploading.m4a", "audio/mp4", size: 0, remote: false)]),
        ],
    ]
}

// MARK: - Option menu (states 41, 42)

extension ChatMessage {
    /// A short conversation the option menu opens over; the pressed message is its middle row.
    public static func sampleMenuConversation(pressed: ChatMessage) -> [ChatMessage] {
        [sample(1901, from: sampleAlice, minutesAgo: 30, text: "Did you get the tickets?"),
         pressed,
         sample(1903, from: sampleAlice, minutesAgo: 5, text: "See you there")]
    }

    /// Alice's text: in a 1:1 with pin and save on, ten options — two pages (state 41).
    public static let sampleMenuIncoming = sample(1902, from: sampleAlice, minutesAgo: 20,
                                                  text: "Are we still on for Friday?")
    /// My own text: eleven options — Edit, Delete and Info instead of Mark unread and Report.
    public static let sampleMenuOutgoing = sample(1904, from: sampleMe, minutesAgo: 20,
                                                  text: "Yes — 10 at the usual place.")
    /// Alice's text in a thread I follow: "Unsubscribe from thread" (state 42).
    public static let sampleMenuSubscribed = ChatMessage(
        id: 1905, kind: .text, conversationID: sampleConversationID, sender: sampleAlice,
        sentAt: sampleNow.addingTimeInterval(-20 * 60), text: "Thread starter — replies below",
        replyCount: 2, threadSubscribed: true, strings: MessageText(replyCount: "2 Replies"))
}

// MARK: - Sticker bubble (message-list/bubble-sticker — bubbles.md §4.10)

extension ChatMessage {
    /// A sticker's `customData` as the Kit writes it — `sticker_url` and `sticker_name`
    /// (`ComposeMessages.swift:197`) — at the sticker keyboard's fixture URL.
    public static func sampleStickerPayload(_ name: String) -> CustomPayload {
        CustomPayload(customType: MessageKind.sticker.type,
                      data: [StickerMessage.urlKey: .string("poc://sticker/emotions/\(name).png"),
                             StickerMessage.nameKey: .string(name)])
    }

    /// A sticker carrying only the `url` key Android names as a fallback — it has no URL (L8).
    public static let sampleStickerLegacyURLPayload = CustomPayload(
        customType: MessageKind.sticker.type,
        data: [StickerMessage.legacyURLKey: .string("poc://sticker/emotions/legacy.png"),
               StickerMessage.nameKey: .string("legacy")])

    private static func stickerSample(_ id: MessageID, from sender: ChatUser, minutesAgo: Double,
                                      _ payload: CustomPayload, receipt: ReceiptState? = .read,
                                      deleted: Bool = false, quoted: QuotedMessage? = nil, replyCount: Int = 0,
                                      pinned: Bool = false, saved: Bool = false,
                                      reactions: [ChatReaction] = []) -> ChatMessage {
        let sent = sampleNow.addingTimeInterval(-minutesAgo * 60)
        return ChatMessage(id: id, kind: .sticker, conversationID: sampleConversationID, sender: sender, sentAt: sent,
                           deletedAt: deleted ? sent.addingTimeInterval(60) : nil,
                           receipt: sender == sampleMe ? receipt : nil,
                           sendFailure: receipt == .failed && sender == sampleMe
                               ? CometChatError(code: "ERR_NETWORK", message: "No connection.") : nil,
                           custom: payload, replyCount: replyCount, quoted: quoted,
                           pinnedAt: pinned ? sent.addingTimeInterval(40) : nil, pinnedBy: pinned ? sender.id : nil,
                           savedAt: saved ? sent.addingTimeInterval(45) : nil, reactions: reactions,
                           strings: MessageText(tombstone: deleted ? CometChatStrings.tombstone : nil,
                                                replyCount: replyCount > 0 ? sampleReplyCountText(replyCount) : nil,
                                                stickerLoadFailed: StickerMessage.composeLoadFailed))
    }

    /// One incoming and one outgoing sticker per state of bubbles.md §4.10, plus the slot defaults
    /// around it (§6). Loading, loaded and failed are the image source's, not the message's: the
    /// `loaded` messages render each under a fixture source that waits, answers or fails (B6). The
    /// failed text is Compose's hardcoded English, as the SwiftUI mapper returns it (L162).
    public static let sampleStickerBubbles: [String: [ChatMessage]] = [
        "loaded": [
            stickerSample(9201, from: sampleAlice, minutesAgo: 20, sampleStickerPayload("wave")),
            stickerSample(9202, from: sampleMe, minutesAgo: 19, sampleStickerPayload("heart")),
        ],
        // v5: the container regains its colour and the pill becomes the plain status line.
        "reply": [
            stickerSample(9211, from: sampleAlice, minutesAgo: 20, sampleStickerPayload("laugh"),
                          quoted: QuotedMessage(messageID: 9001, title: "You",
                                                subtitle: AttributedString("Friday works for me"))),
            stickerSample(9212, from: sampleMe, minutesAgo: 19, sampleStickerPayload("thumbs"),
                          quoted: QuotedMessage(messageID: 9002, title: "Alice Nguyen",
                                                subtitle: AttributedString("See you there"))),
        ],
        // Only the `url` key: no URL, so the failed state at once, whatever the source (L8).
        "legacyURL": [
            stickerSample(9221, from: sampleAlice, minutesAgo: 20, sampleStickerLegacyURLPayload),
            stickerSample(9222, from: sampleMe, minutesAgo: 19, sampleStickerLegacyURLPayload),
        ],
        // The tombstone keeps the sticker's chrome — no container, the time in the pill (L145, L163).
        "deleted": [
            stickerSample(9231, from: sampleAlice, minutesAgo: 20, sampleStickerPayload("wave"), deleted: true),
            stickerSample(9232, from: sampleMe, minutesAgo: 19, sampleStickerPayload("heart"), deleted: true),
        ],
        // The bubble matrix's receipt column, every state inside the pill.
        "receipts": [
            stickerSample(9241, from: sampleAlice, minutesAgo: 30, sampleStickerPayload("wave")),
            stickerSample(9242, from: sampleMe, minutesAgo: 25, sampleStickerPayload("heart"), receipt: .sending),
            stickerSample(9243, from: sampleMe, minutesAgo: 20, sampleStickerPayload("laugh"), receipt: .sent),
            stickerSample(9244, from: sampleMe, minutesAgo: 15, sampleStickerPayload("thumbs"), receipt: .delivered),
            stickerSample(9245, from: sampleMe, minutesAgo: 10, sampleStickerPayload("party"), receipt: .read),
            stickerSample(9246, from: sampleMe, minutesAgo: 5, sampleStickerPayload("cry"), receipt: .failed),
        ],
        "reactions": [
            stickerSample(9251, from: sampleAlice, minutesAgo: 20, sampleStickerPayload("wave"),
                          reactions: [ChatReaction(emoji: "😂", count: 2, reactedByMe: true),
                                      ChatReaction(emoji: "❤️", count: 1, reactedByMe: false)]),
            stickerSample(9252, from: sampleMe, minutesAgo: 19, sampleStickerPayload("heart"),
                          reactions: ["👍", "🎉", "😮", "🙏", "🔥", "👀"].enumerated().map {
                              ChatReaction(emoji: $1, count: $0 + 1, reactedByMe: $0 == 5) }),
        ],
        "thread": [
            stickerSample(9261, from: sampleAlice, minutesAgo: 20, sampleStickerPayload("wave"), replyCount: 1),
            stickerSample(9262, from: sampleMe, minutesAgo: 19, sampleStickerPayload("heart"), replyCount: 4),
        ],
        // The indicators take the pill's white, before the time.
        "pinnedSaved": [
            stickerSample(9271, from: sampleAlice, minutesAgo: 20, sampleStickerPayload("wave"), pinned: true),
            stickerSample(9272, from: sampleMe, minutesAgo: 19, sampleStickerPayload("heart"), pinned: true, saved: true),
        ],
    ]
}

// MARK: - Meeting bubble (message-list/bubble-meeting — bubbles.md §4.9)

extension ChatMessage {
    /// The meeting fixtures' date: `MeetCall.datePattern` pinned to US English and UTC, so the
    /// subtitle reads the same on every machine.
    public static func sampleMeetingDate(_ sentAt: Date) -> String {
        MeetCall.dateText(sentAt, locale: Locale(identifier: "en_US"), timeZone: TimeZone(identifier: "UTC")!)
    }

    /// A meeting as the SwiftUI mapper builds it: the Kit's own `customData` — `callType` and
    /// `sessionID` (`CallButtonsStore.meetingMessage`), so Join reads an empty id (L155) — who
    /// started it as `call`, Compose's title (L156) and the date (L157). `title` adds a
    /// `customData` title.
    private static func meetingSample(_ id: MessageID, video: Bool, byMe: Bool, minutesAgo: Double,
                                      title: String? = nil, pinned: Bool = false, saved: Bool = false,
                                      replyCount: Int = 0, quoted: QuotedMessage? = nil,
                                      reactions: [ChatReaction] = []) -> ChatMessage {
        var data: [String: SuggestionItem.DataValue] = ["callType": .string(video ? "video" : "audio"),
                                                        "sessionID": .string("group_design")]
        if let title { data["title"] = .string(title) }
        let payload = CustomPayload(customType: "meeting", data: data)
        let sent = sampleNow.addingTimeInterval(-minutesAgo * 60)
        let sender = byMe ? sampleMe : sampleAlice
        return ChatMessage(id: id, kind: .meeting, conversationID: sampleConversationID, sender: sender, sentAt: sent,
                           receipt: byMe ? .read : nil, custom: payload, replyCount: replyCount, quoted: quoted,
                           pinnedAt: pinned ? sent.addingTimeInterval(40) : nil, pinnedBy: pinned ? sender.id : nil,
                           savedAt: saved ? sent.addingTimeInterval(45) : nil, reactions: reactions,
                           strings: MessageText(replyCount: replyCount > 0 ? sampleReplyCountText(replyCount) : nil,
                                                meetingTitle: MeetCall.composeTitle(payload, isVideo: video),
                                                meetingDate: sampleMeetingDate(sent)),
                           call: ChatCall(status: nil, initiatedByMe: byMe))
    }

    /// The meeting bubble's states, each incoming and outgoing where it applies.
    public static let sampleMeetingBubbles: [String: [ChatMessage]] = [
        "voice": [
            meetingSample(1801, video: false, byMe: false, minutesAgo: 20),
            meetingSample(1802, video: false, byMe: true, minutesAgo: 10),
        ],
        "video": [
            meetingSample(1811, video: true, byMe: false, minutesAgo: 20),
            meetingSample(1812, video: true, byMe: true, minutesAgo: 10),
        ],
        // State 40 in the bubble: the glyphs at the row's end, in the date's colour.
        "pinSave": [
            meetingSample(1821, video: false, byMe: false, minutesAgo: 30, pinned: true),
            meetingSample(1822, video: true, byMe: true, minutesAgo: 20, saved: true),
            meetingSample(1823, video: true, byMe: false, minutesAgo: 10, pinned: true, saved: true),
        ],
        // A `customData` title; one too long for the row, truncated; an empty one, drawn empty (L156).
        "title": [
            meetingSample(1831, video: true, byMe: false, minutesAgo: 30, title: "Design review"),
            meetingSample(1832, video: false, byMe: true, minutesAgo: 20,
                          title: "Quarterly planning with the whole platform team and guests", pinned: true),
            meetingSample(1833, video: false, byMe: false, minutesAgo: 10, title: ""),
        ],
        // The slot defaults around it: a quote, reactions, the thread row.
        "social": [
            meetingSample(1841, video: true, byMe: false, minutesAgo: 20, replyCount: 3,
                          reactions: [ChatReaction(emoji: "👍", count: 2, reactedByMe: true),
                                      ChatReaction(emoji: "🎉", count: 1, reactedByMe: false)]),
            meetingSample(1842, video: false, byMe: true, minutesAgo: 10,
                          quoted: QuotedMessage(messageID: 1841, title: "Alice Nguyen",
                                                subtitle: AttributedString("Video Call"))),
        ],
        // Deleted: the tombstone, and no status line (L146).
        "deleted": [
            deletedSample(1851, .meeting, from: sampleAlice, minutesAgo: 20),
            deletedSample(1852, .meeting, from: sampleMe, minutesAgo: 10),
        ],
    ]
}

// MARK: - Poll bubble (message-list/bubble-poll — bubbles.md §4.11)

extension ChatMessage {
    /// Voters beyond the samples' three people, for the avatars and counts.
    static let samplePollPriya = ChatUser(id: "priya", name: "Priya Shah")
    static let samplePollSam = ChatUser(id: "sam", name: "Sam Lee")
    static let samplePollNoor = ChatUser(id: "noor", name: "Noor Haddad")

    /// A poll's `customData` as the polls extension writes it — `id`, `question` and `options` keyed
    /// `"1"` … `"n"` (`PollModels.kt:76-87`).
    public static func samplePollPayload(_ question: String, _ options: [String], id: String = "poll-1") -> CustomPayload {
        var keyed: [String: SuggestionItem.DataValue] = [:]
        for (i, option) in options.enumerated() { keyed[String(i + 1)] = .string(option) }
        return CustomPayload(customType: MessageKind.poll.type,
                             data: [PollMessage.idKey: .string(id), PollMessage.questionKey: .string(question),
                                    PollMessage.optionsKey: .object(keyed)])
    }

    /// The extension's results for `votes` — option `i + 1` voted by `votes[i]`; the total is theirs.
    public static func samplePollResults(_ votes: [[ChatUser]]) -> PollResults {
        var options: [String: PollResults.Option] = [:]
        for (i, voters) in votes.enumerated() {
            options[String(i + 1)] = PollResults.Option(
                count: voters.count,
                voters: voters.map { PollResults.Voter(uid: $0.id, name: $0.name, avatar: $0.avatarURL?.absoluteString) })
        }
        return PollResults(total: votes.reduce(0) { $0 + $1.count }, options: options)
    }

    private static func pollSample(_ id: MessageID, from sender: ChatUser, minutesAgo: Double,
                                   _ payload: CustomPayload, _ results: PollResults?, receipt: ReceiptState? = .read,
                                   quoted: QuotedMessage? = nil, replyCount: Int = 0, pinned: Bool = false,
                                   saved: Bool = false, reactions: [ChatReaction] = []) -> ChatMessage {
        let sent = sampleNow.addingTimeInterval(-minutesAgo * 60)
        return ChatMessage(id: id, kind: .poll, conversationID: sampleConversationID, sender: sender, sentAt: sent,
                           receipt: sender == sampleMe ? receipt : nil,
                           sendFailure: receipt == .failed && sender == sampleMe
                               ? CometChatError(code: "ERR_NETWORK", message: "No connection.") : nil,
                           custom: payload, replyCount: replyCount, quoted: quoted,
                           pinnedAt: pinned ? sent.addingTimeInterval(40) : nil, pinnedBy: pinned ? sender.id : nil,
                           savedAt: saved ? sent.addingTimeInterval(45) : nil, reactions: reactions,
                           strings: MessageText(replyCount: replyCount > 0 ? sampleReplyCountText(replyCount) : nil),
                           pollResults: results)
    }

    private static let samplePollLunch = samplePollPayload("Where should we go for the team lunch?",
                                                           ["Tacos", "Sushi", "Pizza"])
    /// Others voted; I have not.
    private static let samplePollOthersVoted = samplePollResults([[sampleAlice, sampleKabir], [samplePollPriya], []])
    /// I voted for Sushi.
    private static let samplePollMyVote = samplePollResults([[sampleAlice], [sampleMe, sampleKabir, samplePollPriya], []])

    /// One incoming and one outgoing poll per state of bubbles.md §4.11, plus the slot defaults around
    /// it (§6). "Voting" is not the message's: the story seeds the spinner on these messages.
    public static let sampleBubblePolls: [String: [ChatMessage]] = [
        // Others have voted, I have not: the bars and avatars show, every indicator empty.
        "notVoted": [
            pollSample(9301, from: sampleAlice, minutesAgo: 20, samplePollLunch, samplePollOthersVoted),
            pollSample(9302, from: sampleMe, minutesAgo: 19, samplePollLunch, samplePollOthersVoted),
        ],
        // My option carries the check.
        "votedByMe": [
            pollSample(9311, from: sampleAlice, minutesAgo: 20, samplePollLunch, samplePollMyVote),
            pollSample(9312, from: sampleMe, minutesAgo: 19, samplePollLunch, samplePollMyVote),
        ],
        "manyOptions": [
            pollSample(9321, from: sampleAlice, minutesAgo: 20,
                       samplePollPayload("Which day works for the offsite?",
                                         ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday", "None"]),
                       samplePollResults([[sampleKabir], [], [sampleMe, sampleAlice], [samplePollPriya], [], [], [], [samplePollSam]])),
            pollSample(9322, from: sampleMe, minutesAgo: 19,
                       samplePollPayload("Which day works for the offsite?",
                                         ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday", "None"]),
                       samplePollResults([[sampleKabir], [], [sampleAlice], [samplePollPriya], [], [], [], [samplePollSam]])),
        ],
        // Compose's three lines for the question, two per option (`CometChatPollBubble.kt:291`, `:403`).
        "longQuestion": [
            pollSample(9331, from: sampleAlice, minutesAgo: 20,
                       samplePollPayload("If we could move the whole quarterly planning session to a different city for a change of scenery, which of these options would you honestly prefer and why?",
                                         ["A quiet mountain retreat with long walks, no signal and a fireplace in every room",
                                          "Stay home"]),
                       samplePollResults([[sampleKabir], [sampleAlice]])),
            pollSample(9332, from: sampleMe, minutesAgo: 19,
                       samplePollPayload("If we could move the whole quarterly planning session to a different city for a change of scenery, which of these options would you honestly prefer and why?",
                                         ["A quiet mountain retreat with long walks, no signal and a fireplace in every room",
                                          "Stay home"]),
                       samplePollResults([[sampleKabir], [sampleAlice]])),
        ],
        // No results injected: every bar at 0 %, no avatars, no counts.
        "zeroVotes": [
            pollSample(9341, from: sampleAlice, minutesAgo: 20, samplePollLunch, nil),
            pollSample(9342, from: sampleMe, minutesAgo: 19, samplePollLunch, nil),
        ],
        // Five voters on one option: three avatars and the count 5; my vote among them.
        "results": [
            pollSample(9351, from: sampleAlice, minutesAgo: 20, samplePollLunch,
                       samplePollResults([[sampleAlice, sampleKabir, samplePollPriya, samplePollSam, sampleMe],
                                          [samplePollNoor], []])),
            pollSample(9352, from: sampleMe, minutesAgo: 19, samplePollLunch,
                       samplePollResults([[sampleAlice, sampleKabir, samplePollPriya, samplePollSam, sampleMe],
                                          [samplePollNoor], []])),
        ],
        // No `options`: Compose's "Unable to load poll".
        "unavailable": [
            pollSample(9361, from: sampleAlice, minutesAgo: 20,
                       CustomPayload(customType: MessageKind.poll.type, data: [PollMessage.questionKey: .string("Lunch?")]), nil),
            pollSample(9362, from: sampleMe, minutesAgo: 19,
                       CustomPayload(customType: MessageKind.poll.type, data: [PollMessage.questionKey: .string("Lunch?")]), nil),
        ],
        // An empty option is skipped; the one after it moves up and votes for its place (L165).
        "skippedOption": [
            pollSample(9371, from: sampleAlice, minutesAgo: 20, samplePollPayload("Ship on Friday?", ["Yes", "", "Next week"]),
                       samplePollResults([[sampleKabir], [], [sampleAlice]])),
            pollSample(9372, from: sampleMe, minutesAgo: 19, samplePollPayload("Ship on Friday?", ["Yes", "", "Next week"]),
                       samplePollResults([[sampleKabir], [], [sampleAlice]])),
        ],
        "reply": [
            pollSample(9381, from: sampleAlice, minutesAgo: 20, samplePollLunch, samplePollOthersVoted,
                       quoted: QuotedMessage(messageID: 9001, title: "You", subtitle: AttributedString("Lunch on Friday?"))),
            pollSample(9382, from: sampleMe, minutesAgo: 19, samplePollLunch, samplePollOthersVoted,
                       quoted: QuotedMessage(messageID: 9002, title: "Alice Nguyen", subtitle: AttributedString("Let's vote"))),
        ],
        "reactions": [
            pollSample(9391, from: sampleAlice, minutesAgo: 20, samplePollLunch, samplePollMyVote,
                       reactions: [ChatReaction(emoji: "😂", count: 2, reactedByMe: true),
                                   ChatReaction(emoji: "❤️", count: 1, reactedByMe: false)]),
            pollSample(9392, from: sampleMe, minutesAgo: 19, samplePollLunch, samplePollMyVote,
                       reactions: ["👍", "🎉", "😮", "🙏", "🔥", "👀"].enumerated().map {
                           ChatReaction(emoji: $1, count: $0 + 1, reactedByMe: $0 == 5) }),
        ],
        "thread": [
            pollSample(9401, from: sampleAlice, minutesAgo: 20, samplePollLunch, samplePollMyVote, replyCount: 1),
            pollSample(9402, from: sampleMe, minutesAgo: 19, samplePollLunch, samplePollMyVote, replyCount: 4),
        ],
        "pinnedSaved": [
            pollSample(9411, from: sampleAlice, minutesAgo: 20, samplePollLunch, samplePollMyVote, pinned: true),
            pollSample(9412, from: sampleMe, minutesAgo: 19, samplePollLunch, samplePollMyVote, pinned: true, saved: true),
        ],
        // The bubble matrix's receipt column.
        "receipts": [
            pollSample(9421, from: sampleAlice, minutesAgo: 30, samplePollLunch, nil),
            pollSample(9422, from: sampleMe, minutesAgo: 25, samplePollLunch, nil, receipt: .sending),
            pollSample(9423, from: sampleMe, minutesAgo: 20, samplePollLunch, nil, receipt: .sent),
            pollSample(9424, from: sampleMe, minutesAgo: 15, samplePollLunch, nil, receipt: .delivered),
            pollSample(9425, from: sampleMe, minutesAgo: 10, samplePollLunch, nil, receipt: .read),
            pollSample(9426, from: sampleMe, minutesAgo: 5, samplePollLunch, nil, receipt: .failed),
        ],
    ]
}

// MARK: - AI surfaces (message-list/ai — plan §2.3, states 32–34 and 38)

extension ChatMessage {
    /// An AI agent (`ChatUser.isAgentic`), as a 1:1 agent chat is with.
    public static let sampleAgent = ChatUser(id: "nova", name: "Nova", isAgentic: true)
    public static let sampleAgentConversationID = "me_user_nova"

    /// The agent's metadata as the mapper reads it — greeting, introduction and four suggestions.
    public static let sampleAgentGreeting = AgentGreeting(
        name: "Nova", greetingMessage: "Hi, I'm Nova 👋",
        introductoryMessage: "Ask me about orders, returns, or anything else.",
        suggestedMessages: ["Where is my order?", "Start a return", "What can you do?", "Talk to a person"])

    /// State 32 — three openers for an empty chat with Alice.
    public static let sampleConversationStarters = [
        "Hey Alice! How was the trip?",
        "Are we still on for Friday?",
        "Did you get a chance to look at the deck I shared yesterday?",
    ]

    /// State 33 — replies to Alice's last message.
    public static let sampleSmartReplies = ["Sounds good!", "Let me check and get back to you.", "Friday works for me."]

    /// State 34 — a summary of the unread messages.
    public static let sampleConversationSummary = """
        Alice shared photos from her trip and asked whether Friday is still on. You confirmed 10 at \
        the usual place, Kabir was added to the chat, and a call about the deck was missed.
        """

    /// A failed AI fetch, as the store publishes it.
    public static let sampleAIError = CometChatError(code: "ERR_AI", message: "The AI service is unavailable.")

    private static func agentSample(_ id: MessageID, from sender: ChatUser, minutesAgo: Double, text: String,
                                    replyCount: Int = 0, reactions: [ChatReaction] = [],
                                    quoted: QuotedMessage? = nil) -> ChatMessage {
        ChatMessage(id: id, kind: .text, conversationID: sampleAgentConversationID, sender: sender,
                    sentAt: sampleNow.addingTimeInterval(-minutesAgo * 60), receipt: sender == sampleMe ? .read : nil,
                    text: text, replyCount: replyCount, quoted: quoted, reactions: reactions,
                    strings: MessageText(replyCount: replyCount > 0 ? sampleReplyCountText(replyCount) : nil))
    }

    /// State 38 — an agent chat's rows: the agent's with an avatar and no name, reactions that are
    /// not drawn, a thread row kept on the agent's and dropped on mine (`AgentChatChrome`).
    public static let sampleAgentChat: [ChatMessage] = [
        agentSample(9601, from: sampleMe, minutesAgo: 12, text: "Where is my order #4471?", replyCount: 2),
        agentSample(9602, from: sampleAgent, minutesAgo: 11, text: "It shipped yesterday and arrives on Thursday.",
                    replyCount: 1, reactions: [ChatReaction(emoji: "👍", count: 1, reactedByMe: true)]),
        agentSample(9603, from: sampleMe, minutesAgo: 10, text: "Great, thanks!",
                    reactions: [ChatReaction(emoji: "🎉", count: 1, reactedByMe: false)],
                    quoted: QuotedMessage(messageID: 9602, title: "Nova",
                                          subtitle: AttributedString("It shipped yesterday and arrives on Thursday."))),
    ]
}
// MARK: - Collaborative bubble (message-list/bubble-collaborative — bubbles.md §4.12)

extension ChatMessage {
    /// The extension's injected entry for a document or a whiteboard, as the mapper hands it over.
    public static func sampleCollaborativeExtensions(_ kind: MessageKind, url: String) -> CollaborativeExtensions {
        kind == .whiteboard
            ? CollaborativeExtensions(whiteboard: .object([CollaborativeMessage.boardURLKey: .string(url)]))
            : CollaborativeExtensions(document: .object([CollaborativeMessage.documentURLKey: .string(url)]))
    }

    /// A collaborative message with the SwiftUI mapper's strings — Compose's reading, localised only
    /// where it equals an English default (`CollaborativeMessage.composeContent`; L19, L171).
    public static func sampleCollaborative(_ id: MessageID, _ kind: MessageKind, from sender: ChatUser,
                                           minutesAgo: Double, url: String? = nil,
                                           data: [String: SuggestionItem.DataValue] = [:],
                                           receipt: ReceiptState? = .read, quoted: QuotedMessage? = nil,
                                           replyCount: Int = 0, pinned: Bool = false, saved: Bool = false,
                                           reactions: [ChatReaction] = []) -> ChatMessage {
        let sent = sampleNow.addingTimeInterval(-minutesAgo * 60)
        let custom = CustomPayload(customType: kind.type, data: data)
        let extensions = url.map { sampleCollaborativeExtensions(kind, url: $0) }
        let content = CollaborativeMessage.composeContent(kind: kind, custom: custom, extensions: extensions)
        return ChatMessage(id: id, kind: kind, conversationID: sampleConversationID, sender: sender, sentAt: sent,
                           receipt: sender == sampleMe ? receipt : nil,
                           sendFailure: receipt == .failed && sender == sampleMe
                               ? CometChatError(code: "ERR_NETWORK", message: "No connection.") : nil,
                           custom: custom, replyCount: replyCount, quoted: quoted,
                           pinnedAt: pinned ? sent.addingTimeInterval(40) : nil, pinnedBy: pinned ? sender.id : nil,
                           savedAt: saved ? sent.addingTimeInterval(45) : nil, reactions: reactions,
                           strings: MessageText(replyCount: replyCount > 0 ? sampleReplyCountText(replyCount) : nil,
                                                collaborativeTitle: content.title,
                                                collaborativeSubtitle: content.subtitle,
                                                collaborativeButton: content.buttonText),
                           collaborativeExtensions: extensions)
    }

    private static let sampleDocumentURL = "https://collab.example/document/q3-plan"
    private static let sampleBoardURL = "https://collab.example/board/sprint-retro"

    /// One incoming and one outgoing collaborative message per state of bubbles.md §4.12, plus the
    /// slot defaults around it (§6). No edited or deleted variant: a collaborative message cannot be
    /// edited, and a deleted one is the skeleton's tombstone (B1).
    public static let sampleCollaborativeBubbles: [String: [ChatMessage]] = [
        "document": [
            sampleCollaborative(9501, .document, from: sampleAlice, minutesAgo: 20, url: sampleDocumentURL),
            sampleCollaborative(9502, .document, from: sampleMe, minutesAgo: 19, url: sampleDocumentURL),
        ],
        "whiteboard": [
            sampleCollaborative(9511, .whiteboard, from: sampleAlice, minutesAgo: 20, url: sampleBoardURL),
            sampleCollaborative(9512, .whiteboard, from: sampleMe, minutesAgo: 19, url: sampleBoardURL),
        ],
        // No link in the metadata or `customData`: the bubble is drawn the same; Open raises "".
        "missingURL": [
            sampleCollaborative(9521, .document, from: sampleAlice, minutesAgo: 20),
            sampleCollaborative(9522, .whiteboard, from: sampleMe, minutesAgo: 19),
        ],
        // `customData`'s own text, one line each; a subtitle equal to the other type's English default
        // becomes this type's (L171).
        "longTitle": [
            sampleCollaborative(9531, .document, from: sampleAlice, minutesAgo: 20, url: sampleDocumentURL,
                                data: [CollaborativeMessage.titleKey:
                                        .string("Quarterly planning — product, design and engineering roadmap"),
                                       CollaborativeMessage.subtitleKey:
                                        .string("Everyone on the call can edit this document while we talk it through")]),
            sampleCollaborative(9532, .whiteboard, from: sampleMe, minutesAgo: 19, url: sampleBoardURL,
                                data: [CollaborativeMessage.titleKey:
                                        .string("Sprint retrospective board for the mobile platform squad"),
                                       CollaborativeMessage.subtitleKey:
                                        .string(CollaborativeMessage.composeDocumentSubtitle)]),
        ],
        // The slot defaults around the bubble: a quote, reactions with overflow, a thread, pinned and saved.
        "social": [
            sampleCollaborative(9541, .document, from: sampleAlice, minutesAgo: 20, url: sampleDocumentURL,
                                quoted: QuotedMessage(messageID: 9001, title: "You",
                                                      subtitle: AttributedString("Can we write the plan together?")),
                                replyCount: 3,
                                reactions: [ChatReaction(emoji: "👍", count: 2, reactedByMe: true),
                                            ChatReaction(emoji: "🎉", count: 1, reactedByMe: false)]),
            sampleCollaborative(9542, .whiteboard, from: sampleMe, minutesAgo: 19, url: sampleBoardURL,
                                replyCount: 1, pinned: true, saved: true,
                                reactions: ["👍", "🎉", "😮", "🙏", "🔥", "👀"].enumerated().map {
                                    ChatReaction(emoji: $1, count: $0 + 1, reactedByMe: $0 == 5) }),
        ],
        // The bubble matrix's receipt column.
        "receipts": [
            sampleCollaborative(9551, .document, from: sampleMe, minutesAgo: 25, url: sampleDocumentURL, receipt: .sending),
            sampleCollaborative(9552, .whiteboard, from: sampleMe, minutesAgo: 20, url: sampleBoardURL, receipt: .sent),
            sampleCollaborative(9553, .document, from: sampleMe, minutesAgo: 15, url: sampleDocumentURL, receipt: .delivered),
            sampleCollaborative(9554, .whiteboard, from: sampleMe, minutesAgo: 10, url: sampleBoardURL, receipt: .read),
            sampleCollaborative(9555, .document, from: sampleMe, minutesAgo: 5, url: sampleDocumentURL, receipt: .failed),
        ],
    ]
}

// MARK: - AI assistant replies (message-list/bubble-ai)

extension ChatMessage {
    /// A card's JSON as the SDK hands it — what the cards renderer draws (bubbles.md §4.13).
    public static let sampleAICardJSON =
        #"{"body":[{"text":"Table for two","type":"text"}],"type":"card","version":"1.0"}"#

    /// A final reply from the agent — `elements` empty draws `text` (Compose's fallback).
    static func aiReply(_ id: MessageID, minutesAgo: Double, text: String?, elements: [AIAssistantReply.Element] = [],
                        group: Bool = false, quoted: QuotedMessage? = nil, replyCount: Int = 0,
                        pinned: Bool = false, saved: Bool = false, reactions: [ChatReaction] = []) -> ChatMessage {
        let sent = sampleNow.addingTimeInterval(-minutesAgo * 60)
        return ChatMessage(id: id, kind: .aiAssistant, conversationID: sampleAgentConversationID, sender: sampleAgent,
                           sentAt: sent, text: text, replyCount: replyCount, quoted: quoted,
                           pinnedAt: pinned ? sent.addingTimeInterval(40) : nil, pinnedBy: pinned ? sampleMe.id : nil,
                           savedAt: saved ? sent.addingTimeInterval(45) : nil, reactions: reactions,
                           strings: MessageText(senderName: sampleAgent.name,
                                                replyCount: replyCount > 0 ? sampleReplyCountText(replyCount) : nil),
                           isGroupMessage: group, assistant: AIAssistantReply(elements: elements))
    }

    /// The streaming placeholder for run `runID` — Android's `StreamMessage`, unsent (`id` 0) and
    /// keyed `stream_<runId>` (VM `findOrCacheStreamMessage`, `CometChatMessageListViewModel.kt:1371-1381`).
    static func aiStream(_ runID: Int, minutesAgo: Double, text: String? = nil, blocks: [AIAssistantStream.Block] = [],
                         started: Bool = false, interrupted: Bool = false, group: Bool = false) -> ChatMessage {
        ChatMessage(id: 0, muid: "stream_\(runID)", kind: .aiAssistant, conversationID: sampleAgentConversationID,
                    sender: sampleAgent, sentAt: sampleNow.addingTimeInterval(-minutesAgo * 60), text: text,
                    strings: MessageText(senderName: sampleAgent.name), isGroupMessage: group,
                    assistant: AIAssistantReply(stream: AIAssistantStream(runID: runID, blocks: blocks,
                                                                          hasRunStarted: started,
                                                                          isInterrupted: interrupted)))
    }

    static func aiQuestion(_ id: MessageID, minutesAgo: Double, _ text: String, group: Bool = false) -> ChatMessage {
        ChatMessage(id: id, kind: .text, conversationID: sampleAgentConversationID, sender: sampleMe,
                    sentAt: sampleNow.addingTimeInterval(-minutesAgo * 60), receipt: .read, text: text,
                    isGroupMessage: group)
    }

    /// The AI bubble's states (bubbles.md §4.15; plan §4 states 35–37), each after the question it
    /// answers, plus the slot defaults around a reply (§6) and the copied defects (L120–L124).
    public static let sampleAIBubbles: [String: [ChatMessage]] = [
        "text": [
            aiQuestion(9301, minutesAgo: 10, "How do I reset my password?"),
            aiReply(9302, minutesAgo: 9, text: """
                Here's how to **reset your password**:
                1. Open *Settings*
                2. Tap `Security`
                3. Choose [Reset password](https://example.com/reset)
                """),
        ],
        "card": [
            aiQuestion(9311, minutesAgo: 10, "Book a table for two tonight"),
            aiReply(9312, minutesAgo: 9, text: "Here's your booking:",
                    elements: [.text("Here's your booking:"), .card(json: sampleAICardJSON)]),
        ],
        // State 35 — nothing arrived and the run has not started.
        "thinking": [
            aiQuestion(9321, minutesAgo: 1, "What's the weather in Lisbon?"),
            aiStream(21, minutesAgo: 0.5),
        ],
        // State 36 — text deltas so far.
        "streamingText": [
            aiQuestion(9331, minutesAgo: 1, "Summarise the release notes"),
            aiStream(31, minutesAgo: 0.5, blocks: [.text(id: "text_0", markdown: "The release brings **three** changes:\n- faster sync\n- ")],
                     started: true),
        ],
        // State 36 — text, then a card building under its execution text.
        "streamingCard": [
            aiQuestion(9341, minutesAgo: 1, "Book a table for two tonight"),
            aiStream(41, minutesAgo: 0.5, blocks: [.text(id: "text_0", markdown: "Let me check what's free."),
                                                   .cardLoading(cardID: "c1", label: "Checking availability…")],
                     started: true),
        ],
        // State 36 — a card with no execution text: Compose's English label (L121).
        "streamingCardFallback": [
            aiQuestion(9351, minutesAgo: 1, "Show my orders"),
            aiStream(51, minutesAgo: 0.5, blocks: [.cardLoading(cardID: "c1", label: AIAssistantStream.composeCardLoadingFallback)],
                     started: true),
        ],
        // The run started and no text came yet: an empty bubble, no thinking label (L120).
        "runStarted": [
            aiQuestion(9361, minutesAgo: 1, "Translate this to French"),
            aiStream(61, minutesAgo: 0.5, started: true),
        ],
        // State 37 — the stream broke after some text.
        "interrupted": [
            aiQuestion(9371, minutesAgo: 1, "Plan a three-day trip to Kyoto"),
            aiStream(71, minutesAgo: 0.5, blocks: [.text(id: "text_0", markdown: "Day one: start at Fushimi Inari")],
                     started: true, interrupted: true),
        ],
        // State 37 — the stream broke before anything came.
        "interruptedEmpty": [
            aiQuestion(9381, minutesAgo: 1, "What's on my calendar?"),
            aiStream(81, minutesAgo: 0.5, started: true, interrupted: true),
        ],
        // The final reply that replaced a placeholder — the copy button under it.
        "complete": [
            aiQuestion(9391, minutesAgo: 3, "Summarise the release notes"),
            aiReply(9392, minutesAgo: 2, text: "The release brings **three** changes:\n- faster sync\n- smaller downloads\n- a new theme"),
        ],
        // In a group the container keeps the incoming fill, and the sender is named.
        "group": [
            aiQuestion(9401, minutesAgo: 3, "@Nova what's the status of the deploy?", group: true),
            aiReply(9402, minutesAgo: 2, text: "The deploy finished at 14:05 — all checks green.", group: true),
            aiStream(91, minutesAgo: 1, blocks: [.text(id: "text_0", markdown: "Checking the logs")], started: true,
                     group: true),
        ],
        // Only unknown elements: no text fallback, an empty bubble (L122).
        "unknownElements": [
            aiQuestion(9411, minutesAgo: 3, "Fill in the form"),
            aiReply(9412, minutesAgo: 2, text: "Please fill in the form.", elements: [.unknown(type: "form")]),
        ],
        // The reply only in elements, no text: no copy button (L123).
        "elementsOnly": [
            aiQuestion(9421, minutesAgo: 3, "Any news?"),
            aiReply(9422, minutesAgo: 2, text: nil, elements: [.text("Two new messages in **#general**.")]),
        ],
        "reply": [
            aiReply(9431, minutesAgo: 2, text: "Yes — Friday at 10:00 works.",
                    quoted: QuotedMessage(messageID: 9001, title: "You", subtitle: AttributedString("Can we meet Friday?"))),
        ],
        "reactions": [
            aiReply(9441, minutesAgo: 2, text: "Glad that helped!",
                    reactions: ["👍", "🎉", "😮", "🙏", "🔥", "👀"].enumerated().map {
                        ChatReaction(emoji: $1, count: $0 + 1, reactedByMe: $0 == 5) }),
        ],
        "thread": [
            aiReply(9451, minutesAgo: 2, text: "I've opened a thread for the details.", replyCount: 3),
        ],
        // Pinned and saved, but the status line is hidden for AI replies: no indicator, no time.
        "pinnedSaved": [
            aiReply(9461, minutesAgo: 2, text: "Your code is **4821**.", pinned: true, saved: true),
        ],
        // message-list/ai-markdown — the three blocks only Markwon's assistant bubble draws.
        // A GFM table, with each alignment the delimiter row can ask for and inline markdown in a cell.
        "markdownTable": [
            aiQuestion(9471, minutesAgo: 3, "Where are we on each platform?"),
            aiReply(9472, minutesAgo: 2, text: """
                Here is the rollout:

                | Platform | Status | Ship |
                |:---|:---:|---:|
                | iOS | **done** | 6.0.1 |
                | Android | pending | `6.0.2` |
                | Web | blocked | — |
                """),
        ],
        // ATX and setext headings, all six levels.
        "markdownHeadings": [
            aiQuestion(9481, minutesAgo: 3, "Summarise the release"),
            aiReply(9482, minutesAgo: 2, text: """
                Release 6.0
                ===========
                ## Highlights
                A faster list and a new composer.
                ### Fixes
                #### Deep
                ##### Deeper
                ###### Deepest
                - one fix
                """),
        ],
        // A fenced code block with its language — the copy button, and v5's syntax colour: one of
        // each token class, a keyword, a `"…"` string and a `//` comment (L261, the deviation).
        "markdownCode": [
            aiQuestion(9491, minutesAgo: 3, "How do I show the list?"),
            aiReply(9492, minutesAgo: 2, text: """
                Use the connected list:

                ```swift
                let list = CometChatMessageList(user: user)
                let title = "Chat"
                // guard against a nil conversation
                if user == nil { return }
                ```
                """),
        ],
    ]
}

// MARK: - Card bubble (message-list/bubble-card — bubbles.md §4.13)

extension ChatMessage {
    /// A Card Schema 1.0 card as the SDK's `getCard()` holds it: a heading, a body that spans a line
    /// break (so the schema must reach the renderer as escaped JSON), a divider and an "Open" button
    /// raising `openUrl`.
    public static func sampleCardSchema(title: String, body: String,
                                        fallbackText: String? = nil) -> SuggestionItem.DataValue {
        var card: [String: SuggestionItem.DataValue] = [
            "version": .string("1.0"),
            "body": .array([
                .object(["id": .string("title"), "type": .string("text"), "content": .string(title),
                         "variant": .string("heading3")]),
                .object(["id": .string("body"), "type": .string("text"), "content": .string(body),
                         "variant": .string("body")]),
                .object(["id": .string("divider"), "type": .string("divider")]),
                .object(["id": .string("open"), "type": .string("button"), "label": .string("Open"),
                         "action": .object(["type": .string("openUrl"), "url": .string("https://www.cometchat.com")])]),
            ]),
        ]
        if let fallbackText { card[ChatCard.fallbackTextKey] = .string(fallbackText) }
        return .object(card)
    }

    /// A card message's payload as the mapper builds it — the card under `card` (bubbles.md §4.13).
    public static func sampleCardPayload(_ card: SuggestionItem.DataValue) -> CustomPayload {
        CustomPayload(customType: MessageKind.card.type, data: [ChatCard.cardKey: card])
    }

    /// A card that is present but not a Card Schema — no `version`, a `body` that is not a list — so
    /// the renderer cannot parse it. With `fallbackText`, the iOS renderer draws that; without, its own
    /// "Unable to display this message" (L175).
    public static func sampleUnparseableCardPayload(fallbackText: String?) -> CustomPayload {
        var card: [String: SuggestionItem.DataValue] = ["body": .int(5)]
        if let fallbackText { card[ChatCard.fallbackTextKey] = .string(fallbackText) }
        return sampleCardPayload(.object(card))
    }

    /// A card message with no card — the SDK's `getCard()` is nil, so the mapper sends no payload.
    public static let sampleNoCardPayload: CustomPayload? = nil

    public static let sampleCardOrder = sampleCardPayload(sampleCardSchema(
        title: "Order #4821 confirmed", body: "2 × Oat latte\nPickup at 10:45", fallbackText: "Order #4821 confirmed"))
    public static let sampleCardInvite = sampleCardPayload(sampleCardSchema(
        title: "Design review", body: "Thursday, 3 PM\nRoom 4B", fallbackText: "Design review invite"))

    private static func cardSample(_ id: MessageID, from sender: ChatUser, minutesAgo: Double,
                                   _ payload: CustomPayload?, text: String? = nil,
                                   receipt: ReceiptState? = .read, deleted: Bool = false,
                                   quoted: QuotedMessage? = nil, replyCount: Int = 0,
                                   pinned: Bool = false, saved: Bool = false,
                                   reactions: [ChatReaction] = []) -> ChatMessage {
        let sent = sampleNow.addingTimeInterval(-minutesAgo * 60)
        return ChatMessage(id: id, kind: .card, conversationID: sampleConversationID, sender: sender, sentAt: sent,
                           deletedAt: deleted ? sent.addingTimeInterval(60) : nil,
                           receipt: sender == sampleMe ? receipt : nil,
                           sendFailure: receipt == .failed && sender == sampleMe
                               ? CometChatError(code: "ERR_NETWORK", message: "No connection.") : nil,
                           text: text, custom: payload, replyCount: replyCount, quoted: quoted,
                           pinnedAt: pinned ? sent.addingTimeInterval(40) : nil, pinnedBy: pinned ? sender.id : nil,
                           savedAt: saved ? sent.addingTimeInterval(45) : nil, reactions: reactions,
                           strings: MessageText(tombstone: deleted ? CometChatStrings.tombstone : nil,
                                                replyCount: replyCount > 0 ? sampleReplyCountText(replyCount) : nil))
    }

    /// One incoming and one outgoing card per state of bubbles.md §4.13, plus the slot defaults
    /// around it (§6).
    public static let sampleCardBubbles: [String: [ChatMessage]] = [
        "renderable": [
            cardSample(9501, from: sampleAlice, minutesAgo: 20, sampleCardInvite, text: "Design review invite"),
            cardSample(9502, from: sampleMe, minutesAgo: 19, sampleCardOrder, text: "Order confirmed"),
        ],
        // Present but unparseable, carrying fallbackText: the iOS renderer draws the card's fallbackText.
        "fallbackText": [
            cardSample(9511, from: sampleAlice, minutesAgo: 20,
                       sampleUnparseableCardPayload(fallbackText: "Your parcel is out for delivery"), text: "Parcel update"),
            cardSample(9512, from: sampleMe, minutesAgo: 19,
                       sampleUnparseableCardPayload(fallbackText: "Invoice #118 is ready"), text: "Invoice"),
        ],
        // Present but unparseable, no fallbackText: the renderer's own placeholder, not the Kit's (L175).
        "unparseable": [
            cardSample(9521, from: sampleAlice, minutesAgo: 20, sampleUnparseableCardPayload(fallbackText: nil),
                       text: "Parcel update"),
            cardSample(9522, from: sampleMe, minutesAgo: 19, sampleUnparseableCardPayload(fallbackText: nil),
                       text: "Invoice"),
        ],
        // No card: the Kit's fallback — the message's text, textPrimary on both sides (L176).
        "fallbackMessageText": [
            cardSample(9531, from: sampleAlice, minutesAgo: 20, sampleNoCardPayload, text: "Your parcel is out for delivery"),
            cardSample(9532, from: sampleMe, minutesAgo: 19, sampleNoCardPayload, text: "Invoice #118 is ready"),
        ],
        // No card and no text: "Card Message".
        "fallbackDefault": [
            cardSample(9541, from: sampleAlice, minutesAgo: 20, sampleNoCardPayload),
            cardSample(9542, from: sampleMe, minutesAgo: 19, sampleNoCardPayload),
        ],
        "reply": [
            cardSample(9551, from: sampleAlice, minutesAgo: 20, sampleCardInvite,
                       quoted: QuotedMessage(messageID: 9001, title: "You", subtitle: AttributedString("When is the review?"))),
            cardSample(9552, from: sampleMe, minutesAgo: 19, sampleCardOrder,
                       quoted: QuotedMessage(messageID: 9002, title: "Alice Nguyen", subtitle: AttributedString("Order for me too"))),
        ],
        "reactions": [
            cardSample(9561, from: sampleAlice, minutesAgo: 20, sampleCardInvite,
                       reactions: [ChatReaction(emoji: "😂", count: 2, reactedByMe: true),
                                   ChatReaction(emoji: "❤️", count: 1, reactedByMe: false)]),
            cardSample(9562, from: sampleMe, minutesAgo: 19, sampleCardOrder,
                       reactions: ["👍", "🎉", "😮", "🙏", "🔥", "👀"].enumerated().map {
                           ChatReaction(emoji: $1, count: $0 + 1, reactedByMe: $0 == 5) }),
        ],
        "thread": [
            cardSample(9571, from: sampleAlice, minutesAgo: 20, sampleCardInvite, replyCount: 1),
            cardSample(9572, from: sampleMe, minutesAgo: 19, sampleCardOrder, replyCount: 4),
        ],
        "pinnedSaved": [
            cardSample(9581, from: sampleAlice, minutesAgo: 20, sampleCardInvite, pinned: true),
            cardSample(9582, from: sampleMe, minutesAgo: 19, sampleCardOrder, pinned: true, saved: true),
        ],
        // The skeleton's tombstone — no factory sees a deleted card (B1).
        "deleted": [
            cardSample(9591, from: sampleAlice, minutesAgo: 20, sampleCardInvite, deleted: true),
            cardSample(9592, from: sampleMe, minutesAgo: 19, sampleCardOrder, deleted: true),
        ],
        // The bubble matrix's receipt column.
        "receipts": [
            cardSample(9701, from: sampleAlice, minutesAgo: 30, sampleCardInvite),
            cardSample(9702, from: sampleMe, minutesAgo: 25, sampleCardOrder, receipt: .sending),
            cardSample(9703, from: sampleMe, minutesAgo: 20, sampleCardOrder, receipt: .sent),
            cardSample(9704, from: sampleMe, minutesAgo: 15, sampleCardOrder, receipt: .delivered),
            cardSample(9705, from: sampleMe, minutesAgo: 10, sampleCardOrder, receipt: .read),
            cardSample(9706, from: sampleMe, minutesAgo: 5, sampleCardOrder, receipt: .failed),
        ],
    ]
}

// MARK: - The performance fixture (message-list/tests, state 39)

extension ChatMessage {
    /// State 39, `perf · 500 messages` (plan §4; tests.md §4 "Wall-clock performance assertions
    /// measure the runner"): the spike's mock list (spike-report.md) as values the built list
    /// draws — `n` messages, text of one to twelve lines, an image every seventh, two senders,
    /// twenty a day (72 minutes apart), the oldest first. Deterministic: the same `n` gives the
    /// same rows on every launch, so a device run can be repeated.
    public static func samplePerf(_ n: Int) -> [ChatMessage] {
        (0..<n).map { i in
            let id = 20_000 + i
            let sender = i.isMultiple(of: 3) ? sampleMe : sampleAlice
            let minutesAgo = Double(n - i) * 72
            if i % 7 == 6 {
                return mediaSample(id, .image, from: sender, minutesAgo: minutesAgo, sampleImages(["harbour.jpg"]))
            }
            let lines = 1 + (i * 5) % 12
            return sample(id, from: sender, minutesAgo: minutesAgo,
                          text: (1...lines).map { "Line \($0) of message \(id - 20_000)" }.joined(separator: "\n"))
        }
    }
}
