import UIKit
import CometChatSDK
import CometChatCore

// The list's fluent surface — v5's names (`CometChatMessageList + Properties.swift` at
// origin/master-v5; surface.md §2 UIKit column), the Kotlin toolkit's behaviour behind each.

extension CometChatMessageList {

    // MARK: - Subject (KML `:1632-1767`)

    /// The chat and, for a thread, its root — Kotlin's `setParentMessage` then `setUser` (plan D9). An
    /// agent chat turns swipe-to-reply and the AI features off, hides the sticky date, and shows its
    /// greeting instead of fetching — unless it is a thread, or `loadLastAgentConversation` (`:1632-1700`).
    @discardableResult
    @objc public func set(user: CometChatSDK.User, parentMessage: BaseMessage? = nil) -> Self {
        self.user = user
        self.group = nil
        if let parentMessage { setParent(parentMessage) }
        let isAgent = UserMapper.map(user).isAgentic
        if isAgent {
            disableSwipeToReply = true
            enableConversationStarters = false
            enableSmartReplies = false
            enableConversationSummary = false
        }
        let goTo = pendingGoToMessageID
        store.setUser(user, parentMessageID: effectiveParentID, gotoMessageID: goTo,
                      messagesRequestBuilder: requestBuilderClosure)
        store.setParentMessage(parentMessage ?? self.parentMessage)
        if isAgent {
            if parentMessageId != -1 {
                goTo > 0 ? startJump(goTo) : store.fetchMessages()
            } else if loadLastAgentConversation {
                store.fetchLastAgentConversation()
            } else {
                store.setUIStateEmpty()
            }
        } else if autoFetch {
            fetchInitial(goTo)
        }
        render()
        return self
    }

    /// Kotlin's `setGroup` (`:1707-1740`) — a group is never an agent chat.
    @discardableResult
    @objc public func set(group: CometChatSDK.Group, parentMessage: BaseMessage? = nil) -> Self {
        self.group = group
        self.user = nil
        if let parentMessage { setParent(parentMessage) }
        let goTo = pendingGoToMessageID
        store.setGroup(group, parentMessageID: effectiveParentID, gotoMessageID: goTo,
                       messagesRequestBuilder: requestBuilderClosure)
        store.setParentMessage(parentMessage ?? self.parentMessage)
        if autoFetch { fetchInitial(goTo) }
        render()
        return self
    }

    /// **Deprecated** — Kotlin's `setParentMessageId` (`:1742-1752`): honoured only when no parent
    /// message is set; applies at the next `set(user:)` / `set(group:)`, as Kotlin's field does.
    @available(*, deprecated, message: "Pass the parent message to set(user:parentMessage:) or set(group:parentMessage:).")
    @discardableResult
    @objc public func set(parentMessageId: Int) -> Self {
        self.parentMessageId = parentMessageId
        return self
    }

    /// Kotlin `setParentMessage` (`:1760-1764`): the thread's root and its id; re-supply it when the
    /// parent updates.
    func setParent(_ message: BaseMessage) {
        parentMessage = message
        parentMessageId = message.id
    }

    /// Core's `effectiveParentMessageID` — the message's id wins over the deprecated id (ML `:810`).
    var effectiveParentID: Int {
        MessageListStore.effectiveParentMessageID(parentMessage: parentMessage, parentMessageID: parentMessageId)
    }

    var requestBuilderClosure: (() -> MessagesRequest.MessageRequestBuilder)? {
        messagesRequestBuilder.map { builder in { builder } }
    }

    /// Inside Kotlin's `autoFetch` branch (`:1680-1690`): a jump, the unread start, or the latest page.
    func fetchInitial(_ goTo: Int) {
        if goTo > 0 {
            startJump(goTo)
        } else if startFromUnreadMessages {
            store.fetchMessagesWithUnreadCount()
        } else {
            store.fetchMessages()
        }
    }

    func startJump(_ id: Int) {
        isGoToMessagePending = true
        store.goToMessage(id)
    }

    /// Android's `setViewModel` — render this store instead of the list's own, as the header's
    /// `set(store:)` does. The store's toolkit should be `.uiKit`.
    @discardableResult
    public func set(store: MessageListStore) -> Self {
        eventTask?.cancel()
        observing = false
        self.store = store
        // Kotlin's `setViewModel` pushes the same six values into the new view model (`:1774-1785`).
        store.disableReceipt = disableReceipt
        store.startFromUnreadMessages = startFromUnreadMessages
        store.unreadThreshold = unreadMessageThreshold
        store.disableSoundForMessages = disableSoundForMessages
        store.customSoundForMessages = customSoundForMessages
        store.loadLastAgentConversation = loadLastAgentConversation
        lastPhase = nil
        rows = [:]
        rowOrder = []
        setupViewModel()
        return self
    }

