import UIKit
import CometChatSDK
import CometChatCore

// One bubble, filled — the row configuration the list used to do inline (`+Table.swift`), moved
// out so a bubble can be filled **outside** the list: MessageInformation draws the inspected
// message above its receipts, ThreadHeader draws the parent, as Kotlin's do through the list's
// bubble (`messageinformation/ui/CometChatMessageInformation.kt:487-518`,
// `threadheader/ui/CometChatThreadHeader.kt:201-209`; batch plan §2.1). The list calls it for
// every row and behaves exactly as before; each slot is the template's closure when it answers,
// else the built-in view (plan §5 rule 4; the Kotlin bubble's `bindViews`,
// `CometChatMessageBubble.kt:557-760`, and the adapter's `bind`, `MessageAdapter.kt:899-1110`).

/// What a host hands ``MessageBubbleConfigurator`` — the list's own values for a row, or a
/// satellite's (MessageInformation: always right, no avatar, no thread view, no gestures;
/// ThreadHeader: the thread view suppressed, no gestures).
@MainActor
struct BubbleContext {
    /// The templates, by kind — v5's `set(templates:)`.
    var templates: [MessageKind: CometChatMessageTemplate] = [:]
    var style: MessageListStyle
    var theme: CometChatUIKitTheme
    /// The row's side — the list's `calculateAlignmentSuffix`; a satellite may force one.
    var alignment: (ChatMessage) -> MessageBubbleAlignment
    /// The side a row's **colours** come from, when it is not the side it sits on — the pinned
    /// messages list puts an own message on the left in the outgoing colours
    /// (plans/ios-uikit-v6-pinnedmessages gaps G3). `nil`, every other host, is ``alignment``.
    var colourAlignment: ((ChatMessage) -> MessageBubbleAlignment)? = nil
    /// Whether an avatar is drawn for a row of this side.
    var showsAvatar: (ChatMessage, MessageBubbleAlignment) -> Bool = { _, _ in false }
    /// Whether the built-in header names the sender (before the minimal and batch rules).
    var showsSenderName: (ChatMessage, MessageBubbleAlignment) -> Bool = { _, _ in false }
    /// The status line's receipt off — Kotlin's `hideReceipts` (L5).
    var hideReceipts = false
    /// The reactions footer off — Kotlin's `setReactionVisibility`.
    var hideReactions = false
    /// v5's `hideModerationStatus`.
    var hideModerationStatus = false
    /// The thread slot off — the template's view and the built-in "N replies" alike: Kotlin's
    /// `setThreadViewVisibility(GONE)` (`MessageAdapter.kt:1094-1097`).
    var hideThreadView = false
    /// A 1:1 chat with an AI agent: no header, no reactions, no gestures, no thread on own rows.
    var isAgentChat = false
    /// The widest the bubble may be — the host's width less the row's sides, ÷ 1.2.
    var maxBubbleWidth: CGFloat
    /// The bubble's margins inside the row, by side (`applyBubbleMargins`).
    var bubbleMargins: (MessageBubbleAlignment) -> BubbleMargins? = { _ in nil }
    /// The controller a template closure is handed.
    var hostController: () -> UIViewController?
    /// The controller a built-in view presents from (the media viewer, the share sheet).
    var presenter: () -> UIViewController?
    /// The logged-in user — whose receipt and quote, who "self" is for a mention.
    var currentUserID: String?
    var enableMultipleAttachments = true
    var services: MessageBubbleServices
    /// The SDK object behind a row.
    var sdkMessage: (ChatMessage) -> BaseMessage?
    /// Where a row sits in a multi-attachment batch.
    var batchPosition: (ChatMessage) -> MessageBatchPosition = { _ in .none }
    /// The status line's time.
    var timeText: (ChatMessage) -> String
    /// The row's taps and presses; `nil` draws a bubble that answers nothing.
    var interactions: BubbleInteractions?
    /// The list's `open` slot builders, so a subclass's override still runs for its rows; `nil`
    /// takes the configurator's default (what those builders do when not overridden).
    var slotBuilders: BubbleSlotBuilders?
}

