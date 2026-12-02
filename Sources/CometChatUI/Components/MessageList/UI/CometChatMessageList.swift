import SwiftUI
import CometChatCore

// The pure message list (C3). No SDK, no session: it takes a `MessageListState` whose rows the
// Core entries builder produced, and renders them. Composes `CometChatListScaffold` with the
// toolbar and search hidden — the navigation bar is the header's, in-list search is `Search`'s —
// and maps its state onto the scaffold's (CometChatUI.md §2).
//
// Built up branch by branch (plan §7): this is the skeleton — states 1–5, 25, 26, 29.

public struct CometChatMessageList: View {

    // Data
    let state: MessageListState
    /// The logged-in user's uid — what makes a row outgoing.
    let currentUserID: String?
    let isGroupConversation: Bool
    /// The chat's name, for the empty state's "Say hi to …".
    let chatName: String?
    /// A main-list agent chat without `loadLastAgentConversation` never pages back (ML `:1400-1402`).
    let olderPaginationSuppressed: Bool
    // Style and bubbles
    let style: CometChatMessageListStyle
    let bubbleFactories: [any BubbleFactory]
    // Visibility — Android's `hide*` names
    let hideAvatar: Bool
    let hideDateSeparator: Bool
    let hideStickyDate: Bool
    let hideNewMessagesSeparator: Bool
    let hideGroupActionMessages: Bool
    let hideLoadingState: Bool
    let hideEmptyState: Bool
    let hideErrorState: Bool
    // Formatting
    let timeFormat: String?
    let dateTimeFormatter: (any CometChatDateTimeFormatter)?
    // Slots
    let leadingView: MessageRowSlot?
    let headerView: MessageRowSlot?
    let replyView: MessageRowSlot?
    let contentView: MessageRowSlot?
    let statusInfoView: MessageRowSlot?
    let bottomView: MessageRowSlot?
    let footerView: MessageRowSlot?
    let threadView: MessageRowSlot?
    let loadingView: (() -> AnyView)?
    let emptyView: (() -> AnyView)?
    let errorView: ((@escaping () -> Void) -> AnyView)?
    let listHeaderView: (() -> AnyView)?
    let listFooterView: (() -> AnyView)?
    let newMessagesSeparatorView: (() -> AnyView)?
    // Callbacks
    let onLoadMore: ((PaginationDirection) -> Void)?
    let onRetry: (() -> Void)?
    /// Accepted and **inert**, as Compose's (`CometChatMessageList.kt:475`): it stops at
    /// `MessageListItem` (`MessageListItem.kt:194`) and never reaches the bubble, so receipts
    /// stay (android-bugs.md L5). `.cometChatMessageListHidden(.receipts)` is inert likewise.
    let hideReceipts: Bool
    /// Where the time is drawn — Android's `timeStampAlignment` (`CometChatMessageList.kt:504`).
    let timeStampAlignment: TimeStampAlignment
    // Reply, reactions and thread (states 18, 19, 20, 45) — Android's names
    let hideReactions: Bool
    let onThreadRepliesClick: ((ChatMessage) -> Void)?
    let onReactionClick: ((ChatMessage, String) -> Void)?
    let onReactionLongClick: ((ChatMessage, String) -> Void)?
    let onAddMoreReactionsClick: ((ChatMessage) -> Void)?
    /// The menu's add-reaction button, Kotlin's semantics: set, it replaces the emoji keyboard
    /// (`CometChatMessageList.kt:4475-4482`; android-bugs.md EK2).
    let onEmojiPickerClick: ((ChatMessage) -> Void)?
    /// Kotlin's `showEmojiKeyBoard(message)` (`:4362`), as a request: raised once the menu has gone
    /// when the add-reaction button was tapped and ``onEmojiPickerClick`` is not set.
    let onShowEmojiKeyboard: ((ChatMessage) -> Void)?
    let onMessagePreviewClick: ((QuotedMessage) -> Void)?
    /// A date pattern for separators older than yesterday (Android's `dateFormat`); Today and
    /// Yesterday stay words. With it or `dateTimeFormatter`, the separators' labels are resolved
    /// again here (CometChatCore.md §2).
    let dateFormat: String?
    /// Android's `enableMultipleAttachments` (`CometChatMessageList.kt:468`), default `true`: the
    /// image, video, file and audio bubbles draw their 1…N layouts and batch rows group (state 27). `false`
    /// switches them to Android's legacy single-attachment bubbles, defects included — never the
    /// SDK's attachment list (bubbles.md B3, android-bugs.md L22) — and stops the grouping.
    let enableMultipleAttachments: Bool
    /// Android's `hideModerationView` (`CometChatMessageList.kt:497`) — state 21.
    let hideModerationView: Bool
    // The option menu, long press and swipe to reply (plan D11, state 41) — Android's names
    let swipeToReplyEnabled: Bool
    let isAgentChat: Bool
    let isThreadView: Bool
    let groupScope: MessageContext.GroupScope
    let isGroupOwner: Bool
    let isPinMessageEnabled: Bool
    let isSaveMessageEnabled: Bool
    let isThreadSubscriptionEnabled: Bool
    let policy: MessageListPolicy
    let optionsPolicy: MessageOptionsPolicy
    let options: ((ChatMessage) -> [MessageOption]?)?
    let addOptions: ((ChatMessage) -> [MessageOption])?
    let hideReplyInThreadOption: Bool
    let hideThreadSubscriptionOption: Bool
    let hideReplyOption: Bool
    let hideCopyMessageOption: Bool
    let hideEditMessageOption: Bool
    let hideDeleteMessageOption: Bool
    let hideShareMessageOption: Bool
    let hideMessagePrivatelyOption: Bool
    let hideMessageInfoOption: Bool
    let hideMarkAsUnreadOption: Bool
    let hideTranslateMessageOption: Bool
    let hideMessageReactionOption: Bool
    let hideFlagOption: Bool
    let quickReactions: [String]
    let onMessageLongClick: ((ChatMessage) -> Void)?
    let onMessageOptionClick: ((ChatMessage, MessageOption) -> Void)?
    let onQuickReactionClick: ((ChatMessage, String) -> Void)?
    let onSwipeToReply: ((ChatMessage) -> Void)?
    // Paging UI (states 9, 10, 23, 24) — Android's names where Compose has a parameter
    let scrollToBottomOnNewMessage: Bool
    let newMessageIndicatorView: ((Int, @escaping () -> Void) -> AnyView)?
    let unreadCount: Int?
    let scrollToMessageId: MessageID?
    let highlightedMessageId: MessageID?
    let scrollToBottomTrigger: Int
    let onScrollToMessageHandled: ((MessageID) -> Void)?
    let onHighlightFinished: ((MessageID) -> Void)?
    let onLoadLatest: (() -> Void)?
    let onLatestMessageSeen: ((ChatMessage) -> Void)?
    // AI (states 32–34, 38; plan §2.3) — Compose's names; the three states are the store's
    let enableConversationStarter: Bool
    let enableSmartReplies: Bool
    let enableConversationSummary: Bool
    let conversationStarterStyle: CometChatAIConversationStarterStyle
    let conversationStarterView: ((ConversationStarterUIState, @escaping (String, Int) -> Void) -> AnyView)?
    let conversationSummaryStyle: CometChatAIConversationSummaryStyle
    let conversationSummaryView: ((ConversationSummaryUIState, @escaping () -> Void) -> AnyView)?
    let smartRepliesStyle: CometChatAISmartRepliesStyle
    let smartRepliesView: ((SmartRepliesUIState, @escaping (String, Int) -> Void, @escaping () -> Void) -> AnyView)?
    let onConversationStarterClick: ((String, Int) -> Void)?
    let onSmartReplyClick: ((String, Int) -> Void)?
    /// Accepted and **inert**, as Compose's (`CometChatMessageList.kt:496`, never read): the agent
    /// greeting's suggested messages always show (android-bugs.md L115).
    let hideAiAssistantSuggestedMessages: Bool
    let conversationStarterUIState: ConversationStarterUIState
    let smartRepliesUIState: SmartRepliesUIState
    let conversationSummaryUIState: ConversationSummaryUIState
    let agentGreeting: AgentGreeting?
    let onComposeMessage: ((String) -> Void)?
    let onClearConversationStarter: (() -> Void)?
    let onClearSmartReplies: (() -> Void)?
    let onDismissConversationSummary: (() -> Void)?
    /// Android's `messageAlignment` (`CometChatMessageList.kt:505`).
    let messageAlignment: MessageListAlignment
    /// Android's `onMessageClick` (`CometChatMessageList.kt:693`).
    let onMessageClick: ((ChatMessage) -> Void)?

