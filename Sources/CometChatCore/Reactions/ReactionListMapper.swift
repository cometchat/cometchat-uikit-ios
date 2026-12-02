import Foundation
import CometChatSDK

/// SDK → values for the reaction list (reactionlist/CometChatCore.md §4.1). Internal, as
/// `MessageMapper` is; the words live in ``ReactionListText``.
enum ReactionListMapper {

    /// One emoji's tab.
    static func tab(_ count: ReactionCount) -> ReactionTab {
        ReactionTab(id: count.reaction, count: count.count, reactedByMe: count.reactedByMe)
    }

    /// The strip: the All tab first with the sum and `reactedByMe: false`, then the counts in
    /// the message's order — no sorting, no de-duplication (`VM:247-268`). Empty in, empty out.
    static func tabs(_ counts: [ReactionCount]) -> [ReactionTab] {
        tabs(counts.map(tab))
    }

    /// The same rule over the bubble chip's values — how fixtures build a strip with no SDK
    /// object.
    static func tabs(_ reactions: [ChatReaction]) -> [ReactionTab] {
        tabs(reactions.map { ReactionTab(id: $0.emoji, count: $0.count, reactedByMe: $0.reactedByMe) })
    }

    static func tabs(_ emojiTabs: [ReactionTab]) -> [ReactionTab] {
        guard !emojiTabs.isEmpty else { return [] }
        let total = emojiTabs.reduce(0) { $0 + $1.count }
        return [ReactionTab(id: ReactionTab.allKey, count: total, reactedByMe: false)] + emojiTabs
    }

    /// One row. `isMe` compares the reactor with `loggedInUID`; `nil` (no session, a seeded
    /// screen) makes every row another's.
    static func user(_ reaction: Reaction, loggedInUID: String?) -> ReactedUser {
        let name = reaction.reactedBy?.name ?? ""
        return ReactedUser(
            id: reaction.id,
            uid: reaction.uid,
            name: name.isEmpty ? reaction.uid : name,
            avatarURL: reaction.reactedBy?.avatar.flatMap { $0.isEmpty ? nil : URL(string: $0) },
            emoji: reaction.reaction,
            reactedAt: Date(timeIntervalSince1970: TimeInterval(reaction.reactedAt)),
            isMe: loggedInUID != nil && reaction.uid == loggedInUID)
    }
}
