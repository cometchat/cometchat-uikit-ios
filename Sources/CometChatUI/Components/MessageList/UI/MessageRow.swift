import SwiftUI
import CometChatCore

// The row — the skeleton of plan §5, laid out from v5's `CometChatMessageBubble.buildUI()`
// (`CometChatMessageBubble.swift:181-261`; CometChatUI.md §1.2):
//
//   row           insets p1 top/bottom, p4 leading/trailing
//   ├─ leading    the avatar, 32 × 32, p2 after it (0 when hidden)
//   └─ column     aligned to the message's side
//      ├─ header        sender name
//      ├─ bubble        reply · content · statusInfo · bottom, in the container
//      ├─ footer        reactions
//      └─ thread        "N replies"
//
// The row never switches on the message's kind: it asks the factory for each slot, and an
// integrator slot outranks the factory's, which outranks the default (rule 4). A deleted
// message is a skeleton state, not a factory key (bubbles.md B1).

/// Spacing from v5's `CometChatSpacing` (v6 has no spacing tokens — CometChatUI.md §1.2).
enum MessageRowMetrics {
    static let rowVertical: CGFloat = 4       // p1
    static let rowHorizontal: CGFloat = 16    // p4
    static let avatarSize: CGFloat = 32
    static let avatarGap: CGFloat = 8         // p2
    static let headerBottom: CGFloat = 4      // p1
    /// The status line's margins: p1 top, 20 leading, p1 bottom, p2 trailing (`MessageUtils.swift:139-157`).
    static let statusInsets = EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 8)
    static let statusMinHeight: CGFloat = 16
    /// The header time's gap after the name — Android's 5 dp (`InternalContentRenderer.kt:1795`);
    /// v5 draws no header time.
    static let headerTimeGap: CGFloat = 5
}

/// The row's resolved slots — integrator first, then factory, then default.
struct MessageRowSlots {
    var leading: MessageRowSlot?
    var header: MessageRowSlot?
    var reply: MessageRowSlot?
    var content: MessageRowSlot?
    var statusInfo: MessageRowSlot?
    var bottom: MessageRowSlot?
    var footer: MessageRowSlot?
    var thread: MessageRowSlot?
}

struct MessageRow: View {
    let message: ChatMessage
    let alignment: MessageAlignment
    let factory: any BubbleFactory
    let style: ResolvedMessageListStyle
    let slots: MessageRowSlots
    /// Android's `shouldShowAvatar`: incoming, in a group or agent chat, and not hidden.
    let showAvatar: Bool
    /// Android's `DefaultHeaderView`: the name on incoming rows in a group.
    let showSenderName: Bool
    let maxBubbleWidth: CGFloat
    let timeText: (ChatMessage) -> String
    /// Android's `timeStampAlignment` (`CometChatMessageBubble.kt:483-487`): `.top` moves the
    /// time from the status line into the header.
    var timeStampAlignment: TimeStampAlignment = .bottom
    /// The device's 12 / 24-hour time — what Compose's header shows with `.top` (L90).
    var deviceTimeText: (ChatMessage) -> String = { CometChatMessageList.deviceTimeText($0.sentAt) }
    /// The reply, footer and thread wiring (`MessageRowSocial.swift`).
    var social = MessageRowSocial()
    /// The factory is the integrator's, not a built-in — a centred row then keeps its full chrome
    /// (bubbles.md B2; android-bugs.md L15).
    var customFactory = false
    /// Where the row sits in a multi-attachment batch (state 27; bubbles.md §5), Core's
    /// `MessageListEntries.batchPositions`. Compose's `MessageListItem` (`:309-316`, `:379-401`):
    /// the leading slot keeps its width and paints only on the first row; the header shows only on
    /// the first and the status line only on the last — an integrator's header or status slot
    /// still shows on every row, and the factory's does not.
    var batch: MessageBatchPosition = .none
    /// Android's `hideModerationView` (`CometChatMessageBubble.kt:254`): no warning in the default
    /// bottom slot, and the factory's bottom slot is told (state 21).
    var hideModerationView = false
    /// The bubble column's long press, with the column's global frame (`MessageRowGestures.swift`).
    /// `nil` on a row without one — decided by the list, from the category (bubbles.md B2).
    var longPress: ((CGRect) -> Void)? = nil
    /// Compose's bubble-level `hideReceipts` (`CometChatMessageBubble.kt:288`, `:568`): the status
    /// line drops its receipt. The list never sets it — its own `hideReceipts` stops at
    /// `MessageListItem` (android-bugs.md L5); the standalone ``CometChatMessageBubble`` does.
    var hideReceipts = false

