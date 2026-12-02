import SwiftUI
import QuickLook
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif
import CometChatCore

/// **The connected message list** — Compose's `CometChatMessageList` (ML,
/// `chatuikit-compose/…/messagelist/ui/CometChatMessageList.kt` at ff3d94b42), the component an
/// integrator uses (CometChatSwiftUI.md, plan C4).
///
/// Owns a ``MessageListStore`` (or is given one) and renders the pure
/// `CometChatUI.CometChatMessageList` with its values. **All appearance lives in the pure layer**;
/// this layer adds the data, the SDK types and Compose's wiring over the store — the target and
/// its thread, the fetch it starts with, the jump, what each menu option does, the reactions' and
/// the bubbles' defaults, the confirmations and the toasts.
///
/// ```swift
/// CometChatMessageList(user: user)
/// CometChatMessageList(group: group, parentMessage: parent)
/// ```
///
/// ## The surface rule
///
/// Every parameter of the pure list that is not the store's data or one of its actions is here,
/// under the same name, plus Compose's data parameters — `user`, `group`, `parentMessage` (and
/// the deprecated `parentMessageId`), `messagesRequestBuilder`, `store`, the behaviour flags the
/// store takes, the callbacks that speak SDK types — and `imageSource`. Row slots, options and
/// the bubble factories speak the pure layer's values, as the other connected components do.
///
/// ## Compose's behaviour, defects included
///
/// - `onLoad`, `onEmpty` and `onError` are called whenever the view's body runs while the state
///   holds, not once (android-bugs.md L6); `onError` hears only the Error state (L25).
/// - `hideReceipts`, `onMessageEdit` and `onMessageReply` do nothing (L5, L7).
///   `hideFlagRemarkInputField` reaches the report dialog, as on v5 — a recorded deviation from
///   Android, where it is dead (batch plan §6.1 A2; android-bugs.md RP B-7, L74 re-verdicted).
///   The Report option opens `CometChatFlagMessage` full screen; the list flags the message.
///   `onEmojiPickerClick` follows the Kotlin toolkit instead of Compose (batch plan
///   §6.1 A2 (d); L100 re-verdicted): set, it replaces the emoji keyboard.
/// - The menu's add-reaction button and the reactions row's "+" / "+N" open the emoji keyboard in a
///   400 pt sheet unless `onEmojiPickerClick` / `onAddMoreReactionsClick` replace it; a pick always
///   adds (EK22).
/// - The behaviour flags reach the store only when the chat or `goToMessageId` changes (L198).
/// - Copy and Share put out the raw text unless `textFormatters` is given (L195).
/// - "Message privately" does nothing without `onMessagePrivately` (L197); a quick reaction always
///   adds (L199).
public struct CometChatMessageList: View {

    // MARK: State

    @State var store: MessageListStore
    /// The list's own state — the jump, the highlight, the confirmations and the presentations.
    /// One object, so a test reads what an action did without a window.
    @State var ui = MessageListConnectedState()
    let goToMessageIdBinding: Binding<MessageID?>?
    /// The calls a meeting Join opens go through this coordinator — `shared` unless a test injects one.
    @Environment(\.cometChatCallCoordinator) var injectedCoordinator

    // MARK: Data

    let user: CometChatSDK.User?
    let group: CometChatSDK.Group?
    let parentMessageId: Int
    let parentMessage: BaseMessage?
    let messagesRequestBuilder: (() -> MessagesRequest.MessageRequestBuilder)?

    // MARK: Behaviour — the store's (ML `:1243-1256`)

    let autoFetch: Bool
    let startFromUnreadMessages: Bool
    let unreadMessageThreshold: Int
    let disableSoundForMessages: Bool
    let customSoundForMessages: URL?
    let disableReceipt: Bool
    let loadLastAgentConversation: Bool
    let smartRepliesKeywords: [String]
    let smartRepliesDelayDuration: Int?
    let textFormatters: [any CometChatTextFormatter]?
    let disableMentionAll: Bool
    let mentionAllLabelId: String?
    let mentionAllLabel: String?
    /// The reaction list sheet's style — Compose's `reactionListStyle` (CML:602), **live**: it
    /// reaches the sheet (batch plan §6.1 A2; android-bugs.md RL14, a recorded deviation from the
    /// Kotlin list, which drops it). `.init()` defers to `.cometChatMessageListReactionListStyle(_:)`.
    let reactionListStyle: CometChatReactionListStyle
    /// Handed to the reaction list sheet — **live** (batch plan §6.1 A2; android-bugs.md RL13, a
    /// recorded deviation from the Kotlin list, which stores it and never hands it over).
    let reactionsRequestBuilder: ReactionsRequestBuilder?
    /// The style `.cometChatMessageListReactionListStyle(_:)` sets above the list.
    @Environment(\.cometChatMessageListReactionListStyle) var environmentReactionListStyle
    /// **Live** — hides the report dialog's remark field (batch plan §6.1 A2; android-bugs.md RP
    /// B-7: dead on both Android toolkits, L74 re-verdicted).
    let hideFlagRemarkInputField: Bool
    /// The render path above the list, re-applied on the report dialog's cover.
    @Environment(\.cometChatRenderPath) var renderPath
    let imageSource: any ImageSource

    // MARK: Forwarded to the pure list

    let style: CometChatMessageListStyle
    let bubbleFactories: [any BubbleFactory]
    let scrollToBottomOnNewMessage: Bool
    let swipeToReplyEnabled: Bool
    let enableMultipleAttachments: Bool
    let hideLoadingState: Bool
    let hideEmptyState: Bool
    let hideErrorState: Bool
    let hideAvatar: Bool
    let hideReceipts: Bool
    let hideReactions: Bool
    let hideGroupActionMessages: Bool
    let hideDateSeparator: Bool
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
    let hideAiAssistantSuggestedMessages: Bool
    let hideModerationView: Bool
    let hideStickyDate: Bool
    let hideNewMessagesSeparator: Bool
    let timeStampAlignment: TimeStampAlignment
    let messageAlignment: MessageListAlignment
    let enableConversationStarter: Bool
    let enableSmartReplies: Bool
    let enableConversationSummary: Bool
    let conversationStarterStyle: CometChatAIConversationStarterStyle
    let conversationStarterView: ((ConversationStarterUIState, @escaping (String, Int) -> Void) -> AnyView)?
    let conversationSummaryStyle: CometChatAIConversationSummaryStyle
    let conversationSummaryView: ((ConversationSummaryUIState, @escaping () -> Void) -> AnyView)?
    let smartRepliesStyle: CometChatAISmartRepliesStyle
    let smartRepliesView: ((SmartRepliesUIState, @escaping (String, Int) -> Void, @escaping () -> Void) -> AnyView)?
    let timeFormat: String?
    let dateFormat: String?
    let dateTimeFormatter: (any CometChatDateTimeFormatter)?
    let leadingView: MessageRowSlot?
    let headerView: MessageRowSlot?
    let replyView: MessageRowSlot?
    let contentView: MessageRowSlot?
    let bottomView: MessageRowSlot?
    let statusInfoView: MessageRowSlot?
    let threadView: MessageRowSlot?
    let footerView: MessageRowSlot?
    let loadingView: (() -> AnyView)?
    let emptyView: (() -> AnyView)?
    let errorView: ((@escaping () -> Void) -> AnyView)?
    let newMessageIndicatorView: ((Int, @escaping () -> Void) -> AnyView)?
    let newMessagesSeparatorView: (() -> AnyView)?
    let listHeaderView: (() -> AnyView)?
    let listFooterView: (() -> AnyView)?
    let quickReactions: [String]
    let options: ((ChatMessage) -> [MessageOption]?)?
    let addOptions: ((ChatMessage) -> [MessageOption])?
    let policy: MessageListPolicy
    let optionsPolicy: MessageOptionsPolicy

