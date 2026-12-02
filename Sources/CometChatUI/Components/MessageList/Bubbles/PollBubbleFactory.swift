import SwiftUI
import CometChatCore

// The poll bubble (bubbles.md §4.11). Behaviour is Compose's `CometChatPollBubble`
// (`CometChatPollBubble.kt:96-590`, drawn from `InternalContentRenderer.kt:1487-1500`): the poll read
// from `customData` and the extension's results by Core's `PollMessage.extract`, a tap raising the
// vote and showing a spinner that only new poll data clears (L11), every bar drawn — at 0 % before
// anyone votes — the avatars and count only on an option with votes, and "Unable to load poll" when
// the poll cannot be read. The vote's network call is the connected layer's: the pure bubble raises
// it, as Compose's `onVote` would (the list passes none there, so Compose's bubble calls the
// extension itself — `CometChatPollBubble.kt:115-152`). The look is v5's
// (`CometChatPollsBubble.swift:143-173`, `PollsOptionView.swift:110-196`, width 240 at
// `CometChatPollsViewModel.swift:103`):
//
//   content       240 wide; inset p3 on every side                                 CPB:150-155
//   ├─ question   Heading4 bold, up to three lines (Compose's maxLines)            PBS:55; CPB.kt:291
//   └─ options    p4 below the question, p5 apart                                  CPB:26, :155
//      └─ option  a 20 pt indicator — `checkmark.circle.fill` on mine, `circle` on the rest, a
//                 spinner while voting; the text p2 after it, up to two lines;
//                 on an option with votes, up to three 20 pt avatars overlapping by 8, then the
//                 count 4 after them; the bar 6 below the text, 8 high, corner 4, from the
//                 text's leading edge to the trailing edge                        POV:20-77, :119-151
//
// Not taken from Compose: its 16 dp top gap is v5's p4 too, but its 20 dp option gap, 4 dp bar gap,
// 28 dp bar inset, 12-dp overlap (8 dp offsets), Caption1 count, 60 % fill on an option not mine
// and 300 ms bar animation give way to v5's. v5's "0" count beside an option with no votes is not
// drawn (Compose `:409`).

// MARK: - Environment

extension EnvironmentValues {
    /// Where a vote goes when the bubble's factory has no `onVote` — the connected list sends it
    /// through the polls extension (`PollVote`).
    @Entry public var cometChatPollVote: PollVoteAction? = nil
    /// A spinner shown from the start on the option at this display index — the story's and the
    /// tests' voting state, which otherwise only a tap reaches.
    @Entry package var cometChatPollVotingSeed: Int? = nil
}

/// A poll option was tapped: the message and the vote Android would send.
public struct PollVoteAction: Sendable {
    let handler: @MainActor @Sendable (ChatMessage, PollVote) -> Void

    public init(_ handler: @escaping @MainActor @Sendable (ChatMessage, PollVote) -> Void) {
        self.handler = handler
    }

    @MainActor public func callAsFunction(_ message: ChatMessage, _ vote: PollVote) {
        handler(message, vote)
    }
}

extension View {
    /// Handles votes on the poll bubbles.
    public func cometChatPollVote(_ action: PollVoteAction?) -> some View {
        environment(\.cometChatPollVote, action)
    }
}

// MARK: - Factory

/// The built-in poll factory — `custom/extension_poll`.
public struct PollBubbleFactory: BubbleFactory {
    /// A tapped option's vote. `nil` hands it to the environment's ``PollVoteAction``.
    public let onVote: (@MainActor @Sendable (ChatMessage, PollVote) -> Void)?

    public init(onVote: (@MainActor @Sendable (ChatMessage, PollVote) -> Void)? = nil) {
        self.onVote = onVote
    }

    public var kind: MessageKind { .poll }

    @MainActor public func content(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView {
        AnyView(CometChatPollBubble(message: message, alignment: alignment, onVote: onVote))
    }
}

// MARK: - Public view

/// A poll message's content — Compose's `CometChatPollBubble(message:alignment:style:onVote:)`.
///
/// Style: `style` over the row's `pollBubbleStyle`, over v5's defaults.
public struct CometChatPollBubble: View {
    let message: ChatMessage
    let alignment: MessageAlignment
    let style: PollBubbleStyle?
    let onVote: (@MainActor @Sendable (ChatMessage, PollVote) -> Void)?

    public init(message: ChatMessage, alignment: MessageAlignment, style: PollBubbleStyle? = nil,
                onVote: (@MainActor @Sendable (ChatMessage, PollVote) -> Void)? = nil) {
        self.message = message; self.alignment = alignment; self.style = style; self.onVote = onVote
    }

