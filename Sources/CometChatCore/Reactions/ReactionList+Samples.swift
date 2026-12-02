import Foundation

// Sample VALUES for the reaction list's stories and matrices (reactionlist/CometChatCore.md §6),
// below the pure layer for the reason Conversation+Samples gives.
//
// Semantic values only: a row carries `isMe: true`, never "You"; a tab carries a count, never
// "❤️ 3". Strips are built through the mapper's All-tab rule, so no fixture holds a strip the
// store would not produce.
//
//   2 · 4  several reactors, none mine; RL1's shape is `samples` with activeTabIndex 1 and the
//          All rows still displayed            →  ReactionTab.samples · ReactedUser.samples
//   3      my row first                         →  ReactionTab.samplesWithMine · ReactedUser.samplesWithMine
//   5      one emoji                            →  ReactionTab.samplesSingle · ReactedUser.samplesSingle
//   6      twelve emojis — the strip scrolls    →  ReactionTab.samplesMany · ReactedUser.samplesMany
//   7      a 60-character name among others     →  ReactedUser.samplesLongName
//   11     error                                →  CometChatError.sampleReactionsFailed

extension ReactedUser {
    static func sample(_ n: Int, _ uid: String, _ name: String, _ emoji: String,
                       isMe: Bool = false) -> ReactedUser {
        ReactedUser(id: "reaction-\(n)", uid: uid, name: name, avatarURL: nil, emoji: emoji,
                    reactedAt: ChatConversation.sampleEpoch.addingTimeInterval(TimeInterval(-60 * n)),
                    isMe: isMe)
    }

    /// Eight reactors across 👍 4, ❤️ 3 and 😂 1 — none of them me.
    public static let samples: [ReactedUser] = [
        sample(1, "andrew", "Andrew Joseph", "👍"),
        sample(2, "george", "George Alan", "❤️"),
        sample(3, "nancy", "Nancy Grace", "👍"),
        sample(4, "henry", "Henry Marino", "😂"),
        sample(5, "susan", "Susan Marie", "❤️"),
        sample(6, "kevin", "Kevin Fernandez", "👍"),
        sample(7, "lucy", "Lucy Bennett", "❤️"),
        sample(8, "omar", "Omar Haddad", "👍"),
    ]

    /// The same message after I reacted 👍: my row first, then seven others.
    public static let samplesWithMine: [ReactedUser] =
        [sample(9, "superhero1", "Iron Man", "👍", isMe: true)] + samples.dropLast()

    /// Two reactors, one emoji.
    public static let samplesSingle: [ReactedUser] = [
        sample(10, "andrew", "Andrew Joseph", "🎉"),
        sample(11, "george", "George Alan", "🎉"),
    ]

    /// One reactor per emoji of ``ReactionTab/samplesMany``.
    public static let samplesMany: [ReactedUser] = zip(ReactionTab.manyEmojis, samples.map(\.name) + samples.prefix(4).map(\.name))
        .enumerated()
        .map { i, pair in sample(20 + i, "user\(i)", pair.1, pair.0) }

    /// A reactor whose 60-character name must end in one line with an ellipsis, among distinct
    /// rows.
    public static let samplesLongName: [ReactedUser] = [
        sample(40, "longname", "Alexandra Konstantinopoulou-Wilhelmina Fitzgerald-Montgomery", "👍"),
    ] + samples.prefix(3)
}

extension ReactionTab {
    static let manyEmojis = ["👍", "❤️", "😂", "😮", "😢", "🙏", "🔥", "🎉", "👏", "😍", "🤔", "💯"]

    /// All 8, 👍 4, ❤️ 3, 😂 1 — matches ``ReactedUser/samples``.
    public static let samples: [ReactionTab] = ReactionListMapper.tabs([
        ChatReaction(emoji: "👍", count: 4, reactedByMe: false),
        ChatReaction(emoji: "❤️", count: 3, reactedByMe: false),
        ChatReaction(emoji: "😂", count: 1, reactedByMe: false),
    ])

    /// The same strip with 👍 mine — matches ``ReactedUser/samplesWithMine``.
    public static let samplesWithMine: [ReactionTab] = ReactionListMapper.tabs([
        ChatReaction(emoji: "👍", count: 4, reactedByMe: true),
        ChatReaction(emoji: "❤️", count: 3, reactedByMe: false),
        ChatReaction(emoji: "😂", count: 1, reactedByMe: false),
    ])

    /// All 2, 🎉 2.
    public static let samplesSingle: [ReactionTab] = ReactionListMapper.tabs([
        ChatReaction(emoji: "🎉", count: 2, reactedByMe: false),
    ])

    /// Twelve emojis, one reactor each: more than the six a strip shows.
    public static let samplesMany: [ReactionTab] = ReactionListMapper.tabs(
        manyEmojis.map { ChatReaction(emoji: $0, count: 1, reactedByMe: false) })
}

extension CometChatError {
    /// A failed reactions fetch.
    public static let sampleReactionsFailed = CometChatError(
        code: "ERR_REACTIONS_FETCH", message: "Could not fetch the reactions")
}