    // MARK: Callbacks — SDK types, as Compose's

    let onError: ((CometChatError) -> Void)?
    let onLoad: (([BaseMessage]) -> Void)?
    let onEmpty: (() -> Void)?
    let onMessageClick: ((BaseMessage) -> Void)?
    let onMessageLongClick: ((BaseMessage) -> Void)?
    let onThreadRepliesClick: ((BaseMessage) -> Void)?
    let onReactionClick: ((BaseMessage, String) -> Void)?
    let onReactionLongClick: ((BaseMessage, String) -> Void)?
    let onAddMoreReactionsClick: ((BaseMessage) -> Void)?
    let onMessageOptionClick: ((BaseMessage, String, String) -> Void)?
    /// Declared and never called, as Compose's (android-bugs.md L100).
    let onEmojiPickerClick: ((BaseMessage) -> Void)?
    let onQuickReactionClick: ((BaseMessage, String) -> Void)?
    /// Declared and never called, as Compose's (android-bugs.md L7).
    let onMessageEdit: ((BaseMessage) -> Void)?
    /// Declared and never called, as Compose's (android-bugs.md L7).
    let onMessageReply: ((BaseMessage) -> Void)?
    let onConversationStarterClick: ((String, Int) -> Void)?
    let onSmartReplyClick: ((String, Int) -> Void)?
    let onMessagePrivately: ((CometChatSDK.User) -> Void)?