    @discardableResult
    @objc public func set(messagesRequestBuilder: MessagesRequest.MessageRequestBuilder) -> Self {
        self.messagesRequestBuilder = messagesRequestBuilder
        return self
    }

    /// Kotlin `setMessagesTypes` (`:1821-1823`) — the types kept, and **nothing more**: Kotlin's field
    /// has no reader, so the request is built from the Kit's defaults whatever is passed here. Pass a
    /// `MessagesRequest.MessageRequestBuilder` with `setTypes` to filter for real
    /// (android-bugs.md L240).
    @discardableResult
    @objc public func set(messagesTypes: [String]) -> Self {
        self.messagesTypes = messagesTypes
        return self
    }

    /// Kotlin `setMessagesCategories` (`:1830-1832`) — inert, as `set(messagesTypes:)`.
    @discardableResult
    @objc public func set(messagesCategories: [String]) -> Self {
        self.messagesCategories = messagesCategories
        return self
    }

    @discardableResult
    @objc public func set(reactionsRequestBuilder: ReactionsRequestBuilder) -> Self {
        // **Live** (batch plan §6.1 A2; android-bugs.md RL13, a recorded deviation): the Kotlin list
        // stores it and never hands it over (`:3402-3408`); v5 passes it to the sheet (`V5MLR:37-39`).
        self.reactionsRequestBuilder = reactionsRequestBuilder
        return self
    }

    /// v5's bundle for the reaction list sheet the list opens (v5 `CometChatMessageList.swift:135`),
    /// handed whole to the sheet's ``CometChatReactionList/set(configuration:)`` — **live** (batch
    /// plan §6.1 A2; android-bugs.md RL14, a recorded deviation from the Kotlin list).
    @discardableResult
    @objc public func set(reactionListConfiguration: ReactionListConfiguration?) -> Self {
        self.reactionListConfiguration = reactionListConfiguration
        return self
    }

    /// v5's `messageInformationConfiguration`, applied to the screen the Info option opens — **live**
    /// (batch plan §6.1 A2; android-bugs.md MI13).
    @discardableResult
    @objc public func set(messageInformationConfiguration: MessageInformationConfiguration?) -> Self {
        self.messageInformationConfiguration = messageInformationConfiguration
        return self
    }

    /// Android's `enableMultipleAttachments` (`:3458`; bubbles.md B3).
    @discardableResult
    @objc public func set(enableMultipleAttachments: Bool) -> Self {
        self.enableMultipleAttachments = enableMultipleAttachments
        reload()
        return self
    }

    @discardableResult
    @objc public func set(customSoundForMessages: URL) -> Self {
        self.customSoundForMessages = customSoundForMessages
        store.customSoundForMessages = customSoundForMessages
        return self
    }

    // MARK: - Templates and options

    /// v5 `set(templates:)`: the list's templates, replacing any set before.
    @discardableResult
    @objc public func set(templates: [CometChatMessageTemplate]) -> Self {
        self.templates = [:]
        return add(templates: templates)
    }

    /// v5 `add(templates:)`: one per kind, the last wins.
    @discardableResult
    @objc public func add(templates: [CometChatMessageTemplate]) -> Self {
        for template in templates { self.templates[template.kind] = template }
        reload()
        return self
    }

    /// Kotlin's `setOptions` (`:3874-3880`): a non-`nil` answer replaces the menu, unfiltered and
    /// uncoloured (android-bugs.md L97).
    @discardableResult
    @objc public func set(options: ((BaseMessage?) -> [CometChatMessageOption]?)?) -> Self {
        optionsOverride = options
        return self
    }

    /// Kotlin's `addOptions` (`:3886-3892`): appended after the defaults, unfiltered.
    @discardableResult
    @objc public func set(addOptions: ((BaseMessage?) -> [CometChatMessageOption])?) -> Self {
        addOptionsProvider = addOptions
        return self
    }

    // MARK: - Bubble margins (KML `:3495-3523` → `MessageAdapter.kt:1911-1936`)

    /// Kotlin `setBubbleMargin` (`:3495-3497`): both sides at once. A side left at `-1` keeps the row's
    /// own padding; the values **add** to it, as Android's margins add to the row parent's padding.
    ///
    /// **Copied defect:** Kotlin applies the margins where it *creates* a row
    /// (`MessageAdapter.kt:1355-1359`), never at bind, so bubbles already built keep their old margins
    /// until a new row is created. This list matches by not reloading: the margins reach a row the next
    /// time it is configured (android-bugs.md L241).
    @discardableResult
    @objc public func set(bubbleMargin: BubbleMargins?) -> Self {
        leftBubbleMargins = bubbleMargin
        rightBubbleMargins = bubbleMargin
        return self
    }

