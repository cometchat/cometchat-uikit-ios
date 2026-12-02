import Foundation

// Sample VALUES live here, below the pure layer.
//
// Why not in CometChatUIPreview with the story catalog: the dependency runs
// CometChatUIPreview → CometChatUI → CometChatUI, so a CometChatUI file cannot import
// CometChatUIPreview without a cycle — which would mean no `#Preview` next to a
// component source, the one place a developer actually looks.
//
// Values belong with the value types. The story CATALOG stays in CometChatUIPreview,
// because that depends on the views.
//
// TIMESTAMPS ARE PINNED — a fixture stamped with the current time moves every
// date-rendering baseline on every run.

extension ChatConversation {
    /// 2025-10-09T07:33:20Z. Fixed forever.
    public static let sampleEpoch = Date(timeIntervalSince1970: 1_760_000_000)

    static func u(_ id: String, _ name: String, _ online: Bool = false) -> ChatUser {
        ChatUser(id: id, name: name, isOnline: online)
    }
    static func g(_ id: String, _ name: String, _ t: ChatGroup.GroupType = .public) -> ChatGroup {
        ChatGroup(id: id, name: name, type: t)
    }

    public static let samples: [ChatConversation] = [
        .init(id: "1", kind: .user(u("alice", "Alice Nguyen", true)), title: "Alice Nguyen",
              avatarURL: URL(string: "poc://avatar/alice"),
              lastMessage: .init(text: "See you at 10 then"),
              unreadCount: 2, updatedAt: sampleEpoch),
        .init(id: "2", kind: .group(g("design", "Design Team")), title: "Design Team",
              avatarURL: URL(string: "poc://avatar/design"),
              lastMessage: .init(text: "Shipped the new header", senderPrefix: "Priya"),
              unreadCount: 0, updatedAt: sampleEpoch.addingTimeInterval(-3600), receipt: .read),
        .init(id: "3", kind: .user(u("bob", "Bob Martinez")), title: "Bob Martinez",
              lastMessage: .init(text: "Sent a photo", messageType: .image, senderPrefix: "You"),
              unreadCount: 128, updatedAt: sampleEpoch.addingTimeInterval(-7200)),
        .init(id: "4", kind: .group(g("eng", "Engineering", ChatGroup.GroupType.private)), title: "Engineering",
              lastMessage: .init(text: "Standup moved to 09:30"),
              unreadCount: 0, updatedAt: sampleEpoch.addingTimeInterval(-86400),
              receipt: .delivered),
        .init(id: "5", kind: .user(u("carla", "Carla Souza", true)), title: "Carla Souza",
              lastMessage: .init(text: "typing placeholder"),
              unreadCount: 0, updatedAt: sampleEpoch.addingTimeInterval(-90000), typing: .someone),
        .init(id: "6", kind: .user(u("dan", "Dan Okafor")), title: "Dan Okafor",
              lastMessage: .init(text: "", isDeleted: true),
              unreadCount: 0, updatedAt: sampleEpoch.addingTimeInterval(-120000), receipt: .failed),
    ]

    /// The same list with the first two conversations pinned, so the pin glyph, the pinned
    /// block at the head and an unpinned row below it are all on screen at once.
    public static var samplesWithPinned: [ChatConversation] {
        samples.enumerated().map { index, c in
            guard index < 2 else { return c }
            return ChatConversation(
                id: c.id, kind: c.kind, title: c.title, avatarURL: c.avatarURL,
                lastMessage: c.lastMessage, unreadCount: c.unreadCount, updatedAt: c.updatedAt,
                typing: c.typing, receipt: c.receipt, isMuted: c.isMuted,
                pinnedAt: sampleEpoch.addingTimeInterval(TimeInterval(-index)), pinnedBy: "me")
        }
    }

    /// One row pinned by an administrator: the glyph is the same, but the unpin affordance is
    /// suppressed because the server refuses it (`isSystemPinned`).
    public static var samplesWithSystemPinned: [ChatConversation] {
        samples.enumerated().map { index, c in
            guard index == 0 else { return c }
            return ChatConversation(
                id: c.id, kind: c.kind, title: c.title, avatarURL: c.avatarURL,
                lastMessage: c.lastMessage, unreadCount: c.unreadCount, updatedAt: c.updatedAt,
                typing: c.typing, receipt: c.receipt, isMuted: c.isMuted,
                pinnedAt: sampleEpoch, pinnedBy: ChatConversation.systemPinnedBy)
        }
    }

    /// The preview cases the mapper gained in step 3, one row each: a missed call, a thread
    /// reply, an agent chat with no subtitle at all, and a conversation with no last message.
    public static let samplesPreviewCases: [ChatConversation] = [
        .init(id: "p1", kind: .user(u("mia", "Mia Rossi")), title: "Mia Rossi",
              lastMessage: .init(text: "Missed Call", messageType: .callMissedVoice),
              unreadCount: 1, updatedAt: sampleEpoch),
        .init(id: "p2", kind: .group(g("design", "Design Team")), title: "Design Team",
              lastMessage: .init(text: "Let's take it to the thread", messageType: .thread,
                                 senderPrefix: "Priya"),
              unreadCount: 0, updatedAt: sampleEpoch.addingTimeInterval(-600)),
        .init(id: "p3", kind: .user(ChatUser(id: "agent", name: "Support Agent",
                                             avatarURL: nil, isOnline: true, isAgentic: true)),
              title: "Support Agent",
              lastMessage: nil,
              unreadCount: 0, updatedAt: sampleEpoch.addingTimeInterval(-1200)),
        .init(id: "p4", kind: .user(u("newbie", "Nia Patel")), title: "Nia Patel",
              lastMessage: .init(text: CometChatStrings.startConversationHint),
              unreadCount: 0, updatedAt: sampleEpoch.addingTimeInterval(-1800)),
    ]

    /// Where row layout actually breaks.
    public static let sampleExtremes: [ChatConversation] = [
        .init(id: "x1", kind: .group(g("long", "Long")),
              title: "A conversation title that is far longer than the row can possibly display",
              lastMessage: .init(text: "And a last message that also runs well past the available width without stopping anywhere sensible"),
              unreadCount: 9999, updatedAt: sampleEpoch),
        .init(id: "x2", kind: .group(g("jp", "日本語")), title: "日本語のグループチャット",
              lastMessage: .init(text: "こんにちは、元気ですか？"), unreadCount: 3, updatedAt: sampleEpoch),
        .init(id: "x3", kind: .user(u("emoji", "🎉")), title: "🎉 emoji only 🚀🔥",
              lastMessage: .init(text: "👍👍👍"), unreadCount: 0, updatedAt: sampleEpoch),
        .init(id: "x4", kind: .user(u("rtl", "أحمد")), title: "أحمد محمود",
              lastMessage: .init(text: "مرحبا كيف حالك"), unreadCount: 1, updatedAt: sampleEpoch),
    ]

    public static func sampleMany(_ n: Int) -> [ChatConversation] {
        (0..<n).map { i in
            .init(id: "m\(i)", kind: .user(u("u\(i)", "Person \(i)", i % 3 == 0)),
                  title: "Conversation \(i)",
                  lastMessage: .init(text: "Message body number \(i) with some length to it"),
                  unreadCount: i % 7, updatedAt: sampleEpoch.addingTimeInterval(TimeInterval(-i * 60)),
                  receipt: i % 4 == 0 ? .read : nil)
        }
    }
}
