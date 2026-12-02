import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif
import CometChatCore

/// **One message bubble, connected** — Compose's `CometChatMessageBubble`
/// (`shared/messagebubble/ui/CometChatMessageBubble.kt:239` at fd4ae7b16), taking the SDK's
/// `BaseMessage`. The message is mapped exactly as the message list maps its rows — through Core's
/// mapper with the effective text formatters — and drawn by the pure `CometChatUI.CometChatMessageBubble`,
/// so a bubble outside the list cannot differ from one inside it (batch plan §2.1).
///
/// ```swift
/// CometChatMessageBubble(message: message, alignment: .outgoing, hideThreadView: true, showAvatar: false)
/// ```
///
/// Every parameter of the pure bubble is forwarded unchanged; `textFormatters` is the list's:
/// `nil` means one mentions formatter, as the list's default. `imageSource` loads the avatar and
/// media, as every connected component's: the Kit's shared cached loader by default.
public struct CometChatMessageBubble: View {
    let message: BaseMessage
    let alignment: MessageAlignment
    let factory: (any BubbleFactory)?
    let style: CometChatMessageListStyle
    let hideReceipts: Bool
    let hideReactions: Bool
    let hideModerationView: Bool
    let hideThreadView: Bool
    let showAvatar: Bool
    let showSenderName: Bool
    let maxBubbleWidth: CGFloat?
    let timeText: ((ChatMessage) -> String)?
    let layoutAlignment: MessageAlignment?
    let hideReplyView: Bool
    let headerView: MessageRowSlot?
    let textFormatters: [any CometChatTextFormatter]?
    let imageSource: any ImageSource
    /// The logged-in user's uid — tests replace it.
    var loggedInUserUID: () -> String? = { CometChat.getLoggedInUser()?.uid }

    public init(
        message: BaseMessage,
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
        headerView: MessageRowSlot? = nil,
        textFormatters: [any CometChatTextFormatter]? = nil,
        imageSource: any ImageSource = CometChatSharedImageSource()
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
        self.textFormatters = textFormatters
        self.imageSource = imageSource
    }

    public var body: some View {
        let uid = loggedInUserUID()
        pure(uid).environment(\.cometChatLoggedInUserID, uid).cometChatImageSource(imageSource)
    }

    /// The pure bubble over the mapped message, every parameter forwarded.
    func pure(_ uid: String?) -> CometChatUI.CometChatMessageBubble {
        CometChatUI.CometChatMessageBubble(
            message: chatMessage(currentUserUID: uid), alignment: alignment, factory: factory, style: style,
            hideReceipts: hideReceipts, hideReactions: hideReactions, hideModerationView: hideModerationView,
            hideThreadView: hideThreadView, showAvatar: showAvatar, showSenderName: showSenderName,
            maxBubbleWidth: maxBubbleWidth, timeText: timeText,
            layoutAlignment: layoutAlignment, hideReplyView: hideReplyView, headerView: headerView)
    }

    /// The SDK message as the list's rows are mapped.
    func chatMessage(currentUserUID: String?) -> ChatMessage {
        let (formatters, mentionAllID) = Self.effectiveFormatters(textFormatters)
        return MessageMapper.bubbleMessage(message, currentUserUID: currentUserUID, formatters: formatters,
                                           mentionAllID: mentionAllID)
    }

    /// The connected list's rule (`CometChatMessageList.applyFormatters`, ML `:830-840`): the given
    /// formatters, with the mention-all id of their mentions formatter; else one mentions formatter.
    static func effectiveFormatters(_ given: [any CometChatTextFormatter]?)
        -> (formatters: [any CometChatTextFormatter], mentionAllID: String?) {
        if let given {
            let mentions = given.lazy.compactMap { $0 as? CometChatMentionsFormatter }.first
            return (given, mentions.map { $0.disableMentionAll ? nil : $0.mentionAllId } ?? "all")
        }
        let mentions = CometChatMentionsFormatter()
        return ([mentions], mentions.mentionAllId)
    }
}
