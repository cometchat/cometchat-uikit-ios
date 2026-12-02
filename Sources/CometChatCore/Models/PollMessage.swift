import Foundation

// The poll message's reading (bubbles.md §4.11). A poll is a `custom/extension_poll` message: its
// `customData` carries `id`, `question` and `options` (`{"1": "Red", "2": "Blue"}`), and the polls
// extension injects the results into its metadata under `@injected.extensions.polls.results`
// (`{"total": 5, "options": {"1": {"count": 2, "voters": {uid: {name, avatar}}}}}`).
//
// Behaviour is Compose's `extractPollData` (chatuikit-core `models/PollModels.kt:104-259`, read by
// `CometChatPollBubble.kt:108-110`) and its vote (`CometChatPollBubble.kt:115-149`, `:259-321`); the
// Kotlin toolkit's tap rule (`pollbubble/PollAnswerAdapter.kt:249-258`) is kept beside it for the
// UIKit side. Pure values: the bubble reads what this decides, so both toolkits read one decision (B9).

// MARK: - The extension's results, as the mapper hands them over

/// The polls extension's results — `metadata.@injected.extensions.polls.results`, decoded to values
/// by the mapper so the bubble needs no SDK object. `nil` on ``ChatMessage/pollResults`` when the
/// metadata carries none, which Android reads as no votes (`PollModels.kt:130-132`, `:216-226`).
public struct PollResults: Hashable, Sendable {
    /// `results.optInt("total", 0)`.
    public let total: Int
    /// `results.options`, by option key (`"1"`, `"2"`, …).
    public let options: [String: Option]

    public init(total: Int = 0, options: [String: Option] = [:]) {
        self.total = total
        self.options = options
    }

    /// One option's results.
    public struct Option: Hashable, Sendable {
        /// `optInt("count", 0)` — the count the bubble shows, whatever `voters` holds.
        public let count: Int
        /// `voters`, in the order the mapper read them. The SDK hands metadata over as an unordered
        /// dictionary, so Android's key order (the server's) is not recoverable on iOS; the mapper
        /// sorts, and the bubble shows the first three.
        public let voters: [Voter]

        public init(count: Int = 0, voters: [Voter] = []) {
            self.count = count
            self.voters = voters
        }
    }

    /// One voter as the extension writes them: the uid key, and its `name` and `avatar` when present.
    public struct Voter: Hashable, Sendable {
        public let uid: String
        public let name: String?
        public let avatar: String?

        public init(uid: String, name: String? = nil, avatar: String? = nil) {
            self.uid = uid
            self.name = name
            self.avatar = avatar
        }
    }
}

// MARK: - The poll, as Android reads it

/// A voter shown beside an option — Android's `VoterInfo` (`PollModels.kt:14-18`).
public struct PollVoterInfo: Hashable, Sendable {
    public let uid: String
    /// The voter's name, else the uid (`optString("name", voterUid)`).
    public let name: String
    public let avatarURL: String?

    public init(uid: String, name: String, avatarURL: String?) {
        self.uid = uid
        self.name = name
        self.avatarURL = avatarURL
    }
}

/// One option — Android's `PollOption` (`PollModels.kt:29-35`).
public struct PollOption: Hashable, Sendable {
    /// The option's key in `customData.options` (`"1"`, `"2"`, …).
    public let id: String
    public let text: String
    public let voteCount: Int
    /// The first three voters (`PollModels.kt:166`), for the avatars.
    public let voters: [PollVoterInfo]
    /// Whether the logged-in user is among this option's voters — all of them, not the three.
    public let isSelected: Bool

    public init(id: String, text: String, voteCount: Int, voters: [PollVoterInfo], isSelected: Bool) {
        self.id = id
        self.text = text
        self.voteCount = voteCount
        self.voters = voters
        self.isSelected = isSelected
    }
}

/// A poll — Android's `PollData` (`PollModels.kt:45-50`).
public struct PollData: Hashable, Sendable {
    public let id: String
    public let question: String
    public let options: [PollOption]
    public let totalVotes: Int

    public init(id: String, question: String, options: [PollOption], totalVotes: Int) {
        self.id = id
        self.question = question
        self.options = options
        self.totalVotes = totalVotes
    }

