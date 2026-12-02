import SwiftUI
import UIKit
import CometChatCore

// The row's reply, footer and thread regions (plan §4 states 18, 19, 20, 45; plan §5):
//
//   bubble        reply     the quoted message, inside the bubble, inset p1   — state 18
//   under it      footer    the reactions: four chips, "+N", add-reaction    — states 20, 45
//                 thread    "N replies"                                      — state 19
//
// Behaviour is Compose's `CometChatMessageBubble` resolution (`CometChatMessageBubble.kt:505-615`)
// and `InternalContentRenderer`'s three defaults (`DefaultReplyView` `:2022-2059`,
// `DefaultFooterView` `:2195-2320`, `DefaultThreadView` `:1968-2002`); the look is v5's
// (`CometChatMessageBubble.swift:383-405`, `CometChatReactions.swift`, `ReactionsButton.swift`,
// `CometChatMessageList.swift:1520-1553`). The rules themselves are Core's
// (`Models/MessageSocial.swift`), so the UIKit toolkit reads the same answers.

/// What the list hands every row for these three regions — Android's `MessageListItem`
/// parameters (`MessageListItem.kt:208-217`).
struct MessageRowSocial {
    /// Whose quote is white (`quoteIsOwn` — the sender rule, android-bugs.md L106).
    var currentUserID: String?
    /// Android's `hideReactions`: drops the factory's and the default footer; an integrator's
    /// footer still wins (`CometChatMessageBubble.kt:597-601`; android-bugs.md L107).
    var reactionsHidden = false
    /// Compose's list always wires an add-more handler, so the default footer always ends with
    /// the add-reaction button (`CometChatMessageList.kt:1986-1989`, ICR `:2295-2298`; L108).
    var showsAddReaction = true
    var onThreadRepliesClick: ((ChatMessage) -> Void)?
    var onReactionClick: ((ChatMessage, String) -> Void)?
    var onReactionLongClick: ((ChatMessage, String) -> Void)?
    var onAddMoreReactionsClick: ((ChatMessage) -> Void)?
    var onMessagePreviewClick: ((QuotedMessage) -> Void)?
    /// A 1:1 chat with an AI agent: Core's `AgentChatChrome` drops the header on incoming rows,
    /// the quote on the agent's answers, the thread row on outgoing rows and every footer — an
    /// integrator's slot still shows (state 38; `CometChatMessageBubble.kt:496`, `:509`, `:582`, `:600`).
    var isAgentChat = false
}

/// A region's content after the precedence of plan §5 rule 4 — integrator, factory, the list's
/// default, nothing — modelled as a value so the resolution is testable without rendering.
enum MessageRowRegion {
    case integrator(AnyView)
    case factory(AnyView)
    case builtIn
    case none

    enum Source: Equatable { case integrator, factory, builtIn, none }

    var source: Source {
        switch self {
        case .integrator: .integrator
        case .factory: .factory
        case .builtIn: .builtIn
        case .none: .none
        }
    }

    /// The reply region: explicit slot, else the factory's, else the quote when the message
    /// carries one and is not deleted (`CometChatMessageBubble.kt:506-523`; ICR `:2031-2032`).
    static func reply(integrator: AnyView?, factory: AnyView?, message: ChatMessage,
                      agentChatHides: Bool = false) -> MessageRowRegion {
        if let integrator { return .integrator(integrator) }
        if agentChatHides { return .none }
        if let factory { return .factory(factory) }
        return message.showsQuote ? .builtIn : .none
    }

    /// The footer region: explicit slot, else — unless reactions are hidden — the factory's,
    /// else the chips when there are reactions (`CometChatMessageBubble.kt:597-615`). The
    /// factory is not asked while reactions are hidden, as Compose (L107).
    static func footer(integrator: AnyView?, factory: () -> AnyView?, reactionsHidden: Bool,
                       message: ChatMessage, agentChatHides: Bool = false) -> MessageRowRegion {
        if let integrator { return .integrator(integrator) }
        if agentChatHides || reactionsHidden { return .none }
        if let own = factory() { return .factory(own) }
        return message.showsReactions ? .builtIn : .none
    }

    /// The thread region: explicit slot, else the factory's, else "N replies" when the count is
    /// above zero and the message is not deleted (`CometChatMessageBubble.kt:579-592`; ICR `:1974`).
    static func thread(integrator: AnyView?, factory: AnyView?, message: ChatMessage,
                       agentChatHides: Bool = false) -> MessageRowRegion {
        if let integrator { return .integrator(integrator) }
        if agentChatHides { return .none }
        if let factory { return .factory(factory) }
        return message.showsThreadIndicator ? .builtIn : .none
    }
}