    /// Kotlin `setLeftBubbleMargin` (`:3508-3510`): incoming rows only.
    @discardableResult
    @objc public func set(leftBubbleMargin: BubbleMargins?) -> Self {
        leftBubbleMargins = leftBubbleMargin
        return self
    }

    /// Kotlin `setRightBubbleMargin` (`:3521-3523`): outgoing rows only.
    @discardableResult
    @objc public func set(rightBubbleMargin: BubbleMargins?) -> Self {
        rightBubbleMargins = rightBubbleMargin
        return self
    }

    /// The margins a row of `alignment` takes — a centred row takes none (`MessageAdapter.kt:1358`).
    func bubbleMargins(for alignment: MessageBubbleAlignment) -> BubbleMargins? {
        switch alignment {
        case .left: leftBubbleMargins
        case .right: rightBubbleMargins
        case .center: nil
        }
    }

    // MARK: - Slots

    @discardableResult
    @objc public func set(loadingView: UIView?) -> Self { customLoadingView = loadingView; renderState(force: true); return self }
    @discardableResult
    @objc public func set(emptyView: UIView?) -> Self { customEmptyView = emptyView; renderState(force: true); return self }
    @discardableResult
    @objc public func set(errorView: UIView?) -> Self { customErrorView = errorView; renderState(force: true); return self }

    /// Kotlin's `setHeaderView` (`:3715-3724`): fixed above the list.
    @discardableResult
    @objc public func set(headerView: UIView?) -> Self {
        headerViewContainer.arrangedSubviews.forEach { $0.removeFromSuperview() }
        if let headerView { headerViewContainer.addArrangedSubview(headerView) }
        headerViewContainer.isHidden = hideHeaderView || headerView == nil
        return self
    }

    /// Kotlin's `setFooterView` (`:3731-3740`): fixed below the list. The AI panels take the same
    /// region (Kotlin attaches them to the footer container, `:1311-1400`).
    @discardableResult
    @objc public func set(footerView: UIView?) -> Self {
        footerViewContainer.arrangedSubviews.forEach { $0.removeFromSuperview() }
        if let footerView { footerViewContainer.addArrangedSubview(footerView) }
        footerViewContainer.isHidden = hideFooterView || footerView == nil
        return self
    }

    /// **Inert**, as Kotlin's `setNewMessageIndicatorView` (`:3774-3777`, a `TODO`): the view is kept
    /// and never shown; the default indicator stays (android-bugs.md L209).
    @discardableResult
    @objc public func set(newMessageIndicatorView: UIView?) -> Self {
        customNewMessageIndicatorView = newMessageIndicatorView
        return self
    }

    // MARK: - Callbacks (v5's six)

    @discardableResult
    @objc public func set(onThreadRepliesClick: ((_ message: BaseMessage, _ template: CometChatMessageTemplate) -> Void)?) -> Self {
        self.onThreadRepliesClick = onThreadRepliesClick
        return self
    }

    @discardableResult
    @objc public func set(onReactionClick: ((_ reaction: ReactionCount, _ message: BaseMessage?) -> Void)?) -> Self {
        self.onReactionClick = onReactionClick
        return self
    }

    /// v5's reaction-list row — raised by the reaction list sheet the list opens, with the delegate's
    /// `onReactionListItemClick(reaction:message:)`: both fire.
    @discardableResult
    @objc public func set(onReactionListItemClick: ((_ reaction: CometChatSDK.Reaction, _ message: BaseMessage?) -> Void)?) -> Self {
        self.onReactionListItemClick = onReactionListItemClick
        return self
    }

    @discardableResult
    @objc public func set(onError: @escaping (_ error: CometChatException) -> Void) -> Self {
        self.onError = onError
        return self
    }

    @discardableResult
    @objc public func set(onLoad: @escaping (_ messages: [BaseMessage]) -> Void) -> Self {
        self.onLoad = onLoad
        return self
    }

    @discardableResult
    @objc public func set(onEmpty: @escaping () -> Void) -> Self {
        self.onEmpty = onEmpty
        return self
    }

    // MARK: - Callbacks (the Kotlin toolkit's)

