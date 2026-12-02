import SwiftUI
import CometChatCore

/// **The thread header** — the strip above a thread's replies: the parent message as a bubble, the
/// reply count, and the bell that follows the thread. Compose's `CometChatThreadHeader`
/// (`threadheader/ui/CometChatThreadHeader.kt` at fd4ae7b16) with v5's look
/// (`CometChatThreadedMessageHeader.swift`).
///
/// Pure: it takes a ``ThreadHeaderState`` and draws it — no SDK, no session. The connected
/// `CometChatSwiftUI.CometChatThreadHeader` owns a store and passes its state here.
///
/// ```swift
/// CometChatThreadHeader(state: .sampleMany, currentUserID: "me")
///     .cometChatThreadHeaderHidden([.threadSubscription])
/// ```
///
/// - The parent is drawn by ``CometChatMessageBubble`` with the "N replies" row suppressed — the
///   thread is already open — and answers no touch. A group parent shows its sender's avatar and
///   name unless `hideAvatar`.
/// - The bar reads "0 Replies", "1 Reply", "12 Replies". `hideReplyCount` hides the text only;
///   `hideReplyCountBar` hides the bar **and the bell** (android-bugs.md TH-A16).
/// - The bell shows when the state says the thread can be followed and it is not hidden — the
///   gate beats the `threadSubscriptionView` slot. A tap calls `onSubscriptionToggle`.
/// - `maxHeight` caps the strip (250 pt by default, v5's); a taller parent scrolls inside it and
///   the bar stays put. `nil` is uncapped.
public struct CometChatThreadHeader: View {
    let state: ThreadHeaderState
    let currentUserID: String?
    let style: CometChatThreadHeaderStyle
    let hideReactions: Bool
    let hideAvatar: Bool
    let hideReceipts: Bool
    let hideReplyCount: Bool
    let hideReplyCountBar: Bool
    let hideThreadSubscription: Bool
    let maxHeight: CGFloat?
    let alignment: MessageListAlignment
    let timeFormat: String?
    let dateTimeFormatter: (any CometChatDateTimeFormatter)?
    let bubbleFactories: [any BubbleFactory]
    let leftBubbleMargin: EdgeInsets
    let rightBubbleMargin: EdgeInsets
    let messageBubbleView: ((ChatMessage) -> AnyView)?
    let replyCountView: ((Int) -> AnyView)?
    let threadSubscriptionView: (() -> AnyView)?
    let onSubscriptionToggle: (() -> Void)?

    /// - Parameters:
    ///   - state: what to draw.
    ///   - currentUserID: the logged-in user — which side the parent sits on, whose receipt shows.
    ///   - leftBubbleMargin, rightBubbleMargin: extra space around an incoming / outgoing parent,
    ///     inside the row's own 16 pt — Compose's bubble margins.
    ///   - onSubscriptionToggle: the bell was tapped.
    public init(
        state: ThreadHeaderState,
        currentUserID: String? = nil,
        style: CometChatThreadHeaderStyle = CometChatThreadHeaderStyle(),
        hideReactions: Bool = false,
        hideAvatar: Bool = false,
        hideReceipts: Bool = false,
        hideReplyCount: Bool = false,
        hideReplyCountBar: Bool = false,
        hideThreadSubscription: Bool = false,
        maxHeight: CGFloat? = 250,
        alignment: MessageListAlignment = .standard,
        timeFormat: String? = nil,
        dateTimeFormatter: (any CometChatDateTimeFormatter)? = nil,
        bubbleFactories: [any BubbleFactory] = [],
        leftBubbleMargin: EdgeInsets = EdgeInsets(),
        rightBubbleMargin: EdgeInsets = EdgeInsets(),
        messageBubbleView: ((ChatMessage) -> AnyView)? = nil,
        replyCountView: ((Int) -> AnyView)? = nil,
        threadSubscriptionView: (() -> AnyView)? = nil,
        onSubscriptionToggle: (() -> Void)? = nil
    ) {
        self.state = state
        self.currentUserID = currentUserID
        self.style = style
        self.hideReactions = hideReactions
        self.hideAvatar = hideAvatar
        self.hideReceipts = hideReceipts
        self.hideReplyCount = hideReplyCount
        self.hideReplyCountBar = hideReplyCountBar
        self.hideThreadSubscription = hideThreadSubscription
        self.maxHeight = maxHeight
        self.alignment = alignment
        self.timeFormat = timeFormat
        self.dateTimeFormatter = dateTimeFormatter
        self.bubbleFactories = bubbleFactories
        self.leftBubbleMargin = leftBubbleMargin
        self.rightBubbleMargin = rightBubbleMargin
        self.messageBubbleView = messageBubbleView
        self.replyCountView = replyCountView
        self.threadSubscriptionView = threadSubscriptionView
        self.onSubscriptionToggle = onSubscriptionToggle
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cometChatHiddenThreadHeaderElements) private var hiddenElements
    @Environment(\.cometChatThreadHeaderMessageBubbleView) private var envMessageBubbleView
    @Environment(\.cometChatThreadHeaderReplyCountView) private var envReplyCountView
    @Environment(\.cometChatThreadHeaderThreadSubscriptionView) private var envThreadSubscriptionView