/// The row's taps and presses — the list's wiring.
@MainActor
struct BubbleInteractions {
    var onLongPress: ((ChatMessage, CometChatMessageBubble) -> Void)?
    var onTap: ((ChatMessage) -> Void)?
    /// Whether a row may be swiped to reply, and the reply it starts.
    var swipeToReply: (ChatMessage) -> Bool = { _ in false }
    var onSwipeToReply: ((ChatMessage) -> Void)?
    /// A tapped quote — the list jumps to the quoted message.
    var onQuoteTap: ((MessageID) -> Void)?
    /// "N replies".
    var onThreadTap: ((BaseMessage, MessageKind) -> Void)?
    var onReactionClick: ((String, ChatMessage) -> Void)?
    var onReactionLongClick: ((String, ChatMessage) -> Void)?
    var onAddMoreReactionsClick: ((ChatMessage) -> Void)?
    /// The jump highlight for a row, `nil` for none.
    var highlight: (ChatMessage) -> UIColor? = { _ in nil }
}

/// The list's `open` slot builders (v5 `:1452-1553`).
@MainActor
struct BubbleSlotBuilders {
    var statusInfo: (CometChatMessageBubble, BaseMessage?) -> Void
    var replyPreview: (CometChatMessageBubble, BaseMessage?) -> Void
    var threadedReplies: (CometChatMessageBubble, BaseMessage?) -> Void
    var moderation: (CometChatMessageBubble, BaseMessage?) -> Void
    var aiActionBar: (CometChatMessageBubble, BaseMessage?) -> Void
}

/// Fills one ``CometChatMessageBubble`` cell from a ``BubbleContext``.
@MainActor
struct MessageBubbleConfigurator {
    let context: BubbleContext

    init(_ context: BubbleContext) { self.context = context }

    private var theme: CometChatUIKitTheme { context.theme }
    private var style: MessageListStyle { context.style }

    // MARK: - The row

