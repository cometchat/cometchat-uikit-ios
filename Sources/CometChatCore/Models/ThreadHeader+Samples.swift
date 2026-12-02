import Foundation

// The thread header's fixtures (CometChatCore.md §6) — semantic values only: a count is a number,
// never "12 Replies"; the bar's text is the mapper's at render. Built from the list's thread roots
// (`ChatMessage.sampleThreads`: 501 Alice's root with 1 reply, 502 my root with 12 and a read
// receipt, 503 a deleted root with 4), pin / save, reactions and the media samples. Every state
// is built through `ThreadHeaderState.init` with the gate the store applies (`id > 0`, the feature
// on), so no fixture holds a state the store would not produce.

extension ThreadHeaderState {

    /// A state for `parent`: its own reply count and flag, the bell available when it has an id.
    static func sample(_ parent: ChatMessage?, replyCount: Int? = nil, subscribed: Bool? = nil) -> ThreadHeaderState {
        ThreadHeaderState(parent: parent, replyCount: replyCount ?? parent?.replyCount ?? 0,
                          threadSubscribed: subscribed ?? parent?.threadSubscribed ?? false,
                          isSubscriptionAvailable: (parent?.id ?? 0) > 0)
    }

    /// State 1 — no parent yet: the empty section over "0 Replies", no bell.
    public static let sampleNoParent = ThreadHeaderState()

    /// State 2 — Alice's root in a one-to-one chat: no avatar, no name.
    public static let sampleIncomingOneToOne = sample(ChatMessage.sampleThreads[0])

    /// State 3 — Alice's root in a group: the 32 pt avatar and her name.
    public static let sampleIncomingGroup = sample(ChatMessage.sampleThreads[0].replacing {
        $0.conversationID = "group_design"
        $0.isGroupMessage = true
    }, replyCount: 3)

    /// State 4 — my root, on the right, with its read receipt.
    public static let sampleOutgoing = sample(ChatMessage.sampleThreads[1])

    /// State 6 — the count's three forms on the same parent.
    public static let sampleZero = sample(ChatMessage.sampleThreads[0], replyCount: 0)
    public static let sampleOne = sample(ChatMessage.sampleThreads[0], replyCount: 1)
    public static let sampleMany = sample(ChatMessage.sampleThreads[0], replyCount: 12)

    /// State 7 — a parent taller than the 250 pt cap: the section scrolls, the bar stays.
    public static let sampleLong = sample(ChatMessage.sampleThreads[0].replacing {
        $0.id = 504
        $0.text = Array(repeating: "Here is the plan for Friday: we meet at nine, walk the floor, then review "
                        + "every open item one by one until the list is empty.", count: 6).joined(separator: "\n\n")
    }, replyCount: 7)

    /// State 8 — a deleted parent: the tombstone, the bar still shown.
    public static let sampleDeleted = sample(ChatMessage.sampleThreads[2])

    /// State 9 — a parent with reactions.
    public static let sampleReactions = sample(ChatMessage.sampleReactions[0], replyCount: 2)

    /// State 11 — pinned, saved, both (the status line's indicators).
    public static let samplePinned = sample(ChatMessage.samplePinSave[0], replyCount: 2)
    public static let sampleSaved = sample(ChatMessage.samplePinSave[1], replyCount: 2)
    public static let samplePinnedSaved = sample(ChatMessage.samplePinSave[2], replyCount: 2)

    /// State 12 — the bell, not following (`bell`) and following (`bell.slash`).
    public static let sampleUnsubscribed = sample(ChatMessage.sampleThreads[1], subscribed: false)
    public static let sampleSubscribed = sample(ChatMessage.sampleThreads[1], subscribed: true)

    /// State 13 — an unsent parent (id 0): no bell.
    public static let sampleUnavailable = sample(ChatMessage.sampleThreads[0].replacing {
        $0.id = 0
        $0.muid = "unsent-501"
    })

    /// State 17 — one media parent per kind: image, file, audio, sticker, poll, card.
    public static let sampleMedia: [(name: String, state: ThreadHeaderState)] = [
        ("image", sample(ChatMessage.sampleMediaBubbles["image1"]?[0], replyCount: 2)),
        ("file", sample(ChatMessage.sampleFileBubbles["types"]?[0], replyCount: 2)),
        ("audio", sample(ChatMessage.sampleAudioBubbles["states"]?[2], replyCount: 2)),
        ("sticker", sample(ChatMessage.sampleStickerBubbles["loaded"]?[0], replyCount: 2)),
        ("poll", sample(ChatMessage.sampleBubblePolls["notVoted"]?[0], replyCount: 2)),
        ("card", sample(ChatMessage.sampleCardBubbles["renderable"]?[0], replyCount: 2)),
    ]
}
