import Foundation

// Fixtures for the message-information sheet — the storybook, previews and tests.
//
// Semantic values only: a receipt carries `Date`s, never a pre-formatted "3/10/2026, 4:12 PM";
// the pattern is the mapper's, and a fixture that bakes it in cannot test it (traps.md). Every
// stamp is a whole number of seconds off the shared `ChatMessage.sampleNow`, as the SDK stores
// whole seconds. Append only — parallel branches append to the sample lists (traps.md).

extension ChatReceipt {
    /// A group member who has not read or received anything — the third group row.
    public static let samplePriya = ChatUser(id: "priya", name: "Priya Shah")
    /// The member who arrives live (state 11).
    public static let sampleMeera = ChatUser(id: "meera", name: "Meera Iyer")

    /// The group message's id in every group fixture.
    public static let sampleGroupMessageID: MessageID = 951

    private static func at(_ minutesAgo: Double?) -> Date? {
        minutesAgo.map { ChatMessage.sampleNow.addingTimeInterval(-$0 * 60) }
    }

    /// One receipt for ``sampleGroupMessageID``.
    public static func sample(_ user: ChatUser?, deliveredAgo: Double?, readAgo: Double?,
                              messageID: MessageID = sampleGroupMessageID) -> ChatReceipt {
        ChatReceipt(messageID: messageID, senderUID: user?.id ?? "", sender: user,
                    deliveredAt: at(deliveredAgo), readAt: at(readAgo))
    }

    /// State 6 — read and delivered, delivered only, and **name alone** (MI21), three distinct names.
    public static let sampleGroupMixed: [ChatReceipt] = [
        sample(ChatMessage.sampleAlice, deliveredAgo: 14, readAgo: 9),
        sample(ChatMessage.sampleKabir, deliveredAgo: 12, readAgo: nil),
        sample(samplePriya, deliveredAgo: nil, readAgo: nil),
    ]

    /// State 7 — everyone has read it.
    public static let sampleGroupAllRead: [ChatReceipt] = [
        sample(ChatMessage.sampleAlice, deliveredAgo: 14, readAgo: 9),
        sample(ChatMessage.sampleKabir, deliveredAgo: 13, readAgo: 7),
        sample(samplePriya, deliveredAgo: 12, readAgo: 2),
    ]

    /// State 8 — everyone has received it, nobody has read it.
    public static let sampleGroupAllDelivered: [ChatReceipt] = [
        sample(ChatMessage.sampleAlice, deliveredAgo: 14, readAgo: nil),
        sample(ChatMessage.sampleKabir, deliveredAgo: 13, readAgo: nil),
        sample(samplePriya, deliveredAgo: 12, readAgo: nil),
    ]

    /// State 11 — state 6 after a live receipt from a member the list did not hold: inserted at
    /// the top, as the store does.
    public static let sampleGroupLiveInsert: [ChatReceipt] =
        [sample(sampleMeera, deliveredAgo: 1, readAgo: nil)] + sampleGroupMixed

    /// State 12 — state 6 after Kabir read it live: his row merged in place.
    public static let sampleGroupLiveUpdate: [ChatReceipt] = [
        sample(ChatMessage.sampleAlice, deliveredAgo: 14, readAgo: 9),
        sample(ChatMessage.sampleKabir, deliveredAgo: 12, readAgo: 1),
        sample(samplePriya, deliveredAgo: nil, readAgo: nil),
    ]

    /// A receipt the SDK sent with no sender — a blank row (MI15).
    public static let sampleNoSender = sample(nil, deliveredAgo: 5, readAgo: nil)
}

extension ChatMessage {
    private static func informationSample(_ id: MessageID, kind: MessageKind = .text, minutesAgo: Double,
                                          _ text: String?, deliveredAgo: Double?, readAgo: Double?,
                                          group: Bool, replyCount: Int = 0,
                                          reactions: [ChatReaction] = []) -> ChatMessage {
        let receipt: ReceiptState = readAgo != nil ? .read : deliveredAgo != nil ? .delivered : .sent
        return ChatMessage(id: id, kind: kind, conversationID: group ? "group_design" : sampleConversationID,
                           sender: sampleMe, sentAt: sampleNow.addingTimeInterval(-minutesAgo * 60),
                           receipt: receipt,
                           deliveredAt: deliveredAgo.map { sampleNow.addingTimeInterval(-$0 * 60) },
                           readAt: readAgo.map { sampleNow.addingTimeInterval(-$0 * 60) },
                           text: text, replyCount: replyCount, reactions: reactions,
                           strings: MessageText(replyCount: replyCount > 0 ? sampleReplyCountText(replyCount) : nil),
                           isGroupMessage: group)
    }

    /// State 3 — a one-to-one message, delivered and read.
    public static let sampleInformationRead =
        informationSample(941, minutesAgo: 20, "See you at eight", deliveredAgo: 19, readAgo: 15, group: false)
    /// State 4 — delivered, not read: the Read line has no date.
    public static let sampleInformationDelivered =
        informationSample(942, minutesAgo: 20, "See you at eight", deliveredAgo: 19, readAgo: nil, group: false)
    /// State 5 — neither: icons and labels, no dates (MI9).
    public static let sampleInformationSent =
        informationSample(943, minutesAgo: 20, "See you at eight", deliveredAgo: nil, readAgo: nil, group: false)
    /// States 6–12 — the group message the receipts are for.
    public static let sampleInformationGroup =
        informationSample(ChatReceipt.sampleGroupMessageID, minutesAgo: 15, "Standup moved to 10:30",
                          deliveredAgo: 14, readAgo: 9, group: true)
    /// State 17 — reactions, a reply count and a status line on the inspected bubble.
    public static let sampleInformationSocial =
        informationSample(952, minutesAgo: 15, "Notes are in the doc", deliveredAgo: 14, readAgo: 9, group: true,
                          replyCount: 2,
                          reactions: [ChatReaction(emoji: "👍", count: 3, reactedByMe: false),
                                      ChatReaction(emoji: "🎉", count: 1, reactedByMe: true)])
    /// State 18 — an image.
    public static var sampleInformationImage: ChatMessage { sampleMediaBubbles["image1"]![1] }
    /// State 19 — a deleted message: the tombstone over the receipts, which still load.
    public static var sampleInformationDeleted: ChatMessage { sampleDeleted[2] }
}