    /// - Parameters:
    ///   - hideReactions: Drops the reactions footer — the factory's and the default; an
    ///     explicit `footerView` still shows (`CometChatMessageBubble.kt:597-601`).
    ///   - onThreadRepliesClick: The "N replies" row was tapped.
    ///   - onReactionClick: A reaction chip was tapped, with its emoji.
    ///   - onReactionLongClick: A reaction chip was long-pressed, with its emoji.
    ///   - onAddMoreReactionsClick: The reactions row's "+" / "+N" chip was tapped.
    ///   - onEmojiPickerClick: The menu's add-reaction button was tapped — raised while the menu is
    ///     still up, and it **replaces** the emoji keyboard (Kotlin, android-bugs.md EK2, EK24).
    ///   - onShowEmojiKeyboard: The menu's add-reaction button asked for the emoji keyboard (no
    ///     `onEmojiPickerClick`) — raised once the menu has gone, so a sheet can be presented.
    ///   - onMessagePreviewClick: A reply's quote was tapped — the connected list jumps to the
    ///     quoted message (Compose's internal `handleMessagePreviewClick`,
    ///     `CometChatMessageList.kt:1199-1220`).
    ///   - dateFormat: A pattern for date separators older than yesterday, and the sticky date
    ///     on such a day (Android's `dateFormat`). Today and Yesterday stay words; a
    ///     `dateTimeFormatter`'s answer wins over it (`MessageListHelpers.kt:600-615`).
    ///   - enableMultipleAttachments: The media and file bubbles' 1…N layouts and batch grouping;
    ///     `false` draws Android's legacy single-attachment bubbles (bubbles.md B3).
    ///   - hideModerationView: No warning under a disapproved message; a factory's bottom slot is
    ///     told the flag, and an explicit `bottomView` still shows (`CometChatMessageBubble.kt:525-543`).
    ///   - swipeToReplyEnabled: Swiping a row toward the trailing edge raises `onSwipeToReply`
    ///     (`CometChatMessageList.kt:455`). Never in an agent chat, and never on a row
    ///     `policy.swipeToReplyEligible` refuses (`SwipeToReplyModifier.kt:68-84`).
    ///   - isAgentChat: The chat is with an AI agent: no long press and no swipe on any row
    ///     (`MessageListItem.kt:424-425`, `CometChatMessageList.kt:804-805`).
    ///   - isThreadView: The list shows a thread's replies — no Reply in thread, no Mark unread.
    ///   - groupScope: The logged-in user's scope in the group; with `isGroupOwner`, what makes
    ///     Delete appear on others' messages (`MessageOptionsUtils.kt:247-253`).
    ///   - isPinMessageEnabled: The SDK's `isPinMessageEnabled()` — the connected list passes it.
    ///   - isSaveMessageEnabled: The SDK's `isSaveMessageEnabled()`.
    ///   - isThreadSubscriptionEnabled: `CometChatSession.isThreadSubscriptionEnabled()`.
    ///   - policy: The list's rules — here, swipe eligibility.
    ///   - optionsPolicy: The menu's rules (CometChatCore.md §6.1).
    ///   - options: **Replaces** the menu when it answers non-nil — unfiltered by the `hide…Option`
    ///     flags; `addOptions` is then not asked (VM `:876-885`).
    ///   - addOptions: Appended after the default options, unfiltered.
    ///   - hideReplyOption: Hides `reply` and `reply_to_message` (android-bugs.md L27).
    ///   - hideMessageReactionOption: Hides the `react` id and the menu's quick reactions.
    ///   - hideFlagOption: Hides Report.
    ///   - quickReactions: The menu's reactions bar; empty falls back to Compose's popup set
    ///     (`CometChatMessagePopupMenu.kt:90`, `:192`).
    ///   - onMessageLongClick: A long press opened the menu — raised with the list's current copy
    ///     of the message, after the menu is built; not for an unsent or deleted message
    ///     (`CometChatMessageList.kt:896-930`).
    ///   - onMessageOptionClick: An option was chosen — not "More" or "Back", and not an option
    ///     with its own `onClick`, which runs instead (`:2322-2327`).
    ///   - onQuickReactionClick: A reaction on the menu's bar was tapped (`:2330-2335`).
    ///   - onSwipeToReply: A row was swiped to reply — Compose hands it to the view model's
    ///     `onMessageReply` (`:1913`); the connected list does the same.
    ///   - scrollToBottomOnNewMessage: Compose's flag (`CometChatMessageList.kt:454`). Whatever
    ///     its value, a list at the bottom follows new messages: its fallback — within five rows
    ///     of the end — always holds there (`:1512-1520`; android-bugs.md L85).
    ///   - newMessageIndicatorView: Replaces the indicator; it gets the count and the tap that
    ///     scrolls down (Compose `(count, onClick)`, `:649`).
    ///   - unreadCount: The conversation's unread count; reaching 0 clears the indicator's count
    ///     (Compose's view-model `unreadCount`, `:1468-1472`). Nil: not tracked.
    ///   - scrollToMessageId: Scrolls this message to the top of the list once it is among the
    ///     rows, then reports it through `onScrollToMessageHandled` (the view model's
    ///     `scrollToMessageId`, `:1312-1334`).
    ///   - highlightedMessageId: Highlights this message's row at full strength, then fades it
    ///     over two seconds and reports it through `onHighlightFinished` (`:1336-1357`).
    ///   - scrollToBottomTrigger: Changing it scrolls to the newest row — the view model's
    ///     `scrollToBottomEvent` (`:1583-1592`).
    ///   - onScrollToMessageHandled: The list scrolled to `scrollToMessageId`; clear it.
    ///   - onHighlightFinished: The highlight faded; clear `highlightedMessageId`.
    ///   - onLoadLatest: The indicator was tapped while newer messages are unfetched: reload the
    ///     newest page; the list scrolls down when it lands (`:2133-2139`). Without it the list
    ///     scrolls to the newest row it has.
    ///   - onLatestMessageSeen: The rows changed while the list was at the bottom: the newest
    ///     message is on screen — reset the unread count and mark it read (`:1451-1455`).
    ///   - enableConversationStarter: Draws the conversation starter in the empty state, over the
    ///     empty view — even with `hideEmptyState` — while `conversationStarterUIState` is not idle
    ///     (`CometChatMessageList.kt:1683-1728`). State 32.
    ///   - enableSmartReplies: Draws smart replies over the bottom of the rows while
    ///     `smartRepliesUIState` is not idle (`:2071-2118`). State 33.
    ///   - enableConversationSummary: Draws the summary over the top of the rows while
    ///     `conversationSummaryUIState` is not idle (`:2041-2069`). State 34.
    ///   - conversationStarterView: Replaces the starter panel; it gets the state and the tap.
    ///   - conversationSummaryView: Replaces the summary panel; it gets the state and the dismiss.
    ///   - smartRepliesView: Replaces the smart-replies panel; it gets the state, the tap and the close.
    ///   - onConversationStarterClick: A starter was tapped — raised **instead of**
    ///     `onComposeMessage`; the starters are cleared either way (`:1690-1705`).
    ///   - onSmartReplyClick: A smart reply was tapped — raised instead of `onComposeMessage`;
    ///     the replies are cleared either way (`:2078-2093`).
    ///   - hideAiAssistantSuggestedMessages: Inert, as Compose's (android-bugs.md L115).
    ///   - conversationStarterUIState: The store's starters (`vm.conversationStarterUIState`).
    ///   - smartRepliesUIState: The store's smart replies (`vm.smartRepliesUIState`).
    ///   - conversationSummaryUIState: The store's summary (`vm.conversationSummaryUIState`).
    ///   - agentGreeting: The agent's greeting, introduction and suggested messages, from its
    ///     metadata — drawn in an empty agent chat (`isAgentChat`, state 38).
    ///   - onComposeMessage: The seam into the composer: a starter or smart reply with no
    ///     integrator callback, or an agent suggestion, hands its text here — the connected list
    ///     emits `CometChatUIEvent.composeMessage(id:text:)` for the chat's receiver
    ///     (`:1594-1597`, `:1695-1701`).
    ///   - onClearConversationStarter: Clear the starters — the view model's `clearConversationStarter()`.
    ///   - onClearSmartReplies: Clear the replies, after a tap or the ✕ — `clearSmartReplies()`.
    ///   - onDismissConversationSummary: The summary's ✕ — `dismissConversationSummary()`.
    ///   - messageAlignment: `.leftAligned` draws every row but an action or call on the leading
    ///     side, as incoming (`MessageListItem.kt:246-262`); an integrator's row slots are still told
    ///     the sender's alignment (`:386-406`; android-bugs.md L196).
    ///   - onMessageClick: A row was tapped — any row, the bubble's own buttons excepted
    ///     (`MessageListItem.kt:343-346`). Nil: the row takes no tap.
    public init(
        state: MessageListState,
        currentUserID: String? = nil,
        isGroupConversation: Bool = false,
        chatName: String? = nil,
        olderPaginationSuppressed: Bool = false,
        style: CometChatMessageListStyle = .init(),
        bubbleFactories: [any BubbleFactory] = [],
        hideAvatar: Bool = false,
        hideDateSeparator: Bool = false,
        hideStickyDate: Bool = false,
        hideNewMessagesSeparator: Bool = false,
        hideGroupActionMessages: Bool = false,
        hideLoadingState: Bool = false,
        hideEmptyState: Bool = false,
        hideErrorState: Bool = false,
        timeFormat: String? = nil,
        dateTimeFormatter: (any CometChatDateTimeFormatter)? = nil,
        leadingView: MessageRowSlot? = nil,
        headerView: MessageRowSlot? = nil,
        replyView: MessageRowSlot? = nil,
        contentView: MessageRowSlot? = nil,
        statusInfoView: MessageRowSlot? = nil,
        bottomView: MessageRowSlot? = nil,
        footerView: MessageRowSlot? = nil,
        threadView: MessageRowSlot? = nil,
        loadingView: (() -> AnyView)? = nil,
        emptyView: (() -> AnyView)? = nil,
        errorView: ((@escaping () -> Void) -> AnyView)? = nil,
        listHeaderView: (() -> AnyView)? = nil,
        listFooterView: (() -> AnyView)? = nil,
        newMessagesSeparatorView: (() -> AnyView)? = nil,
        onLoadMore: ((PaginationDirection) -> Void)? = nil,
        onRetry: (() -> Void)? = nil,
        hideReceipts: Bool = false,
        timeStampAlignment: TimeStampAlignment = .bottom,
        hideReactions: Bool = false,
        onThreadRepliesClick: ((ChatMessage) -> Void)? = nil,
        onReactionClick: ((ChatMessage, String) -> Void)? = nil,
        onReactionLongClick: ((ChatMessage, String) -> Void)? = nil,
        onAddMoreReactionsClick: ((ChatMessage) -> Void)? = nil,
        onEmojiPickerClick: ((ChatMessage) -> Void)? = nil,
        onShowEmojiKeyboard: ((ChatMessage) -> Void)? = nil,
        onMessagePreviewClick: ((QuotedMessage) -> Void)? = nil,
        dateFormat: String? = nil,
        enableMultipleAttachments: Bool = true,
        hideModerationView: Bool = false,
        swipeToReplyEnabled: Bool = true,
        isAgentChat: Bool = false,
        isThreadView: Bool = false,
        groupScope: MessageContext.GroupScope = .participant,
        isGroupOwner: Bool = false,
        isPinMessageEnabled: Bool = false,
        isSaveMessageEnabled: Bool = false,
        isThreadSubscriptionEnabled: Bool = true,
        policy: MessageListPolicy = .default,
        optionsPolicy: MessageOptionsPolicy = .default,
        options: ((ChatMessage) -> [MessageOption]?)? = nil,
        addOptions: ((ChatMessage) -> [MessageOption])? = nil,
        hideReplyInThreadOption: Bool = false,
        hideThreadSubscriptionOption: Bool = false,
        hideReplyOption: Bool = false,
        hideCopyMessageOption: Bool = false,
        hideEditMessageOption: Bool = false,
        hideDeleteMessageOption: Bool = false,
        hideShareMessageOption: Bool = false,
        hideMessagePrivatelyOption: Bool = false,
        hideMessageInfoOption: Bool = false,
        hideMarkAsUnreadOption: Bool = false,
        hideTranslateMessageOption: Bool = false,
        hideMessageReactionOption: Bool = false,
        hideFlagOption: Bool = false,
        quickReactions: [String] = CometChatMessageList.defaultQuickReactions,
        onMessageLongClick: ((ChatMessage) -> Void)? = nil,
        onMessageOptionClick: ((ChatMessage, MessageOption) -> Void)? = nil,
        onQuickReactionClick: ((ChatMessage, String) -> Void)? = nil,
        onSwipeToReply: ((ChatMessage) -> Void)? = nil,
        scrollToBottomOnNewMessage: Bool = true,
        newMessageIndicatorView: ((Int, @escaping () -> Void) -> AnyView)? = nil,
        unreadCount: Int? = nil,
        scrollToMessageId: MessageID? = nil,
        highlightedMessageId: MessageID? = nil,
        scrollToBottomTrigger: Int = 0,
        onScrollToMessageHandled: ((MessageID) -> Void)? = nil,
        onHighlightFinished: ((MessageID) -> Void)? = nil,
        onLoadLatest: (() -> Void)? = nil,
        onLatestMessageSeen: ((ChatMessage) -> Void)? = nil,
        enableConversationStarter: Bool = false,
        enableSmartReplies: Bool = false,
        enableConversationSummary: Bool = false,
        conversationStarterStyle: CometChatAIConversationStarterStyle = .init(),
        conversationStarterView: ((ConversationStarterUIState, @escaping (String, Int) -> Void) -> AnyView)? = nil,
        conversationSummaryStyle: CometChatAIConversationSummaryStyle = .init(),
        conversationSummaryView: ((ConversationSummaryUIState, @escaping () -> Void) -> AnyView)? = nil,
        smartRepliesStyle: CometChatAISmartRepliesStyle = .init(),
        smartRepliesView: ((SmartRepliesUIState, @escaping (String, Int) -> Void, @escaping () -> Void) -> AnyView)? = nil,
        onConversationStarterClick: ((String, Int) -> Void)? = nil,
        onSmartReplyClick: ((String, Int) -> Void)? = nil,
        hideAiAssistantSuggestedMessages: Bool = false,
        conversationStarterUIState: ConversationStarterUIState = .idle,
        smartRepliesUIState: SmartRepliesUIState = .idle,
        conversationSummaryUIState: ConversationSummaryUIState = .idle,
        agentGreeting: AgentGreeting? = nil,
        onComposeMessage: ((String) -> Void)? = nil,
        onClearConversationStarter: (() -> Void)? = nil,
        onClearSmartReplies: (() -> Void)? = nil,
        onDismissConversationSummary: (() -> Void)? = nil,
        messageAlignment: MessageListAlignment = .standard,
        onMessageClick: ((ChatMessage) -> Void)? = nil
    ) {
        self.state = state; self.currentUserID = currentUserID
        self.isGroupConversation = isGroupConversation; self.chatName = chatName
        self.olderPaginationSuppressed = olderPaginationSuppressed
        self.style = style; self.bubbleFactories = bubbleFactories
        self.hideAvatar = hideAvatar; self.hideDateSeparator = hideDateSeparator
        self.hideStickyDate = hideStickyDate; self.hideNewMessagesSeparator = hideNewMessagesSeparator
        self.hideGroupActionMessages = hideGroupActionMessages
        self.hideLoadingState = hideLoadingState; self.hideEmptyState = hideEmptyState
        self.hideErrorState = hideErrorState
        self.timeFormat = timeFormat; self.dateTimeFormatter = dateTimeFormatter
        self.leadingView = leadingView; self.headerView = headerView; self.replyView = replyView
        self.contentView = contentView; self.statusInfoView = statusInfoView
        self.bottomView = bottomView; self.footerView = footerView; self.threadView = threadView
        self.loadingView = loadingView; self.emptyView = emptyView; self.errorView = errorView
        self.listHeaderView = listHeaderView; self.listFooterView = listFooterView
        self.newMessagesSeparatorView = newMessagesSeparatorView
        self.onLoadMore = onLoadMore; self.onRetry = onRetry
        self.hideReceipts = hideReceipts; self.timeStampAlignment = timeStampAlignment
        self.hideReactions = hideReactions
        self.onThreadRepliesClick = onThreadRepliesClick
        self.onReactionClick = onReactionClick; self.onReactionLongClick = onReactionLongClick
        self.onAddMoreReactionsClick = onAddMoreReactionsClick
        self.onEmojiPickerClick = onEmojiPickerClick
        self.onShowEmojiKeyboard = onShowEmojiKeyboard
        self.onMessagePreviewClick = onMessagePreviewClick
        self.dateFormat = dateFormat
        self.enableMultipleAttachments = enableMultipleAttachments
        self.hideModerationView = hideModerationView
        self.swipeToReplyEnabled = swipeToReplyEnabled; self.isAgentChat = isAgentChat
        self.isThreadView = isThreadView; self.groupScope = groupScope; self.isGroupOwner = isGroupOwner
        self.isPinMessageEnabled = isPinMessageEnabled; self.isSaveMessageEnabled = isSaveMessageEnabled
        self.isThreadSubscriptionEnabled = isThreadSubscriptionEnabled
        self.policy = policy; self.optionsPolicy = optionsPolicy
        self.options = options; self.addOptions = addOptions
        self.hideReplyInThreadOption = hideReplyInThreadOption
        self.hideThreadSubscriptionOption = hideThreadSubscriptionOption
        self.hideReplyOption = hideReplyOption; self.hideCopyMessageOption = hideCopyMessageOption
        self.hideEditMessageOption = hideEditMessageOption; self.hideDeleteMessageOption = hideDeleteMessageOption
        self.hideShareMessageOption = hideShareMessageOption
        self.hideMessagePrivatelyOption = hideMessagePrivatelyOption
        self.hideMessageInfoOption = hideMessageInfoOption; self.hideMarkAsUnreadOption = hideMarkAsUnreadOption
        self.hideTranslateMessageOption = hideTranslateMessageOption
        self.hideMessageReactionOption = hideMessageReactionOption; self.hideFlagOption = hideFlagOption
        self.quickReactions = quickReactions
        self.onMessageLongClick = onMessageLongClick; self.onMessageOptionClick = onMessageOptionClick
        self.onQuickReactionClick = onQuickReactionClick; self.onSwipeToReply = onSwipeToReply
        self.scrollToBottomOnNewMessage = scrollToBottomOnNewMessage
        self.newMessageIndicatorView = newMessageIndicatorView
        self.unreadCount = unreadCount
        self.scrollToMessageId = scrollToMessageId
        self.highlightedMessageId = highlightedMessageId
        self.scrollToBottomTrigger = scrollToBottomTrigger
        self.onScrollToMessageHandled = onScrollToMessageHandled
        self.onHighlightFinished = onHighlightFinished
        self.onLoadLatest = onLoadLatest
        self.onLatestMessageSeen = onLatestMessageSeen
        self.enableConversationStarter = enableConversationStarter
        self.enableSmartReplies = enableSmartReplies
        self.enableConversationSummary = enableConversationSummary
        self.conversationStarterStyle = conversationStarterStyle
        self.conversationStarterView = conversationStarterView
        self.conversationSummaryStyle = conversationSummaryStyle
        self.conversationSummaryView = conversationSummaryView
        self.smartRepliesStyle = smartRepliesStyle
        self.smartRepliesView = smartRepliesView
        self.onConversationStarterClick = onConversationStarterClick
        self.onSmartReplyClick = onSmartReplyClick
        self.hideAiAssistantSuggestedMessages = hideAiAssistantSuggestedMessages
        self.conversationStarterUIState = conversationStarterUIState
        self.smartRepliesUIState = smartRepliesUIState
        self.conversationSummaryUIState = conversationSummaryUIState
        self.agentGreeting = agentGreeting
        self.onComposeMessage = onComposeMessage
        self.onClearConversationStarter = onClearConversationStarter
        self.onClearSmartReplies = onClearSmartReplies
        self.onDismissConversationSummary = onDismissConversationSummary
        self.messageAlignment = messageAlignment
        self.onMessageClick = onMessageClick
    }