    /// The side the row sits on, when it is not the side its colours come from — the pinned
    /// messages list draws an own message leading-aligned in the outgoing colours
    /// (plans/ios-uikit-v6-pinnedmessages gaps G3). `nil`, the list's case, is ``alignment``.
    var layoutAlignment: MessageAlignment? = nil

    /// The side the row sits on.
    private var side: MessageAlignment { layoutAlignment ?? alignment }

    var body: some View {
        if let whole = factory.bubbleView(message, alignment) {
            whole
        } else if alignment == .centred {
            centredRow
        } else {
            sideRow
        }
    }

    var bubbleStyle: ResolvedMessageBubbleStyle {
        let tiered = tieredBubbleStyle
        // An AI reply outside a group has a clear container, after every tier: Compose decides it by
        // category and receiver (`CometChatMessageBubble.kt:378-414`; bubbles.md §4.15, L124).
        if AIAssistantReply.drawsClearContainer(message) {
            return ResolvedMessageBubbleStyle.merging(MessageBubbleStyle(backgroundColor: .clear), over: tiered)
        }
        // A sticker's chrome comes after every tier, a factory's included: Compose decides it by
        // category and type (`CometChatMessageBubble.kt:420-456`; bubbles.md §4.10, L160, L163).
        guard StickerMessage.drawsStickerChrome(message) else { return tiered }
        return tiered.stickerChrome(theme: theme, colorScheme: colorScheme)
    }

    private var tieredBubbleStyle: ResolvedMessageBubbleStyle {
        let base = style.bubble(alignment)
        guard let own = factory.style(for: alignment) else { return base }
        // Tier 1 over tier 2: the factory's own values, then the list's.
        return ResolvedMessageBubbleStyle.merging(own, over: base)
    }

    // MARK: Incoming / outgoing

    private var sideRow: some View {
        let s = bubbleStyle
        let edge: HorizontalAlignment = side == .outgoing ? .trailing : .leading
        return HStack(alignment: .bottom, spacing: 0) {
            if side == .outgoing { Spacer(minLength: 0) }
            if showAvatar {
                slot(slots.leading, factory.leadingView) { defaultAvatar }
                    .opacity(batch.isFirst ? 1 : 0)                  // alpha 0, width kept (MLI `:316`)
                    .padding(.trailing, MessageRowMetrics.avatarGap)
            }
            VStack(alignment: edge, spacing: 0) {
                // An agent chat drops the incoming header — the factory's and the default — and
                // keeps an integrator's (state 38; `CometChatMessageBubble.kt:493-499`).
                let agentHidesHeader = AgentChatChrome.hidesHeader(alignment: alignment, isAgentChat: social.isAgentChat)
                if slots.header != nil || (batch.isFirst && !agentHidesHeader && (showSenderName
                    || factory.headerView(message, alignment) != nil || headerTime != nil)) {
                    Group {
                        if batch.isFirst && !agentHidesHeader {
                            slot(slots.header, factory.headerView) { defaultHeader(s) }
                        } else if let header = slots.header {
                            // A batch row past the first: only the integrator's header (MLI `:379-384`).
                            header(message, alignment)
                        }
                    }
                    .padding(.bottom, MessageRowMetrics.headerBottom)
                }
                bubble(s)
                aiCopyRegion
                footerRegion
                threadRegion
            }
            .modifier(MessageBubblePress(action: longPress))
            .cometChatShareSource(CometChatShareSource.message(message.id))
            .frame(maxWidth: maxBubbleWidth, alignment: Alignment(horizontal: edge, vertical: .center))
            if side == .incoming { Spacer(minLength: 0) }
        }
        .padding(.vertical, MessageRowMetrics.rowVertical)
        .padding(.horizontal, MessageRowMetrics.rowHorizontal)
        .environment(\.cometChatMessageBubbleStyle, s)
    }

