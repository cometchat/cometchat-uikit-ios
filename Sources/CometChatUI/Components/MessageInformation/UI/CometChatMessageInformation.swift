import SwiftUI
import CometChatCore

/// **Message information** — one of my messages as a bubble on top, its delivery and read
/// receipts below. The presentational sheet: it renders a state and decides nothing, so it has no
/// SDK, no session and no network (`CometChatSwiftUI.CometChatMessageInformation` is the connected
/// one).
///
/// Behaviour is Android's (Compose / Kotlin `CometChatMessageInformation` at fd4ae7b16, the
/// Kotlin View toolkit winning where they differ); the look is v5's
/// (`CometChatMessageInformation.swift` on master-v5):
///
/// - An inline navigation title, "Message Info"; no back or close control — the sheet is swiped
///   away. `.medium` and `.large` detents with the system grabber, applied here so any host that
///   presents it as a sheet gets them.
/// - The bubble, **always outgoing**, no avatar, its thread view blank, in a `background2`
///   container with 20 pt insets — drawn through ``CometChatMessageBubble`` and touch-blocked.
///   ``bubbleView`` replaces it inside the container.
/// - Below it, by state: the shimmer (`initial`, `loading`); for a one-to-one message the Read and
///   Delivered rows, **always both**, dated from the message itself (MI2, MI9); for a group one row
///   per receipt (``MessageInformationReceiptRow``); nothing for an empty or failed group.
/// - The whole column scrolls (MI20).
///
/// ```swift
/// CometChatMessageInformation(uiState: .loaded, conversationKind: .group, message: message,
///                             receipts: receipts)
/// ```
public struct CometChatMessageInformation: View {
    let uiState: MessageInformationUIState
    let conversationKind: MessageInformationConversationKind?
    let message: ChatMessage
    let receipts: [ChatReceipt]
    let style: CometChatMessageInformationStyle
    let toolBarTitleText: String?
    let hideToolBar: Bool
    let bubbleFactories: [any BubbleFactory]
    let bubbleView: ((ChatMessage) -> AnyView)?
    let onDismiss: (() -> Void)?

    /// - Parameters:
    ///   - uiState: which region renders below the bubble.
    ///   - conversationKind: the one-to-one block or the group rows; `nil` renders as `initial` does.
    ///   - message: the inspected message — the bubble, and the one-to-one block's dates.
    ///   - receipts: the group rows, in order.
    ///   - toolBarTitleText: replaces "Message Info".
    ///   - hideToolBar: hides the navigation bar and its title.
    ///   - bubbleFactories: the bubble's renderers, ahead of the built-ins (Compose's map).
    ///   - bubbleView: replaces the bubble inside its container; wins over the modifier.
    ///   - onDismiss: called when the presented sheet goes away.
    public init(
        uiState: MessageInformationUIState,
        conversationKind: MessageInformationConversationKind?,
        message: ChatMessage,
        receipts: [ChatReceipt],
        style: CometChatMessageInformationStyle = .init(),
        toolBarTitleText: String? = nil,
        hideToolBar: Bool = false,
        bubbleFactories: [any BubbleFactory] = [],
        bubbleView: ((ChatMessage) -> AnyView)? = nil,
        onDismiss: (() -> Void)? = nil
    ) {
        self.uiState = uiState
        self.conversationKind = conversationKind
        self.message = message
        self.receipts = receipts
        self.style = style
        self.toolBarTitleText = toolBarTitleText
        self.hideToolBar = hideToolBar
        self.bubbleFactories = bubbleFactories
        self.bubbleView = bubbleView
        self.onDismiss = onDismiss
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.cometChatMessageInformationBubbleView) private var slotBubbleView