    /// Whether the logged-in user has voted — any option selected (`CometChatPollBubble.kt:255-257`).
    public var hasUserVoted: Bool { options.contains(where: \.isSelected) }

    /// The display index of the logged-in user's option, `-1` when none (`CometChatPollBubble.kt:260-262`).
    public var selectedIndex: Int { options.firstIndex(where: \.isSelected) ?? -1 }
}

/// A vote, as Android sends it: `callExtension("polls", "POST", "/v2/vote", {"vote": position, "id": pollId})`
/// (`CometChatPollBubble.kt:115-149`; Kotlin `pollbubble/CometChatPollBubble.kt:344-375`). The pure
/// bubble raises it; the connected layer sends it and only logs a failure (android-bugs.md L11).
public struct PollVote: Hashable, Sendable {
    /// `customData.optString("id")` when not empty, else the message's id.
    public let pollID: String
    /// The option's text — the second argument of Compose's `onVote(message, optionText, position)`.
    public let optionText: String
    /// The 1-based **display** position of the tapped option — what Android sends as `vote`. Not the
    /// option's key: after a skipped option they differ (android-bugs.md L165).
    public let position: Int

    public init(pollID: String, optionText: String, position: Int) {
        self.pollID = pollID
        self.optionText = optionText
        self.position = position
    }

    /// The extension, method and endpoint Android calls.
    public static let extensionSlug = "polls"
    public static let method = "POST"
    public static let endpoint = "/v2/vote"

    /// The request body: `{"vote": position, "id": pollID}`.
    public var body: [String: SuggestionItem.DataValue] {
        ["vote": .int(position), "id": .string(pollID)]
    }
}

// MARK: - Reading

/// How both Android toolkits read a poll message.
public enum PollMessage {
    public static let idKey = "id"
    public static let questionKey = "question"
    public static let optionsKey = "options"
    /// Compose keeps the first three voters of an option for its avatars (`PollModels.kt:166`), as
    /// Kotlin shows three (`PollAnswerAdapter.kt:114`).
    public static let maxVoters = 3

    /// The poll `message` carries, for `loggedInUserID` — Compose's `extractPollData` (`PollModels.kt:104-205`).
    /// `nil` — the bubble's "Unable to load poll" — when there is no `customData`, no `question`,
    /// or `options` is missing or not an object.
    ///
    /// Copied as Compose reads it: the options are looked up under the keys `"1"` … `"n"`, `n` the
    /// number of keys, so a gap or a zero-based key drops options (android-bugs.md L166); an option
    /// whose text is empty is skipped, and every later option moves up a place (L165); the question
    /// and each option are `org.json` strings — a number as its literal, JSON `null` as `"null"`.
    public static func extract(_ message: ChatMessage, loggedInUserID: String?) -> PollData? {
        guard let custom = message.custom,
              let question = custom.optString(questionKey),
              case .object(let optionsJSON)? = custom.data[optionsKey] else { return nil }
        // `customData.getString("id")` when present, else the message's id (`:109-113`).
        let pollID = custom.optString(idKey) ?? String(message.id)
        let results = message.pollResults
        // `optionsJson.optString(key, "")` — the same org.json reading as `customData`'s.
        let optionsPayload = CustomPayload(customType: custom.customType, data: optionsJSON)
        var options: [PollOption] = []
        if !optionsJSON.isEmpty {
            for i in 1...optionsJSON.count {
                let key = String(i)
                let text = optionsPayload.optString(key) ?? ""
                guard !text.isEmpty else { continue }
                let result = results?.options[key]
                let voters = result?.voters ?? []
                options.append(PollOption(
                    id: key, text: text, voteCount: result?.count ?? 0,
                    voters: voters.prefix(maxVoters).map {
                        PollVoterInfo(uid: $0.uid, name: $0.name ?? $0.uid, avatarURL: $0.avatar)
                    },
                    isSelected: loggedInUserID.map { me in voters.contains { $0.uid == me } } ?? false))
            }
        }
        return PollData(id: pollID, question: question, options: options, totalVotes: results?.total ?? 0)
    }