    /// Kotlin `setOnItemClick` (`:3795`).
    @discardableResult
    @objc public func set(onItemClick: ((_ message: BaseMessage, _ position: Int) -> Void)?) -> Self {
        self.onItemClick = onItemClick
        return self
    }

    /// Kotlin `setOnItemLongClick` (`:3800`) — raised after the menu opens.
    @discardableResult
    @objc public func set(onItemLongClick: ((_ message: BaseMessage, _ position: Int) -> Void)?) -> Self {
        self.onItemLongClick = onItemLongClick
        return self
    }

    /// Kotlin `setOnMessagePrivately` (`:3818`) — "Message privately" fetched its sender.
    @discardableResult
    @objc public func set(onMessagePrivately: ((_ user: CometChatSDK.User) -> Void)?) -> Self {
        self.onMessagePrivately = onMessagePrivately
        return self
    }

    /// Kotlin `setOnReactionLongClick` (`:3826`).
    @discardableResult
    @objc public func set(onReactionLongClick: ((_ message: BaseMessage, _ reaction: String) -> Void)?) -> Self {
        self.onReactionLongClick = onReactionLongClick
        return self
    }

    /// Kotlin `setOnAddMoreReactionsClick` (`:3830`) — the "+N" chip.
    @discardableResult
    @objc public func set(onAddMoreReactionsClick: ((_ message: BaseMessage) -> Void)?) -> Self {
        self.onAddMoreReactionsClick = onAddMoreReactionsClick
        return self
    }

    /// Kotlin `setMessageOptionClickListener` (`:3848`) — every option, built in or not, after the
    /// list's own handling (`invokeMessageOptionClick`, `:3954-3977`).
    @discardableResult
    @objc public func set(onMessageOptionClick: ((_ message: BaseMessage, _ optionID: String, _ optionName: String) -> Void)?) -> Self {
        self.onMessageOptionClick = onMessageOptionClick
        return self
    }

    /// Kotlin `setQuickReactionClickListener` (`:3900`); with none, a quick reaction is added.
    @discardableResult
    @objc public func set(onQuickReactionClick: ((_ message: BaseMessage, _ reaction: String) -> Void)?) -> Self {
        self.onQuickReactionClick = onQuickReactionClick
        return self
    }

    /// Kotlin `setEmojiPickerClick` (`:3923`) — the menu's add-reaction button. Set, it **replaces**
    /// the emoji keyboard (android-bugs.md EK2); unset, the menu closes and the keyboard opens in a
    /// 400 pt sheet.
    ///
    /// Kotlin's order (`:4475-4482`; EK24): the closure runs **while the menu is still presented**,
    /// and the menu is dismissed after it returns. A host that presents its own picker from inside
    /// the closure must present from the top presented controller (the menu), or after the menu has
    /// gone — a controller presented on the list's host at that moment is refused by UIKit.
    @discardableResult
    @objc public func set(onEmojiPickerClick: (() -> Void)?) -> Self {
        self.onEmojiPickerClick = onEmojiPickerClick
        return self
    }

    // MARK: - Formatting

    /// A tapped mention in a text bubble. The integrator's mentions formatter hears it first —
    /// `onMentionAllClick` for mention-all, `onMentionClick` with the mentioned `User` otherwise
    /// (v5's `set(onMentionClicked:)`) — and then a user mention opens that user's chat: `OpenChat`
    /// on the bus, as the React UI Kit does (GA plan D5; android-bugs.md L313). Mention-all opens
    /// nothing.
    func mentionTapped(_ mention: CometChatMention, in message: ChatMessage) {
        let formatter = store.textFormatters.lazy.compactMap { $0 as? CometChatMentionsFormatter }.first
        if mention.isMentionAll {
            formatter?.onMentionAllClick?()
            return
        }
        guard let uid = mention.uid else { return }
        if let onMentionClick = formatter?.onMentionClick,
           let user = store.sdkMessage(for: message)?.mentionedUsers.first(where: { $0.uid == uid }) {
            onMentionClick(user)
        }
        store.openChat(forMentionedUID: uid, in: message)
    }

    @discardableResult
    public func set(textFormatters: [any CometChatTextFormatter]) -> Self {
        store.textFormatters = textFormatters
        return self
    }

    /// Kotlin `setMentionAllLabelId` (`:2168-2180`): the mention-all id and label the default mentions
    /// formatter matches; ignored with `disableMentionAll`.
    @discardableResult
    @objc public func setMentionAllLabel(_ id: String, _ label: String) -> Self {
        mentionAllLabelID = id
        mentionAllLabel = label
        if !disableMentionAll, !id.isEmpty, !label.isEmpty { store.mentionAllID = id }
        return self
    }