    @Environment(\.cometChatMessageBubbleStyle) private var bubbleStyle
    @Environment(\.cometChatLoggedInUserID) private var loggedInUserID
    @Environment(\.cometChatPollVote) private var voteAction
    @Environment(\.cometChatPollVotingSeed) private var votingSeed
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    /// Compose's `loadingOptionIndex` (`CometChatPollBubble.kt:265`).
    @State private var voting = PollVoteState(rule: .compose)

    public var body: some View {
        let s = ResolvedPollBubbleStyle((style ?? PollBubbleStyle()).merged(over: bubbleStyle?.pollBubbleStyle),
                                        alignment: alignment, theme: theme, colorScheme: colorScheme)
        if let poll = PollMessage.extract(message, loggedInUserID: loggedInUserID) {
            PollBubbleContent(poll: poll, style: s, voting: seeded, tap: { tap($0, poll) })
                // New poll data clears the spinner — and only that (`:267-270`; L11).
                .onChange(of: poll) { voting.pollDataChanged() }
        } else {
            PollUnavailableContent(style: s)
        }
    }

    /// The state drawn: the seed stands in for a tap until one happens.
    private var seeded: PollVoteState {
        guard let votingSeed, voting.voting.isEmpty else { return voting }
        var state = voting
        if let poll = PollMessage.extract(message, loggedInUserID: loggedInUserID) {
            _ = state.tap(votingSeed, of: poll, in: message)
        }
        return state
    }

    private func tap(_ index: Int, _ poll: PollData) {
        var state = seeded
        guard let vote = state.tap(index, of: poll, in: message) else { return }
        voting = state
        Self.deliver(vote, for: message, onVote: onVote, action: voteAction)
    }

    /// The factory's `onVote` when it has one, else the environment's action; with neither the vote
    /// goes nowhere and its spinner stays, as a failed vote's (L11).
    static func deliver(_ vote: PollVote, for message: ChatMessage,
                        onVote: (@MainActor @Sendable (ChatMessage, PollVote) -> Void)?, action: PollVoteAction?) {
        if let onVote { onVote(message, vote) } else { action?(message, vote) }
    }
}

// MARK: - Metrics

/// v5's measurements; padding tokens named as v5 names them.
enum PollBubbleMetrics {
    /// v5 pins the poll bubble to 240 (`CometChatPollsViewModel.swift:103`; Compose the same, `:274`).
    static let width: CGFloat = 240
    /// The content's inset — `p3` on every side (`CometChatPollsBubble.swift:150-154`).
    static let inset: CGFloat = 12
    /// Between the question and the options — `p4` (`:155`).
    static let questionGap: CGFloat = 16
    /// Between options — `p5` (`:26`).
    static let optionSpacing: CGFloat = 20
    /// The indicator — 20 × 20 (`PollsOptionView.swift:22`).
    static let indicator: CGFloat = 20
    /// Between the indicator and the text — `p2` (`:133`).
    static let textGap: CGFloat = 8
    /// The avatars overlap — stack spacing −8 (`:50`).
    static let avatarOverlap: CGFloat = -8
    /// Between the last avatar and the count (`:67`).
    static let countGap: CGFloat = 4
    /// The bar below the text — `p1 + 2` (`:149`).
    static let barGap: CGFloat = 6
    /// The bar's height and corner (`:30`; `PollBubbleStyle.swift:87`).
    static let barHeight: CGFloat = 8
    static let barCorner: CGFloat = 4
    /// Compose's lines: three for the question, two per option (`CometChatPollBubble.kt:291`, `:403`).
    static let questionLines = 3
    static let optionLines = 2
}

// MARK: - Content

/// The question and its options.
struct PollBubbleContent: View {
    let poll: PollData
    let style: ResolvedPollBubbleStyle
    let voting: PollVoteState
    let tap: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(poll.question)
                .font(style.questionFont)
                .foregroundStyle(style.questionColor)
                .lineLimit(PollBubbleMetrics.questionLines)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            VStack(spacing: PollBubbleMetrics.optionSpacing) {
                ForEach(Array(poll.options.enumerated()), id: \.offset) { index, option in
                    PollOptionRow(option: option, poll: poll, style: style,
                                  isVoting: voting.isVoting(index), tap: { tap(index) })
                        .accessibilityIdentifier("cometchat.message.poll.option.\(index)")
                }
            }
            .padding(.top, PollBubbleMetrics.questionGap)
        }
        .padding(PollBubbleMetrics.inset)
        .frame(width: PollBubbleMetrics.width)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(PollMessage.accessibilityLabel(poll))
        .accessibilityIdentifier("cometchat.message.poll")
    }
}

/// One option: indicator, text, voters and count, and the bar.
struct PollOptionRow: View {
    let option: PollOption
    let poll: PollData
    let style: ResolvedPollBubbleStyle
    let isVoting: Bool
    let tap: () -> Void