    @Environment(\.cometChatTheme) var theme
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.cometChatRenderPath) var renderPath
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    @Environment(\.cometChatHiddenMessageListElements) var hiddenElements
    /// The open option menu (`CometChatMessageList+Menu.swift`).
    @State var menu: MessageMenuRequest?
    /// The row the open menu has lifted (``MessageMenuSource``).
    @State var menuSource = MessageMenuSource()
    /// What to do once the menu's cover has gone — the emoji keyboard asked for by its add-reaction
    /// button (Kotlin's step 2, raised after step 3 on iOS: one modal at a time; EK-N3).
    @State var menuFollowUp = MessageMenuFollowUp()

    // Initialiser flags union with the environment: a subtree may hide more, never reveal less.
    var isAvatarHidden: Bool { hideAvatar || hiddenElements.contains(.avatar) }
    var isDateSeparatorHidden: Bool { hideDateSeparator || hiddenElements.contains(.dateSeparator) }
    var isStickyDateHidden: Bool { hideStickyDate || hiddenElements.contains(.stickyDate) }
    var isUnreadSeparatorHidden: Bool { hideNewMessagesSeparator || hiddenElements.contains(.unreadSeparator) }
    var areGroupActionsHidden: Bool { hideGroupActionMessages || hiddenElements.contains(.groupActionMessages) }
    var isLoadingStateHidden: Bool { hideLoadingState || hiddenElements.contains(.loadingState) }
    var isEmptyStateHidden: Bool { hideEmptyState || hiddenElements.contains(.emptyState) }
    var isErrorStateHidden: Bool { hideErrorState || hiddenElements.contains(.errorState) }
    var areReactionsHidden: Bool { hideReactions || hiddenElements.contains(.reactions) }
    /// Compose has no flag for it; `MessageListElement.newMessageIndicator` hides it.
    var isNewMessageIndicatorHidden: Bool { hiddenElements.contains(.newMessageIndicator) }

    // An explicit initialiser argument wins over a modifier.
    @Environment(\.cometChatMessageLeadingView) private var envLeadingView
    @Environment(\.cometChatMessageHeaderView) private var envHeaderView
    @Environment(\.cometChatMessageReplyView) private var envReplyView
    @Environment(\.cometChatMessageContentView) private var envContentView
    @Environment(\.cometChatMessageStatusInfoView) private var envStatusInfoView
    @Environment(\.cometChatMessageBottomView) private var envBottomView
    @Environment(\.cometChatMessageFooterView) private var envFooterView
    @Environment(\.cometChatMessageThreadView) private var envThreadView
    @Environment(\.cometChatMessageListLoadingView) private var envLoadingView
    @Environment(\.cometChatMessageListEmptyView) var envEmptyView
    @Environment(\.cometChatMessageListErrorView) private var envErrorView
    @Environment(\.cometChatMessageListHeaderView) private var envListHeaderView
    @Environment(\.cometChatMessageListFooterView) private var envListFooterView
    @Environment(\.cometChatNewMessagesSeparatorView) private var envNewMessagesSeparatorView
    @Environment(\.cometChatNewMessageIndicatorView) private var envNewMessageIndicatorView
    @Environment(\.cometChatMessageListStorySeed) private var storySeed

    var rowSlots: MessageRowSlots {
        let told = senderAlignedSlot
        return MessageRowSlots(leading: told(leadingView ?? envLeadingView), header: told(headerView ?? envHeaderView),
                               reply: told(replyView ?? envReplyView), content: told(contentView ?? envContentView),
                               statusInfo: told(statusInfoView ?? envStatusInfoView),
                               bottom: told(bottomView ?? envBottomView),
                               footer: told(footerView ?? envFooterView), thread: told(threadView ?? envThreadView))
    }

    /// The sender's alignment of `message` — incoming, outgoing or centred (`getMessageAlignment`).
    func senderAlignment(_ message: ChatMessage) -> MessageAlignment {
        MessageAlignment.of(category: message.kind.category, senderUID: message.sender.id, currentUserUID: currentUserID)
    }

    /// The side the row is drawn on — the sender's, or the leading side for `.leftAligned`.
    func rowAlignment(_ message: ChatMessage) -> MessageAlignment {
        messageAlignment.rowAlignment(senderAlignment(message))
    }

    /// Compose hands an integrator's slot the sender's alignment, not the row's
    /// (`MessageListItem.kt:386-406`; android-bugs.md L196): with `.leftAligned` a slot is told
    /// `.outgoing` for a message drawn on the leading side. `.standard` changes nothing.
    var senderAlignedSlot: (MessageRowSlot?) -> MessageRowSlot? {
        guard messageAlignment != .standard else { return { $0 } }
        let list = self
        return { slot in
            guard let slot else { return nil }
            let told: MessageRowSlot = { message, _ in slot(message, list.senderAlignment(message)) }
            return told
        }
    }
    /// What every row needs for its reply, footer and thread regions.
    var rowSocial: MessageRowSocial {
        MessageRowSocial(currentUserID: currentUserID, reactionsHidden: areReactionsHidden,
                         onThreadRepliesClick: onThreadRepliesClick, onReactionClick: onReactionClick,
                         onReactionLongClick: onReactionLongClick, onAddMoreReactionsClick: onAddMoreReactionsClick,
                         onMessagePreviewClick: onMessagePreviewClick, isAgentChat: isAgentChat)
    }
    var resolvedListHeaderView: (() -> AnyView)? { listHeaderView ?? envListHeaderView }
    var resolvedListFooterView: (() -> AnyView)? { listFooterView ?? envListFooterView }
    var resolvedNewMessagesSeparatorView: (() -> AnyView)? { newMessagesSeparatorView ?? envNewMessagesSeparatorView }

    /// What the scroll body's paging UI takes (MessageListPaging.swift).
    func paging(_ entries: [MessageListEntry]) -> MessageListPaging {
        MessageListPaging(
            hidesIndicator: isNewMessageIndicatorHidden,
            indicatorView: newMessageIndicatorView ?? envNewMessageIndicatorView,
            scrollToBottomOnNewMessage: scrollToBottomOnNewMessage, unreadCount: unreadCount,
            scrollToMessageId: scrollToMessageId, highlightedMessageId: highlightedMessageId,
            scrollToBottomTrigger: scrollToBottomTrigger, onScrollToMessageHandled: onScrollToMessageHandled,
            onHighlightFinished: onHighlightFinished, onLoadLatest: onLoadLatest,
            onLatestMessageSeen: onLatestMessageSeen, currentUserID: currentUserID,
            allMessages: entries.compactMap(\.message), seed: storySeed)
    }

    var resolved: ResolvedMessageListStyle {
        ResolvedMessageListStyle(style, theme: theme, colorScheme: colorScheme, renderPath: renderPath,
                                 reduceTransparency: reduceTransparency)
    }

    var factoryMap: BubbleFactoryMap { BubbleFactoryMap(custom: bubbleFactories) }

    public var body: some View {
        let s = resolved
        VStack(spacing: 0) {
            if let header = resolvedListHeaderView { header() }
            CometChatListScaffold(
                title: "", state: scaffoldState, style: s.scaffold,
                hideToolbar: true, hideSearchBox: true,
                hideLoadingState: scaffoldHidesLoading, hideEmptyState: scaffoldHidesEmpty,
                hideErrorState: isErrorStateHidden,
                loadingView: loadingView ?? envLoadingView ?? { AnyView(MessageListShimmer(surface: s.scaffold.shimmer.surface)) },
                emptyView: resolvedEmptyView,
                errorView: errorView ?? envErrorView
            ) { _ in
                // ONE branch for populated and paginating: moving between `switch` branches
                // destroys the subtree, and with it the scroll offset (CometChatUI.md §2.1).
                if let render = listRenderState {
                    list(render.entries, hasOlder: render.hasOlder, hasNewer: render.hasNewer,
                         paginating: render.paginating, s)
                }
            }
            if let footer = resolvedListFooterView { footer() }
        }
        // The style's background on every path, as the UIKit list and v5 paint it: on glass the
        // header and composer float above and sample it (plan D7, reversed 2026-11-25, ENG-58001).
        .background(s.backgroundColor)
        .modifier(menuPresenter(s))
    }

    /// Non-nil whenever there are rows — `.populated` and `.paginating` share one identity.
    var listRenderState: (entries: [MessageListEntry], hasOlder: Bool, hasNewer: Bool, paginating: PaginationDirection?)? {
        switch state {
        case .populated(let e, let older, let newer): (e, older, newer, nil)
        case .paginating(let e, let direction): (e, direction == .older, direction == .newer, direction)
        case .loading, .empty, .error: nil
        }
    }

    /// The component supplies the copy; the scaffold owns the layout. Android's defaults:
    /// "No Messages Yet" over "Say hi to …" or "Start a conversation" — Core's
    /// `MessageListEmptyCopy` (`MessageListHelpers.kt:167-179`); "Something went wrong." over
    /// "Please try again later." (`:302-305`).
    var scaffoldState: ListScaffoldState {
        switch state {
        case .loading: .loading
        case .empty:
            .empty(.init(icon: "bubble.left.and.bubble.right", title: emptyCopy.title, subtitle: emptyCopy.subtitle))
        case .error: .error(message: CometChatStrings.somethingWentWrong, retry: onRetry)
        case .populated, .paginating: .content
        }
    }

    /// The time on a status line: `dateTimeFormatter.time` → `timeFormat` → the device's 12- or
    /// 24-hour setting (Android `CometChatMessageList.kt:842-857`, `CometChatDate.kt:388`).
    func timeText(for message: ChatMessage) -> String {
        if let custom = dateTimeFormatter?.time(message.sentAt) { return custom }
        guard let timeFormat else { return Self.deviceTimeText(message.sentAt) }
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = timeFormat
        return formatter.string(from: message.sentAt)
    }

    /// The device's 12- or 24-hour time — Android's `defaultTimePattern()` (`CometChatDate.kt:388`).
    static func deviceTimeText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = DateFormatter.dateFormat(fromTemplate: "jmm", options: 0, locale: .current) ?? "h:mm a"
        return formatter.string(from: date)
    }
}

// MARK: - Previews

#Preview("Message list — populated") {
    CometChatMessageList(state: .populated(ChatMessage.sampleEntries, hasOlder: true, hasNewer: false),
                         currentUserID: ChatMessage.sampleMe.id, chatName: "Alice Nguyen")
}

#Preview("Message list — states") {
    VStack(spacing: 12) {
        CometChatMessageList(state: .loading).frame(height: 200)
        CometChatMessageList(state: .empty, chatName: "Alice Nguyen").frame(height: 200)
        CometChatMessageList(state: .error(MessageListError(source: .olderPage, error: .unknown)),
                             onRetry: {}).frame(height: 200)
    }
}