    /// Compose's parameters (surface.md §2, §5), less `modifier`, `viewModel` (here `store`) and
    /// `reactionListStyle` (the `ReactionList` component's), plus `policy`, `optionsPolicy` and
    /// `imageSource`.
    ///
    /// - Parameters:
    ///   - store: inject one to seed state, share it, or supply a subclass — Compose's `viewModel`.
    ///     A seeded store is inert: nothing is fetched (CometChatSwiftUI.md §3).
    ///   - user: the one-to-one chat. Set on the store when the view appears and when its uid
    ///     changes, never here (ML `:1238-1304`).
    ///   - group: the group chat, as `user`; `user` wins when both are given (ML `:1258-1283`).
    ///   - parentMessageId: **Deprecated** — pass `parentMessage`. The thread by id, honoured only
    ///     when `parentMessage` is nil (ML `:449`, `:810`).
    ///   - parentMessage: the thread's root. Its id is the thread; the object itself is handed to
    ///     the store whenever it changes, for realtime replies' subscription state (ML `:1230-1232`).
    ///   - messagesRequestBuilder: replaces the default request; the store reads its filter back.
    ///   - goToMessageId: jump to and highlight this message — from search, say. The list resets
    ///     the binding to `nil` once the jump lands (CometChatSwiftUI.md §2, "Two-way state").
    ///   - autoFetch: fetch when the chat is set (ML `:1294`).
    ///   - startFromUnreadMessages: open at the first unread message, the conversation's unread
    ///     count first (ML `:1298-1299`).
    ///   - unreadMessageThreshold: the summary is fetched with more unread than this (default 30).
    ///   - disableSoundForMessages: no incoming sound; wins over `customSoundForMessages`.
    ///   - customSoundForMessages: the incoming sound; `nil` keeps the Kit's.
    ///   - disableReceipt: no delivery or read receipt is sent.
    ///   - loadLastAgentConversation: an agent chat opens its latest conversation instead of the
    ///     greeting (ML `:1285-1293`).
    ///   - smartRepliesKeywords: smart replies only for a message containing one, ignoring case;
    ///     empty: every message.
    ///   - smartRepliesDelayDuration: milliseconds before smart replies are fetched; `nil` keeps
    ///     10 000.
    ///   - textFormatters: `nil` means one mentions formatter, configured by `disableMentionAll`
    ///     and `mentionAllLabelId` + `mentionAllLabel` (both non-empty) — Compose's
    ///     `effectiveTextFormatters` (ML `:830-840`). Copy and Share run only these (L195).
    ///   - reactionListStyle: the reaction list sheet's style (Compose's); `.init()` takes the
    ///     `.cometChatMessageListReactionListStyle(_:)` set above the list, if any.
    ///   - reactionsRequestBuilder: the reaction list sheet's request builder — pointed at the
    ///     message and each tab's emoji, and mutated per tab (RL20).
    ///   - hideFlagRemarkInputField: hides the report dialog's remark field — **live**, a recorded
    ///     deviation (RP B-7; L74 re-verdicted).
    ///   - hideReceipts: **no effect** — receipts stay, as Compose's (L5).
    ///   - options: replaces the menu when it answers non-nil; `addOptions` then is not asked.
    ///   - onError: the Error state's error — a failed older page or jump — every time the body
    ///     runs while it holds (L6, L25).
    ///   - onLoad: the held messages, every time the body runs while messages show (L6).
    ///   - onEmpty: every time the body runs while the list is empty (L6).
    ///   - onMessageClick: a row was tapped.
    ///   - onMessageLongClick: a long press opened the menu, with the list's current copy.
    ///   - onThreadRepliesClick: the "N replies" row, or Reply in thread, was chosen.
    ///   - onReactionClick: replaces the default — toggle that reaction of mine (ML `:1970-1980`).
    ///   - onReactionLongClick: replaces the default — the reaction list in a `.medium` sheet with
    ///     a grabber, opened on All (ML `:1981-1985`; Kotlin `:620-625`, `:4391-4421`).
    ///   - onAddMoreReactionsClick: replaces the default — the emoji keyboard in a 400 pt sheet
    ///     (Kotlin `:627-633`, `:4425-4440`); a pick adds the reaction and closes the sheet.
    ///   - onMessageOptionClick: every chosen option, after the built-in handling, with its id and
    ///     title (ML `:1043-1045`) — not one with its own `onClick`.
    ///   - onEmojiPickerClick: the menu's add-reaction button — Kotlin's semantics (batch plan §6.1
    ///     A2 (d)): called while the menu is still up, and it **replaces** the emoji keyboard (EK2,
    ///     EK24). Unset, the menu closes and the 400 pt emoji keyboard sheet opens.
    ///   - onQuickReactionClick: replaces the default — add that reaction (ML `:2330-2335`).
    ///   - onMessageEdit: **never called**, as Compose's (L7).
    ///   - onMessageReply: **never called**, as Compose's (L7).
    ///   - onConversationStarterClick: replaces `ComposeMessage` for a starter.
    ///   - onSmartReplyClick: replaces `ComposeMessage` for a smart reply.
    ///   - onMessagePrivately: the sender, fetched, when "Message privately" is chosen (ML `:1608-1612`).
    ///   - imageSource: loads avatars, images and stickers; defaults to the Kit's shared cached loader.
    public init(
        store: MessageListStore? = nil,
        style: CometChatMessageListStyle = .init(),
        user: CometChatSDK.User? = nil,
        group: CometChatSDK.Group? = nil,
        parentMessageId: Int = -1,
        parentMessage: BaseMessage? = nil,
        messagesRequestBuilder: (() -> MessagesRequest.MessageRequestBuilder)? = nil,
        scrollToBottomOnNewMessage: Bool = true,
        swipeToReplyEnabled: Bool = true,
        autoFetch: Bool = true,
        startFromUnreadMessages: Bool = false,
        unreadMessageThreshold: Int = 30,
        disableSoundForMessages: Bool = false,
        customSoundForMessages: URL? = nil,
        disableReceipt: Bool = false,
        enableMultipleAttachments: Bool = true,
        hideLoadingState: Bool = false,
        hideEmptyState: Bool = false,
        hideErrorState: Bool = false,
        hideAvatar: Bool = false,
        hideReceipts: Bool = false,
        hideReactions: Bool = false,
        hideGroupActionMessages: Bool = false,
        hideDateSeparator: Bool = false,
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
        hideFlagRemarkInputField: Bool = false,
        hideAiAssistantSuggestedMessages: Bool = false,
        hideModerationView: Bool = false,
        hideStickyDate: Bool = false,
        hideNewMessagesSeparator: Bool = false,
        timeStampAlignment: TimeStampAlignment = .bottom,
        messageAlignment: MessageListAlignment = .standard,
        enableConversationStarter: Bool = false,
        enableSmartReplies: Bool = false,
        enableConversationSummary: Bool = false,
        smartRepliesKeywords: [String] = [],
        smartRepliesDelayDuration: Int? = nil,
        conversationStarterStyle: CometChatAIConversationStarterStyle = .init(),
        conversationStarterView: ((ConversationStarterUIState, @escaping (String, Int) -> Void) -> AnyView)? = nil,
        conversationSummaryStyle: CometChatAIConversationSummaryStyle = .init(),
        conversationSummaryView: ((ConversationSummaryUIState, @escaping () -> Void) -> AnyView)? = nil,
        smartRepliesStyle: CometChatAISmartRepliesStyle = .init(),
        smartRepliesView: ((SmartRepliesUIState, @escaping (String, Int) -> Void, @escaping () -> Void) -> AnyView)? = nil,
        reactionListStyle: CometChatReactionListStyle = .init(),
        reactionsRequestBuilder: ReactionsRequestBuilder? = nil,
        textFormatters: [any CometChatTextFormatter]? = nil,
        disableMentionAll: Bool = false,
        mentionAllLabelId: String? = nil,
        mentionAllLabel: String? = nil,
        timeFormat: String? = nil,
        dateFormat: String? = nil,
        dateTimeFormatter: (any CometChatDateTimeFormatter)? = nil,
        bubbleFactories: [any BubbleFactory] = [],
        leadingView: MessageRowSlot? = nil,
        headerView: MessageRowSlot? = nil,
        replyView: MessageRowSlot? = nil,
        contentView: MessageRowSlot? = nil,
        bottomView: MessageRowSlot? = nil,
        statusInfoView: MessageRowSlot? = nil,
        threadView: MessageRowSlot? = nil,
        footerView: MessageRowSlot? = nil,
        loadingView: (() -> AnyView)? = nil,
        emptyView: (() -> AnyView)? = nil,
        errorView: ((@escaping () -> Void) -> AnyView)? = nil,
        newMessageIndicatorView: ((Int, @escaping () -> Void) -> AnyView)? = nil,
        newMessagesSeparatorView: (() -> AnyView)? = nil,
        listHeaderView: (() -> AnyView)? = nil,
        listFooterView: (() -> AnyView)? = nil,
        quickReactions: [String] = CometChatUI.CometChatMessageList.defaultQuickReactions,
        options: ((ChatMessage) -> [MessageOption]?)? = nil,
        addOptions: ((ChatMessage) -> [MessageOption])? = nil,
        onError: ((CometChatError) -> Void)? = nil,
        onLoad: (([BaseMessage]) -> Void)? = nil,
        onEmpty: (() -> Void)? = nil,
        onMessageClick: ((BaseMessage) -> Void)? = nil,
        onMessageLongClick: ((BaseMessage) -> Void)? = nil,
        onThreadRepliesClick: ((BaseMessage) -> Void)? = nil,
        onReactionClick: ((BaseMessage, String) -> Void)? = nil,
        onReactionLongClick: ((BaseMessage, String) -> Void)? = nil,
        onAddMoreReactionsClick: ((BaseMessage) -> Void)? = nil,
        onMessageOptionClick: ((BaseMessage, String, String) -> Void)? = nil,
        onEmojiPickerClick: ((BaseMessage) -> Void)? = nil,
        onQuickReactionClick: ((BaseMessage, String) -> Void)? = nil,
        onMessageEdit: ((BaseMessage) -> Void)? = nil,
        onMessageReply: ((BaseMessage) -> Void)? = nil,
        onConversationStarterClick: ((String, Int) -> Void)? = nil,
        onSmartReplyClick: ((String, Int) -> Void)? = nil,
        onMessagePrivately: ((CometChatSDK.User) -> Void)? = nil,
        goToMessageId: Binding<MessageID?>? = nil,
        loadLastAgentConversation: Bool = false,
        policy: MessageListPolicy = .default,
        optionsPolicy: MessageOptionsPolicy = .default,
        imageSource: any ImageSource = CometChatSharedImageSource()
    ) {
        // Nothing starts here: `State(wrappedValue:)` keeps only the first initialiser's store, so
        // the target, the flags and the callbacks are applied in `body` (CometChatSwiftUI.md §3).
        _store = State(wrappedValue: store ?? MessageListStore(policy: policy))
        self.style = style
        self.user = user; self.group = group
        self.parentMessageId = parentMessageId; self.parentMessage = parentMessage
        self.messagesRequestBuilder = messagesRequestBuilder
        self.scrollToBottomOnNewMessage = scrollToBottomOnNewMessage
        self.swipeToReplyEnabled = swipeToReplyEnabled
        self.autoFetch = autoFetch
        self.startFromUnreadMessages = startFromUnreadMessages
        self.unreadMessageThreshold = unreadMessageThreshold
        self.disableSoundForMessages = disableSoundForMessages
        self.customSoundForMessages = customSoundForMessages
        self.disableReceipt = disableReceipt
        self.enableMultipleAttachments = enableMultipleAttachments
        self.hideLoadingState = hideLoadingState; self.hideEmptyState = hideEmptyState
        self.hideErrorState = hideErrorState; self.hideAvatar = hideAvatar
        self.hideReceipts = hideReceipts; self.hideReactions = hideReactions
        self.hideGroupActionMessages = hideGroupActionMessages; self.hideDateSeparator = hideDateSeparator
        self.hideReplyInThreadOption = hideReplyInThreadOption
        self.hideThreadSubscriptionOption = hideThreadSubscriptionOption
        self.hideReplyOption = hideReplyOption; self.hideCopyMessageOption = hideCopyMessageOption
        self.hideEditMessageOption = hideEditMessageOption; self.hideDeleteMessageOption = hideDeleteMessageOption
        self.hideShareMessageOption = hideShareMessageOption
        self.hideMessagePrivatelyOption = hideMessagePrivatelyOption
        self.hideMessageInfoOption = hideMessageInfoOption; self.hideMarkAsUnreadOption = hideMarkAsUnreadOption
        self.hideTranslateMessageOption = hideTranslateMessageOption
        self.hideMessageReactionOption = hideMessageReactionOption; self.hideFlagOption = hideFlagOption
        self.hideFlagRemarkInputField = hideFlagRemarkInputField
        self.hideAiAssistantSuggestedMessages = hideAiAssistantSuggestedMessages
        self.hideModerationView = hideModerationView; self.hideStickyDate = hideStickyDate
        self.hideNewMessagesSeparator = hideNewMessagesSeparator
        self.timeStampAlignment = timeStampAlignment; self.messageAlignment = messageAlignment
        self.enableConversationStarter = enableConversationStarter
        self.enableSmartReplies = enableSmartReplies
        self.enableConversationSummary = enableConversationSummary
        self.smartRepliesKeywords = smartRepliesKeywords
        self.smartRepliesDelayDuration = smartRepliesDelayDuration
        self.conversationStarterStyle = conversationStarterStyle
        self.conversationStarterView = conversationStarterView
        self.conversationSummaryStyle = conversationSummaryStyle
        self.conversationSummaryView = conversationSummaryView
        self.smartRepliesStyle = smartRepliesStyle; self.smartRepliesView = smartRepliesView
        self.reactionListStyle = reactionListStyle
        self.reactionsRequestBuilder = reactionsRequestBuilder
        self.textFormatters = textFormatters; self.disableMentionAll = disableMentionAll
        self.mentionAllLabelId = mentionAllLabelId; self.mentionAllLabel = mentionAllLabel
        self.timeFormat = timeFormat; self.dateFormat = dateFormat; self.dateTimeFormatter = dateTimeFormatter
        self.bubbleFactories = bubbleFactories
        self.leadingView = leadingView; self.headerView = headerView; self.replyView = replyView
        self.contentView = contentView; self.bottomView = bottomView; self.statusInfoView = statusInfoView
        self.threadView = threadView; self.footerView = footerView
        self.loadingView = loadingView; self.emptyView = emptyView; self.errorView = errorView
        self.newMessageIndicatorView = newMessageIndicatorView
        self.newMessagesSeparatorView = newMessagesSeparatorView
        self.listHeaderView = listHeaderView; self.listFooterView = listFooterView
        self.quickReactions = quickReactions
        self.options = options; self.addOptions = addOptions
        self.onError = onError; self.onLoad = onLoad; self.onEmpty = onEmpty
        self.onMessageClick = onMessageClick; self.onMessageLongClick = onMessageLongClick
        self.onThreadRepliesClick = onThreadRepliesClick
        self.onReactionClick = onReactionClick; self.onReactionLongClick = onReactionLongClick
        self.onAddMoreReactionsClick = onAddMoreReactionsClick
        self.onMessageOptionClick = onMessageOptionClick
        self.onEmojiPickerClick = onEmojiPickerClick
        self.onQuickReactionClick = onQuickReactionClick
        self.onMessageEdit = onMessageEdit; self.onMessageReply = onMessageReply
        self.onConversationStarterClick = onConversationStarterClick
        self.onSmartReplyClick = onSmartReplyClick
        self.onMessagePrivately = onMessagePrivately
        self.goToMessageIdBinding = goToMessageId
        self.loadLastAgentConversation = loadLastAgentConversation
        self.policy = policy; self.optionsPolicy = optionsPolicy
        self.imageSource = imageSource
    }

