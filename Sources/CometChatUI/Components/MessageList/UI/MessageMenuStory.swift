import SwiftUI
import CometChatCore

/// The storybook's frame for the option menu (states 41–42): a conversation, and the menu open on
/// one of its messages, folded or with "More" expanded — drawn in place rather than presented, so a snapshot sees
/// it. The pressed row sits 42 % down the screen; the menu places itself around it by v5's rules,
/// exactly as when presented (`MessagePopupLayout`). The menu is drawn at rest: `presented` and every
/// stagger state keep their final defaults, so a baseline never catches a frame of the entrance.
package struct MessageMenuStory: View {
    let messages: [ChatMessage]
    let pressed: ChatMessage
    let currentUserID: String
    let context: MessageContext
    /// The card with "More" already expanded.
    let expanded: Bool
    /// The options to draw in place of the policy's own — the Kit's strings follow the process's
    /// language, so a picture in another language is handed its translated options.
    let options: [MessageOption]?
    /// The card's "More" row, for the same reason.
    let moreOption: MessageOption?
    /// The list's and the lifted row's times and day labels, for the same reason.
    let dateTimeFormatter: (any CometChatDateTimeFormatter)?

    package init(messages: [ChatMessage], pressed: ChatMessage, currentUserID: String,
                 context: MessageContext, expanded: Bool = false, options: [MessageOption]? = nil,
                 moreOption: MessageOption? = nil,
                 dateTimeFormatter: (any CometChatDateTimeFormatter)? = nil) {
        self.messages = messages; self.pressed = pressed; self.currentUserID = currentUserID
        self.context = context; self.expanded = expanded
        self.options = options; self.moreOption = moreOption; self.dateTimeFormatter = dateTimeFormatter
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var rowHeight: CGFloat = 0

    package var body: some View {
        let s = ResolvedMessageListStyle(.init(), theme: theme, colorScheme: colorScheme, renderPath: renderPath)
        let alignment = MessageAlignment.of(category: pressed.kind.category, senderUID: pressed.sender.id,
                                            currentUserUID: currentUserID)
        let options = options ?? MessageOptionsPolicy.default.resolve(
            pressed, context: context,
            destructiveColor: ResolvedMessagePopupMenuStyle(theme: theme, colorScheme: colorScheme).destructiveColor)
        let reactions = MessageOptionsPolicy.showsQuickReactions(for: pressed, hideMessageReactionOption: false)
            ? CometChatMessageList.defaultQuickReactions : nil
        GeometryReader { proxy in
            let row = CGRect(x: 0, y: (proxy.size.height * 0.42).rounded(), width: proxy.size.width, height: rowHeight)
            // The column's edge on the message's side — the screen's, so mirrored in right-to-left, as the
            // frames a real press reports are; its width does not move the menu.
            let onRight = (alignment == .outgoing) != (layoutDirection == .rightToLeft)
            let edge = onRight ? row.maxX - MessageRowMetrics.rowHorizontal - 1
                               : row.minX + MessageRowMetrics.rowHorizontal
            let column = CGRect(x: edge, y: row.minY + MessageRowMetrics.rowVertical, width: 1,
                                height: max(rowHeight - 2 * MessageRowMetrics.rowVertical, 0))
            ZStack(alignment: .topLeading) {
                CometChatMessageList(state: .populated(ChatMessage.sampleRows(messages), hasOlder: false, hasNewer: false),
                                     currentUserID: currentUserID, isGroupConversation: context.isGroup,
                                     dateTimeFormatter: dateTimeFormatter)
                preview(s, alignment: alignment, width: proxy.size.width)
                    .fixedSize(horizontal: false, vertical: true)
                    .hidden()
                    .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { rowHeight = $0 }
                if rowHeight > 0 {
                    MessagePopupMenu(options: options, quickReactions: reactions,
                                     anchor: MessagePressAnchor(column: column, row: row),
                                     trailing: alignment == .outgoing,
                                     preview: AnyView(preview(s, alignment: alignment, width: proxy.size.width)),
                                     initiallyExpanded: expanded, moreOption: moreOption, onOption: { _ in }, onReaction: { _ in }, onDismiss: {})
                }
            }
        }
    }

    private func preview(_ s: ResolvedMessageListStyle, alignment: MessageAlignment, width: CGFloat) -> some View {
        let map = BubbleFactoryMap(custom: [])
        // As the list's preview: the avatar's place kept, the avatar not drawn.
        var slots = MessageRowSlots()
        slots.leading = { _, _ in
            AnyView(Color.clear.frame(width: MessageRowMetrics.avatarSize, height: MessageRowMetrics.avatarSize))
        }
        return MessageRow(message: pressed, alignment: alignment, factory: map.factory(for: pressed), style: s,
                          slots: slots,
                          showAvatar: alignment == .incoming && context.isGroup,
                          showSenderName: alignment != .outgoing && context.isGroup,
                          maxBubbleWidth: width / 1.2,
                          timeText: { [dateTimeFormatter] in
                              dateTimeFormatter?.time($0.sentAt) ?? CometChatMessageList.deviceTimeText($0.sentAt)
                          })
            .environment(\.cometChatLoggedInUserID, currentUserID)
            .frame(width: width)
    }
}