    private func bubble(_ s: ResolvedMessageBubbleStyle) -> some View {
        BubbleStackLayout(maxWidth: maxBubbleWidth) {
            replyRegion
            content
            // Compose's `shouldHideStatusInfo`: no line under a meeting or AI bubble, unless the
            // integrator supplies one (`CometChatMessageBubble.kt:558-562`).
            if slots.statusInfo != nil || (batch.isLast && !MessageStatusLine.isHidden(for: message.kind)) {
                slot(slots.statusInfo, factory.statusInfoView) { defaultStatusInfo(s) }
            }
            bottomRegion
        }
        // v5 masks the bubble (`roundViewCorners` sets `masksToBounds`, `ViewTransformation.swift:37`):
        // one clip over the fill and the regions, so an edge-to-edge region — the moderation
        // warning — takes the bubble's corners with no fill showing round its edge.
        .background(s.backgroundColor)
        .clipShape(RoundedRectangle(cornerRadius: s.cornerRadius))
        .overlay {
            if s.borderWidth > 0 {
                RoundedRectangle(cornerRadius: s.cornerRadius).strokeBorder(s.borderColor, lineWidth: s.borderWidth)
            }
        }
    }

    @ViewBuilder private var content: some View {
        if let integrator = slots.content {
            integrator(message, alignment)
        } else if message.isDeleted {
            // Deletion wins over whatever the kind registers (B1, L14); only an integrator's
            // content slot outranks it, as Compose's `contentView` (`CometChatMessageBubble.kt:717`).
            CometChatDeleteBubble(message: message, alignment: alignment)
        } else {
            factory.content(message, alignment)
        }
    }

    // MARK: Centred — group actions and calls, chrome-less

    /// Compose's `useMinimalSlots` (`CometChatMessageBubble.kt:463`): an action or call row drawn
    /// by the built-in renderer takes no default or factory chrome — only the slots an integrator
    /// passed, which Compose resolves before the minimal rule (`:493-615`). An integrator's
    /// factory turns the rule off, and the row gets the full chrome of a side row, centred (L15).
    var usesMinimalChrome: Bool { !customFactory }