    // MARK: Derived (ML `:796-813`)

    /// `goToMessageId`, from the binding or the internal state.
    var goToMessageId: Binding<MessageID?> { goToMessageIdBinding ?? binding(\.internalGoToMessageId) }

    /// A binding to one of ``ui``'s values.
    func binding<Value>(_ keyPath: ReferenceWritableKeyPath<MessageListConnectedState, Value>) -> Binding<Value> {
        let ui = ui
        return Binding(get: { ui[keyPath: keyPath] }, set: { ui[keyPath: keyPath] = $0 })
    }

    /// Compose detects an agent chat from the `user` parameter, before the store knows the chat
    /// (ML `:800-802`).
    var isAgentChat: Bool { user.map(UserMapper.map)?.isAgentic ?? false }

    /// `parentMessage?.id ?: parentMessageId` (ML `:810`).
    var effectiveParentMessageID: Int {
        MessageListStore.effectiveParentMessageID(parentMessage: parentMessage, parentMessageID: parentMessageId)
    }

    /// A main-list agent chat without `loadLastAgentConversation` never pages back (ML `:1402`).
    var olderPaginationSuppressed: Bool {
        isAgentChat && effectiveParentMessageID <= 0 && !loadLastAgentConversation
    }

    /// Compose's `isGroupConversation = group != null` (ML `:1191`) — even when `user` is given too.
    var isGroupConversation: Bool { group != nil }