    /// Configures `cell` for `message`.
    func configure(_ cell: CometChatMessageBubble, with message: ChatMessage) {
        let raw = context.sdkMessage(message)
        cell.message = raw
        cell.chatMessage = message
        let alignment = context.alignment(message)
        let colours = context.colourAlignment?(message) ?? alignment
        cell.colourAlignment = colours == alignment ? nil : colours
        let template = context.templates[CometChatMessageTemplate.key(for: message.kind)]
        let controller = context.hostController()
        let maxBubble = context.maxBubbleWidth

        // The whole row.
        if let whole = template?.bubbleView?(raw, alignment, controller) {
            cell.set(bubbleView: whole)
            return
        }
        cell.set(bubbleAlignment: alignment)
        // An action or call row drawn by the built-in renderer takes no chrome; a template turns the
        // minimal rule off (`CometChatMessageBubble.kt:633`; android-bugs.md L15).
        let minimal = alignment == .center && template == nil
        let batch = context.batchPosition(message)
        let bubbleStyle = resolvedStyle(for: message, alignment: colours)
        cell.set(maxBubbleWidth: maxBubble,
                 fixed: context.hideModerationStatus ? nil : MessageModerationView.bubbleWidth(for: message))

        // Chrome
        // A sticker's and a 1:1 AI reply's container is clear, after every tier (Core's rules, L124, L160).
        let clear = StickerMessage.drawsStickerChrome(message) || AIAssistantReply.drawsClearContainer(message)
        cell.applyBubbleChrome(background: minimal || clear ? .clear : bubbleStyle.backgroundColor,
                               cornerRadius: bubbleStyle.cornerRadius, borderWidth: minimal ? 0 : bubbleStyle.borderWidth,
                               borderColor: bubbleStyle.borderColor)

        // The bubble's own margins inside the row (`applyBubbleMargins`, `MessageAdapter.kt:1374-1381`).
        cell.apply(bubbleMargins: context.bubbleMargins(alignment))

        // Leading — a template's leading view replaces the avatar (`CometChatMessageBubble.kt:1138`,
        // `:1193-1196`), and a hidden avatar still hides the whole column (`:645-653`).
        cell.set(leadingView: template?.leadingView?(raw, alignment, controller))
        let showsAvatar = context.showsAvatar(message, alignment)
        cell.hide(avatar: !showsAvatar)
        if showsAvatar, cell.leadingSlotView.isHidden {
            cell.avatar.configure(name: message.sender.name, url: message.sender.avatarURL, theme: theme)
            // Within a batch only the first paints; the column keeps its width (`:1027-1037`).
            cell.avatarContainerView.alpha = batch.isFirst ? 1 : 0
        }

        // Header — the sender's name on incoming rows in a group (or every row, left-aligned);
        // none in an agent chat (`isHideName`, `:745-760`; `:1053-1060`).
        if let header = template?.headerView?(raw, alignment, controller) {
            cell.set(headerView: header)
        } else if !minimal, batch.isFirst, context.showsSenderName(message, alignment) {
            let header = MessageHeaderLabelView()
            header.configure(name: message.strings.senderName ?? message.sender.name, time: nil,
                             style: bubbleStyle, theme: theme)
            cell.set(headerView: header)
        }

        // Reply
        if let reply = template?.replyView?(raw, alignment, controller) {
            cell.set(replyView: reply)
        } else if !minimal {
            build(\.replyPreview, on: cell, message: raw) { addReplyPreview(on: $0) }
        }

        // Content
        let content = contentContext(for: message, alignment: colours, style: bubbleStyle, raw: raw, maxWidth: maxBubble)
        if message.isDeleted {
            installBuiltIn(DeleteBubbleView.self, in: cell, message: message, context: content) { DeleteBubbleView() }
        } else if let view = template?.contentView?(raw, alignment, controller) {
            cell.builtInContent?.removeFromSuperview()
            cell.builtInContent = nil
            cell.set(contentView: view)
        } else {
            installBuiltInContent(in: cell, message: message, context: content)
        }

        // Status line — hidden on meeting and AI rows and past the last row of a batch (L4).
        if let status = template?.statusInfoView?(raw, alignment, controller) {
            cell.set(statusInfoView: status)
        } else if !minimal, !MessageStatusLine.isHidden(for: message.kind), batch.isLast {
            build(\.statusInfo, on: cell, message: raw) { addStatusLine(on: $0) }
        }

        // Bottom — the moderation warning (`bindBottomView`, `InternalContentRenderer.kt:1115-1221`).
        if let bottom = template?.bottomView?(raw, alignment, controller) {
            cell.set(bottomView: bottom)
        } else {
            build(\.moderation, on: cell, message: raw) { addModerationView(on: $0) }
        }

        // AI copy, footer, thread
        if !minimal {
            build(\.aiActionBar, on: cell, message: raw) { addAIActionBar(on: $0) }
            if let footer = template?.footerView?(raw, alignment, controller) {
                cell.set(footerView: footer)
            } else if !context.hideReactions, !context.isAgentChat {
                addReactions(on: cell, message: message)
            }
            // The thread slot — a template's view replaces the built-in "N replies" row
            // (`CometChatMessageBubble.kt:1144`, `:1248-1251`); a hidden thread view hides both.
            if context.hideThreadView {
                cell.set(viewReply: nil)
            } else if let thread = template?.threadView?(raw, alignment, controller) {
                cell.set(viewReply: thread)
            } else if !(context.isAgentChat && alignment == .right) {
                build(\.threadedReplies, on: cell, message: raw) { addThreadIndicator(on: $0) }
            }
        }

        installInteractions(on: cell, message: message)
    }