    public var body: some View {
        let s = ResolvedMessageInformationStyle(style, theme: theme, colorScheme: colorScheme,
                                                renderPath: renderPath, reduceTransparency: reduceTransparency)
        NavigationStack {
            content(s)
                .navigationTitle(hideToolBar ? "" : title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    // A styled title is drawn as the principal item; unset, the system draws it
                    // (glass on 26) — `UINavigationBar.appearance` is never touched.
                    if !hideToolBar, s.titleTextStyle != nil || s.titleTextColor != nil {
                        ToolbarItem(placement: .principal) {
                            Text(title)
                                .font(s.titleTextStyle ?? theme.typography.heading4Bold)
                                .foregroundStyle(s.titleTextColor ?? theme.colors(for: colorScheme).textPrimary)
                                .accessibilityAddTraits(.isHeader)
                        }
                    }
                }
                .toolbar(hideToolBar ? .hidden : .automatic, for: .navigationBar)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .modifier(MessageInformationSheetChrome(cornerRadius: s.cornerRadius, background: s.backgroundColor))
        .onDisappear { onDismiss?() }
    }

    /// The scrolling column — the bubble once, outside the state branch, so a realtime merge never
    /// rebuilds it (traps.md: one view tree); only the region below changes.
    func content(_ s: ResolvedMessageInformationStyle) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                header(s)
                regionView(s)
            }
        }
        .background { (s.backgroundColor ?? Color.clear).ignoresSafeArea() }
    }

    // MARK: - The title

    /// ``toolBarTitleText`` or "Message Info".
    var title: String { toolBarTitleText ?? CometChatStrings.messageInfo }

    // MARK: - The bubble

    private func header(_ s: ResolvedMessageInformationStyle) -> some View {
        MessageInformationBubbleHeader(background: s.backgroundHighlightColor, isToolBarHidden: hideToolBar) {
            if let custom = effectiveBubbleView {
                custom(message)
            } else {
                AnyView(bubble)
            }
        } isCustom: { effectiveBubbleView != nil }
    }

    /// The slot: the initialiser's argument, else the modifier's.
    var effectiveBubbleView: ((ChatMessage) -> AnyView)? { bubbleView ?? slotBubbleView }

    /// The inspected message through the shared bubble — always outgoing, no avatar, no thread view
    /// (Compose `alignment = RIGHT`, `shouldShowDefaultAvatar = false`, CMI `:302-333`).
    var bubble: CometChatMessageBubble {
        CometChatMessageBubble(message: message, alignment: .outgoing, factory: factory,
                               hideThreadView: true, showAvatar: false, showSenderName: false)
    }

    /// The integrator's factory for the message — Compose's `factoryMap[buildFactoryKey(message)]`:
    /// none for a deleted message, whose key no factory registers; the last given wins.
    var factory: (any BubbleFactory)? {
        guard !message.isDeleted else { return nil }
        return bubbleFactories.last { $0.kind == message.kind }
    }

    // MARK: - Below the bubble

    /// What the region below the bubble shows — Android's matrix (CMI `:206-253`; KMI `:329-381`).
    enum Region: Equatable { case shimmer, userBlock, groupRows, nothing }

    static func region(for state: MessageInformationUIState,
                       kind: MessageInformationConversationKind?) -> Region {
        switch state {
        case .initial, .loading:
            return .shimmer
        case .loaded:
            switch kind {
            case .user: return .userBlock
            case .group: return .groupRows
            case nil: return .nothing
            }
        case .empty, .error:
            return kind == .user ? .userBlock : .nothing
        }
    }

    var region: Region { Self.region(for: uiState, kind: conversationKind) }

    @ViewBuilder
    private func regionView(_ s: ResolvedMessageInformationStyle) -> some View {
        switch region {
        case .shimmer:
            MessageInformationShimmer(surface: s.shimmerSurface)
        case .userBlock:
            MessageInformationUserBlock(readAt: message.readAt, deliveredAt: message.deliveredAt, style: s)
        case .groupRows:
            LazyVStack(spacing: 0) {
                ForEach(receipts) { receipt in
                    MessageInformationReceiptRow(receipt: receipt, style: style)
                }
            }
        case .nothing:
            EmptyView()
        }
    }
}

// MARK: - Presentation chrome

/// The sheet's corner and background when presented: the style's radius if set (else the
/// system's), and a painted background only where one resolves — on Liquid Glass with none set,
/// the system's sheet material stays.
private struct MessageInformationSheetChrome: ViewModifier {
    let cornerRadius: CGFloat?
    let background: Color?

    func body(content: Content) -> some View {
        let cornered = Group {
            if let cornerRadius { content.presentationCornerRadius(cornerRadius) } else { content }
        }
        if let background {
            cornered.presentationBackground(background)
        } else {
            cornered
        }
    }
}

// MARK: - The bubble header

/// v5's bubble container (VMI `:180-199`): `background2`, 20 pt on every side, the bubble on the
/// trailing edge. Touch-blocked — Compose's transparent `clickable` (CMI `:335-344`), Kotlin's
/// empty-click overlay — unless the bubble is the integrator's.
struct MessageInformationBubbleHeader<Bubble: View>: View {
    let background: Color
    let isToolBarHidden: Bool
    @ViewBuilder let bubble: () -> Bubble
    let isCustom: () -> Bool