    // MARK: Body

    public var body: some View {
        ui.onMessagePrivately = onMessagePrivately
        let state = store.state
        // ML `:1744`, `:1756`, `:1764`: inside composition, so on every re-evaluation (L6).
        let _ = reportState(state)
        let store = store
        return pureList(state)
            // A tapped user mention opens that user's chat — `OpenChat` on the bus (GA plan D5, the
            // React UI Kit's rule; android-bugs.md L313). A text factory's own `onMentionClick` runs too.
            .environment(\.cometChatMentionOpensChat) { user, message in
                store.openChat(forMentionedUID: user.id, in: message)
            }
            .cometChatImageSource(imageSource)
            .cometChatVideoPosterSource(CometChatSharedVideoPosterSource())
            .cometChatAudioPlayback(CometChatSharedAudioPlayback())
            .cometChatConnectionNotice(store.connectionNotice)
            .modifier(bubbleActions)
            .cometChatToast(Binding(get: { store.toast }, set: { if $0 == nil { store.clearToast() } }))
            .cometChatPinSaveConfirmation(store.pinSaveConfirmation,
                                          onConfirm: { store.confirmPinSave($0) },
                                          onDismiss: { store.dismissPinSaveConfirmation() })
            .modifier(DeleteConfirmationAlert(message: binding(\.deleteConfirmation)) { store.deleteMessage($0) })
            .cometChatImageViewer(request: binding(\.imageViewerRequest))
            .cometChatVideoViewer(request: binding(\.videoViewerRequest))
            .cometChatSystemVideoPlayer(url: binding(\.systemVideoURL))
            .quickLookPreview(binding(\.quickLookURL))
            .cometChatShare(item: binding(\.shareItem), source: \.source) { item in ShareSheet(items: item.items) }
            // Batch plan §2.2 — the satellites' sheets and the flag message's cover.
            .modifier(MessageListSatellitePresenter(sheet: binding(\.presentedSheet),
                                                    flagMessage: binding(\.flagMessage),
                                                    onEmojiPicked: { message, emoji in emojiPicked(emoji, on: message) },
                                                    reactionList: { message in reactionListSheet(for: message) },
                                                    messageInformation: { message in messageInformationSheet(for: message) },
                                                    flagMessageDialog: { message in flagMessageDialog(for: message) }))
            // ML `:1623-1646` / KML `:1066-1087` — the report dialog's submit, handled by the list.
            .onChange(of: store.flagState) { _, state in flagStateChanged(state) }
            // Above the list, never in a row: the meeting a Join opened (CometChatSwiftUI.md §4).
            .modifier(ComponentCallCover(cover: ui.callCover, coordinator: CallCoordinator.resolved(injectedCoordinator)))
            // ML `:1608-1612`, `:1545-1571` — the store's one-shot outputs.
            .task(id: ObjectIdentifier(store)) { await collectEvents() }
            // ML `:1230-1232` — the parent, keyed on the object alone.
            .task(id: parentMessage.map(ObjectIdentifier.init)) { store.setParentMessage(parentMessage) }
            // ML `:1238-1304` — the chat, the flags and the first fetch.
            .task(id: SetupKey(uid: user?.uid, guid: group?.guid, goToMessageId: goToMessageId.wrappedValue)) {
                Self.prewarmEmojiKeyboard()
                setUp()
            }
            // ML `:830-840` — the effective formatters, every composition.
            .task(id: FormatterKey(formatterIDs: textFormatters?.map { ObjectIdentifier($0) },
                                   disableMentionAll: disableMentionAll, mentionAllLabelId: mentionAllLabelId,
                                   mentionAllLabel: mentionAllLabel)) {
                applyFormatters()
            }
            // ML `:1552-1556`, `:1567-1571`.
            .onChange(of: StarterKey(enabled: enableConversationStarter, uid: user?.uid, guid: group?.guid)) { _, key in
                if key.enabled { ui.showConversationStarter = true }
            }
            .onChange(of: StarterKey(enabled: enableConversationSummary, uid: user?.uid, guid: group?.guid)) { _, key in
                if key.enabled { ui.showConversationSummary = true }
            }
    }