extension MessageRow {

    var replyRegion: some View {
        region(.reply(integrator: slots.reply?(message, alignment),
                      factory: factory.replyView(message, alignment), message: message,
                      agentChatHides: AgentChatChrome.hidesReply(kind: message.kind, isAgentChat: social.isAgentChat))) {
            if let quote = message.quoted {
                let own = message.quoteIsOwn(currentUserUID: social.currentUserID)
                MessageQuoteView(quote: quote, style: own ? style.outgoingQuote : style.incomingQuote,
                                 onTap: social.onMessagePreviewClick.map { click in { click(quote) } })
            }
        }
    }

    var footerRegion: some View {
        region(.footer(integrator: slots.footer?(message, alignment),
                       factory: { factory.footerView(message, alignment) },
                       reactionsHidden: social.reactionsHidden, message: message,
                       agentChatHides: AgentChatChrome.hidesFooter(isAgentChat: social.isAgentChat))) {
            MessageReactionsFooter(message: message, style: style.reaction,
                                   showsAddReaction: social.showsAddReaction,
                                   onReactionClick: social.onReactionClick,
                                   onReactionLongClick: social.onReactionLongClick,
                                   onAddMoreReactionsClick: social.onAddMoreReactionsClick)
        }
    }

    var threadRegion: some View {
        region(.thread(integrator: slots.thread?(message, alignment),
                       factory: factory.threadView(message, alignment), message: message,
                       agentChatHides: AgentChatChrome.hidesThread(alignment: alignment, isAgentChat: social.isAgentChat))) {
            MessageThreadIndicator(text: message.strings.replyCount ?? "", style: style.threadIndicator,
                                   onTap: social.onThreadRepliesClick.map { click in { click(message) } })
        }
    }

    @ViewBuilder
    private func region<Default: View>(_ resolved: MessageRowRegion,
                                       @ViewBuilder builtIn: () -> Default) -> some View {
        switch resolved {
        case .integrator(let view), .factory(let view): view
        case .builtIn: builtIn()
        case .none: EmptyView()
        }
    }
}

// MARK: - Reply — state 18

/// The quoted message inside a bubble — v5's `CometChatMessagePreview` with its close button
/// hidden (`CometChatMessageList.swift:1495-1517`; `Message Preview/CometChatMessagePreview.swift:84-193`),
/// inset 4 on every side (`CometChatMessageBubble.swift:400-404`). The composer's
/// `DefaultReplyPreview` is the same anatomy with a close button and the composer's style, so
/// its glyph and text helpers are shared rather than the view.
struct MessageQuoteView: View {
    let quote: QuotedMessage
    let style: ResolvedMessageQuoteStyle
    /// Android's `onMessagePreviewClick` — the list jumps to the quoted message.
    let onTap: (() -> Void)?

    /// v5's accent (`CometChatMessagePreview.swift:34`).
    static let accentWidth: CGFloat = 4
    /// v5 pins the line to its hidden close button: 15 wide, p2 from the edge, p1 before it
    /// (`CometChatMessagePreview.swift:105-131`) — the button hides, the constraints stay.
    static let subtitleTrailing: CGFloat = 8 + 15 + 4
    /// v5's type glyph (`CometChatMessagePreview.swift:43`).
    @ScaledMetric(relativeTo: .body) private var glyphSize: CGFloat = 12

    var body: some View {
        Group {
            // Compose passes no click when the list has none (ICR `:2053-2055`).
            if let onTap {
                Button(action: onTap) { card }.buttonStyle(.plain)
            } else {
                card
            }
        }
        .padding(4)                                                       // v5: p1, every side
        .accessibilityIdentifier("cometchat.message.quote")
    }