    /// An option's share of the votes, a whole percent — `Math.round(count * 100f / total)`, `0` with
    /// no votes (`PollModels.kt:253-259`). The bar fills to this rounded percent (`CometChatPollBubble.kt:364-367`).
    public static func percentage(_ voteCount: Int, of totalVotes: Int) -> Int {
        guard totalVotes > 0 else { return 0 }
        return Int((Float(voteCount) * 100 / Float(totalVotes) + 0.5).rounded(.down))
    }

    /// The vote for the option at `index` — Compose's `onVote(message, option.text, index + 1)` with
    /// the default handler's id: `customData.optString("id")` when not empty, else the message's id
    /// (`CometChatPollBubble.kt:118-120`, `:313`).
    public static func vote(_ message: ChatMessage, poll: PollData, index: Int) -> PollVote {
        let id = message.custom?.optString(idKey).flatMap { $0.isEmpty ? nil : $0 } ?? String(message.id)
        return PollVote(pollID: id, optionText: poll.options[index].text, position: index + 1)
    }

    // MARK: Accessibility

    /// The bubble, read aloud — `cometchat_a11y_poll` (`CometChatPollBubble.kt:251`, `:283`).
    public static func accessibilityLabel(_ poll: PollData) -> String {
        CometChatStrings.a11yPollQuestion(poll.question)
    }

    /// An option, read aloud (`CometChatPollBubble.kt:352-360`): its text; then, once I have voted or
    /// it has votes, its percent and count — "N votes", never singular (android-bugs.md L167); then
    /// ", your vote" on mine.
    public static func optionAccessibilityLabel(_ option: PollOption, in poll: PollData) -> String {
        var label = CometChatStrings.a11yPollOptionText(option.text)
        if poll.hasUserVoted || option.voteCount > 0 {
            label += CometChatStrings.a11yPollOptionStats(
                percent: percentage(option.voteCount, of: poll.totalVotes), votes: option.voteCount)
            if option.isSelected { label += CometChatStrings.a11yPollYourVote }
        }
        return label
    }
}

// MARK: - The tap rule

/// Which option shows a spinner while its vote is in flight, and whether a tap votes — per toolkit.
///
/// A failed vote is only logged; nothing clears the spinner but new poll data (android-bugs.md L11).
/// - ``Rule/compose`` (`CometChatPollBubble.kt:264-270`, `:306-315`): one spinner; a tap votes only
///   while no spinner shows and on an option that is not already mine; new poll data clears it.
/// - ``Rule/kotlin`` (`PollAnswerAdapter.kt:249-258`): the tapped option counts as chosen at once;
///   any other option still votes, and each tapped one keeps its spinner until the cell is bound again.
public struct PollVoteState: Equatable, Sendable {
    public enum Rule: Sendable { case compose, kotlin }

    public let rule: Rule
    /// The display indexes showing a spinner.
    public private(set) var voting: Set<Int> = []
    /// Kotlin's `myChosenOptionPosition` — the poll's own choice until a tap replaces it.
    public private(set) var chosenIndex: Int?

    /// A fresh state — Compose's `remember`, Kotlin's bind with the poll's current choice.
    public init(rule: Rule = .compose, poll: PollData? = nil) {
        self.rule = rule
        let selected = poll?.selectedIndex ?? -1
        chosenIndex = selected >= 0 ? selected : nil
    }

    /// Whether the option at `index` shows a spinner.
    public func isVoting(_ index: Int) -> Bool { voting.contains(index) }

    /// A tap on the option at `index` of `poll`: the vote to send, or `nil` when the tap does nothing.
    public mutating func tap(_ index: Int, of poll: PollData, in message: ChatMessage) -> PollVote? {
        guard poll.options.indices.contains(index) else { return nil }
        switch rule {
        case .compose:
            guard voting.isEmpty, poll.selectedIndex != index else { return nil }
        case .kotlin:
            guard chosenIndex != index else { return nil }
            chosenIndex = index
        }
        voting.insert(index)
        return PollMessage.vote(message, poll: poll, index: index)
    }

    /// New poll data arrived — Compose's `LaunchedEffect(pollData) { loadingOptionIndex = null }`. The
    /// Kotlin rule rebinds the cell with a fresh state instead.
    public mutating func pollDataChanged() {
        if rule == .compose { voting = [] }
    }
}