    /// The pure list over the store's values and Compose's wiring.
    func pureList(_ state: MessageListState) -> CometChatUI.CometChatMessageList {
        let store = store
        return CometChatUI.CometChatMessageList(
            state: state,
            currentUserID: store.loggedInUserUID,
            isGroupConversation: isGroupConversation,
            chatName: user?.name ?? group?.name,
            olderPaginationSuppressed: olderPaginationSuppressed,
            style: style,
            bubbleFactories: bubbleFactories,
            hideAvatar: hideAvatar,
            hideDateSeparator: hideDateSeparator,
            hideStickyDate: hideStickyDate,
            hideNewMessagesSeparator: hideNewMessagesSeparator,
            hideGroupActionMessages: hideGroupActionMessages,
            hideLoadingState: hideLoadingState,
            hideEmptyState: hideEmptyState,
            hideErrorState: hideErrorState,
            timeFormat: timeFormat,
            dateTimeFormatter: dateTimeFormatter,
            leadingView: leadingView,
            headerView: headerView,
            replyView: replyView,
            contentView: contentView,
            statusInfoView: statusInfoView,
            bottomView: bottomView,
            footerView: footerView,
            threadView: threadView,
            loadingView: loadingView,
            emptyView: emptyView,
            errorView: errorView,
            listHeaderView: listHeaderView,
            listFooterView: listFooterView,
            newMessagesSeparatorView: newMessagesSeparatorView,
            // ML `:1387-1411`: the pure list decides when; the store fetches.
            onLoadMore: { direction in
                switch direction {
                case .older: store.fetchMessages()
                case .newer: store.fetchNextMessages()
                }
            },
            // ML `:1751-1753`.
            onRetry: { store.fetchMessages() },
            hideReceipts: hideReceipts,
            timeStampAlignment: timeStampAlignment,
            hideReactions: hideReactions,
            onThreadRepliesClick: { forward($0, to: onThreadRepliesClick) },
            onReactionClick: { message, emoji in reactionClicked(message, emoji) },
            // Kotlin `:620-625`: the callback replaces the default, the reaction list sheet.
            onReactionLongClick: { [ui] message, emoji in
                if let onReactionLongClick {
                    guard let raw = store.sdkMessage(for: message) else { return }
                    onReactionLongClick(raw, emoji)
                } else {
                    ui.sheet = .reactionList(message, emoji)
                }
            },
            // Kotlin `:627-633`: the callback replaces the default, the emoji keyboard sheet.
            onAddMoreReactionsClick: { [ui] message in
                if let onAddMoreReactionsClick { forward(message, to: onAddMoreReactionsClick) }
                else { ui.sheet = .emojiKeyboard(message) }
            },
            // Kotlin `:4475-4482` — step 1, the listener (the pure list runs steps 2 and 3).
            onEmojiPickerClick: onEmojiPickerClick.map { handler in { forward($0, to: handler) } },
            // Step 2, once the menu's cover has gone: the same sheet as the "+" chip.
            onShowEmojiKeyboard: { [ui] message in ui.sheet = .emojiKeyboard(message) },
            onMessagePreviewClick: { quoted in messagePreviewClicked(quoted) },
            dateFormat: dateFormat,
            enableMultipleAttachments: enableMultipleAttachments,
            hideModerationView: hideModerationView,
            swipeToReplyEnabled: swipeToReplyEnabled,
            isAgentChat: isAgentChat,
            isThreadView: effectiveParentMessageID > 0,
            groupScope: Self.groupScope(group),
            isGroupOwner: Self.isGroupOwner(group, loggedInUID: store.loggedInUserUID),
            isPinMessageEnabled: CometChatSession.isPinMessageEnabled(),
            isSaveMessageEnabled: CometChatSession.isSaveMessageEnabled(),
            isThreadSubscriptionEnabled: CometChatSession.isThreadSubscriptionEnabled(),
            policy: policy,
            optionsPolicy: optionsPolicy,
            options: options,
            addOptions: addOptions,
            hideReplyInThreadOption: hideReplyInThreadOption,
            hideThreadSubscriptionOption: hideThreadSubscriptionOption,
            hideReplyOption: hideReplyOption,
            hideCopyMessageOption: hideCopyMessageOption,
            hideEditMessageOption: hideEditMessageOption,
            hideDeleteMessageOption: hideDeleteMessageOption,
            hideShareMessageOption: hideShareMessageOption,
            hideMessagePrivatelyOption: hideMessagePrivatelyOption,
            hideMessageInfoOption: hideMessageInfoOption,
            hideMarkAsUnreadOption: hideMarkAsUnreadOption,
            hideTranslateMessageOption: hideTranslateMessageOption,
            hideMessageReactionOption: hideMessageReactionOption,
            hideFlagOption: hideFlagOption,
            quickReactions: quickReactions,
            onMessageLongClick: { forward($0, to: onMessageLongClick) },
            onMessageOptionClick: { message, option in optionSelected(option, of: message) },
            onQuickReactionClick: { message, emoji in quickReactionClicked(message, emoji) },
            // ML `:1910-1914`: the view model's `onMessageReply`.
            onSwipeToReply: { store.onMessageReply($0) },
            scrollToBottomOnNewMessage: scrollToBottomOnNewMessage,
            newMessageIndicatorView: newMessageIndicatorView,
            unreadCount: store.unreadCount,
            scrollToMessageId: store.scrollToMessageID ?? ui.quoteTarget,
            highlightedMessageId: ui.highlightedMessageId,
            scrollToBottomTrigger: store.scrollToBottomToken,
            onScrollToMessageHandled: { scrollLanded($0) },
            onHighlightFinished: { [ui] id in if ui.highlightedMessageId == id { ui.highlightedMessageId = nil } },
            // ML `:2133-2139`: newer messages unfetched — clear and refetch the latest.
            onLoadLatest: {
                store.clear()
                store.fetchMessages()
            },
            // ML `:1451-1455`.
            onLatestMessageSeen: { message in
                store.resetUnreadCount()
                store.markLastMessageAsRead(message)
            },
            enableConversationStarter: enableConversationStarter && ui.showConversationStarter,
            enableSmartReplies: enableSmartReplies,
            enableConversationSummary: enableConversationSummary && ui.showConversationSummary,
            conversationStarterStyle: conversationStarterStyle,
            conversationStarterView: conversationStarterView,
            conversationSummaryStyle: conversationSummaryStyle,
            conversationSummaryView: conversationSummaryView,
            smartRepliesStyle: smartRepliesStyle,
            smartRepliesView: smartRepliesView,
            onConversationStarterClick: onConversationStarterClick,
            onSmartReplyClick: onSmartReplyClick,
            hideAiAssistantSuggestedMessages: hideAiAssistantSuggestedMessages,
            conversationStarterUIState: store.conversationStarterUIState,
            smartRepliesUIState: store.smartRepliesUIState,
            conversationSummaryUIState: store.conversationSummaryUIState,
            agentGreeting: store.agentGreeting,
            // ML `:1695-1701`, `:1734-1741`, `:2083-2089`.
            onComposeMessage: { store.composeMessage($0) },
            onClearConversationStarter: { store.clearConversationStarter() },
            onClearSmartReplies: { store.clearSmartReplies() },
            onDismissConversationSummary: { store.dismissConversationSummary() },
            messageAlignment: messageAlignment,
            onMessageClick: onMessageClick.map { handler in { forward($0, to: handler) } })
    }

    // MARK: Effects

    struct SetupKey: Equatable {
        let uid: String?
        let guid: String?
        let goToMessageId: MessageID?
    }

    struct FormatterKey: Equatable {
        let formatterIDs: [ObjectIdentifier]?
        let disableMentionAll: Bool
        let mentionAllLabelId: String?
        let mentionAllLabel: String?
    }

    struct StarterKey: Equatable {
        let enabled: Bool
        let uid: String?
        let guid: String?
    }