    /// The row's gestures — none on an action, call or AI row, nor in an agent chat (`:1062-1092`),
    /// and none at all without ``BubbleContext/interactions``.
    private func installInteractions(on cell: CometChatMessageBubble, message: ChatMessage) {
        cell.accessibilityIdentifier = "cometchat.message.\(message.id)"
        guard let interactions = context.interactions else {
            cell.setSwipeToReply(enabled: false)
            cell.setHighlight(nil)
            return
        }
        let longPressable = !context.isAgentChat && !message.kind.isCentred && message.kind.category != "agentic"
            && !message.isDeleted
        if longPressable, let onLongPress = interactions.onLongPress {
            cell.onLongPressGestureRecognised { [weak cell] in
                guard let cell, let current = cell.chatMessage else { return }
                onLongPress(current, cell)
            }
        }
        if let onTap = interactions.onTap {
            cell.onTap = { onTap(message) }
        }
        let swipeable = interactions.swipeToReply(message)
        cell.setSwipeToReply(enabled: swipeable)
        if swipeable, let onSwipe = interactions.onSwipeToReply {
            cell.onSwipeReplyDetected { _ in onSwipe(message) }
        }
        cell.setHighlight(interactions.highlight(message))
    }

    private func build(_ builder: KeyPath<BubbleSlotBuilders, (CometChatMessageBubble, BaseMessage?) -> Void>,
                       on cell: CometChatMessageBubble, message raw: BaseMessage?,
                       default fallback: (CometChatMessageBubble) -> Void) {
        if let builders = context.slotBuilders {
            builders[keyPath: builder](cell, raw)
        } else {
            fallback(cell)
        }
    }

    // MARK: - Style and content context

    /// The bubble's resolved values for the row's side — the list's style, centred rows the action style.
    func resolvedStyle(for message: ChatMessage, alignment: MessageBubbleAlignment) -> ResolvedBubbleStyle {
        var s = ResolvedBubbleStyle(style.messageBubbleStyle.style(for: alignment), action: style.actionBubbleStyle,
                                    alignment: alignment, theme: theme)
        // A sticker's time sits in v5's black 60 % pill over the transparent container.
        if StickerMessage.drawsStickerChrome(message) {
            s.timePillBackground = theme.composerConstant(.bubbleStickerTimePill)
            s.timeTextColor = theme.white
        }
        return s
    }

    /// What a built-in content view is handed.
    func contentContext(for message: ChatMessage, alignment: MessageBubbleAlignment, style: ResolvedBubbleStyle,
                        raw: BaseMessage?, maxWidth: CGFloat) -> MessageBubbleContext {
        MessageBubbleContext(alignment: alignment, style: style, theme: theme, maxBubbleWidth: maxWidth,
                             currentUserID: context.currentUserID,
                             enableMultipleAttachments: context.enableMultipleAttachments,
                             sdkMessage: raw, presenter: context.presenter, services: context.services)
    }

    // MARK: - Built-in content

    /// The built-in view for the message's kind — Kotlin's `InternalContentRenderer.createContentView`
    /// (`:111-160`); an unknown kind the unsupported fallback.
    func installBuiltInContent(in cell: CometChatMessageBubble, message: ChatMessage, context: MessageBubbleContext) {
        switch message.kind {
        case .text:
            installBuiltIn(TextBubbleView.self, in: cell, message: message, context: context) { TextBubbleView() }
        case .image, .video:
            installBuiltIn(MediaBubbleView.self, in: cell, message: message, context: context) { MediaBubbleView() }
        case .file:
            installBuiltIn(FileBubbleView.self, in: cell, message: message, context: context) { FileBubbleView() }
        case .audio, .voiceNote:
            installBuiltIn(AudioBubbleView.self, in: cell, message: message, context: context) { AudioBubbleView() }
        case .groupAction:
            installBuiltIn(GroupActionBubbleView.self, in: cell, message: message, context: context) { GroupActionBubbleView() }
        case .audioCall, .videoCall:
            let view = installBuiltIn(CallActionBubbleView.self, in: cell, message: message, context: context,
                                      configure: false) { CallActionBubbleView() }
            view.callStyle = style.callActionBubbleStyle
            view.configure(message, context)
        default:
            if !installExtendedContent(in: cell, message: message, context: context) {
                // The unsupported fallback (plan state 25; L76).
                installBuiltIn(UnsupportedBubbleView.self, in: cell, message: message, context: context) {
                    UnsupportedBubbleView()
                }
            }
        }
    }