    private var card: some View {
        let shape = RoundedRectangle(cornerRadius: style.cornerRadius)
        return HStack(alignment: .top, spacing: 0) {
            Rectangle()
                .fill(style.accentColor)
                .frame(width: Self.accentWidth)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {                     // v5: p1
                Text(quote.title)
                    .font(style.titleFont)
                    .foregroundStyle(style.titleTextColor)
                    .lineLimit(1)
                    .padding(.trailing, 8)                                // v5: p2
                HStack(spacing: 4) {                                      // v5: s1
                    if let glyph = quote.glyph {
                        ComposerButtonGlyph(image: glyph.previewImage, tint: style.glyphTint,
                                            box: glyphSize, mode: .aspectFit,
                                            uiImage: glyph.glyphSymbolName.flatMap { UIImage(systemName: $0) })
                            .accessibilityHidden(true)
                    }
                    Text(ComposerPreviewText.styled(quote.subtitle, font: style.subtitleFont))
                        .font(style.subtitleFont)
                        .foregroundStyle(style.subtitleTextColor)
                        .lineLimit(1)
                }
                .padding(.trailing, Self.subtitleTrailing)
            }
            .padding(.leading, 8)                                         // v5: p2
            .padding(.vertical, 8)                                        // v5: p2
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // The accent has no height of its own: without this it takes all it is offered.
        .fixedSize(horizontal: false, vertical: true)
        .background(style.backgroundColor)
        .clipShape(shape)
        .overlay {
            if style.borderWidth > 0 { shape.strokeBorder(style.borderColor, lineWidth: style.borderWidth) }
        }
        .contentShape(shape)
    }
}

// MARK: - Reactions — states 20, 45

/// The reactions under a bubble: at most four chips, then "+N" for the rest, highlighted when a
/// hidden reaction is mine (Core's ``ReactionChipLayout``), then the add-reaction button
/// (Compose `DefaultFooterView`, ICR `:2195-2320`). The chips are v5's (`ReactionsButton.swift`),
/// 3 apart, pulled 6 up over the bubble's edge and 3 in from it (`MessageList + Reactions.swift:74-75`,
/// `CometChatReactions.swift:61`).
struct MessageReactionsFooter: View {
    let message: ChatMessage
    let style: ResolvedMessageReactionStyle
    let showsAddReaction: Bool
    let onReactionClick: ((ChatMessage, String) -> Void)?
    let onReactionLongClick: ((ChatMessage, String) -> Void)?
    let onAddMoreReactionsClick: ((ChatMessage) -> Void)?

    /// One chip of the footer, in drawing order.
    enum Item: Equatable {
        /// A reaction of its own — tap raises `onReactionClick`, long press `onReactionLongClick`.
        case reaction(ChatReaction)
        /// "+N" — tap raises `onAddMoreReactionsClick` (ICR `:2283`; android-bugs.md L105).
        case overflow(count: Int, highlighted: Bool)
        /// The add-reaction button — tap raises `onAddMoreReactionsClick` (ICR `:2306`; L108).
        case addReaction

        var isReaction: Bool { if case .reaction = self { true } else { false } }
    }

    /// Core's four-chip layout, then the add-reaction button when the list wires one.
    static func items(_ reactions: [ChatReaction], showsAddReaction: Bool) -> [Item] {
        let layout = ReactionChipLayout(reactions)
        var items = layout.chips.map(Item.reaction)
        if layout.hasOverflow {
            items.append(.overflow(count: layout.overflowCount, highlighted: layout.overflowReactedByMe))
        }
        if showsAddReaction { items.append(.addReaction) }
        return items
    }

    /// What a tap on `item` raises.
    func tap(_ item: Item) {
        switch item {
        case .reaction(let r): onReactionClick?(message, r.emoji)
        case .overflow, .addReaction: onAddMoreReactionsClick?(message)
        }
    }

    /// What a long press on `item` raises: only a reaction's own chip has one (ICR `:2246`;
    /// `.clickable` on the other two, `:2283`, `:2306`).
    func longPress(_ item: Item) {
        if case .reaction(let r) = item { onReactionLongClick?(message, r.emoji) }
    }

    var body: some View {
        HStack(spacing: 3) {                                              // v5 stack spacing
            ForEach(Array(Self.items(message.reactions, showsAddReaction: showsAddReaction).enumerated()),
                    id: \.offset) { _, item in
                chip(item)
                    .onTapGesture { tap(item) }
                    .modifier(LongPress(enabled: item.isReaction) {
                        longPress(item)
                    })
                    .accessibilityAction { tap(item) }
            }
        }
        .padding(.horizontal, 3)                                          // v5 layoutMargins
        .padding(.top, -6)                                                // v5: over the bubble's edge
    }