    /// ML `:1238-1304`. Skipped when the store already shows this chat and there is nowhere to jump
    /// — so a flag changed later reaches the store only with the next chat or jump (L198).
    func setUp() {
        let currentID = user?.uid ?? group?.guid
        let goTo = goToMessageId.wrappedValue
        if let currentID, currentID == store.initializedID, goTo == nil { return }
        applyFormatters()
        store.disableReceipt = disableReceipt
        store.hideDeleteMessage = false
        store.startFromUnreadMessages = startFromUnreadMessages
        store.unreadThreshold = unreadMessageThreshold
        store.disableSoundForMessages = disableSoundForMessages
        if let customSoundForMessages { store.customSoundForMessages = customSoundForMessages }
        store.loadLastAgentConversation = loadLastAgentConversation
        store.enableConversationStarter = enableConversationStarter
        store.enableSmartReplies = enableSmartReplies
        store.enableConversationSummary = enableConversationSummary
        store.smartRepliesKeywords = smartRepliesKeywords
        if let smartRepliesDelayDuration { store.smartRepliesDelay = smartRepliesDelayDuration }
        let parent = effectiveParentMessageID
        if let user {
            // An agent has its own greeting; every AI feature is off (ML `:1260-1266`).
            if isAgentChat {
                store.enableConversationStarter = false
                store.enableSmartReplies = false
                store.enableConversationSummary = false
            }
            store.setUser(user, parentMessageID: parent, gotoMessageID: goTo ?? 0,
                          messagesRequestBuilder: messagesRequestBuilder)
        } else if let group {
            store.setGroup(group, parentMessageID: parent, gotoMessageID: goTo ?? 0,
                           messagesRequestBuilder: messagesRequestBuilder)
        }
        if isAgentChat && parent <= 0 {
            if loadLastAgentConversation { store.fetchLastAgentConversation() } else { store.setUIStateEmpty() }
        } else if autoFetch && (user != nil || group != nil) {
            if let goTo, goTo > 0 {
                store.goToMessage(goTo, highlight: true)
            } else if startFromUnreadMessages {
                store.fetchMessagesWithUnreadCount()
            } else {
                store.fetchMessages()
            }
        }
    }

    /// ML `:830-840`: the integrator's formatters as given, else one mentions formatter. Copy and
    /// Share take only the integrator's — none means the raw text (ML `:944-950`; L195).
    func applyFormatters() {
        if let textFormatters {
            store.textFormatters = textFormatters
            let mentions = textFormatters.lazy.compactMap { $0 as? CometChatMentionsFormatter }.first
            store.mentionAllID = mentions.map { $0.disableMentionAll ? nil : $0.mentionAllId } ?? "all"
        } else {
            let mentions = CometChatMentionsFormatter()
            mentions.disableMentionAll = disableMentionAll
            if let id = mentionAllLabelId, let label = mentionAllLabel, !id.isEmpty, !label.isEmpty {
                mentions.setMentionAllLabel(id, label)
            }
            store.textFormatters = [mentions]
            store.mentionAllID = disableMentionAll ? nil : mentions.mentionAllId
        }
        store.copyTextFormatters = textFormatters ?? []
    }

    /// The store's one-shot outputs (ML `:1545-1564`, `:1608-1612`).
    func collectEvents() async {
        let store = store, ui = ui
        for await event in store.events { ui.handle(event) }
    }

    /// `onLoad` / `onEmpty` / `onError` for the state on screen (ML `:1744`, `:1756-1759`, `:1764`).
    func reportState(_ state: MessageListState) {
        switch state {
        case .loading: break
        case .empty: onEmpty?()
        case .error(let error): onError?(error.error)
        case .populated, .paginating: onLoad?(store.items)
        }
    }

    // MARK: The reaction list

    /// The style the sheet gets: the parameter, or — left at `.init()` — the cascading modifier's.
    var effectiveReactionListStyle: CometChatReactionListStyle {
        Self.reactionListStyle(reactionListStyle, environment: environmentReactionListStyle)
    }

    /// The parameter wins when it is set; left at `.init()`, the modifier's style, if any.
    static func reactionListStyle(_ parameter: CometChatReactionListStyle,
                                  environment: CometChatReactionListStyle?) -> CometChatReactionListStyle {
        parameter == .init() ? (environment ?? parameter) : parameter
    }

    /// The reaction list sheet's content for `message` (reactionlist/CometChatSwiftUI.md §4): the
    /// connected list over the SDK message, with the list's builder and style (RL13, RL14 — live),
    /// **no** `selectedReaction` (the Kotlin host's order opens on All, RL2), and `onEmpty`
    /// dismissing. A row tap is not forwarded — Compose's list passes none (CML:2449-2460).
    func reactionListSheet(for message: ChatMessage) -> AnyView {
        guard let raw = store.sdkMessage(for: message) else {
            return AnyView(MessageListSatellitePlaceholder(sheet: .reactionList(message, "")))
        }
        let ui = ui
        return AnyView(MessageListReactionListSheet(
            message: raw, reactionsRequestBuilder: reactionsRequestBuilder, style: effectiveReactionListStyle,
            onEmpty: { if case .reactionList? = ui.sheet { ui.sheet = nil } }))
    }

    // MARK: Message information

    /// The message-information sheet's content for `message` (messageinformation/CometChatSwiftUI.md
    /// §4): the connected sheet over the SDK message, with the list's `bubbleFactories`, `onError` and
    /// its style's ``CometChatMessageListStyle/messageInformationStyle`` — live (§6.1 A2; MI13, a
    /// recorded deviation) — and **no** `textFormatters`: the Kotlin list hands none (KML `:4320-4328`;
    /// MI12), so the sheet makes its own mentions formatter (§6.1 A10). Its detents and grabber are
    /// the sheet's own. `onDismiss` clears only its own case.
    func messageInformationSheet(for message: ChatMessage) -> AnyView {
        guard let raw = store.sdkMessage(for: message) else {
            return AnyView(MessageListSatellitePlaceholder(sheet: .messageInformation(message)))
        }
        let ui = ui
        return AnyView(CometChatMessageInformation(
            message: raw, style: style.messageInformationStyle ?? .init(), bubbleFactories: bubbleFactories,
            imageSource: imageSource,
            onDismiss: { if case .messageInformation? = ui.sheet { ui.sheet = nil } }, onError: onError))
    }

    // MARK: The flag message

    /// Opening and closing the report dialog run unanimated — v5's `animated: false` on both ends
    /// (V5L `:2474`; V5 `:316`).
    static var flagMessageTransaction: Transaction {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        return transaction
    }

    /// The Report option (report/CometChatSwiftUI.md §4): the dialog over the chat, its error line
    /// cleared — Compose's `flagDialogMessage = message; showFlagError = false` (ML `:1024-1027`),
    /// minus the fetch, which the dialog does (Kotlin).
    func openFlagMessage(_ message: ChatMessage) {
        let ui = ui
        withTransaction(Self.flagMessageTransaction) {
            ui.flagMessageShowError = false
            ui.flagMessage = message
        }
    }