    public var body: some View {
        let s = ResolvedThreadHeaderStyle(style, theme: theme, colorScheme: colorScheme)
        let shape = RoundedRectangle(cornerRadius: s.cornerRadius)
        // One view tree: the count and the parent change on every event, and a branch per state would
        // rebuild the bubble and lose the inner scroll (traps.md).
        ThreadHeaderHeightCap(maxHeight: maxHeight) {
        VStack(spacing: 0) {
            ViewThatFits(in: .vertical) {
                bubbleSection
                ScrollView(.vertical) { bubbleSection }
                    .scrollBounceBehavior(.basedOnSize)
            }
            // A container of its own, so its identifier does not overwrite the bubble's or a slot's.
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("cometchat.threadHeader.parent")
            if !isHidden(.replyCountBar) {
                ThreadHeaderReplyCountBar(
                    replyCount: state.replyCount, replyCountText: state.replyCountText, style: s,
                    hideReplyCount: isHidden(.replyCount), showsBell: showsBell,
                    isSubscribed: state.threadSubscribed, replyCountView: replyCountView ?? envReplyCountView,
                    threadSubscriptionView: threadSubscriptionView ?? envThreadSubscriptionView,
                    onSubscriptionToggle: onSubscriptionToggle)
            }
        }
        }
        .frame(maxWidth: .infinity)
        .background(s.backgroundColor)
        .clipShape(shape)
        .overlay {
            if s.strokeWidth > 0 { shape.strokeBorder(s.strokeColor, lineWidth: s.strokeWidth) }
        }
        .environment(\.cometChatLoggedInUserID, currentUserID)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cometchat.threadHeader")
    }

    // MARK: - The parent

    /// The parent's section: v5's 8 pt above and below; empty — but present — before a parent is set
    /// (state 1, Compose's empty box).
    var bubbleSection: some View {
        VStack(spacing: 0) {
            if let parent = state.parent {
                if let custom = messageBubbleView ?? envMessageBubbleView {
                    custom(parent)
                } else {
                    bubble(parent)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, ThreadHeaderMetrics.sectionVertical)
    }

    /// The parent, inside its side's bubble margin.
    func bubble(_ parent: ChatMessage) -> some View {
        messageBubble(parent)
            .padding(rowAlignment(parent) == .outgoing ? rightBubbleMargin : leftBubbleMargin)
    }

    /// The parent through the shared bubble, the thread row suppressed (Compose `threadView = {}`;
    /// Kotlin `setThreadViewVisibility(GONE)`): it never shows "N replies" — the thread is open.
    func messageBubble(_ parent: ChatMessage) -> CometChatMessageBubble {
        let side = rowAlignment(parent)
        let map = BubbleFactoryMap(custom: bubbleFactories)
        return CometChatMessageBubble(
            message: parent, alignment: side,
            factory: map.isCustom(parent) ? map.factory(for: parent) : nil,
            hideReceipts: isHidden(.receipts), hideReactions: isHidden(.reactions),
            hideThreadView: true,
            showAvatar: showsAvatar(parent, side), showSenderName: side != .outgoing && parent.isGroupMessage,
            timeText: timeText(for:))
    }

    /// Compose: left-aligned mode draws the parent on the left; otherwise the logged-in sender's is on
    /// the right (`:315-323`).
    func rowAlignment(_ parent: ChatMessage) -> MessageAlignment {
        alignment.rowAlignment(MessageAlignment.of(category: parent.kind.category, senderUID: parent.sender.id,
                                                   currentUserUID: currentUserID))
    }

    /// The list's rule: an incoming parent in a group shows its sender's avatar, unless hidden.
    func showsAvatar(_ parent: ChatMessage, _ side: MessageAlignment) -> Bool {
        !isHidden(.avatar) && side == .incoming && parent.isGroupMessage
    }

    /// `dateTimeFormatter.time` → `timeFormat` → the device's time — the list's rule.
    func timeText(for message: ChatMessage) -> String {
        if let custom = dateTimeFormatter?.time(message.sentAt) { return custom }
        guard let timeFormat else { return CometChatMessageList.deviceTimeText(message.sentAt) }
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = timeFormat
        return formatter.string(from: message.sentAt)
    }

    // MARK: - Visibility

    /// Whether the bell — or its slot — shows: **the gate beats the slot** (Compose `:413-417`), and
    /// hiding the bar hides it too (TH-A16).
    var showsBell: Bool {
        state.isSubscriptionAvailable && !isHidden(.threadSubscription) && !isHidden(.replyCountBar)
    }

    /// Hidden by the initialiser **or** the environment — a union, never an override.
    func isHidden(_ element: ThreadHeaderElement) -> Bool {
        if hiddenElements.contains(element) { return true }
        switch element {
        case .reactions: return hideReactions
        case .avatar: return hideAvatar
        case .receipts: return hideReceipts
        case .replyCount: return hideReplyCount
        case .replyCountBar: return hideReplyCountBar
        case .threadSubscription: return hideThreadSubscription
        default: return false
        }
    }
}

/// Compose's `heightIn(max = maxHeight)` on the strip (`:221-225`): the content is offered at most
/// `maxHeight` — even under an unbounded proposal, such as a scroll view's — so a tall parent scrolls
/// inside and the bar stays at the bottom. `nil` passes the proposal through.
struct ThreadHeaderHeightCap: Layout {
    let maxHeight: CGFloat?

    func capped(_ proposal: ProposedViewSize) -> ProposedViewSize {
        guard let maxHeight else { return proposal }
        return ProposedViewSize(width: proposal.width, height: min(proposal.height ?? .infinity, maxHeight))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let size = child.sizeThatFits(capped(proposal))
        return CGSize(width: size.width, height: min(size.height, maxHeight ?? .infinity))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }
}

// MARK: - Previews

#Preview("Thread header — incoming, outgoing, no parent") {
    VStack(spacing: 24) {
        CometChatThreadHeader(state: .sampleIncomingGroup, currentUserID: "me")
        CometChatThreadHeader(state: .sampleSubscribed, currentUserID: "me")
        CometChatThreadHeader(state: .sampleNoParent, currentUserID: "me")
    }
}