    @ViewBuilder
    private func chip(_ item: Item) -> some View {
        switch item {
        case .reaction(let reaction):
            ReactionChip(style: style, active: reaction.reactedByMe, spacing: 4) {  // v5: p1
                Text(verbatim: reaction.emoji).font(style.emojiFont)
                Text(verbatim: String(reaction.count)).font(style.countFont).foregroundStyle(style.countTextColor)
            }
            .accessibilityIdentifier("cometchat.message.reaction.\(reaction.emoji)")
        case .overflow(let count, let highlighted):
            // v5 draws "+N" as a chip whose emoji is "+", with no gap before the count
            // (`CometChatReactions.swift:118-125`).
            ReactionChip(style: style, active: highlighted, spacing: 0) {
                Text(verbatim: "+").font(style.emojiFont).foregroundStyle(style.countTextColor)
                Text(verbatim: String(count)).font(style.countFont).foregroundStyle(style.countTextColor)
            }
            .accessibilityIdentifier("cometchat.message.reaction.more")
        case .addReaction:
            ReactionChip(style: style, active: false, spacing: 0) {
                Image(CometChatAsset.addReaction)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 16, height: 16)                         // ICR `:2314`
                    .foregroundStyle(style.addReactionIconTint)
            }
            .accessibilityLabel(CometChatStrings.addReaction)
            .accessibilityIdentifier("cometchat.message.reaction.add")
        }
    }

    /// A long press only where Android has one, so the other chips answer a tap at once.
    ///
    /// High priority: the chips sit inside the bubble column, whose own long press (the menu, a
    /// 0.2 s recogniser) otherwise wins and a chip's long press never fires — Android's chip
    /// consumes its long press (ICR `:2246`), which is what opens the reaction list. It also begins
    /// sooner than the bubble's recogniser, so the chip's press is decided first.
    private struct LongPress: ViewModifier {
        let enabled: Bool
        let action: () -> Void
        func body(content: Content) -> some View {
            if enabled {
                content.highPriorityGesture(
                    LongPressGesture(minimumDuration: MessageLongPressMetrics.chipPressDuration)
                        .onEnded { _ in action() })
            } else {
                content
            }
        }
    }
}

/// One v5 reaction chip: 24 high, p / p2 in, the emoji and count `spacing` apart; mine drawn
/// in the active colours (`ReactionsButton.swift:62-104`).
struct ReactionChip<Content: View>: View {
    let style: ResolvedMessageReactionStyle
    let active: Bool
    let spacing: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: style.cornerRadius)
        HStack(spacing: spacing) { content() }
            .padding(.vertical, 2)                                        // v5: p
            .padding(.horizontal, 8)                                      // v5: p2
            // v5 fixes the height at 24; a floor keeps large text from clipping.
            .frame(minHeight: 24)
            .background(active ? style.activeBackgroundColor : style.backgroundColor, in: shape)
            .overlay {
                shape.strokeBorder(active ? style.activeBorderColor : style.borderColor,
                                   lineWidth: active ? style.activeBorderWidth : style.borderWidth)
            }
            .contentShape(shape)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityAddTraits(active ? .isSelected : [])
    }
}

// MARK: - Thread — state 19

/// "N replies" under a bubble — v5's threaded-replies view (`CometChatMessageList.swift:1520-1553`):
/// the 16-pt glyph, then the label, s1 apart and s1 in, the label a point above the glyph's
/// centre. The text is the mapper's (`MessageText.replyCount`; android-bugs.md L19).
struct MessageThreadIndicator: View {
    let text: String
    let style: ResolvedThreadIndicatorStyle
    /// Android's `onThreadRepliesClick`.
    let onTap: (() -> Void)?

    /// v5's `threadedMessageImage` (`MessageListStyle.swift:32`).
    static let symbol = "arrow.turn.down.right"

    var body: some View {
        Button { onTap?() } label: {
            HStack(spacing: 4) {                                          // v5: s1
                ComposerButtonGlyph(image: Image(systemName: Self.symbol), tint: style.iconTint, box: 16,
                                    mode: .aspectFit, uiImage: UIImage(systemName: Self.symbol))
                    .accessibilityLabel(CometChatStrings.threadReplies)  // ICR `:1991`
                Text(text)
                    .font(style.font)
                    .foregroundStyle(style.textColor)
                    .offset(y: -1)                                        // v5: centre − 1
            }
            .padding(.horizontal, 4)                                      // v5: s1
            .padding(.top, 4)                                             // v5: s1
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("cometchat.message.thread")
    }
}