    /// Cancel, the X, a scrim tap or a successful report: the dialog goes, unanimated. Reads nothing
    /// from `ui.sheet` beyond its own case (traps.md).
    func closeFlagMessage() {
        let ui = ui
        withTransaction(Self.flagMessageTransaction) {
            ui.flagMessage = nil
            ui.flagMessageShowError = false
        }
    }

    /// The list's `flagState` (ML `:1623-1646`; Kotlin `handleFlagState`, KML `:1066-1087`): success
    /// closes the dialog — silently (B-5) — and an error shows its line; both reset. The list's own
    /// `onError` is not called, as on neither Android list.
    func flagStateChanged(_ state: MessageFlagState) {
        switch state {
        case .success:
            closeFlagMessage()
            store.resetFlagState()
        case .error:
            ui.flagMessageShowError = true
            store.resetFlagState()
        case .idle, .inProgress:
            break
        }
    }

    /// The report dialog's content for `message` (report/CometChatSwiftUI.md §4): the connected
    /// dialog over the SDK message. Kotlin passes it nothing but the callbacks (B-9) — no style, no
    /// texts, no map — so neither does this; the remark flag is the one deviation (RP B-7, live).
    func flagMessageDialog(for message: ChatMessage) -> AnyView {
        guard let raw = store.sdkMessage(for: message) else {
            return AnyView(MessageListSatellitePlaceholder(sheet: .flagMessage(message)))
        }
        let list = self
        return AnyView(MessageListFlagMessageCover(
            message: message, raw: raw, store: store, ui: ui,
            hideFlagRemarkInputField: hideFlagRemarkInputField, renderPath: renderPath,
            close: { list.closeFlagMessage() }))
    }

    // MARK: The emoji keyboard

    /// A pick in the emoji keyboard's sheet (Kotlin `:4369-4372`, `:4431-4433`): the reaction is
    /// **added** — never removed, so re-picking my own reaction sends it again (EK22, EK-D2) — with
    /// v5's medium haptic, and the sheet closes. `message` is the sheet case's, never read back from
    /// `ui.sheet` (traps.md).
    func emojiPicked(_ emoji: String, on message: ChatMessage) {
        Self.emojiPickHaptic()
        store.addReaction(message, emoji: emoji)
        if case .emojiKeyboard? = ui.sheet { ui.sheet = nil }
    }

    /// v5's pick feedback (`UIImpactFeedbackGenerator(.medium)`); tests replace it.
    nonisolated(unsafe) static var emojiPickHaptic: @MainActor () -> Void = {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    /// Parses the bundled emoji file in the background so the keyboard's first sheet opens full
    /// (EK-D5). Once per process; later calls return the cache.
    static func prewarmEmojiKeyboard() {
        Task.detached(priority: .utility) { _ = try? await BundledEmojiRepository.shared.loadCategories() }
    }

    // MARK: SDK types

    /// Rows are values; callbacks are SDK objects. A miss means the row left between render and
    /// tap, and doing nothing is right (CometChatSwiftUI.md §2).
    func forward(_ message: ChatMessage, to handler: ((BaseMessage) -> Void)?) {
        guard let handler, let raw = store.sdkMessage(for: message) else { return }
        handler(raw)
    }

    /// `it.scope == ADMIN / MODERATOR` (`MessageOptionsUtils.kt:249-253`).
    static func groupScope(_ group: CometChatSDK.Group?) -> MessageContext.GroupScope {
        switch group?.scope {
        case .admin: .admin
        case .moderator: .moderator
        default: .participant
        }
    }

    /// `it.owner == loggedInUser.uid` (`MessageOptionsUtils.kt:252`).
    static func isGroupOwner(_ group: CometChatSDK.Group?, loggedInUID: String?) -> Bool {
        guard let owner = group?.owner, let loggedInUID else { return false }
        return owner == loggedInUID
    }
}

/// The connected list's own state (Compose's `remember`ed values, ML `:861-888`, `:1075-1084`) and
/// the callbacks the store's outputs reach — read when the output arrives, as Compose's collector
/// reads the parameter of the composition it runs in.
@MainActor
@Observable
final class MessageListConnectedState {
    /// `goToMessageId` when the integrator passes no binding.
    var internalGoToMessageId: MessageID?
    /// Compose's `highlightedMessageId` (ML `:1083`): the row highlighted after a jump.
    var highlightedMessageId: MessageID?
    /// A quoted message already in the list — Compose scrolls to it without the store (ML `:1203-1214`).
    var quoteTarget: MessageID?
    /// ML `:1075`, `:1079`: hidden by the store's remove events until re-enabled or the chat changes.
    var showConversationStarter = true
    var showConversationSummary = true
    /// ML `:866`: the delete confirmation's message.
    var deleteConfirmation: ChatMessage?
    var imageViewerRequest: MediaViewerRequest?
    var videoViewerRequest: MediaViewerRequest?
    var systemVideoURL: URL?
    /// A local file opened from a file bubble (ICR `openFileAttachment`, `:519-548`).
    var quickLookURL: URL?
    /// What the Share option hands the share sheet (ML `shareMessage`, `:2563-2697`).
    var shareItem: MessageListShareItem?
    /// The satellite on screen — the reaction list, message information, the emoji keyboard or
    /// the flag message (batch plan §2.2; `MessageListSatellites.swift`).
    var sheet: MessageListSheet?
    /// The report dialog's error line — Compose's `showFlagError` (ML `:877`): set on the list's
    /// `.error`, cleared only when the dialog opens or closes, so it stays through a retry (K-10).
    var flagMessageShowError = false
    /// Builds the report dialog's store for a message id; `nil` — the default — lets the dialog make
    /// its own. Tests replace it, so a presented dialog never reaches the SDK.
    @ObservationIgnored var makeFlagMessageStore: ((Int) -> CometChatFlagMessageStore)?
    /// The meeting a Join opened, on the list's own cover when no root presenter is installed.
    @ObservationIgnored let callCover = CallCoverState()
    @ObservationIgnored var onMessagePrivately: ((CometChatSDK.User) -> Void)?
    /// The Share option's fetch in flight — tests wait on it.
    @ObservationIgnored var shareTask: Task<Void, Never>?

    /// One of the store's outputs (ML `:1545-1564`, `:1608-1612`).
    func handle(_ event: MessageListStoreEvent) {
        switch event {
        case .removeConversationStarter: showConversationStarter = false
        case .removeConversationSummary: showConversationSummary = false
        case .messageSenderFetched(let sender): onMessagePrivately?(sender)
        default: break
        }
    }
}