    /// v5 gives a centred row the whole width inside its insets (`CometChatMessageBubble.swift:282-288`);
    /// Compose's column is `weight(1f, fill = false)` (`:675`). No ÷ 1.2 cap.
    private var centredRow: some View {
        let s = bubbleStyle
        return HStack(spacing: 0) {
            Spacer(minLength: 0)
            VStack(alignment: .center, spacing: 0) {
                if usesMinimalChrome {
                    if let header = slots.header {
                        header(message, alignment).padding(.bottom, MessageRowMetrics.headerBottom)
                    }
                    centredContainer(s) {
                        slots.reply?(message, alignment)
                        content
                        slots.statusInfo?(message, alignment)
                        slots.bottom?(message, alignment)
                    }
                    slots.footer?(message, alignment)
                    slots.thread?(message, alignment)
                } else {
                    // Compose asks the factory's header first (`CometChatMessageBubble.kt:493-500`);
                    // its `DefaultHeaderView` names the sender on any row but an outgoing one in a
                    // group (`InternalContentRenderer.kt:1759-1761`).
                    if showSenderName || slots.header != nil || factory.headerView(message, alignment) != nil
                        || headerTime != nil {
                        slot(slots.header, factory.headerView) { defaultHeader(s) }
                            .padding(.bottom, MessageRowMetrics.headerBottom)
                    }
                    centredContainer(s) {
                        replyRegion
                        content
                        if slots.statusInfo != nil || !MessageStatusLine.isHidden(for: message.kind) {
                            slot(slots.statusInfo, factory.statusInfoView) { defaultStatusInfo(s) }
                        }
                        bottomRegion
                    }
                    footerRegion
                    threadRegion
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, MessageRowMetrics.rowVertical)
        .padding(.horizontal, MessageRowMetrics.rowHorizontal)
        .environment(\.cometChatMessageBubbleStyle, s)
    }

    /// The centred pill: the regions stacked as wide as the widest, in the resolved container.
    private func centredContainer<Regions: View>(_ s: ResolvedMessageBubbleStyle,
                                                 @ViewBuilder _ regions: () -> Regions) -> some View {
        BubbleStackLayout(maxWidth: .infinity) { regions() }
            .background(s.backgroundColor, in: RoundedRectangle(cornerRadius: s.cornerRadius))
            .overlay {
                if s.borderWidth > 0 {
                    RoundedRectangle(cornerRadius: s.cornerRadius).strokeBorder(s.borderColor, lineWidth: s.borderWidth)
                }
            }
    }

    // MARK: Defaults

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    /// v5's bubble avatar: `extendedPrimary500` with white Heading4 bold initials
    /// (`AvatarStyle.swift:14-25`, `MessageBubbleStyle.swift:78`).
    private var defaultAvatar: some View {
        let c = theme.colors(for: colorScheme)
        return CometChatAvatar(title: message.sender.name, url: message.sender.avatarURL,
                               size: MessageRowMetrics.avatarSize, backgroundColor: c.avatarFallbackBackground,
                               textColor: c.avatarFallbackText, font: theme.typography.heading4Bold)
    }

    /// The header's time with `.top` (Core's `MessageStatusLine.headerTime`).
    var headerTime: String? {
        MessageStatusLine.headerTime(message, timeStampAlignment: timeStampAlignment,
                                     deviceTime: deviceTimeText(message))
    }

    /// Android's `DefaultHeaderView` (`InternalContentRenderer.kt:1749-1799`): the name on
    /// incoming rows in a group, then — with `.top` — the time, 5 dp after a name. v5 has no
    /// header time (`MessageBubbleTimeAlignment` is declared and never read), so it takes
    /// Compose's `DateStyle.default()`: `textSecondary`, Caption1 regular (`DateStyle.kt:52-58`).
    private func defaultHeader(_ s: ResolvedMessageBubbleStyle) -> some View {
        HStack(spacing: 0) {
            if showSenderName {
                Text(message.strings.senderName ?? message.sender.name)
                    .font(s.senderNameFont)
                    .foregroundStyle(s.senderNameTextColor)
                    .lineLimit(1)
            }
            if let headerTime {
                Text(headerTime)
                    .font(theme.typography.caption1Regular)
                    .foregroundStyle(theme.colors(for: colorScheme).textSecondary)
                    .lineLimit(1)
                    .padding(.leading, showSenderName ? MessageRowMetrics.headerTimeGap : 0)
            }
        }
    }

    /// The bottom slot (state 21) — Compose's `resolvedBottom` (`CometChatMessageBubble.kt:525-543`):
    /// the integrator's, else the factory's, told `hideModerationView`, else the moderation warning
    /// when Core's rule draws one (`MessageModerationNotice`). Not suppressed on a deleted row (L110).
    @ViewBuilder private var bottomRegion: some View {
        slot(slots.bottom, { factory.bottomView($0, $1, hideModerationView: hideModerationView) }) {
            if message.showsModerationNotice(hideModerationView: hideModerationView) {
                MessageModerationNotice(message: message)
            }
        }
    }

    /// The copy button under a finished AI reply (bubbles.md §4.15) — Compose's `resolvedAiCopy`
    /// (`CometChatMessageBubble.kt:544-551`, drawn at `:769-772`): outside the bubble, between it and
    /// the footer, and only when neither the integrator nor the factory supplies a bottom slot. When
    /// it shows is Core's `AIAssistantReply.copyText` (L123).
    @ViewBuilder private var aiCopyRegion: some View {
        if let text = aiCopyText {
            AIAssistantCopyButton(text: text)
        }
    }

    /// What the copy button copies, or `nil` when the row draws none.
    var aiCopyText: String? {
        guard slots.bottom == nil,
              factory.bottomView(message, alignment, hideModerationView: hideModerationView) == nil else { return nil }
        return AIAssistantReply.copyText(message)
    }

    /// What the default status line holds (Core's `MessageStatusLine`).
    var statusLine: MessageStatusLine {
        let line = MessageStatusLine.resolve(message, alignment: alignment, timeStampAlignment: timeStampAlignment,
                                             time: timeText(message))
        guard hideReceipts else { return line }
        return MessageStatusLine(indicators: line.indicators, time: line.time, edited: line.edited, receipt: nil)
    }

    /// The status line — states 11–14 and 40 (`MessageStatusInfoView`).
    private func defaultStatusInfo(_ s: ResolvedMessageBubbleStyle) -> some View {
        MessageStatusInfoView(line: statusLine, style: s)
    }

    /// Integrator, then factory, then default (plan §5 rule 4).
    @ViewBuilder
    private func slot<Default: View>(_ integrator: MessageRowSlot?,
                                     _ factorySlot: @MainActor (ChatMessage, MessageAlignment) -> AnyView?,
                                     @ViewBuilder default fallback: () -> Default) -> some View {
        if let integrator {
            integrator(message, alignment)
        } else if let fromFactory = factorySlot(message, alignment) {
            fromFactory
        } else {
            fallback()
        }
    }
}

extension ResolvedMessageBubbleStyle {
    /// A factory's sparse style laid over the list's resolved one — tier 1 over tier 2.
    static func merging(_ own: MessageBubbleStyle, over base: ResolvedMessageBubbleStyle) -> ResolvedMessageBubbleStyle {
        var merged = ResolvedMessageBubbleStyle(
            backgroundColor: own.backgroundColor ?? base.backgroundColor,
            cornerRadius: own.cornerRadius ?? base.cornerRadius,
            borderColor: own.borderColor ?? base.borderColor,
            borderWidth: own.borderWidth ?? base.borderWidth,
            senderNameTextColor: own.senderNameTextColor ?? base.senderNameTextColor,
            senderNameFont: own.senderNameFont ?? base.senderNameFont,
            timeTextColor: own.timeTextColor ?? base.timeTextColor,
            timeFont: own.timeFont ?? base.timeFont,
            textColor: own.textColor ?? base.textColor,
            textFont: own.textFont ?? base.textFont)
        merged.textBubbleStyle = own.textBubbleStyle?.merged(over: base.textBubbleStyle) ?? base.textBubbleStyle
        merged.deleteBubbleStyle = own.deleteBubbleStyle?.merged(over: base.deleteBubbleStyle) ?? base.deleteBubbleStyle
        merged.callActionBubbleStyle = own.callActionBubbleStyle?.merged(over: base.callActionBubbleStyle)
            ?? base.callActionBubbleStyle
        merged.imageBubbleStyle = own.imageBubbleStyle?.merged(over: base.imageBubbleStyle) ?? base.imageBubbleStyle
        merged.videoBubbleStyle = own.videoBubbleStyle?.merged(over: base.videoBubbleStyle) ?? base.videoBubbleStyle
        merged.fileBubbleStyle = own.fileBubbleStyle?.merged(over: base.fileBubbleStyle) ?? base.fileBubbleStyle
        merged.audioBubbleStyle = own.audioBubbleStyle?.merged(over: base.audioBubbleStyle) ?? base.audioBubbleStyle
        merged.audiosBubbleStyle = own.audiosBubbleStyle?.merged(over: base.audiosBubbleStyle) ?? base.audiosBubbleStyle
        merged.meetCallBubbleStyle = own.meetCallBubbleStyle?.merged(over: base.meetCallBubbleStyle)
            ?? base.meetCallBubbleStyle
        merged.pollBubbleStyle = own.pollBubbleStyle?.merged(over: base.pollBubbleStyle) ?? base.pollBubbleStyle
        merged.collaborativeBubbleStyle = own.collaborativeBubbleStyle?.merged(over: base.collaborativeBubbleStyle)
            ?? base.collaborativeBubbleStyle
        return merged
    }
}

/// The bubble's vertical stack, as wide as its widest region's natural width and no wider than
/// the row allows — Android's `IntrinsicSize.Max` on the bubble column
/// (`CometChatMessageBubble.kt:673-682`). A plain `VStack` would take the full width the
/// moment any region is greedy (the status line leads with a spacer), which v5 and Android
/// never do: a short message draws a short bubble.
struct BubbleStackLayout: Layout {
    let maxWidth: CGFloat

    /// Each region's natural width and its heights by proposed width, kept for the layout pass.
    /// Uncached, every row re-measured every region three times per pass — once unconstrained,
    /// once to size, once to place — and the nested stacks multiplied that during a fling until
    /// the main thread never went idle (`MessageListScrollTests.testFastFlingsDoNotHangTheList`).
    struct Cache {
        var natural: [CGFloat]?
        var heights: [CGFloat: [CGFloat]] = [:]
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func updateCache(_ cache: inout Cache, subviews: Subviews) { cache = Cache() }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let width = bubbleWidth(proposal, subviews, &cache)
        let height = heights(width, subviews, &cache).reduce(0, +)
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        var y = bounds.minY
        for (subview, height) in zip(subviews, heights(bounds.width, subviews, &cache)) {
            subview.place(at: CGPoint(x: bounds.minX, y: y), anchor: .topLeading,
                          proposal: ProposedViewSize(width: bounds.width, height: height))
            y += height
        }
    }

    /// The widest region's natural (unconstrained) width, capped by the row's and the proposal's.
    private func bubbleWidth(_ proposal: ProposedViewSize, _ subviews: Subviews, _ cache: inout Cache) -> CGFloat {
        let cap = min(proposal.width ?? maxWidth, maxWidth)
        let natural: [CGFloat]
        if let known = cache.natural {
            natural = known
        } else {
            natural = subviews.map { $0.sizeThatFits(.unspecified).width }
            cache.natural = natural
        }
        return min(natural.max() ?? 0, cap)
    }

    /// Each region's height at `width`.
    private func heights(_ width: CGFloat, _ subviews: Subviews, _ cache: inout Cache) -> [CGFloat] {
        if let known = cache.heights[width] { return known }
        let measured = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
        cache.heights[width] = measured
        return measured
    }
}