    /// Whether the bubble answers a touch — only the integrator's own.
    var answersTouches: Bool { isCustom() }

    var body: some View {
        let custom = isCustom()
        // The list's row brings its own 16 / 4 padding; the container makes up v5's 20.
        bubble()
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.horizontal, custom ? MessageInformationMetrics.bubbleInset
                     : MessageInformationMetrics.bubbleInset - MessageRowMetrics.rowHorizontal)
            .padding(.vertical, custom ? MessageInformationMetrics.bubbleInset
                     : MessageInformationMetrics.bubbleInset - MessageRowMetrics.rowVertical)
            .background(background)
            .allowsHitTesting(custom)
            .accessibilityElement(children: custom ? .contain : .combine)
            .accessibilityAddTraits(isToolBarHidden ? .isHeader : [])
            .accessibilityIdentifier("cometchat.messageInformation.bubble")
    }
}

// MARK: - The one-to-one block

/// The one-to-one receipts — Read, then Delivered, **always both** (MI9), each titled by v5's
/// 16 pt tick and its label, its date below **only when the message carries the stamp**
/// (Kotlin `updateUserReceiptView`, KMI `:408-438`). Dated from the message, never from the
/// store's receipts: a stamp that arrives while the sheet is open is not shown (MI2).
struct MessageInformationUserBlock: View {
    let readAt: Date?
    let deliveredAt: Date?
    let style: ResolvedMessageInformationStyle

    var body: some View {
        VStack(spacing: 0) {
            ForEach(rows, id: \.state) { row in
                MessageInformationUserRow(state: row.state, date: row.date, style: style)
            }
        }
    }

    /// Read, then Delivered — both, whatever the stamps; each date or `nil` (never v5's "---").
    var rows: [(state: ReceiptState, date: String?)] {
        [(.read, readAt.map { MessageReceiptMapper.dateText($0) }),
         (.delivered, deliveredAt.map { MessageReceiptMapper.dateText($0) })]
    }
}

/// One one-to-one row: `[tick] Read` over its date, v5's list-item margins.
struct MessageInformationUserRow: View {
    let state: ReceiptState
    let date: String?
    let style: ResolvedMessageInformationStyle

    @ScaledMetric(relativeTo: .body) private var tick = MessageInformationMetrics.tickSize

    var isRead: Bool { state == .read }
    var label: String { isRead ? CometChatStrings.read : CometChatStrings.delivered }

    var body: some View {
        VStack(alignment: .leading, spacing: MessageInformationMetrics.titleGap) {
            HStack(spacing: 4) {
                Image(CometChatReceipts.art(state))
                    .resizable()
                    .scaledToFit()
                    .frame(width: tick, height: tick)
                    .foregroundStyle(isRead ? style.readTint : style.deliveredTint)
                    .accessibilityLabel(CometChatStrings.receiptAccessibilityLabel(state))
                Text(label)
                    .font(isRead ? style.itemReadTextStyle : style.itemDeliveredTextStyle)
                    .foregroundStyle(isRead ? style.userReadTitleColor : style.userDeliveredTitleColor)
            }
            if let date {
                Text(date)
                    .font(isRead ? style.itemReadDateTextStyle : style.itemDeliveredDateTextStyle)
                    .foregroundStyle(isRead ? style.itemReadDateTextColor : style.itemDeliveredDateTextColor)
            }
        }
        .padding(.vertical, MessageInformationMetrics.rowVertical)
        .padding(.horizontal, MessageInformationMetrics.rowHorizontal)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CometChatStrings.receiptAccessibilityLabel(state))
        .accessibilityValue(date ?? "")
        .accessibilityIdentifier("cometchat.messageInformation.row.\(isRead ? "read" : "delivered")")
    }
}

// MARK: - Previews

#Preview("Message information — group") {
    CometChatMessageInformation(uiState: .loaded, conversationKind: .group,
                                message: ChatMessage.sampleInformationGroup,
                                receipts: ChatReceipt.sampleGroupMixed)
        .environment(\.cometChatLoggedInUserID, ChatMessage.sampleMe.id)
}

#Preview("Message information — one-to-one") {
    CometChatMessageInformation(uiState: .loaded, conversationKind: .user,
                                message: ChatMessage.sampleInformationRead, receipts: [])
        .environment(\.cometChatLoggedInUserID, ChatMessage.sampleMe.id)
}