    /// Installs the built-in view for an extended kind — meeting, sticker, poll, collaborative, card
    /// and AI (bubbles.md §4.9-§4.15); `false` when the kind has none, which draws the unsupported
    /// fallback.
    @discardableResult
    func installExtendedContent(in cell: CometChatMessageBubble, message: ChatMessage,
                                context: MessageBubbleContext) -> Bool {
        switch message.kind {
        case .meeting:
            installBuiltIn(MeetingBubbleView.self, in: cell, message: message, context: context) { MeetingBubbleView() }
        case .sticker:
            installBuiltIn(StickerBubbleView.self, in: cell, message: message, context: context) { StickerBubbleView() }
        case .poll:
            installBuiltIn(PollBubbleView.self, in: cell, message: message, context: context) { PollBubbleView() }
        case .document, .whiteboard:
            installBuiltIn(CollaborativeBubbleView.self, in: cell, message: message, context: context) {
                CollaborativeBubbleView()
            }
        case _ where message.kind.category == MessageKind.card.category:
            // Every `card` type is a card (Kotlin `BubbleFactory.CARD_KEY`, `InternalContentRenderer.kt:152-153`).
            installBuiltIn(CardBubbleView.self, in: cell, message: message, context: context) { CardBubbleView() }
        case _ where message.kind.category == MessageKind.aiAssistant.category:
            installBuiltIn(AIAssistantBubbleView.self, in: cell, message: message, context: context) {
                AIAssistantBubbleView()
            }
        default:
            return false
        }
        return true
    }

    /// Reuses the cell's built-in view when it is of `type`, else builds one with `make`.
    @discardableResult
    func installBuiltIn<V: UIView & MessageBubbleContent>(_ type: V.Type, in cell: CometChatMessageBubble,
                                                          message: ChatMessage, context: MessageBubbleContext,
                                                          configure: Bool = true, make: () -> V) -> V {
        let view: V
        if let reused = cell.builtInContent as? V, Swift.type(of: reused) == V.self {
            view = reused
        } else {
            cell.builtInContent?.removeFromSuperview()
            view = make()
            cell.builtInContent = view
        }
        cell.set(contentView: view)
        if configure { view.configure(message, context) }
        return view
    }

    // MARK: - Default slots (what the list's `open` builders do, v5 `:1452-1553`)

    /// The status line (v5 `buildMessageFooterView`, `:1476-1493`).
    func addStatusLine(on cell: CometChatMessageBubble) {
        guard let value = cell.chatMessage else { return }
        let alignment = cell.alignment
        // The receipt follows the sender, not the side — a left-aligned list keeps it on my messages
        // (Kotlin `shouldHideReceipt`, `InternalContentRenderer.kt:1308-1331`).
        let line = MessageStatusLine.resolve(value, alignment: value.sender.id == context.currentUserID ? .outgoing : .incoming,
                                             timeStampAlignment: .bottom, time: context.timeText(value))
        let view = MessageStatusInfoView()
        view.configure(line, style: resolvedStyle(for: value, alignment: cell.colourAlignment ?? alignment), showsReceipt: !context.hideReceipts,
                       theme: theme)
        view.accessibilityIdentifier = "cometchat.message.status"
        cell.set(statusInfoView: view)
    }

    /// The quote (v5 `addMessageReplyPreview`, `:1495-1517`): shown when the message carries one and
    /// is not deleted; not on the agent's own replies in a 1:1 chat (`CometChatMessageBubble.kt:611-622`).
    /// A tap jumps to the quoted message.
    func addReplyPreview(on cell: CometChatMessageBubble) {
        guard let value = cell.chatMessage, value.showsQuote, let quote = value.quoted else { return }
        if value.kind.category == "agentic" && !value.isGroupMessage { return }
        let view = MessageQuoteView()
        let onQuoteTap = context.interactions?.onQuoteTap
        view.configure(quote, own: value.quoteIsOwn(currentUserUID: context.currentUserID), theme: theme,
                       onTap: onQuoteTap.map { tap in { tap(quote.messageID) } })
        cell.set(replyView: view)
    }