    var body: some View {
        Button(action: tap) {
            VStack(alignment: .leading, spacing: PollBubbleMetrics.barGap) {
                HStack(alignment: .top, spacing: 0) {
                    indicator
                    Text(option.text)
                        .font(style.optionFont)
                        .foregroundStyle(style.optionColor)
                        .lineLimit(PollBubbleMetrics.optionLines)
                        .truncationMode(.tail)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, PollBubbleMetrics.textGap)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    // Only an option with votes shows them (Compose `:409-415`).
                    if option.voteCount > 0 { voters }
                }
                bar.padding(.leading, PollBubbleMetrics.indicator + PollBubbleMetrics.textGap)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Compose turns off only the tap of the option whose vote is in flight, without dimming it
        // (`:375-379`); the others take the tap and the rule ignores it (L11).
        .allowsHitTesting(!isVoting)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PollMessage.optionAccessibilityLabel(option, in: poll))
    }

    /// The spinner while voting, the check on my option once I have voted, else the empty circle
    /// (Compose `PollRadioButton`, `:525-565`; v5's glyphs, `CometChatPollsBubble.swift:46-49`).
    @ViewBuilder private var indicator: some View {
        ZStack {
            if isVoting {
                ProgressView()
                    .controlSize(.regular)
                    .tint(style.spinnerTint)
                    .accessibilityIdentifier("cometchat.message.poll.voting")
            } else if option.isSelected && poll.hasUserVoted {
                Image(systemName: "checkmark.circle.fill")
                    .resizable()
                    .foregroundStyle(style.selectedTint)
            } else if let width = style.unselectedStrokeWidth {
                Circle().strokeBorder(style.unselectedTint, lineWidth: width)
            } else {
                Image(systemName: "circle")
                    .resizable()
                    .foregroundStyle(style.unselectedTint)
            }
        }
        .frame(width: PollBubbleMetrics.indicator, height: PollBubbleMetrics.indicator)
    }

    /// Up to three voters overlapping, later ones on top as v5 stacks them, then the count.
    private var voters: some View {
        HStack(spacing: 0) {
            HStack(spacing: PollBubbleMetrics.avatarOverlap) {
                ForEach(option.voters, id: \.uid) { voter in
                    CometChatAvatar(title: voter.name, url: voter.avatarURL.flatMap(URL.init(string:)),
                                    size: style.avatarSize, backgroundColor: style.avatarBackground,
                                    textColor: style.avatarTextColor, font: style.avatarFont)
                }
            }
            .padding(.trailing, option.voters.isEmpty ? 0 : PollBubbleMetrics.countGap)
            Text(String(option.voteCount))
                .font(style.countFont)
                .foregroundStyle(style.countColor)
        }
    }

    /// The share, always drawn — at 0 % before anyone votes (Compose `:418-448`), filled to the
    /// rounded whole percent (`:364-367`).
    private var bar: some View {
        let fraction = CGFloat(PollMessage.percentage(option.voteCount, of: poll.totalVotes)) / 100
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: PollBubbleMetrics.barCorner).fill(style.progressTrack)
                if fraction > 0 {
                    RoundedRectangle(cornerRadius: PollBubbleMetrics.barCorner)
                        .fill(style.progressColor)
                        // Past 100 % (a count above the total) Compose's row clips it at the track's end.
                        .frame(width: geo.size.width * min(fraction, 1))
                }
            }
        }
        .frame(height: PollBubbleMetrics.barHeight)
    }
}

/// Compose's `PollErrorBubble` (`CometChatPollBubble.kt:573-590`) — v5 has no such state: the option
/// text's font in its colour at 60 %, centred in the 240 box, inset 12 on three sides.
struct PollUnavailableContent: View {
    let style: ResolvedPollBubbleStyle

    var body: some View {
        Text(CometChatStrings.pollUnavailable)
            .font(style.optionFont)
            .foregroundStyle(style.optionColor.opacity(0.6))
            .frame(maxWidth: .infinity)
            .padding(EdgeInsets(top: PollBubbleMetrics.inset, leading: PollBubbleMetrics.inset,
                                bottom: 0, trailing: PollBubbleMetrics.inset))
            .frame(width: PollBubbleMetrics.width)
            .accessibilityIdentifier("cometchat.message.poll.unavailable")
    }
}

// MARK: - Previews

#Preview("Poll — not voted, voted, unavailable") {
    VStack {
        ForEach(ChatMessage.sampleBubblePolls["notVoted"] ?? []) { m in
            CometChatPollBubble(message: m, alignment: m.sender == ChatMessage.sampleMe ? .outgoing : .incoming)
        }
        ForEach(ChatMessage.sampleBubblePolls["unavailable"] ?? []) { m in
            CometChatPollBubble(message: m, alignment: .incoming)
        }
    }
    .environment(\.cometChatLoggedInUserID, ChatMessage.sampleMe.id)
    .padding()
}
