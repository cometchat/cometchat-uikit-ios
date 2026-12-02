import SwiftUI
import CometChatCore

/// **One message bubble, on its own** — Android's public `CometChatMessageBubble` composable
/// (`shared/messagebubble/ui/CometChatMessageBubble.kt:239` at fd4ae7b16) restated over the row the
/// message list draws, so a bubble outside the list looks exactly like one inside it. Message
/// information draws the inspected message with it, the thread header the parent, and a host can
/// put one anywhere (batch plan §2.1).
///
/// ```swift
/// CometChatMessageBubble(message: message, alignment: .outgoing, showAvatar: false,
///                        hideThreadView: true)
/// ```
///
/// - The **factory** draws the payload and may answer any slot; `nil` takes the built-in factory for
///   the message's kind (a deleted message's tombstone whatever its kind). Passing one is Compose's
///   `factory != null`: an action or call row then keeps its full chrome (android-bugs.md L15).
/// - The **style** is the message list's; the bubble resolves it against the theme at render.
/// - The **flags** are Compose's: `hideReceipts` drops the status line's receipt, `hideReactions`
///   the reactions footer, `hideModerationView` the moderation warning, and `hideThreadView` the
///   "N replies" row — Compose passes an empty thread view, the View toolkit sets it `GONE`.
/// - `showAvatar` draws the sender's avatar on an incoming bubble (Compose's
///   `shouldShowDefaultAvatar`); `showSenderName` names the sender above it.
/// - `maxBubbleWidth` caps the bubble; `nil` takes the list's rule, the available width ÷ 1.2.
///   `timeText` is the status line's time; `nil` takes the device's 12- or 24-hour time.
///
/// - `layoutAlignment` puts the bubble on a side other than its colours' — the pinned-messages list
///   draws an own message on the leading side in the outgoing colours; `hideReplyView` drops the
///   quoted parent; `headerView` replaces the header (pinned's "name • date"). Their defaults leave
///   the bubble as above (plans/ios-uikit-v6-pinnedmessages gaps G3).
///
/// A standalone bubble answers no touch: it has no long press, no menu and no add-reaction button.
/// Who "self" is — for receipts' side, a quote's colour, a mention — is read from
/// `cometChatLoggedInUserID` in the environment.
public struct CometChatMessageBubble: View {
    let message: ChatMessage
    let alignment: MessageAlignment
    let factory: (any BubbleFactory)?
    let style: CometChatMessageListStyle
    let hideReceipts: Bool
    let hideReactions: Bool
    let hideModerationView: Bool
    let hideThreadView: Bool
    let showAvatar: Bool
    let showSenderName: Bool
    let layoutAlignment: MessageAlignment?
    let hideReplyView: Bool
    let headerView: MessageRowSlot?
    let maxBubbleWidth: CGFloat?
    let timeText: ((ChatMessage) -> String)?

    public init(
        message: ChatMessage,
        alignment: MessageAlignment,
        factory: (any BubbleFactory)? = nil,
        style: CometChatMessageListStyle = CometChatMessageListStyle(),
        hideReceipts: Bool = false,
        hideReactions: Bool = false,
        hideModerationView: Bool = false,
        hideThreadView: Bool = false,
        showAvatar: Bool = true,
        showSenderName: Bool = false,
        maxBubbleWidth: CGFloat? = nil,
        timeText: ((ChatMessage) -> String)? = nil,
        layoutAlignment: MessageAlignment? = nil,
        hideReplyView: Bool = false,
        headerView: MessageRowSlot? = nil
    ) {
        self.message = message
        self.alignment = alignment
        self.factory = factory
        self.style = style
        self.hideReceipts = hideReceipts
        self.hideReactions = hideReactions
        self.hideModerationView = hideModerationView
        self.hideThreadView = hideThreadView
        self.showAvatar = showAvatar
        self.showSenderName = showSenderName
        self.maxBubbleWidth = maxBubbleWidth
        self.timeText = timeText
        self.layoutAlignment = layoutAlignment
        self.hideReplyView = hideReplyView
        self.headerView = headerView
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.cometChatLoggedInUserID) private var currentUserID
    @Environment(\.cometChatMessageListWidth) private var hostWidth
    /// The width the bubble was offered — the list's rule needs it (`MessageListContent.swift`).
    @State private var width: CGFloat = 0

    public var body: some View {
        row
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("cometchat.message.\(message.id != 0 ? String(message.id) : (message.muid ?? ""))")
            .environment(\.cometChatMessageListWidth, hostWidth ?? (width > 0 ? width : nil))
            .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { width = $0 }
    }

    /// The row the list draws, with the standalone bubble's inputs.
    var row: MessageRow {
        let resolved = ResolvedMessageListStyle(style, theme: theme, colorScheme: colorScheme, renderPath: renderPath,
                                                reduceTransparency: reduceTransparency)
        var row = MessageRow(message: message, alignment: alignment, factory: drawingFactory, style: resolved,
                             slots: slots, showAvatar: showAvatar && (layoutAlignment ?? alignment) == .incoming,
                             showSenderName: showSenderName, maxBubbleWidth: effectiveMaxBubbleWidth,
                             timeText: timeText ?? { CometChatMessageList.deviceTimeText($0.sentAt) })
        row.social = social
        row.customFactory = factory != nil && !message.isDeleted
        row.hideModerationView = hideModerationView
        row.hideReceipts = hideReceipts
        row.layoutAlignment = layoutAlignment
        return row
    }

    /// The factory that draws the message: the given one, else the built-in for its kind.
    var drawingFactory: any BubbleFactory {
        factory ?? BubbleFactoryMap().factory(for: message)
    }

    /// `hideThreadView` is Compose's empty thread view (`threadView = {}`), which outranks the
    /// factory's and the default.
    var slots: MessageRowSlots {
        var slots = MessageRowSlots()
        if hideThreadView { slots.thread = { _, _ in AnyView(EmptyView()) } }
        if hideReplyView { slots.reply = { _, _ in AnyView(EmptyView()) } }
        slots.header = headerView
        return slots
    }

    /// No callbacks — so no quote jump, no thread tap and no add-reaction button
    /// (Compose draws the button only with an add-more handler, ICR `:2295-2298`).
    var social: MessageRowSocial {
        MessageRowSocial(currentUserID: currentUserID, reactionsHidden: hideReactions, showsAddReaction: false)
    }

    /// The cap: the given one, else the list's rule — the offered width ÷ 1.2 (v5's text bubble,
    /// bubbles.md §4.1) — and no cap before the width is known.
    var effectiveMaxBubbleWidth: CGFloat {
        if let maxBubbleWidth { return maxBubbleWidth }
        return width > 0 ? width / 1.2 : .infinity
    }
}

// MARK: - Previews

#Preview("Message bubble — incoming, outgoing") {
    VStack(spacing: 0) {
        CometChatMessageBubble(message: ChatMessage.samples[0], alignment: .incoming)
        CometChatMessageBubble(message: ChatMessage.samples[1], alignment: .outgoing)
    }
    .environment(\.cometChatLoggedInUserID, ChatMessage.sampleMe.id)
}