    /// "N replies" (v5 `addThreadedRepliesView`, `:1520-1553`).
    func addThreadIndicator(on cell: CometChatMessageBubble) {
        guard let value = cell.chatMessage, value.showsThreadIndicator else { return }
        let view = MessageThreadIndicatorView()
        let onThreadTap = context.interactions?.onThreadTap
        view.configure(text: value.strings.replyCount ?? CometChatStrings.threadReplyCount(value.replyCount),
                       image: style.threadedMessageImage, style: resolvedStyle(for: value, alignment: cell.colourAlignment ?? cell.alignment),
                       onTap: onThreadTap.map { tap in
                           { [weak cell] in
                               guard let raw = cell?.message else { return }
                               tap(raw, value.kind)
                           }
                       })
        cell.set(viewReply: view)
    }

    /// The moderation warning (v5 `addModerationView`, `:1452-1462`).
    func addModerationView(on cell: CometChatMessageBubble) {
        guard !context.hideModerationStatus, let value = cell.chatMessage,
              MessageModerationView.bubbleWidth(for: value) != nil else {
            cell.set(bottomView: nil)
            return
        }
        cell.set(bottomView: MessageModerationView(theme: theme))
    }

    /// The AI reply's copy bar (v5 `addAIActionBarView`, `:1464-1474`; plan §2.3).
    func addAIActionBar(on cell: CometChatMessageBubble) {
        guard let value = cell.chatMessage, let text = AIAssistantReply.copyText(value) else { return }
        let button = UIButton(type: .system)
        button.setImage(CometChatAsset.copy.uiImage.withRenderingMode(.alwaysOriginal), for: .normal)
        button.accessibilityLabel = CometChatStrings.a11yCopy
        button.accessibilityIdentifier = "cometchat.message.ai.copy"
        button.addAction(UIAction { _ in UIPasteboard.general.string = text }, for: .touchUpInside)
        let wrap = UIView()
        button.translatesAutoresizingMaskIntoConstraints = false
        wrap.addSubview(button)
        NSLayoutConstraint.activate([
            button.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 4),
            button.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 4),
            button.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
            button.widthAnchor.constraint(equalToConstant: 24), button.heightAnchor.constraint(equalToConstant: 24),
            wrap.trailingAnchor.constraint(greaterThanOrEqualTo: button.trailingAnchor),
        ])
        cell.aiCopyView.subviews.forEach { $0.removeFromSuperview() }
        cell.aiCopyView.cometChatEmbed(wrap)
        cell.aiCopyView.isHidden = false
    }

    /// The reactions under the bubble — Kotlin's `bindFooterView` (`InternalContentRenderer.kt:1257-1273`):
    /// any reaction, a deleted message's too (L16).
    func addReactions(on cell: CometChatMessageBubble, message: ChatMessage) {
        // A reconfigured row keeps its cell without `prepareForReuse`: the last reaction removed
        // must take its chips with it (ENG-40948).
        guard message.showsReactions else { cell.set(footerView: nil); return }
        let view = MessageReactionsView()
        view.configure(message.reactions, theme: theme)
        if let interactions = context.interactions {
            let click = interactions.onReactionClick, longClick = interactions.onReactionLongClick
            let more = interactions.onAddMoreReactionsClick
            view.onReactionClick = click.map { tap in { emoji in tap(emoji, message) } }
            view.onReactionLongClick = longClick.map { press in { emoji in press(emoji, message) } }
            view.onMoreClick = more.map { tap in { tap(message) } }
        }
        view.accessibilityIdentifier = "cometchat.message.reactions"
        cell.set(footerView: view)
    }
}