    @discardableResult
    public func set(datePattern: ((_ timestamp: Int?) -> String)?) -> Self { self.datePattern = datePattern; reload(); return self }
    @discardableResult
    public func set(timePattern: ((_ timestamp: Int?) -> String)?) -> Self { self.timePattern = timePattern; reload(); return self }
    @discardableResult
    public func set(dateSeparatorPattern: ((_ timestamp: Int?) -> String)?) -> Self {
        self.dateSeparatorPattern = dateSeparatorPattern
        reload()
        return self
    }

    // MARK: - AI

    @discardableResult
    @objc public func set(smartRepliesKeywords: [String]) -> Self {
        store.smartRepliesKeywords = smartRepliesKeywords
        return self
    }

    /// v5's seconds (default 10); the store takes Kotlin's milliseconds.
    @discardableResult
    @objc public func set(smartRepliesDelayDuration: Int) -> Self {
        store.smartRepliesDelay = smartRepliesDelayDuration * 1000
        return self
    }

    /// Kotlin `setStreamingSpeed` (`:2542-2556`): the delay between streamed characters, in
    /// milliseconds — applied to the agent chat's stream service **only if it exists already**, so a
    /// call before `set(user:)` is kept and never applied (android-bugs.md L211).
    @discardableResult
    @objc public func set(streamingSpeed: Int) -> Self {
        self.streamingSpeed = streamingSpeed
        store.aiStreamService?.setStreamDelay(streamingSpeed)
        return self
    }

    /// v5 `set(suggestedMessages:)` — Kotlin `setAIAssistantSuggestedMessages` (`:2424`).
    @discardableResult
    @objc public func set(suggestedMessages: [String]) -> Self {
        self.suggestedMessages = suggestedMessages
        renderState(force: true)
        return self
    }

    /// v5 `set(emptyChatAIGreetingView:)` — Kotlin `setAIAssistantEmptyChatGreetingView` (`:2385`).
    @discardableResult
    @objc public func set(emptyChatAIGreetingView: UIView) -> Self {
        self.emptyChatAIGreetingView = emptyChatAIGreetingView
        renderState(force: true)
        return self
    }

    @discardableResult
    @objc public func set(loadLastAgentConversation: Bool) -> Self {
        self.loadLastAgentConversation = loadLastAgentConversation
        return self
    }

    // MARK: - Commands (v5's; `Void`, not `Self` — surface.md §1)

    @objc public func connect() { store.connectListeners() }
    @objc public func disconnect() { store.disconnectListeners() }

    @objc public func add(message: BaseMessage) { store.addMessage(message) }
    @objc public func update(message: BaseMessage) { store.updateMessage(message) }
    @objc public func remove(message: BaseMessage) { store.removeMessage(message) }

    /// Deletes on the server, then updates the row (plan D8).
    @objc public func delete(message: BaseMessage) {
        guard let value = store.messages.first(where: { $0.id == message.id }) else { return }
        store.deleteMessage(value)
    }

    @objc public func clearList() { store.clear() }

    /// Kotlin `scrollToBottom` (`:4601-4620`): with newer pages still unfetched, the latest page is
    /// fetched again; otherwise the list scrolls to its last row.
    @objc public func scrollToBottom(isAnimated: Bool = true) {
        newMessageCount = 0
        isGoToMessagePending = false
        newMessageIndicator.isHidden = true
        if store.hasMoreNewMessages {
            store.clear()
            store.clearScrollToMessage()
            store.fetchMessages()
        } else {
            scrollToLastItem(animated: isAnimated)
        }
    }

    @objc public func scrollToLastVisibleCell() {
        guard let last = tableView.indexPathsForVisibleRows?.max() else { return }
        tableView.scrollToRow(at: last, at: .bottom, animated: true)
    }

    /// Kotlin `gotoMessage` (`:4559-4570`): before `set(user:)` / `set(group:)` the id waits for them;
    /// after, the list jumps now — scroll and highlight when held, else a window fetch.
    @objc public func goToMessage(withId id: Int, highlight: Bool = true) {
        guard id != 0 else { return }
        pendingGoToMessageID = id
        guard user != nil || group != nil else { return }
        if highlight {
            navigateToMessage(id)
        } else if let index = rowOrder.firstIndex(where: { rows[$0]?.message?.id == id }) {
            tableView.scrollToRow(at: IndexPath(row: index, section: 0), at: .middle, animated: false)
        } else {
            isGoToMessagePending = true
            store.goToMessage(id, highlight: false)
        }
    }

    @objc public func isEmpty() -> Bool { store.messages.isEmpty }
}
