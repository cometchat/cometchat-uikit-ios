//
//  MessageListViewModel.swift
 
//
//  Created by Pushpsen Airekar on 01/12/22.
//

import Foundation
import CometChatSDK


protocol MessageListViewModelProtocol {
    var user: CometChatSDK.User? { get set }
    var group: CometChatSDK.Group? { get set }
    var parentMessage: CometChatSDK.BaseMessage? { get set }
    var selectedMessages: [CometChatSDK.BaseMessage] { get set }
    var messagesRequestBuilder: CometChatSDK.MessagesRequest.MessageRequestBuilder { get set }
    var messages: [(date: Date, messages: [BaseMessage])] { get set }
    var reload: (() -> Void)? { get set }
    var streamingSpeed: Int? { get set }
    var newMessageReceived: ((_ message: BaseMessage) -> Void)? { get set }
    var appendAtIndex: ((_ section: Int, _ row: Int, _ baseMessage: BaseMessage, _ isNewSectionAdded: Bool) -> Void)? { get set }
    var updateAtIndex: ((Int, Int, BaseMessage) -> Void)? { get set }
    var updateReceiptAtIndex: ((Int, Int, BaseMessage) -> Void)? { get set }
    var deleteAtIndex: ((Int, Int, BaseMessage) -> Void)? { get set }
    var failure: ((CometChatSDK.CometChatException) -> Void)? { get set }
    func fetchNextMessages()
    func fetchPreviousMessages(completion: (() -> Void)?)
    func fetchUnreadMessageCount()

    var messagesRequest: MessagesRequest? { get set }
    var messageBubbleStyle: (incoming: MessageBubbleStyle, outgoing: MessageBubbleStyle) { get set }
    var actionBubbleStyle: GroupActionBubbleStyle { get set }
    var callActionBubbleStyle: CallActionBubbleStyle { get set }
    var additionalConfiguration: AdditionalConfiguration { get set }
    var textFormatters: [CometChatTextFormatter] { get set }
    var templates: [String: CometChatMessageTemplate] { get set }
    var threadedPArentMessageId: Int { get set }
    var hasFetchedMessagesBefore: Bool { get set }
    var isAllMessagesFetchedInNext: Bool { get set }
    var isAllMessagesFetchedInPrevious: Bool { get set }
    var isFetchingNext: Bool { get set }
    var isUIUpdating: Bool { get set }
    var disableSwipeToReply: Bool { get set }
    var hideCopyMessageOption: Bool { get set }
    var hideDeleteMessageOption: Bool { get set }
    var hideEditMessageOption: Bool { get set }
    var hideFlagMessageOption: Bool { get set }
    var hideMessageInfoOption: Bool { get set }
    var hideMessagePrivatelyOption: Bool { get set }
    var hidePinMessageOption: Bool { get set }
    var hideReactionOption: Bool { get set }
    var hideReplyInThreadOption: Bool { get set }
    var hideReplyMessageOption: Bool { get set }
    var hideSaveMessageOption: Bool { get set }
    var hideShareMessageOption: Bool { get set }
    var hideTranslateMessageOption: Bool { get set }
    var showMarkAsUnreadOption: Bool { get set }
    var enableMultipleAttachments: Bool { get set }
    var enablePinMessage: Bool { get set }
    var enableSaveMessage: Bool { get set }

    var ccMessageSent: ((_ message: BaseMessage, _ status: MessageStatus) -> Void)? { get set }
    var deleteBatch: (([(section: Int, row: Int, msg: BaseMessage)], [Int]) -> Void)? { get set }
    var hideBottomSpinner: (() -> Void)? { get set }
    var onFirstMessageFetch: (() -> Void)? { get set }
    var updateConversationCount: (() -> Void)? { get set }
    var hideHeaderView: ((Bool) -> Void)? { get set }
    var hideFooterView: ((Bool) -> Void)? { get set }
    var setHeaderView: ((UIView) -> Void)? { get set }
    var setFooterView: ((UIView) -> Void)? { get set }
    var scrollToMessageId: ((Int, Bool) -> Void)? { get set }
    var captureAnchorMessageId: (() -> Int?)? { get set }
    var restoreAnchor: ((Int) -> Void)? { get set }
    var didCompleteFetchNextWithMetrics: ((_ oldOffsetY: CGFloat, _ oldContentHeight: CGFloat) -> Void)? { get set }
    var willStartFetchNext: (() -> Void)? { get set }

    func connect()
    func disconnect()
    func set(group: Group, messagesRequestBuilder: CometChatSDK.MessagesRequest.MessageRequestBuilder?, parentMessage: BaseMessage?)
    func set(user: User, messagesRequestBuilder: CometChatSDK.MessagesRequest.MessageRequestBuilder?, parentMessage: BaseMessage?, withParent: Bool)
    func set(messagesRequestBuilder: CometChatSDK.MessagesRequest.MessageRequestBuilder)
    func fetchNextMessagesForPagination(completion: ((Int) -> ())?)
    func getConversation(conversationWith: String, conversationType: CometChat.ConversationType, completion: @escaping(Conversation?) -> ())
    func getIndexPath(for message: BaseMessage) -> IndexPath?
    func getTemplate(for message: BaseMessage) -> CometChatMessageTemplate?
    func goToMessage(messageId: Int)
    func indexPathForMessageId(_ id: Int) -> IndexPath?
    func loadLastAgentConversation(didLoad: @escaping (Bool, Int) -> Void)
    func markConversationAsRead(_ conversationWith: String, _ conversationType: CometChat.ReceiverType)
    func markMessageAsUnread(_ message: BaseMessage, completion: @escaping(Conversation) -> (), failure: @escaping() -> ())
    func removeMarkedFailedStreamMessages()
    @discardableResult func add(message: BaseMessage) -> Self
    @discardableResult func update(message: BaseMessage) -> Self
    @discardableResult func updatePinSaveState(message: BaseMessage) -> Self
    @discardableResult func delete(message: BaseMessage) -> Self
    @discardableResult func remove(message: BaseMessage) -> Self
    @discardableResult func clearList() -> Self
    func isMessageAlreadyLoaded(_ id: Int) -> Bool
    func messageAt(indexPath: IndexPath) -> BaseMessage?
    func applyThreadSubscription(parentMessageId: Int, isSubscribed: Bool)
}

extension MessageListViewModelProtocol {
    func fetchPreviousMessages() { fetchPreviousMessages(completion: nil) }
    func fetchNextMessagesForPagination() { fetchNextMessagesForPagination(completion: nil) }
    func set(user: User, messagesRequestBuilder: CometChatSDK.MessagesRequest.MessageRequestBuilder?) {
        set(user: user, messagesRequestBuilder: messagesRequestBuilder, parentMessage: nil, withParent: false)
    }
    func set(group: Group, messagesRequestBuilder: CometChatSDK.MessagesRequest.MessageRequestBuilder?) {
        set(group: group, messagesRequestBuilder: messagesRequestBuilder, parentMessage: nil)
    }
}

open class MessageListViewModel: NSObject, MessageListViewModelProtocol {
    
    var scrollToMessageId: ((Int, Bool) -> Void)?

    var gotoMessageId: Int = 0
    var gotoMessage: BaseMessage?
    private var hasMorePreviousMessages: Bool = true
    private var hasMoreNewMessages: Bool = true

    
    var threadedPArentMessageId: Int = 0
    var deleteBatch: (([(section: Int, row: Int, msg: BaseMessage)], [Int]) -> Void)?

    var group: CometChatSDK.Group?
    var user: CometChatSDK.User?
    var parentMessage: CometChatSDK.BaseMessage?
    var quotedMessage: CometChatSDK.BaseMessage?
    var messages: [(date: Date, messages: [CometChatSDK.BaseMessage])] = []
    var selectedMessages: [CometChatSDK.BaseMessage] = []
    var messagesRequestBuilder: CometChatSDK.MessagesRequest.MessageRequestBuilder
    var messageActionRequestBuilder = MessagesRequest.MessageRequestBuilder().build()
    var messageNextRequestBuilder = MessagesRequest.MessageRequestBuilder().build()
    var messagesRequest: MessagesRequest?
    var messagesNextRequest: MessagesRequest?
    var messagesNextRequestPagination: MessagesRequest?
    private var filterMessagesRequest: MessagesRequest?
    var reload: (() -> Void)?
    var hideBottomSpinner: (() -> Void)?
    var pushTableView: (() -> Void)?
    var onFirstMessageFetch: (() -> Void)?
    var newMessageReceived: ((_ message: BaseMessage) -> Void)?
    var ccMessageSent: ((_ message: BaseMessage, _ status: MessageStatus) -> Void)?
    var appendAtIndex: ((_ section: Int, _ row: Int, _ baseMessage: BaseMessage, _ isNewSectionAdded: Bool) -> Void)?

    var updateAtIndex: ((Int, Int, BaseMessage) -> Void)?
    var updateReceiptAtIndex: ((Int, Int, BaseMessage) -> Void)?
    var updateConversationCount: (() -> Void)?
    var deleteAtIndex: ((Int, Int, BaseMessage) -> Void)?
    var hideHeaderView: ((Bool) -> Void)?
    var hideFooterView: ((Bool) -> Void)?
    var setHeaderView: ((UIView) -> Void)?
    var setFooterView: ((UIView) -> Void)?
    var appendMessagesAtTop: ((Int, Int) -> Void)?
    var failure: ((CometChatSDK.CometChatException) -> Void)?
    var unReadMessageCount: Int?
    private var disableReceipt: Bool = false
    private var disableReaction: Bool = false
    var currentRandomDate = Date().timeIntervalSinceReferenceDate
    var isAllMessagesFetchedInPrevious = false
    var isAllMessagesFetchedInNext = false
    var cellHeight = [IndexPath: CGFloat]()
    
    // In MessageListViewModel
    var isFetchingNext = false

    var isUIUpdating: Bool = false
    /// Moves on every jump to a message. A page read that started before the jump belongs to the
    /// window being left, so its answer is dropped (a stale older page landed in the jumped-to window).
    internal var readGeneration = 0
    var templates = [String: CometChatMessageTemplate]()
    var hideDeletedMessages: Bool = false
    var hasFetchedMessagesBefore = false
    var additionalConfiguration = AdditionalConfiguration()

    var placeholder: StreamMessage?
    var streamPlaceholderRunId: Int?
    var isThinkingHidden = false
    
    var currentConversation: Conversation?
    
    var messageBubbleStyle = CometChatMessageBubble.style {
        didSet {
            additionalConfiguration.messageBubbleStyle = messageBubbleStyle
        }
    }
    var actionBubbleStyle = CometChatMessageBubble.actionBubbleStyle {
        didSet {
            additionalConfiguration.actionBubbleStyle = actionBubbleStyle
        }
    }
    var callActionBubbleStyle = CometChatMessageBubble.callActionBubbleStyle {
        didSet {
            additionalConfiguration.callActionBubbleStyle = callActionBubbleStyle
        }
    }
    
    var textFormatters = ChatConfigurator.getDataSource().getTextFormatters() {
        didSet {
            additionalConfiguration.textFormatter = textFormatters
        }
    }
    
    public var hideReplyInThreadOption: Bool = false{
        didSet{
            additionalConfiguration.hideReplyInThreadOption = hideReplyInThreadOption
        }
    }
    public var enablePinMessage: Bool = false{
        didSet{
            additionalConfiguration.enablePinMessage = enablePinMessage
        }
    }
    public var hidePinMessageOption: Bool = false{
        didSet{
            additionalConfiguration.hidePinMessageOption = hidePinMessageOption
        }
    }
    public var enableSaveMessage: Bool = false{
        didSet{
            additionalConfiguration.enableSaveMessage = enableSaveMessage
        }
    }
    public var hideSaveMessageOption: Bool = false{
        didSet{
            additionalConfiguration.hideSaveMessageOption = hideSaveMessageOption
        }
    }
    public var hideFlagMessageOption: Bool = false{
        didSet{
            additionalConfiguration.hideFlagMessageOption = hideFlagMessageOption
        }
    }
    public var hideTranslateMessageOption: Bool = false{
        didSet{
            additionalConfiguration.hideTranslateMessageOption = hideTranslateMessageOption
        }
    }
    public var hideEditMessageOption: Bool = false{
        didSet{
            additionalConfiguration.hideEditMessageOption = hideEditMessageOption
        }
    }
    public var hideDeleteMessageOption: Bool = false{
        didSet{
            additionalConfiguration.hideDeleteMessageOption = hideDeleteMessageOption
        }
    }
    public var hideReactionOption: Bool = false{
        didSet{
            additionalConfiguration.hideReactionOption = hideReactionOption
        }
    }
    public var hideMessagePrivatelyOption: Bool = false{
        didSet{
            additionalConfiguration.hideMessagePrivatelyOption = hideMessagePrivatelyOption
        }
    }
    public var hideCopyMessageOption: Bool = false{
        didSet{
            additionalConfiguration.hideCopyMessageOption = hideCopyMessageOption
        }
    }
    public var hideReplyMessageOption: Bool = false{
        didSet{
            additionalConfiguration.hideReplyMessageOption = hideReplyMessageOption
        }
    }
    public var disableSwipeToReply: Bool = false
    
    public var hideMessageInfoOption: Bool = false{
        didSet{
            additionalConfiguration.hideMessageInfoOption = hideMessageInfoOption
        }
    }
    public var hideShareMessageOption: Bool = false{
        didSet{
            additionalConfiguration.hideShareMessageOption = hideShareMessageOption
        }
    }
    
    /// Sets streaming delay in milliseconds (e.g. 100 = smooth, 200 = slow)
    public var streamingSpeed: Int? {
        didSet { setupStreamingSpeedIfNeeded() }
    }
    
    private var pendingAIMessages: [Int: AIAssistantMessage] = [:]
    /// Run ids this list's stream bubbles buffer replies under, when they differ from the placeholder's.
    private var bubbleStreamRunIds: Set<Int> = []

    public var showMarkAsUnreadOption: Bool = true{
        didSet{
            additionalConfiguration.showMarkAsUnreadOption = showMarkAsUnreadOption
        }
    }

    /// When true (default), messages that carry attachments render with the new
    /// per-type batch bubbles (Images/Video/Audios/Files). When false, they fall back
    /// to the deprecated single-attachment bubbles.
    public var enableMultipleAttachments: Bool = true{
        didSet{
            additionalConfiguration.enableMultipleAttachments = enableMultipleAttachments
        }
    }

    /// Seam over the non-hermetic SDK request/response calls (fetch pages, unread
    /// counts, logged-in user). Defaults to the live SDK-backed implementation so
    /// existing callers are unaffected; tests inject a fake.
    internal var service: MessageListServicing

    /// Seam over the listener registries, so `connect()`/`disconnect()` symmetry is
    /// assertable without a live SDK. Defaults to the real registrar.
    internal var listeners: ListenerRegistering = SDKListenerRegistrar.shared

    /// What this list remembers for the offline (ON) path. Empty and unused while offline is off.
    internal let offline = MessageListOfflineState()

    /// Offline ON: a notice for the screen to show (a removed unsent message, a full queue, lost
    /// unsent messages). Never fired while offline is off.
    internal var onOfflineNotice: ((OfflineNotice) -> Void)?
    /// Runs a block later on the main queue. A seam so a test need not wait.
    internal var offlineAfter: (TimeInterval, DispatchWorkItem) -> Void = { delay, work in
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    /// Offline ON: `getMessageDetails`, two-phase. A seam so a test can answer each phase.
    internal var offlineMessageDetails: (Int, MessageDetailsListener) -> Void = { id, listener in
        CometChat.getMessageDetails(id, listener: listener)
    }

    /// Offline ON: a jump or start-from-unread target could not be anchored (not cached, and the
    /// server has no answer). The screen drops its jump state: loading view, unread separator.
    internal var onOfflineJumpUnavailable: (() -> Void)?

    /// Offline ON: a read ended with the not-connected error over saved messages.
    internal var onOfflineNotConnected: (() -> Void)?

    /// Offline ON: a read the user or app started failed online while rows are on screen. The rows stay
    /// and no error view shows; the screen only reports it to `onError` (D84 rule 5). A not-connected
    /// failure over rows reports nothing (rule 2).
    internal var onOfflineReadFailed: ((CometChatException) -> Void)?

    /// Offline ON, D84 rule 9: the connection is back and the older "Connect to load more" edge loads its
    /// page once by itself. The screen does what a tap on the edge does and calls back when the read has
    /// settled.
    internal var onOfflineLoadOlderEdge: ((_ settled: @escaping () -> Void) -> Void)?

    /// Offline ON, D84 rule 9: as `onOfflineLoadOlderEdge`, for the newer edge.
    internal var onOfflineLoadNewerEdge: (() -> Void)?

    /// Offline ON: the connection is back and the error view is going to read once more; the screen
    /// takes the error view down and shows the loader (D83).
    internal var onOfflineReloadAfterError: (() -> Void)?

    /// Offline ON: whether the reader is at the bottom of the list (the view answers). Unset means yes.
    internal var offlineIsAtBottom: (() -> Bool)?

    /// Offline ON: a refresh after a partial sync found more missed than one page; the screen offers
    /// "jump to latest" and calls `offlineApplyLatestWindow()` on tap.
    internal var onOfflineJumpToLatest: (() -> Void)?

    /// Offline ON: a Delete or Retry of an unsent row that the SDK refused, the server delete it
    /// fell back to, or a refused delete of a sent message or reaction (BUG-3); the screen shows
    /// today's error notice and leaves the row as it is.
    internal var onOfflineActionError: ((CometChatException) -> Void)?

    /// The Chat SDK offline surface the unsent-row actions use. A seam for tests.
    internal var offlineSDK: OfflineSDK = LiveOfflineSDK.shared

    /// Asks whether offline is on (`OfflineGate.isOn`). A seam for tests.
    internal var offlineGate: () -> Bool = { OfflineGate.isOn() }

    public override init() {
        messagesRequestBuilder = MessagesRequest.MessageRequestBuilder()
        service = LiveMessageListService()
        isUIUpdating = true
        messages = []
        super.init()
        setUpDefaultTemplate()
        
        // Clean up stream state for agentic users when needed
        if let user = user, user.isAgentic && parentMessage?.id == 0 {
            isUIUpdating = false
            messages.removeAll()
            // Only this list's own runs: a process-wide cleanupAll() would also stop
            // a reply streaming in another chat.
            stopOwnedStreams()
            return
        }
    }

    /// Test/internal seam: inject a custom service. Mirrors the default init but
    /// skips the agentic stream-cleanup branch (which needs a configured user).
    internal init(service: MessageListServicing) {
        messagesRequestBuilder = MessagesRequest.MessageRequestBuilder()
        self.service = service
        isUIUpdating = true
        messages = []
        super.init()
        setUpDefaultTemplate()
    }

    func set(group: Group, messagesRequestBuilder: CometChatSDK.MessagesRequest.MessageRequestBuilder?, parentMessage: BaseMessage? = nil) {
        self.group = group
        self.parentMessage = parentMessage
        self.messagesRequestBuilder = messagesRequestBuilder?.set(guid: group.guid).setParentMessageId(parentMessageId: parentMessage?.id ?? 0) ?? MessagesRequest.MessageRequestBuilder()
            .set(guid: group.guid)
            .hideReplies(hide: true)
            .setParentMessageId(parentMessageId: parentMessage?.id ?? 0)
            .set(types: ChatConfigurator.getDataSource().getAllMessageTypes() ?? [])
            .set(categories: ChatConfigurator.getDataSource().getAllMessageCategories() ?? [])
        self.messagesRequest = self.messagesRequestBuilder.build()
        self.offline.baseAnchorMessageId = self.messagesRequest?.messageID ?? 0
        self.fetchUnreadMessageCount()
    }
        
    func set(user: User, messagesRequestBuilder: CometChatSDK.MessagesRequest.MessageRequestBuilder?, parentMessage: BaseMessage? = nil, withParent: Bool = false) {
        self.user = user
        self.parentMessage = parentMessage
        var builder = messagesRequestBuilder?
            .set(uid: user.uid ?? "")
            .setParentMessageId(parentMessageId: parentMessage?.id ?? 0)
            .set(types: ChatConfigurator.getDataSource().getAllMessageTypes() ?? [])
            .set(categories: ChatConfigurator.getDataSource().getAllMessageCategories() ?? [])
        ?? MessagesRequest.MessageRequestBuilder()
            .set(uid: user.uid ?? "")
            .hideReplies(hide: true)
            .setParentMessageId(parentMessageId: parentMessage?.id ?? 0)
            .set(types: ChatConfigurator.getDataSource().getAllMessageTypes() ?? [])
            .set(categories: ChatConfigurator.getDataSource().getAllMessageCategories() ?? [])

        if withParent {
            builder = builder.set(withParent: true)
        }
        self.messagesRequestBuilder = builder
        self.messagesRequest = self.messagesRequestBuilder.build()
        self.offline.baseAnchorMessageId = self.messagesRequest?.messageID ?? 0
        self.fetchUnreadMessageCount()
    }
    
    func set(messagesRequestBuilder: CometChatSDK.MessagesRequest.MessageRequestBuilder) {
        if let user = user {
            self.messagesRequestBuilder = messagesRequestBuilder.set(uid: user.uid ?? "").setParentMessageId(parentMessageId: parentMessage?.id ?? 0)
            self.messagesRequest = self.messagesRequestBuilder.build()
            self.offline.baseAnchorMessageId = self.messagesRequest?.messageID ?? 0
        } else if let group = group {
            self.messagesRequestBuilder = messagesRequestBuilder.set(guid: group.guid).setParentMessageId(parentMessageId: parentMessage?.id ?? 0)
            self.messagesRequest = self.messagesRequestBuilder.build()
            self.offline.baseAnchorMessageId = self.messagesRequest?.messageID ?? 0
        }
    }
    
    func isMessageAlreadyLoaded(_ id: Int) -> Bool {
        return messages
            .flatMap { $0.messages }
            .contains(where: { $0.id == id })
    }
    
    // MARK: - Mark as unread flow
    
    func getConversation(conversationWith: String, conversationType: CometChat.ConversationType, completion: @escaping(Conversation?) -> ()) {
        // Offline ON (read once): the cached conversation answers first, so a chat opened by id works
        // without a connection.
        if OfflineGate.isOn() {
            offlineGetConversation(conversationWith: conversationWith, conversationType: conversationType, completion: completion)
            return
        }
        CometChat.getConversation(
            conversationWith: conversationWith,
            conversationType: conversationType,
            onSuccess: { [weak self] conversation in
                guard let this = self else { return }
                this.currentConversation = conversation
                completion(conversation)
            },
            onError: { error in
                CometChatLogger.error("Error fetching conversation: \(error?.errorDescription ?? "")")
                completion(nil)
            }
        )
    }
    
    func markConversationAsRead(_ conversationWith: String, _ conversationType: CometChat.ReceiverType) {
        CometChat.markConversationAsRead(
            conversationWithId: conversationWith,
            receiverType: conversationType
        ) { message in
            CometChatLogger.debug("\(message)")
            if let currentConversation = self.currentConversation {
                currentConversation.unreadMessageCount = 0
                currentConversation.lastReadMessageId = 0
                CometChatConversationEvents.ccUpdateConversation(conversation: currentConversation)
            }
        } onError: { error in
            CometChatLogger.error("Error marking conversation as read: \(error.errorDescription)")
            // Offline ON: the read could not reach the server (opened offline). Remember it; the hub
            // sends one markAsRead after the next sync so the badge does not come back (AC-7.4).
            if OfflineGate.isOn() {
                OfflineHub.shared.rememberReadWhileOffline(id: conversationWith, type: conversationType)
            }
        }
    }
    
    func markMessageAsUnread(_ message: BaseMessage, completion: @escaping(Conversation) -> (), failure: @escaping() -> ()) {
        CometChat.markMessageAsUnread(baseMessage: message) { conversation in
            CometChatConversationEvents.ccUpdateConversation(conversation: conversation)
            completion(conversation)
        } onError: { error in
            CometChatLogger.error("\(error?.errorDescription ?? "")")
            failure()
        }
    }
    
    // MARK: - Load Last Agent Conversation

    /// Attempts to load the most recent agent conversation thread for the current
    /// AI agent user.
    ///
    /// Agent chats are modelled as threads: the first user message of a session becomes
    /// the thread parent and every later turn is a reply to it. To find the latest
    /// session we fetch the top-level (session-starter) messages with `hideReplies: true`,
    /// pick the most recent one, and then reconfigure the request builder to load that
    /// thread (`parentMessageId`, `hideReplies: false`, `withParent: true`).
    ///
    /// - Parameter didLoad: Invoked with `(true, parentMessageId)` when a previous
    ///   conversation was found and the view model has been configured to load it.
    ///   Invoked with `(false, 0)` when the user is not an agent, no previous
    ///   conversation exists, or the fetch fails — the caller should then fall back to
    ///   starting a new agent chat.
    /// Retained reference for the last-agent-conversation request to prevent premature deallocation.
    private var lastAgentConversationRequest: MessagesRequest?
    
    func loadLastAgentConversation(didLoad: @escaping (Bool, Int) -> Void) {
        guard let user = user, user.isAgentic, let uid = user.uid else {
            CometChatLogger.debug("[AIAgent] VM.loadLastAgentConversation skipped - user is not an agent (hasUser=\(self.user != nil), isAgentic=\(self.user?.isAgentic ?? false), hasUid=\(self.user?.uid != nil))")
            didLoad(false, 0)
            return
        }

        CometChatLogger.debug("[AIAgent] VM.loadLastAgentConversation: fetching parent messages")

        lastAgentConversationRequest = MessagesRequest.MessageRequestBuilder()
            .set(uid: uid)
            .hideReplies(hide: true)
            .set(types: ChatConfigurator.getDataSource().getAllMessageTypes() ?? [])
            .set(categories: ChatConfigurator.getDataSource().getAllMessageCategories() ?? [])
            .set(limit: 30)
            .build()

        lastAgentConversationRequest?.fetchPrevious(onSuccess: { [weak self] fetchedMessages in
            guard let this = self else {
                CometChatLogger.debug("[AIAgent] VM.loadLastAgentConversation: self released during fetchPrevious")
                return
            }
            this.lastAgentConversationRequest = nil

            CometChatLogger.debug("[AIAgent] VM.loadLastAgentConversation: fetched \(fetchedMessages?.count ?? 0) parent candidates")

            // Only true session starters (parentMessageId == 0) qualify as conversations.
            let sessionStarters = (fetchedMessages ?? []).filter { $0.parentMessageId == 0 }

            CometChatLogger.debug("[AIAgent] VM.loadLastAgentConversation: \(sessionStarters.count) session starters after filter; ids=\(sessionStarters.map { $0.id })")

            guard let latest = sessionStarters.max(by: { $0.id < $1.id }) else {
                CometChatLogger.debug("[AIAgent] VM.loadLastAgentConversation - no previous conversation found")
                DispatchQueue.main.async { didLoad(false, 0) }
                return
            }

            CometChatLogger.debug("[AIAgent] VM.loadLastAgentConversation: picked latest parent id=\(latest.id), configuring builder with withParent: true")
            this.configureForExistingAgentConversation(parentMessage: latest)
            DispatchQueue.main.async { didLoad(true, latest.id) }
        }, onError: { [weak self] error in
            self?.lastAgentConversationRequest = nil
            CometChatLogger.error("[AIAgent] VM.loadLastAgentConversation failed: \(error?.errorDescription ?? "unknown error")")
            DispatchQueue.main.async { didLoad(false, 0) }
        })
    }

    /// Reconfigures the view model so the next fetch loads the full thread for an existing
    /// agent conversation.
    ///
    /// `setParentMessageId` alone fetches only the thread *replies* (the AI responses and
    /// later turns) and excludes the root message, which is why the very first user message
    /// would be missing. `set(withParent: true)` includes that parent message in the results.
    ///
    /// We use `set(messageID: -1)` to anchor at the latest messages (bottom of thread) and
    /// paginate backwards, so the user sees the most recent conversation turn first.
    func configureForExistingAgentConversation(parentMessage: BaseMessage) {
        guard let user = user else { return }
        self.parentMessage = parentMessage
        self.threadedPArentMessageId = parentMessage.id
        self.messagesRequestBuilder = MessagesRequest.MessageRequestBuilder()
            .set(uid: user.uid ?? "")
            .setParentMessageId(parentMessageId: parentMessage.id)
            .set(withParent: true)
            .set(types: ChatConfigurator.getDataSource().getAllMessageTypes() ?? [])
            .set(categories: ChatConfigurator.getDataSource().getAllMessageCategories() ?? [])
            .set(messageID: -1)
        self.messagesRequest = self.messagesRequestBuilder.build()
        self.offline.baseAnchorMessageId = -1
        // Reset pagination flags so the freshly configured thread is fetched cleanly.
        self.isAllMessagesFetchedInPrevious = false
        // We're anchored at the latest message (messageID: -1), so there are no newer
        // messages to paginate forward into.
        self.isAllMessagesFetchedInNext = true
        self.hasFetchedMessagesBefore = false
    }

    // MARK: - Go To Message 

    func goToMessage(messageId: Int) {
        guard messageId != 0 else { return }

        gotoMessageId = messageId

        // Offline ON (read once): the cached message starts the jump when there is one. Positioning
        // (no paging, no live auto-scroll) begins there, before any read.
        let offlineOn = OfflineGate.isOn()
        supersedeReadsForJump(offlineOn: offlineOn)
        if offlineOn {
            offlineGoToMessage(messageId: messageId)
            return
        }

        CometChat.getMessageDetails(messageId) { [weak self] message in
            guard let this = self else { return }
            this.gotoMessage = message
            this.fetchSurroundingMessages(goToMessage: message)
        } onError: { [weak self] error in
            guard let this = self, let error = error else { return }
            this.failure?(error)
        }
    }


    /// A jump replaces the window: an older or newer page already being read was asked for the window
    /// being left, and must not land in the new one. Its answer is dropped and its busy flag is
    /// released; the jump's own reads are made after this.
    func supersedeReadsForJump(offlineOn: Bool) {
        readGeneration &+= 1
        isUIUpdating = false
        isFetchingNext = false
        // Offline ON: the same for the two-phase reads, which are matched by token.
        if offlineOn { offline.supersedeReadsForJump() }
    }

    func fetchSurroundingMessages(goToMessage: BaseMessage) {
        // A read started since the jump began (a scroll while the target was being looked up) is stale too.
        readGeneration &+= 1

        messagesRequest = messagesRequestBuilder.set(messageID: goToMessage.id).build()

        fetchPreviousMessages()
    }


    private func fetchNewerMessages(
        anchorMessage: BaseMessage,
        olderMessages: [BaseMessage],
        anchoredRequest: MessagesRequest
    ) {
        
        let generation = readGeneration
        service.fetchNextMessages(request: anchoredRequest) { [weak self] result in
            guard let this = self, generation == this.readGeneration else { return }

            switch result {
            case .success(let newerRaw):

                this.prepareProcessedMessageWindow(
                    olderRaw: olderMessages,
                    goToMessage: anchorMessage,
                    newerRaw: newerRaw
                )

            case .failure(let error):
                this.failure?(error)
            }
        }
    }


    func prepareProcessedMessageWindow(
        olderRaw: [BaseMessage],
        goToMessage: BaseMessage,
        newerRaw: [BaseMessage]
    ) {
        var fullSnapshot: [BaseMessage] = []
        fullSnapshot.append(contentsOf: olderRaw)
        fullSnapshot.append(goToMessage)
        fullSnapshot.append(contentsOf: newerRaw)
        
        let fullList = filteredNonAIToolMessages(fullSnapshot)

        self.processMessageList(fullList) { [weak self] processedSnapshot in
            guard let this = self else { return }

            // 🚨 IMPORTANT: reset current list for GoTo window
            this.messages.removeAll()
            this.isAllMessagesFetchedInPrevious = false
            this.isAllMessagesFetchedInNext = false

            // group into: [(date, messages[])]
            this.groupMessages(messages: processedSnapshot)

            // After grouping, update pagination anchors
            this.finalizeGoToPaginationState(anchorMessageId: goToMessage.id)
            

            // Scroll to the target message
            if let _ = this.indexPathForMessageId(goToMessage.id) {
                DispatchQueue.main.async {
                    this.scrollToMessageId?(goToMessage.id, false)
                }
            } else {
                CometChatLogger.warning("could not find the target message in the grouped message list")
                this.offlineEndPositioning()   // nothing to scroll to
            }
        }
    }
    
    func indexPathForMessageId(_ id: Int) -> IndexPath? {
        for (sectionIndex, section) in messages.enumerated() {
            if let rowIndex = section.messages.firstIndex(where: { $0.id == id }) {
                return IndexPath(row: rowIndex, section: sectionIndex)
            }
        }
        return nil
    }
    
    private func finalizeGoToPaginationState(anchorMessageId: Int) {

        // 1. Clear GoTo flags
        self.gotoMessageId = 0
        self.gotoMessage = nil

        // 2. Reset pagination COMPLETE state
        self.isAllMessagesFetchedInPrevious = false
        self.isAllMessagesFetchedInNext = false

        // 3. Reset request builders to align with the new window
        resetCursorsToWindowEdges()
    }

    /// Point the paging requests at the edges of the window on screen.
    func resetCursorsToWindowEdges() {
        // Cursors anchor on rows with a server id: an unsent row has id 0.
        let oldestId = MessageListCursors.oldestServerId(messages)
        if oldestId > 0 {
            // Oldest = bottom-most
            self.messagesRequestBuilder = self.messagesRequestBuilder
                .set(messageID: oldestId)

            self.messagesRequest = self.messagesRequestBuilder.build()
        }

        let newestId = MessageListCursors.newestServerId(messages)
        if newestId > 0 {
            self.messagesNextRequest = self.messagesRequestBuilder
                .set(messageID: newestId)
                .build()
        }
    }

    
    private func filteredNonAIToolMessages(_ list: [BaseMessage]) -> [BaseMessage] {
        return list.filter {
            let name = String(describing: type(of: $0))
            return !(name.contains("AIToolArgumentMessage") || name.contains("AIToolResultMessage"))
        }
    }
    
    func sendActiveChatChangeEvent() {
        
        onFirstMessageFetch?()
        
        var id = [String:Any]()
        if let user = user {
            id["uid"] = user.uid
        }
        if let group = group {
            id["guid"] = group.guid
        }
        if parentMessage?.id != 0 {
            id["parentMessageId"] = parentMessage?.id
        }
        if let unReadMessageCount = unReadMessageCount{
            id["unReadMessageCount"] = unReadMessageCount
        }
        
        CometChatUIEvents.ccActiveChatChanged(id: id, lastMessage: messages.last?.messages.last, user: user, group: group)
    }

    func fetchNextMessages() {
        guard let messagesRequest = messagesRequest else { return }
        service.fetchNextMessages(request: messagesRequest) { [weak self] result in
            guard let this = self else { return }
            switch result {
            case .success(let fetchedMessages):
                if fetchedMessages.count > 0 {
                    this.processMessageList(fetchedMessages, {fetchedMessages_ in
                        this.groupMessages(messages: fetchedMessages_)
                    })
                }
            case .failure(let error):
                this.failure?(error)
            }
        }
    }
    
    func setUpDefaultTemplate() {
        additionalConfiguration.textFormatter = self.textFormatters
        additionalConfiguration.messageBubbleStyle = messageBubbleStyle
        additionalConfiguration.actionBubbleStyle = actionBubbleStyle
        additionalConfiguration.callActionBubbleStyle = callActionBubbleStyle
        additionalConfiguration.enableMultipleAttachments = enableMultipleAttachments

        let messageTypes =  ChatConfigurator.getDataSource().getAllMessageTemplates(additionalConfiguration: additionalConfiguration)
        messageTypes.forEach { template in
            templates["\(template.category)_\(template.type)"] = template
        }
    }
    
    func fetchPreviousMessages(completion: (() -> Void)? = nil) {
        guard let messagesRequest = messagesRequest else {
            CometChatLogger.debug("[AIAgent] VM.fetchPreviousMessages: messagesRequest is nil — bailing")
            return
        }
        if isAllMessagesFetchedInPrevious == true {
            CometChatLogger.debug("[AIAgent] VM.fetchPreviousMessages: isAllMessagesFetchedInPrevious=true — bailing")
            return
        }
        // Offline ON: the window around a jump or the first unread is painted but the list has not
        // scrolled to its anchor yet. An older page read now would move the window under the scroll
        // (the around read itself still runs: `gotoMessage` is set until it paints).
        if offline.positioning, gotoMessage == nil { return }
        isUIUpdating = true
        hasFetchedMessagesBefore = true
        // Offline ON (read once for this read): two phases, cached then server. A jump to a message
        // reads its window the same way and falls back to the cache when the server is out of reach.
        if OfflineGate.isOn() {
            if let anchor = gotoMessage {
                offlineFetchJumpWindow(anchor: anchor, olderRequest: messagesRequest)
            } else {
                offlineFetchPreviousMessages(request: messagesRequest, completion: completion)
            }
            return
        }
        CometChatLogger.debug("[AIAgent] VM.fetchPreviousMessages: starting fetchPrevious; parentMessage.id=\(parentMessage?.id ?? -1), threadedPArentMessageId=\(threadedPArentMessageId)")
        let generation = readGeneration
        service.fetchPreviousMessages(request: messagesRequest) { [weak self] result in
            guard let this = self, generation == this.readGeneration else { return }
            this.isUIUpdating = false
            switch result {
            case .success(let fetchedMessages):
                
                if let gotoMessage = this.gotoMessage{
                    if fetchedMessages.isEmpty {
                        this.isAllMessagesFetchedInPrevious = true
                    }

                    this.messagesNextRequest = this.messagesRequestBuilder.set(messageID: this.gotoMessage?.id ?? 0).build()
                    this.fetchNewerMessages(
                        anchorMessage: gotoMessage,
                        olderMessages: fetchedMessages,
                        anchoredRequest: this.messagesNextRequest!
                    )
                    return
                }
                
                let fetchedMessages = fetchedMessages.filter { message in
                    let messageType = String(describing: type(of: message))
                    return !(messageType.contains("AIToolArgumentMessage") || messageType.contains("AIToolResultMessage"))
                }

                // Drop messages that are already loaded on screen. Pagination pages are normally
                // disjoint, but loading a previous agent conversation uses `set(withParent: true)`,
                // which makes the SDK re-include the thread parent (the first message) on every
                // page. Without this guard, scrolling up then back would re-append that first message.
                let dedupedMessages = fetchedMessages.filter { !this.isMessageAlreadyLoaded($0.id) }
                CometChatLogger.debug("[AIAgent] VM.fetchPreviousMessages: deduped \(dedupedMessages.count) messages (before dedup: \(fetchedMessages.count))")

                if dedupedMessages.isEmpty {
                    CometChatLogger.debug("[AIAgent] VM.fetchPreviousMessages: dedupedMessages empty → marking all fetched, calling appendMessagesAtTop")
                    this.isAllMessagesFetchedInPrevious = true
                    this.appendMessagesAtTop?(0, 0)
                }
                this.processMessageList(dedupedMessages, {fetchedMessages_ in
                    CometChatLogger.debug("[AIAgent] VM.fetchPreviousMessages: processMessageList → groupMessages with \(fetchedMessages_.count)")
                    this.groupMessages(messages: fetchedMessages_)
                })
                self?.sendActiveChatChangeEvent()
                completion?()
            case .failure(let error):
                CometChatLogger.error("[AIAgent] VM.fetchPreviousMessages failure: \(error.errorDescription)")
                this.failure?(error)
                completion?()
            }
        }
    }
    
    func fetchMissedMessages() {
        // Newest row with a server id: an unsent row at the top has id 0, which would make the
        // request start from the beginning of the conversation.
        let id = MessageListCursors.newestServerId(messages)
        if id > 0 {
            if let user = self.user, let _ = user.uid {
                messageNextRequestBuilder = messagesRequestBuilder.set(messageID: id).build()
            } else if let _ = self.group {
                messageNextRequestBuilder = messagesRequestBuilder.set(messageID: id).build()
            }
            fetchNextMessagesFromLastMessage()
        }
    }
    
    func fetchUnreadMessageCount() {
        if let uid = user?.uid {
            service.unreadMessageCountForUser(uid: uid) { [weak self] countDic in
                guard let this = self else { return }
                this.unReadMessageCount = countDic[uid] as? Int
            } onError: { [weak self] error in
                guard let this = self, let error = error else { return }
                this.failure?(error)
            }
            return
        }

        if let guid = group?.guid {
            service.unreadMessageCountForGroup(guid: guid) { [weak self] countDic in
                guard let this = self else { return }
                this.unReadMessageCount = countDic[guid] as? Int
            } onError: { [weak self] error in
                guard let this = self, let error = error else { return }
                this.failure?(error)
            }
            return
        }
    }
    
    var captureAnchorMessageId: (() -> Int?)?
    var restoreAnchor: ((Int) -> Void)?

    
    // Callbacks the VC will assign
    /// Called by VM to get VC's current metrics before starting fetch.
    /// Must return (oldOffsetY, oldContentHeight)
    var captureScrollMetrics: (() -> (oldOffsetY: CGFloat, oldContentHeight: CGFloat))?

    /// Called by VM to tell VC that fetch finished and VM updated its messages.
    /// VM passes the previously captured metrics back to VC for restoration.
    var didCompleteFetchNextWithMetrics: ((_ oldOffsetY: CGFloat, _ oldContentHeight: CGFloat) -> Void)?

    // OPTIONAL: called just before starting the network fetch (VC can show spinner / disable)
    var willStartFetchNext: (() -> Void)?

    // Modify fetchNextMessagesForPagination to use the above:
    func fetchNextMessagesForPagination(completion: ((Int) -> ())? = nil) {
        if isAllMessagesFetchedInNext {
            CometChatLogger.debug("[AIAgent] fetchNextMessagesForPagination: BLOCKED by isAllMessagesFetchedInNext=true")
            return
        }
        if isFetchingNext { return }
        // Offline ON: not before the list is positioned on its jump or first-unread anchor.
        if offline.positioning { return }
        
        isFetchingNext = true
        CometChatLogger.debug("[AIAgent] fetchNextMessagesForPagination: STARTING (isAllMessagesFetchedInNext was false)")
        
        let anchorMessageId = messages.first?.messages.first
        
        // Build request (existing logic)
        let newestServerId = MessageListCursors.newestServerId(messages)
        guard messages.first?.messages.first != nil, newestServerId > 0 else {
            isFetchingNext = false
            return
        }
        if let user = user {
            self.messagesNextRequestPagination = self.messagesRequestBuilder
                .set(uid: user.uid ?? "")
                .set(messageID: newestServerId)
                .build()
        } else if let group = group {
            self.messagesNextRequestPagination = self.messagesRequestBuilder
                .set(guid: group.guid)
                .set(messageID: newestServerId)
                .build()
        }
        guard let request = messagesNextRequestPagination else { return }
        
        let oldMetrics = captureScrollMetrics?() ?? (oldOffsetY: CGFloat(0), oldContentHeight: CGFloat(0))
        
        willStartFetchNext?()

        if OfflineGate.isOn() {
            offlineFetchNextMessagesForPagination(request: request, oldMetrics: oldMetrics,
                                                  anchorMessageId: anchorMessageId, completion: completion)
            return
        }
        offlineHandleKillSwitch()   // offline is off now: the next operation reveals stranded sends

        let generation = readGeneration
        service.fetchNextMessages(request: request) { [weak self] result in
            guard let this = self, generation == this.readGeneration else { return }

            switch result {
            case .success(let fetched):
                if fetched.isEmpty {
                    this.isFetchingNext = false
                    this.isAllMessagesFetchedInNext = true
                    DispatchQueue.main.async {
                        this.hideBottomSpinner?()
                    }
                    return
                }
                
                this.processMessageList(fetched) { processed in
                    this.groupMessages(messages: processed, atBottom: true)
                    
                    DispatchQueue.main.async {
                        this.isFetchingNext = false
                        
                        this.didCompleteFetchNextWithMetrics?(oldMetrics.oldOffsetY, oldMetrics.oldContentHeight)
                        
                        if let id = anchorMessageId {
                            self?.scrollToMessageId?(id.id, true)
                        }
                        completion?(anchorMessageId?.id ?? 0)
                    }
                }
                
            case .failure(let error):
                this.isFetchingNext = false
                DispatchQueue.main.async {
                    this.failure?(error)
                }
            }
        }
    }

    func messageAt(indexPath: IndexPath) -> BaseMessage? {
        guard messages.indices.contains(indexPath.section) else { return nil }
        let sectionMessages = messages[indexPath.section].messages
        guard sectionMessages.indices.contains(indexPath.row) else { return nil }
        return sectionMessages[indexPath.row]
    }

    
    func fetchNextMessagesFromLastMessage() {
            MessagesListBuilder.fetchNextMessages(messageRequest: messageNextRequestBuilder) { [weak self] result in
                guard let this = self else { return }
                switch result {
                case .success(let fetchedMessages):
                    if fetchedMessages.count > 0 {
                        this.processMessageList(fetchedMessages, { fetchedMessages_ in
                            
                            var missedMessagesWithoutActions = [BaseMessage]()
                            for message in fetchedMessages_ {
                                if message as? ActionMessage == nil {
                                    missedMessagesWithoutActions.append(message)
                                }
                            }
                            
                            this.groupMessages(messages: missedMessagesWithoutActions, atBottom: true)
                            if MessageListCursors.newestServerId(this.messages) != fetchedMessages.last?.id {
                                this.fetchNextMessagesFromLastMessage()
                            }
                        })
                    } else {
                        DispatchQueue.main.async { [weak self] in
                            self?.sendActiveChatChangeEvent()
                        }
                    }
                case .failure(let error):
                    this.failure?(error)
                }
            }
    }
    
    func updateUserAndGroup() {
        if let user = user {
            CometChat.getUser(UID: user.uid ?? "") { [weak self] user in
                guard let this = self else { return }
                this.user = user
            } onError: { _ in   }
        } else if let group = group {
            CometChat.getGroup(GUID: group.guid) { [weak self] group in
                guard let this = self else { return }
                this.group = group
            } onError: { _ in   }
        }
    }
    
    func fetchActionMessages(_ success: @escaping (Bool) -> ()) {
        let id = MessageListCursors.oldestServerId(messages)
        if id > 0 {
            let messageActionRequest = MessagesRequest.MessageRequestBuilder().set(messageID: id)
                .set(categories: ["action"]).set(types: ["message"])
            if let user = self.user, let uid = user.uid {
                messageActionRequestBuilder = messageActionRequest.set(uid: uid).build()
            } else if let group = self.group {
                messageActionRequestBuilder = messageActionRequest.set(guid: group.guid).build()
            }
            MessagesListBuilder.fetchNextMessages(messageRequest: messageActionRequestBuilder) { [weak self] result in
                guard let this = self else { return }
                switch result {
                case .success(let fetchedMessages):
                    this.groupActionMessages(messages: fetchedMessages, withRefresh: true)
                    success(true)
                case .failure(let error):
                    this.failure?(error)
                    success(true)
                }
            }
        }
    }
    
    private func groupMessages(messages: [BaseMessage], atBottom: Bool = false) {

        // Offline ON: pages are normally disjoint, but a reconnect fetch, a forward page and an agent
        // thread that re-includes its parent can hand back rows already shown (D4). Offline OFF takes
        // the page as it is, as it always did.
        let messages = OfflineGate.isOn() ? offlineDropShownDuplicates(messages) : messages
        
        CometChatLogger.debug("[AIAgent] VM.groupMessages: called with \(messages.count) messages, atBottom=\(atBottom)")
        if let lastMessage = messages.last{
            if lastMessage.deliveredAt == 0.0 {
                self.markAsDelivered(message: lastMessage)
            }
            if lastMessage.readAt == 0.0 {
                self.markAsRead(message: lastMessage)
            }
        }
        
        let groupedMessages = Dictionary(grouping: messages) { (element) -> Date in
            let date = Date(timeIntervalSince1970: TimeInterval(element.sentAt))
            return date.reduceToMonthDayYear()
        }

        let _ = groupedMessages.map { (date: Date, messages: [BaseMessage]) in
            var messages = messages
            messages.reverse()
            if let index = self.messages.firstIndex(where: {$0.date == date}) {
                if atBottom == false {
                    self.messages[index].messages.append(contentsOf: messages)
                } else {
                    self.messages[index].messages.insert(contentsOf: messages, at: 0)
                }
            } else {
                self.messages.append((date: date, messages: messages))
            }
        }
        self.messages = self.messages.sorted(by: { $0.date.compare($1.date) == .orderedDescending})
        
        CometChatLogger.debug("[AIAgent] VM.groupMessages: total grouped sections=\(self.messages.count), total messages=\(self.messages.flatMap{$0.messages}.count) → calling reload")
        self.reload?()

    }
        
    private func groupActionMessages(messages: [BaseMessage], withRefresh: Bool) {
        let groupedMessages = Dictionary(grouping: messages) { (element) -> Date in
            let date = Date(timeIntervalSince1970: TimeInterval(element.sentAt))
            return date.reduceToMonthDayYear()
        }
        for baseMessage in messages {
            if let actionMessage = baseMessage as? ActionMessage,
               let actionOnMessage = actionMessage.actionOn as? BaseMessage {
                let _ = groupedMessages.map { (date: Date, messages: [BaseMessage]) in
                    if let index = self.messages.firstIndex(where: {$0.date == date}) {
                        if let index_ = self.messages[index].messages.firstIndex(where: {$0.id == actionOnMessage.id}) {
                            self.messages[index].messages[index_] = actionOnMessage
                        }
                    }
                }
            }
        }
        self.reload?()
    }
    
    func processMessageList(_ messageList:[BaseMessage], _ messages: @escaping ([BaseMessage]) -> ()) {
        var messagesList = [BaseMessage]()
        for message in messageList {
            if let message_ = message as? InteractiveMessage, message_.messageCategory == .interactive {
                if message_.type == MessageTypeConstants.form {
                    let formMessage = FormMessage.toFormMessage(message_)
                    messagesList.append(formMessage)
                } else if message_.type == MessageTypeConstants.card {
                    let cardMessage = CardMessage.toCardMessage(message_)
                    messagesList.append(cardMessage)
                } else if message_.type == MessageTypeConstants.scheduler {
                    let schedulerMessage = SchedulerMessage.toSchedulerMessage(message_)
                    messagesList.append(schedulerMessage)
                } else {
                    let customMessage = CustomInteractiveMessage.toCustomInteractiveMessage(message_)
                    messagesList.append(customMessage)
                }
                
            } else {
                messagesList.append(message)
            }
        }
        messages(messagesList)
    }
    
    // MARK:- connect message listener
    public func connect() {
        listeners.add(.uiEvents, id: "message-list-event-listener\(currentRandomDate)", listener: self as CometChatUIEventListener)
        listeners.add(.connectionSDK, id: "messages-connection-sdk-listener\(currentRandomDate)", listener: self)
        listeners.add(.callSDK, id: "message-list-call-sdk-listner-\(currentRandomDate)", listener: self)
        listeners.add(.callEvents, id: "message-list-call-event-listner-\(currentRandomDate)", listener: self)
        listeners.add(.messageEvents, id: "event-listener-\(currentRandomDate)", listener: self)
        listeners.add(.groupSDK, id: "message-list-groups-sdk-listner-\(currentRandomDate)", listener: self)
        listeners.add(.groupEvents, id: "message-list-groups-events-listener-\(currentRandomDate)", listener: self)
        listeners.add(.aiAssistantSDK, id: "message-list-ai-events-listener-\(currentRandomDate)", listener: self)
        listeners.add(.threadEvents, id: "message-list-thread-events-listener-\(currentRandomDate)", listener: self)
        // Inert while offline is off: the hub's SDK listeners never fire.
        listeners.add(.offlineHub, id: "message-list-offline-hub-listener-\(currentRandomDate)", listener: self as OfflineHubObserver)
    }

    // MARK:- disconnect message listener
    public func disconnect() {
        listeners.remove(.uiEvents, id: "message-list-event-listener\(currentRandomDate)")
        listeners.remove(.connectionSDK, id: "messages-connection-sdk-listener\(currentRandomDate)")
        listeners.remove(.callSDK, id: "message-list-call-sdk-listner-\(currentRandomDate)")
        listeners.remove(.messageEvents, id: "event-listener-\(currentRandomDate)")
        listeners.remove(.callEvents, id: "message-list-call-event-listner-\(currentRandomDate)")
        listeners.remove(.groupSDK, id: "message-list-groups-sdk-listner-\(currentRandomDate)")
        listeners.remove(.groupEvents, id: "message-list-groups-events-listener-\(currentRandomDate)")
        listeners.remove(.aiAssistantSDK, id: "message-list-ai-events-listener-\(currentRandomDate)")
        listeners.remove(.threadEvents, id: "message-list-thread-events-listener-\(currentRandomDate)")
        listeners.remove(.offlineHub, id: "message-list-offline-hub-listener-\(currentRandomDate)")
    }

    func checkThreadedMessageBelongsToThisConversation(message: BaseMessage) -> Bool {
        if (parentMessage == nil && message.parentMessageId == 0) {
            return true
        }
        if parentMessage?.id == message.parentMessageId || quotedMessage?.id == message.parentMessageId {
            return true
        }
        if threadedPArentMessageId == message.parentMessageId && user?.isAgentic == true {
            return true
        }
        return false
    }
    
    func ifThreadedMessageUpdateCount(message: BaseMessage) {
        DispatchQueue.main.async { [weak self] in
            guard let this = self else { return }
            if message.parentMessageId > 0 && this.parentMessage == nil {
                for (sectionIndex, messageData) in this.messages.enumerated() {
                    let (date, messages) = messageData
                    for (rowIndex, baseMessage) in messages.enumerated() {
                        if baseMessage.id == message.parentMessageId {
                            baseMessage.replyCount = (baseMessage.replyCount + 1)
                            this.updateAtIndex?(sectionIndex, rowIndex, baseMessage)
                            if !LoggedInUserInformation.isLoggedInUser(uid: message.sender?.uid ?? ""){
                                this.updateConversationCount?()
                            }
                            return
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Thread subscription

    /// Writes the flag onto every message object this list holds for the thread, and
    /// re-renders those rows. The message objects are the source of truth — there is no
    /// kit-side cache — so a surface that changes the state must stamp them here.
    ///
    /// The cells need no write of their own: `cell.baseMessage` is weak and points at
    /// these same instances, so stamping the array is enough. Re-rendering is not,
    /// which is why `updateAtIndex` is called too.
    func applyThreadSubscription(parentMessageId: Int, isSubscribed: Bool) {
        guard parentMessageId > 0 else { return }

        DispatchQueue.main.async { [weak self] in
            guard let this = self else { return }

            if this.parentMessage?.id == parentMessageId {
                this.parentMessage?.threadSubscribed = isSubscribed
            }

            for (sectionIndex, messageData) in this.messages.enumerated() {
                for (rowIndex, baseMessage) in messageData.1.enumerated() {
                    // The thread's root, and any reply already rendered in it.
                    guard baseMessage.id == parentMessageId
                            || baseMessage.parentMessageId == parentMessageId else { continue }

                    baseMessage.threadSubscribed = isSubscribed
                    this.updateAtIndex?(sectionIndex, rowIndex, baseMessage)
                }
            }
        }
    }

    /// Reconciles a thread reply's subscription flag when it arrives, or is edited, in
    /// real time.
    ///
    /// A socket frame never carries the flag, so it always reads `false` — which would
    /// render a followed thread as unfollowed. Resolved as:
    ///
    /// - **Mentions me** (case 3) — from anyone, myself included, on a fresh reply or on
    ///   an edit that adds or preserves the mention. The server subscribes me, so stamp
    ///   the reply and the held parent and mirror the flip.
    /// - **I authored it** (case 4) — a fresh threaded send subscribes me. Not on an edit:
    ///   editing my own message does not re-subscribe me, so callers pass
    ///   `ownAuthorshipSubscribes: false` there.
    /// - **Any other reply** — the subscription is unchanged, so inherit the parent's
    ///   current state onto the reply, correcting the socket's `false`.
    /// - **My own root** (case 2) — relayed here from another device. Sending it
    ///   subscribed me, so stamp it; anyone else's root leaves me unsubscribed.
    ///
    /// Safe to call for every message — a top-level mention never subscribes.
    /// Mirrors only — the server has already made the write, and the next fetch confirms it.
    func applyIncomingReplySubscription(message: BaseMessage,
                                        ownAuthorshipSubscribes: Bool = true) {
        let parentMessageId = message.parentMessageId
        let isOwnReply = LoggedInUserInformation.isLoggedInUser(uid: message.sender?.uid ?? "")

        guard parentMessageId > 0 else {
            // Case 2 echo — a root we sent, relayed here from another device, arrives
            // flagless like every socket frame. Sending it subscribed us, so stamp it;
            // somebody else's root leaves us unsubscribed and is left alone. Not on an
            // edit, which never subscribes anyone.
            if isOwnReply, ownAuthorshipSubscribes, message.id > 0 {
                message.threadSubscribed = true
            }
            return
        }

        // A mention counts whoever sent it — including an edit of my own message that
        // mentions me — so this is deliberately not gated on the sender.
        let mentionsMe = message.mentionedUsers.contains {
            LoggedInUserInformation.isLoggedInUser(uid: $0.uid)
        }

        if mentionsMe || (isOwnReply && ownAuthorshipSubscribes) {
            message.threadSubscribed = true
            applyThreadSubscription(parentMessageId: parentMessageId, isSubscribed: true)
            CometChatThreadEvents.ccThreadSubscriptionChanged(parentMessageId: parentMessageId,
                                                              isSubscribed: true)
        } else if let parentMessage, parentMessage.id == parentMessageId {
            // Correct the socket's false from the parent we hold.
            message.threadSubscribed = parentMessage.threadSubscribed
        }
    }

    /// Cases 2 and 4 — we sent a message, and the server subscribed us to its thread.
    /// Own sends never arrive on a listener, hence the separate entry point.
    ///
    /// - A **reply** (case 4) stamps the reply and mirrors the flip onto the whole
    ///   thread, so the open thread view and its parent row follow at once.
    /// - A **root** (case 2) stamps that one message only. Its thread cannot be open
    ///   anywhere yet, so there is nothing to mirror and no event worth publishing —
    ///   but the flag has to be written, or the action sheet reads the send result's
    ///   default `false` and offers "subscribe" for a thread we already follow.
    ///
    /// No re-render for the root case: the caller stamps before handing this same
    /// object to `update(message:)`, which swaps it in for the optimistic placeholder
    /// and redraws the row.
    func applyOwnMessageSent(message: BaseMessage) {
        let parentMessageId = message.parentMessageId

        guard parentMessageId > 0 else {
            // An id is only assigned once the server accepts the message.
            guard message.id > 0 else { return }
            message.threadSubscribed = true
            return
        }

        message.threadSubscribed = true
        applyThreadSubscription(parentMessageId: parentMessageId, isSubscribed: true)
        CometChatThreadEvents.ccThreadSubscriptionChanged(parentMessageId: parentMessageId,
                                                          isSubscribed: true)
    }

    func isReactionOfThisList(receipt: ReactionEvent) -> Bool {
        if let parentMessage = parentMessage, receipt.parentMessageId != 0 {
            if (receipt.parentMessageId == parentMessage.id) {
                return true
            } else {
                return false
            }
        } else {
            if let user = user {
                if (receipt.receiverType == CometChat.ReceiverType.user && (receipt.receiverId == user.uid || receipt.reaction?.reactedBy?.uid == user.uid)) {
                    return true
                }
            } else if let group = group {
                if (receipt.receiverType == CometChat.ReceiverType.group && (receipt.receiverId == group.guid)) {
                    return true
                }
            }
        }
        return false
    }
    
    func updateReaction(reactionEvent: ReactionEvent, updateType: CometChat.ReactionAction) {
        guard let reaction = reactionEvent.reaction else { return }
        if isReactionOfThisList(receipt: reactionEvent) {
            for (index, (_, message)) in messages.enumerated() {
                if let messageIndex = message.firstIndex(where: { $0.id == reaction.messageId }) {
                    let reactedMessage = message[messageIndex]
                    let updatedMessage = CometChat.updateMessageWithReactionInfo(baseMessage: reactedMessage, messageReaction: reaction, action: updateType)
                    self.messages[index].messages[messageIndex] = updatedMessage
                    self.updateAtIndex?(index, messageIndex, updatedMessage)
                    return
                }
            }
        }
    }
    
    func getTemplate(for message: BaseMessage) -> CometChatMessageTemplate? {
        return templates["\(MessageUtils.getDefaultMessageCategories(message: message))_\(MessageUtils.getDefaultMessageTypes(message: message))"]
    }
    
    func isMessageForThisUser(message: BaseMessage) -> Bool {
        switch message.receiverType {
        case .user:
            if (CometChat.getLoggedInUser()?.uid == message.sender?.uid && message.receiverUid == self.user?.uid)  || (CometChat.getLoggedInUser()?.uid != message.sender?.uid && message.sender?.uid == self.user?.uid) {
                return true
            } else {
                return false
            }
        case .group:
            if message.receiverUid == self.group?.guid {
                return true
            } else {
                return false
            }
        @unknown default:
            return false
        }
    }
}

extension MessageListViewModel {
    
    @discardableResult
    public func add(message: BaseMessage) -> Self {
        
        if parentMessage != nil, message.messageCategory == .action {
            return self
        }
        
        guard let loggedInUser = CometChat.getLoggedInUser() else { return self }
        if getTemplate(for: message) == nil { return self } ///Checking if template exists
        
        // Offline ON (read once for this add): keyed upsert into the sorted place. A message the sweep
        // delivered (source == .sync) is already counted in the synced conversation: no per-message
        // receipt and no unread +1 (UIK-SYNC-02).
        let offlineOn = OfflineGate.isOn()
        let isSyncDelivered = offlineOn && MessageIdentity.isSyncDelivered(message)

        if isMessageForThisUser(message: message), !isSyncDelivered {
            markAsRead(message: message)
            markAsDelivered(message: message)
            if !LoggedInUserInformation.isLoggedInUser(uid: message.sender?.uid ?? ""){
                updateConversationCount?()
            }
        }
        
        
        DispatchQueue.main.async { [weak self] in
            guard let this = self else { return }

            if offlineOn {
                guard this.offlineBelongsHere(message) else { return }
                // A swept message never inserts past the end of a window anchored on an older message.
                this.offlineUpsertOne(message, insertIfMissing: !(isSyncDelivered && this.offline.anchoredWindow), isSync: isSyncDelivered)
                return
            }

            // Keyed upsert (D4): a message whose server id is already shown replaces that row
            // instead of being inserted a second time.
            if message.id > 0, this.isMessageAlreadyLoaded(message.id) {
                this.applyUpdate(newMessage: message)
                return
            }
            
            if (message.receiverType == .user) && ((CometChat.getLoggedInUser()?.uid == message.sender?.uid && message.receiverUid == this.user?.uid)  || (CometChat.getLoggedInUser()?.uid != message.sender?.uid && message.sender?.uid == this.user?.uid))
                ||
               (message.receiverType == .group) && message.receiverUid == this.group?.guid {
                
                if let lastMessage = this.messages.first?.messages.last, String().compareDates(newTimeInterval: Double(message.muid) ?? 0.0, currentTimeInterval: Double(lastMessage.muid) ?? 0.0)  || Calendar.current.isDateInToday(Date(timeIntervalSince1970: TimeInterval(lastMessage.sentAt))) {
                    this.messages[0].messages.insert(message, at: 0)
                    this.appendAtIndex?(0, 0, message, false)
                } else {
                    this.messages.insert((date: Date(timeIntervalSince1970: TimeInterval( Double(message.muid) ?? 0.0)), messages: [message]), at: 0)
                    this.appendAtIndex?(0, 0, message, true)
                }
                
            }
        }
        return self
    }
    
    @discardableResult
    public func update(message: BaseMessage) -> Self {
        let offlineOn = OfflineGate.isOn()
        processMessageList([message]) { [weak self] messages in
            guard let messages_ = messages.first else { return }

            // `add(message:)` mutates `messages` on the main queue, so this has to as
            // well. Sending a message produces .inProgress then .success; without the
            // hop the ack could run its lookup before the queued insert had placed the
            // placeholder, find nothing, and drop the update. The placeholder then
            // stayed at `id == 0`, which leaves the cell's long-press handler nil —
            // no context menu, so no pin or save on a just-sent message.
            DispatchQueue.main.async { [weak self] in
                guard let this = self else { return }
                if offlineOn {
                    this.offlineApplyUpdate(messages_)
                } else {
                    this.applyUpdate(newMessage: messages_)
                }
            }
        }
        return self
    }

    /// Replaces the stored copy of `newMessage` and reloads its row. Main queue only.
    private func applyUpdate(newMessage: BaseMessage) {
        var newMessage = newMessage

        let located: (section: Int, row: Int)?

        if let section = messages.firstIndex(where: { (date: Date, messages: [BaseMessage]) in
            if let muid = Double(newMessage.muid), muid != 0.0 {
                if date.timeIntervalSince1970 == 0.0 {
                    return true
                } else {
                    return String().compareDates(newTimeInterval: muid,
                                                 currentTimeInterval: date.timeIntervalSince1970)
                }

            } else {
                return String().compareDates(newTimeInterval: Double(newMessage.sentAt),
                                             currentTimeInterval: date.timeIntervalSince1970)
            }
        }),
        let row = messages[section].messages.firstIndex(where: {
            if newMessage.muid != "" {
                return $0.muid == newMessage.muid
            } else {
                return $0.id == newMessage.id
            }
        }) {
            located = (section, row)
        } else {
            // The date predicate above resolves a section from the message's own
            // timestamp, which can miss when the stored copy sits in a section keyed on
            // a different day — a placeholder inserted with a `muid`-derived date, or a
            // message that changed section since. Fall back to identity across every
            // section so a real match is not mistaken for "not in the list".
            located = messages.enumerated().compactMap { section, entry -> (section: Int, row: Int)? in
                guard let row = entry.messages.firstIndex(where: {
                    ($0.muid != "" && $0.muid == newMessage.muid) || ($0.id != 0 && $0.id == newMessage.id)
                }) else { return nil }
                return (section, row)
            }.first
        }

        guard let target = located else { return }
        let section = target.section
        let row = target.row

        let oldMessage = messages[section].messages[row]

        if newMessage.quotedMessage == nil, let oldQuoted = oldMessage.quotedMessage {
            newMessage.quotedMessage = oldQuoted
        }

        messages[section].messages[row] = newMessage

        updateAtIndex?(section, row, newMessage)
    }
    
    /// Refreshes a message whose pin/save state changed.
    ///
    /// Routes through `updateReceiptAtIndex`, which rebuilds only the status-info view,
    /// rather than `update(message:)`'s full `reloadRows` — a pin or save touches nothing
    /// but the meta row, and reloading the row makes stickers and media flicker. Falls
    /// back to the full path when no receipt handler is wired.
    @discardableResult
    public func updatePinSaveState(message: BaseMessage) -> Self {
        for (section, currentMessages) in messages.enumerated() {
            guard let row = currentMessages.messages.firstIndex(where: { $0.id == message.id }) else { continue }

            messages[section].messages[row] = message
            if let receiptUpdate = updateReceiptAtIndex {
                receiptUpdate(section, row, message)
            } else {
                updateAtIndex?(section, row, message)
            }
            return self
        }
        return self
    }

    @discardableResult
    public func update(receipt: MessageReceipt) -> Self {
        if !disableReceipt {
            let loggedInUid = CometChat.getLoggedInUser()?.uid
            // Offline ON: an unsent row (id 0) takes no receipt, and a receipt for a server id not
            // shown yet (its ack has not landed) is held until a row acquires that id (BEH-SEND-32).
            let offlineOn = OfflineGate.isOn()
            if offlineOn, let id = Int(receipt.messageId), id > 0,
               messages.contains(where: { $0.messages.contains(where: { $0.id <= 0 }) }),
               !messages.contains(where: { $0.messages.contains(where: { $0.id == id }) }) {
                offline.heldReceipts.hold(messageId: id, receipt: receipt)
            }
            
            //Checking For User
            if receipt.receiverType == .user && receipt.sender?.uid == self.user?.uid {
                for (section, currentMessages) in messages.enumerated() {
                    for (row, message) in currentMessages.messages.enumerated() {
                        if message.senderUid == loggedInUid && !(offlineOn && message.id <= 0) {
                            // Check if this receipt applies to this message
                            let isMatchingMessage = String(message.id) == receipt.messageId || message.id <= Int(receipt.messageId) ?? 0
                            
                            if receipt.receiptType == .read && message.readAt == 0.0 && isMatchingMessage {
                                DispatchQueue.main.async { [weak self] in
                                    guard let this = self else { return }
                                    // Update receipt value on main thread to avoid race conditions
                                    message.readAt = Double(receipt.timeStamp)
                                    this.messages[section].messages[row] = message
                                    // Use updateReceiptAtIndex if available, fallback to updateAtIndex for backward compatibility
                                    if let receiptUpdate = this.updateReceiptAtIndex {
                                        receiptUpdate(section, row, message)
                                    } else {
                                        this.updateAtIndex?(section, row, message)
                                    }
                                }
                            } else if receipt.receiptType == .delivered && message.deliveredAt == 0.0 && isMatchingMessage {
                                DispatchQueue.main.async { [weak self] in
                                    guard let this = self else { return }
                                    // Update receipt value on main thread to avoid race conditions
                                    message.deliveredAt = Double(receipt.timeStamp)
                                    this.messages[section].messages[row] = message
                                    // Use updateReceiptAtIndex if available, fallback to updateAtIndex for backward compatibility
                                    if let receiptUpdate = this.updateReceiptAtIndex {
                                        receiptUpdate(section, row, message)
                                    } else {
                                        this.updateAtIndex?(section, row, message)
                                    }
                                }
                            } else if String(message.id) == receipt.messageId {
                                // Ensure receipt values are up to date even if already set
                                DispatchQueue.main.async { [weak self] in
                                    guard let this = self else { return }
                                    // Update receipt values if the incoming receipt has newer data
                                    if receipt.receiptType == .read && message.readAt == 0.0 {
                                        message.readAt = Double(receipt.timeStamp)
                                    } else if receipt.receiptType == .delivered && message.deliveredAt == 0.0 {
                                        message.deliveredAt = Double(receipt.timeStamp)
                                    }
                                    this.messages[section].messages[row] = message
                                    // Use updateReceiptAtIndex if available, fallback to updateAtIndex for backward compatibility
                                    if let receiptUpdate = this.updateReceiptAtIndex {
                                        receiptUpdate(section, row, message)
                                    } else {
                                        this.updateAtIndex?(section, row, message)
                                    }
                                }
                            }
                        }
                    }
                }
            } else if receipt.receiverType == .group && receipt.receiverId == group?.guid {
                
                //Checking For Group
                for (section, currentMessages) in messages.enumerated() {
                    for (row, message) in currentMessages.messages.enumerated() {
                        if offlineOn && message.id <= 0 { continue }
                        
                        if receipt.receiptType == .readByAll && message.readAt == 0.0 {
                            DispatchQueue.main.async { [weak self] in
                                guard let this = self else { return }
                                // Update receipt value on main thread to avoid race conditions
                                message.readAt = Double(receipt.timeStamp)
                                this.messages[section].messages[row] = message
                                // Use updateReceiptAtIndex if available, fallback to updateAtIndex for backward compatibility
                                if let receiptUpdate = this.updateReceiptAtIndex {
                                    receiptUpdate(section, row, message)
                                } else {
                                    this.updateAtIndex?(section, row, message)
                                }
                            }
                        } else if receipt.receiptType == .deliveredToAll && message.deliveredAt == 0.0 {
                            DispatchQueue.main.async { [weak self] in
                                guard let this = self else { return }
                                // Update receipt value on main thread to avoid race conditions
                                message.deliveredAt = Double(receipt.timeStamp)
                                this.messages[section].messages[row] = message
                                // Use updateReceiptAtIndex if available, fallback to updateAtIndex for backward compatibility
                                if let receiptUpdate = this.updateReceiptAtIndex {
                                    receiptUpdate(section, row, message)
                                } else {
                                    this.updateAtIndex?(section, row, message)
                                }
                            }
                        } else if String(message.id) == receipt.messageId {
                            // Ensure receipt values are up to date even if already set
                            DispatchQueue.main.async { [weak self] in
                                guard let this = self else { return }
                                // Update receipt values if the incoming receipt has newer data
                                if receipt.receiptType == .readByAll && message.readAt == 0.0 {
                                    message.readAt = Double(receipt.timeStamp)
                                } else if receipt.receiptType == .deliveredToAll && message.deliveredAt == 0.0 {
                                    message.deliveredAt = Double(receipt.timeStamp)
                                }
                                this.messages[section].messages[row] = message
                                // Use updateReceiptAtIndex if available, fallback to updateAtIndex for backward compatibility
                                if let receiptUpdate = this.updateReceiptAtIndex {
                                    receiptUpdate(section, row, message)
                                } else {
                                    this.updateAtIndex?(section, row, message)
                                }
                            }
                        }
                        
                    }
                }
            }
        }
        return self
    }
    
    func getIndexPath(for message: BaseMessage) -> IndexPath? {
        if let section = messages.firstIndex(where: { (date: Date, messages: [BaseMessage]) in
            if let muid = Double(message.muid), muid != 0.0 {
                if date.timeIntervalSince1970 == 0.0 {
                    return true
                } else {
                    return String().compareDates(newTimeInterval:  muid, currentTimeInterval:  date.timeIntervalSince1970) ? true : false
                }
                
            } else {
                return String().compareDates(newTimeInterval: Double(message.sentAt), currentTimeInterval: date.timeIntervalSince1970) ? true : false
            }
        }), let row = messages[section].messages.firstIndex(where: {
            if message.muid != "" {
                return $0.muid == message.muid
                
            } else {
                return $0.id == message.id
            }
        }) {
            return IndexPath(row: row, section: section)
        }
        return nil
    }

    
    
    @discardableResult
    public func remove(message: BaseMessage) -> Self {
        if OfflineGate.isOn() {
            offlineRemoveRow(message)
            return self
        }
        if let section = messages.firstIndex(where: { (date: Date, messages: [BaseMessage]) in
            return String().compareDates(newTimeInterval: date.timeIntervalSince1970, currentTimeInterval: Double(message.sentAt)) ? true : false
        }), let row = messages[section].messages.firstIndex(where: { $0.id == message.id || $0.muid == message.muid}) {
            messages[section].messages.remove(at: row)
            self.deleteAtIndex?(section, row, message)
        }
        return self
    }
    
    @discardableResult
    public func delete(message: BaseMessage) -> Self {
        // Offline ON: a refused delete (offline, for one) leaves the row and shows the error notice
        // (BUG-3), as the delete of an unsent row does, instead of saying nothing.
        if offlineGate() {
            offlineServerDelete(message)
            return self
        }
        CometChat.deleteMessage(message.id) { message in
            CometChatMessageEvents.onMessageDeleted(message: message)
        } onError: { [weak self] error in
            guard let this = self else { return }
            this.failure?(error)
        }
        return self
    }
    
    @discardableResult
    public func copy(message: BaseMessage) -> Self {
        if let message = message as? TextMessage {
            UIPasteboard.general.string = message.text
        }
        return self
    }
    
    @discardableResult
    public func clearList() -> Self {
        self.messages.removeAll()
        self.offline.reset(toGen: OfflineHub.shared.gen)
        return self
    }
    
    @discardableResult
    public func markAsRead(message: BaseMessage) -> Self {
        if !disableReceipt && message.readAt == 0 {
            if (
                (message.receiverType == .group && message.receiverUid == group?.guid && (message.sender?.uid != CometChat.getLoggedInUser()?.uid)) ||
                (message.receiverType == .user && (message.sender?.uid != CometChat.getLoggedInUser()?.uid))
            ) {
                CometChat.markAsRead(baseMessage: message)
                message.readAt = Double(NSDate().timeIntervalSince1970)
                CometChatMessageEvents.ccMessageRead(message: message)
            }
        }
        return self
    }
    
    @discardableResult
    public func markAsDelivered(message: BaseMessage) -> Self {
        if !disableReceipt && message.deliveredAt == 0 {
            CometChat.markAsDelivered(baseMessage: message)
        }
        return self
    }
    
    @discardableResult
    public func disable(receipt: Bool) -> Self {
        self.disableReceipt = receipt
        return self
    }
    
    @discardableResult
    public func disable(reactions: Bool) -> Self {
        self.disableReaction = reactions
        return self
    }
}

extension MessageListViewModel: CometChatThreadEventListener {

    /// Another surface changed the subscription — keep the objects this list holds in step.
    /// This is a write-back, not a server call: whoever published has already done that.
    public func ccThreadSubscriptionChanged(parentMessageId: Int, isSubscribed: Bool) {
        applyThreadSubscription(parentMessageId: parentMessageId, isSubscribed: isSubscribed)
    }
}

extension MessageListViewModel: CometChatMessageEventListener {

    /// Every realtime message arrival lands here, whatever its type.
    func onMessageReceived(message: BaseMessage) {

        if self.getTemplate(for: message) == nil { return }
        ifThreadedMessageUpdateCount(message: message)
        // Stamp before the message is added, so it renders with the right state.
        applyIncomingReplySubscription(message: message)
        if checkThreadedMessageBelongsToThisConversation(message: message) {
            // Offline ON: a swept message makes no sound or indicator (UIK-SYNC-02).
            if !(OfflineGate.isOn() && MessageIdentity.isSyncDelivered(message)) {
                self.newMessageReceived?(message)
            }
            self.add(message: message)
        }
    }

    public func onFormMessageReceived(message: FormMessage) {
        onMessageReceived(message: message)
    }

    public func onSchedulerMessageReceived(message: SchedulerMessage) {
        onMessageReceived(message: message)
    }

    public func onCustomInteractiveMessageReceived(message: CustomInteractiveMessage) {
        onMessageReceived(message: message)
    }

    public func onCardMessageReceived(message: CardMessage) {
        onMessageReceived(message: message)
    }

    public func onNewCardMessageReceived(cardMessage: BaseMessage) {
        onMessageReceived(message: cardMessage)
    }

    public func onTextMessageReceived(textMessage: TextMessage) {
        onMessageReceived(message: textMessage)
    }

    public func onMediaMessageReceived(mediaMessage: MediaMessage) {
        onMessageReceived(message: mediaMessage)
    }

    public func onCustomMessageReceived(customMessage: CustomMessage) {
        onMessageReceived(message: customMessage)
    }

    public func onMessagesDelivered(receipt: MessageReceipt) {
        update(receipt: receipt)
    }
    
    public func onMessagesRead(receipt: MessageReceipt) {
        update(receipt: receipt)
    }
    
    public func onMessagesReadByAll(receipt: MessageReceipt) {
        update(receipt: receipt)
    }
    
    public func onMessagesDeliveredToAll(receipt: MessageReceipt) {
        update(receipt: receipt)
    }
    
    public func ccMessageRead(message: CometChatSDK.BaseMessage) {
        self.update(message: message)
    }
    
    public func ccMessageDeleted(message: BaseMessage) {
        if checkThreadedMessageBelongsToThisConversation(message: message) {
            if hideDeletedMessages {
                remove(message: message)
            } else {
                update(message: message)
            }
        }
        markQuotesDeleted(of: message)
    }
    
    public func onMessageDeleted(message: BaseMessage) {
        if checkThreadedMessageBelongsToThisConversation(message: message) {
            if hideDeletedMessages {
                remove(message: message)
            } else {
                update(message: message)
            }
        }
        markQuotesDeleted(of: message)
    }

    /// A loaded reply keeps its own copy of the message it quotes, so deleting the
    /// original leaves the reply's preview showing the deleted content. Marks every
    /// loaded copy as deleted and refreshes those rows so the preview reads
    /// "This message was deleted".
    func markQuotesDeleted(of deleted: BaseMessage) {
        guard deleted.id > 0 else { return }
        let deletedAt = deleted.deletedAt > 0 ? deleted.deletedAt : Date().timeIntervalSince1970
        DispatchQueue.main.async { [weak self] in
            guard let this = self else { return }
            for (sectionIndex, section) in this.messages.enumerated() {
                for (rowIndex, message) in section.messages.enumerated() {
                    guard let quoted = message.quotedMessage, quoted.id == deleted.id,
                          quoted.deletedAt <= 0 else { continue }
                    quoted.deletedAt = deletedAt
                    quoted.deletedBy = deleted.deletedBy
                    this.updateAtIndex?(sectionIndex, rowIndex, message)
                }
            }
        }
    }
    
    public func ccReplyToMessage(message: BaseMessage, status: MessageStatus) {
        if status == .inProgress {
            quotedMessage = message
        } else if status == .error || status == .success {
            quotedMessage = nil
        }
    }
    
    public func ccMessageSent(message: CometChatSDK.BaseMessage, status: MessageStatus) {
        ccMessageSent?(message, status)
        
        if status == .success {
            // Offline ON: a reply counted when it was queued is not counted again by its ack.
            if !offlineTakeCountedReply(message) {
                ifThreadedMessageUpdateCount(message: message)
            }
            // Cases 2 and 4: sending subscribes the sender server-side, for a thread
            // reply and for a root alike — mirror it locally.
            applyOwnMessageSent(message: message)
        }

        if checkThreadedMessageBelongsToThisConversation(message: message) {
            switch status {
            case .inProgress:
                if user?.isAgentic == true {
                    markFailedStreamBubblesForRemoval()
                }
                add(message: message)
                if user?.isAgentic ?? false, message is TextMessage {
                    CometChatAIStreamService.shared.isAIBusy = true
                }
            case .success, .error:
                if (user?.isAgentic ?? false && threadedPArentMessageId <= 0 && !messages.isEmpty) {
                    threadedPArentMessageId = message.id
                    self.messagesRequestBuilder = messagesRequestBuilder.set(uid: user?.uid ?? "").setParentMessageId(parentMessageId: threadedPArentMessageId)
                    self.messagesRequest = self.messagesRequestBuilder.build()
                }
                if let message = message as? TextMessage, threadedPArentMessageId > 0, user?.isAgentic ?? false, status != .error {
                    startStreaming(runId: message.id, assistant: user!)
                }
            }
            update(message: message)
        }
    }
    
    public func removeMarkedFailedStreamMessages() {
        DispatchQueue.main.async { [weak self] in
            guard let this = self else { return }
            
            var deletions: [(section: Int, row: Int, msg: BaseMessage)] = []
            var emptySections: [Int] = []
            
            for section in this.messages.indices.reversed() {
                for row in this.messages[section].messages.indices.reversed() {
                    let msg = this.messages[section].messages[row]
                    if msg.metaData?["__remove_stream_error__"] as? Bool == true {
                        deletions.append((section, row, msg))
                        this.messages[section].messages.remove(at: row)
                    }
                }
                if this.messages[section].messages.isEmpty {
                    emptySections.append(section)
                }
            }
            
            // Remove empty sections from data source
            for section in emptySections.sorted(by: >) {
                if section < this.messages.count {
                    this.messages.remove(at: section)
                }
            }
            
            // Perform table updates cleanly
            this.deleteBatch?(deletions, emptySections)
        }
    }

    
    private func markFailedStreamBubblesForRemoval() {
        for section in messages.indices {
            for row in messages[section].messages.indices {
                if let streamMessage = messages[section].messages[row] as? StreamMessage,
                   streamMessage.metaData?["__stream_error__"] as? Bool == true {
                    messages[section].messages[row].metaData?["__remove_stream_error__"] = true
                }
            }
        }
    }
    
    public func ccMessageEdited(message: BaseMessage, status: MessageStatus) {
        if checkThreadedMessageBelongsToThisConversation(message: message) {
            if status == .success{
                self.update(message: message)
            }
        }
    }
    
    public func onMessageModerated(message: BaseMessage) {
        if MessageUtils.isMessageModerationDisapproved(message: message) {
            for (index, (_, messages)) in messages.enumerated() {
                if let messageIndex = messages.firstIndex(where: { $0.id == message.id }) {
                    self.messages[index].messages[messageIndex] = message
                    self.updateAtIndex?(index, messageIndex, message)
                    return
                }
            }
        }
    }

    
    public func onMessageEdited(message: BaseMessage) {
        // Case 5: an edited thread reply that mentions me subscribes me to the parent
        // server-side, whoever edited it and whether the mention was just added or
        // preserved. `ownAuthorshipSubscribes: false` because editing my own message
        // does not re-subscribe me — only a mention does. A no-op on non-thread edits.
        applyIncomingReplySubscription(message: message, ownAuthorshipSubscribes: false)

        if checkThreadedMessageBelongsToThisConversation(message: message) {
            self.update(message: message)
        }
    }

    /// The payload is the updated message, so the meta-row fast path is enough — no reload.
    /// A message not in this conversation simply isn't found and is ignored.
    public func onMessagePinned(message: BaseMessage) {
        updatePinSaveState(message: message)
    }

    public func onMessageUnpinned(message: BaseMessage) {
        updatePinSaveState(message: message)
    }

    public func onMessageSaved(message: BaseMessage) {
        updatePinSaveState(message: message)
    }

    public func onMessageUnsaved(message: BaseMessage) {
        updatePinSaveState(message: message)
    }

    /// This device already applied the change optimistically, so only a failure needs
    /// acting on — the emitter carries the rolled-back message.
    public func ccMessagePinned(message: BaseMessage, status: MessageStatus) {
        guard status == .error else { return }
        updatePinSaveState(message: message)
    }

    public func ccMessageSaved(message: BaseMessage, status: MessageStatus) {
        guard status == .error else { return }
        updatePinSaveState(message: message)
    }

    public func onMessageReactionAdded(reactionEvent: ReactionEvent) {
        if !disableReaction {
            updateReaction(reactionEvent: reactionEvent, updateType: .REACTION_ADDED)
        }
    }
    
    public func onMessageReactionRemoved(reactionEvent: ReactionEvent) {
        if !disableReaction {
            updateReaction(reactionEvent: reactionEvent, updateType: .REACTION_REMOVED)
        }
    }
    
}


extension MessageListViewModel: CometChatGroupDelegate {
    
    public func onGroupMemberJoined(action: CometChatSDK.ActionMessage, joinedUser: CometChatSDK.User, joinedGroup: CometChatSDK.Group) {
        self.newMessageReceived?(action)
        self.add(message: action)
    }
    
    public func onGroupMemberLeft(action: CometChatSDK.ActionMessage, leftUser: CometChatSDK.User, leftGroup: CometChatSDK.Group) {
        /*
         close detail
         */
        self.newMessageReceived?(action)
        self.add(message: action)
    }
    
    public func onGroupMemberKicked(action: CometChatSDK.ActionMessage, kickedUser: CometChatSDK.User, kickedBy: CometChatSDK.User, kickedFrom: CometChatSDK.Group) {
        /*
         // append to list.
         */
        self.newMessageReceived?(action)
        self.add(message: action)
        
    }
    
    public func onGroupMemberBanned(action: CometChatSDK.ActionMessage, bannedUser: CometChatSDK.User, bannedBy: CometChatSDK.User, bannedFrom: CometChatSDK.Group) {
        /*
         Append to the list.
         */
        self.newMessageReceived?(action)
        self.add(message: action)
    }
    
    public func onGroupMemberUnbanned(action: CometChatSDK.ActionMessage, unbannedUser: CometChatSDK.User, unbannedBy: CometChatSDK.User, unbannedFrom: CometChatSDK.Group) {
        /*
         Do Nothing.
         */
        self.newMessageReceived?(action)
        self.add(message: action)
    }
    
    public func onGroupMemberScopeChanged(action: CometChatSDK.ActionMessage, scopeChangeduser: CometChatSDK.User, scopeChangedBy: CometChatSDK.User, scopeChangedTo: String, scopeChangedFrom: String, group: CometChatSDK.Group) {
        self.newMessageReceived?(action)
        self.add(message: action)
    }
    
    public func onMemberAddedToGroup(action: CometChatSDK.ActionMessage, addedBy: CometChatSDK.User, addedUser: CometChatSDK.User, addedTo: CometChatSDK.Group) {
        self.newMessageReceived?(action)
        self.add(message: action)
    }
}



extension MessageListViewModel: CometChatGroupEventListener { 
    
    public func ccGroupMemberKicked(action: ActionMessage, kickedUser: User, kickedBy: User, kickedFrom: Group) {
        self.newMessageReceived?(action)
        self.add(message: action)
    }
    
    public func ccGroupMemberAdded(messages: [ActionMessage], usersAdded: [User], groupAddedIn: Group, addedBy: User) {
        if groupAddedIn.guid == group?.guid {
            messages.forEach { messages in
                self.newMessageReceived?(messages)
                self.add(message: messages)
            }
        }
    }
    
    public func ccGroupMemberBanned(action: ActionMessage, bannedUser: User, bannedBy: User, bannedFrom: Group) {
        self.newMessageReceived?(action)
        self.add(message: action)
    }
    
    public func ccGroupMemberUnbanned(action: ActionMessage, unbannedUser: User, unbannedBy: User, unbannedFrom: Group) {
        self.newMessageReceived?(action)
        self.add(message: action)
    }
    
    public func ccGroupMemberScopeChanged(action: ActionMessage, updatedUser: User, scopeChangedTo: String, scopeChangedFrom: String, group: Group) {
        if group.guid == self.group?.guid {
            if (CometChat.getLoggedInUser()?.uid == updatedUser.uid) {
                if let newScope = CometChat.GroupMemberScopeType.from(string: scopeChangedFrom) {
                    self.group?.scope = newScope
                }
            }
            self.newMessageReceived?(action)
            self.add(message: action)
        }
    }
    
}

extension MessageListViewModel: CometChatCallDelegate {
    public func onIncomingCallReceived(incomingCall: CometChatSDK.Call?, error: CometChatSDK.CometChatException?) {
        if let incomingCall = incomingCall {
            self.add(message: incomingCall)
        }
    }
    
    public func onOutgoingCallAccepted(acceptedCall: CometChatSDK.Call?, error: CometChatSDK.CometChatException?) {
        if let acceptedCall = acceptedCall {
            self.add(message: acceptedCall)
        }
    }
    
    public func onOutgoingCallRejected(rejectedCall: CometChatSDK.Call?, error: CometChatSDK.CometChatException?) {
        if let rejectedCall = rejectedCall {
            self.add(message: rejectedCall)
        }
    }
    
    public func onIncomingCallCancelled(canceledCall: CometChatSDK.Call?, error: CometChatSDK.CometChatException?) {
        if let canceledCall = canceledCall {
            self.add(message: canceledCall)
        }
    }
    
    public func onCallEndedMessageReceived(endedCall: Call?, error: CometChatException?) {
        if let endedCall = endedCall {
            self.add(message: endedCall)
        }
    }
    
}

extension MessageListViewModel:  CometChatCallEventListener {
    
    public func ccOutgoingCall(call: Call) {
        self.add(message: call)
    }

    public func ccCallAccepted(call: Call) {
        self.add(message: call)
    }

    public func ccCallRejected(call: Call) {
        self.add(message: call)
    }

    public func ccCallEnded(call: Call) {
        if let _ =   (call.callReceiver as? User) {
            self.add(message: call)
        }
    }
    
}


extension MessageListViewModel: CometChatUIEventListener {
    
    public func showPanel(id: [String : Any]?, alignment: UIAlignment, view: UIView?) {
        if !isForThisView(id: id) { return }
        if let view = view {
            switch alignment {
            case .messageListTop:
                setHeaderView?(view)
            case .messageListBottom:
                setFooterView?(view)
            case .composerTop, .composerBottom: break
            }
        }
    }
    
    public func hidePanel(id: [String : Any]?, alignment: UIAlignment) {
        if !isForThisView(id: id) { return }
        switch alignment {
        case .messageListTop:
            hideHeaderView?(true)
        case .messageListBottom:
            hideFooterView?(true)
        case .composerTop, .composerBottom:
            hideFooterView?(true)
        }
    }
    
    fileprivate func isForThisView(id: [String:Any]?) -> Bool {
        guard let id = id , !id.isEmpty else { return false }
        if (id["uid"] != nil && id["uid"] as? String ==
            self.user?.uid) || (id["guid"] != nil && id["guid"] as? String ==
                                      self.group?.guid) {
            
            if (id["parentMessageId"] != nil &&
                id["parentMessageId"] as? Int == self.parentMessage?.id) {
                return true
            }else if(id["parentMessageId"] == nil && self.parentMessage == nil ){
                return true;
            }
        }
        return false
    }
}

extension MessageListViewModel: AIAssistantEventsDelegate, QueueCompletionCallback {
    
    // MARK: - AI Assistant Message Handling
    
    public func onAIAssistantMessageReceived(message: AIAssistantMessage) {
        isThinkingHidden = false
        let runId = message.runId
        guard runId > 0 else { return }
        
        guard self.getTemplate(for: message) != nil else { return }
        
        ifThreadedMessageUpdateCount(message: message)
        
        if checkThreadedMessageBelongsToThisConversation(message: message) {
            
            CometChatAIStreamService.shared.aiAssistantMessages[runId] = message
            CometChatAIStreamService.shared.setQueueCompletionCallback(runId: runId, callback: self)
        }
    }
    
    public func onAIAssistantEventReceived(_ event: AIAssistantBaseEvent) {
        let runId = event.id
        rememberBubbleRunId(of: event)
        
        CometChatAIStreamService.shared.handleIncomingEvent(runId: runId, event: event)
        if CometChatAIStreamService.shared.runExists(runId: runId) {
            processNextEvent(runId: runId, event: event)
        }
    }
    
    private func processNextEvent(runId: Int, event: AIAssistantBaseEvent) {
        guard runId == event.id else { return }
        
        let delay = CometChatAIStreamService.shared.streamProcessingDelay
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(Int(delay))) {
            switch event {
            case let run as AIAssistantRunStartedEvent:
                self.handleRunStarted(run)
            case let run as AIAssistantRunFinishedEvent:
                self.handleRunFinished(run)
            case let toolEnd as AIAssistantToolEndedEvent:
                self.handleToolCallEnd(toolEnd)
            default:
                break // Other events handled separately
            }
        }
    }
    
    
    // MARK: - Run Lifecycle
    
    private func handleRunStarted(_ event: AIAssistantRunStartedEvent) {
        CometChatLogger.debug("🚀 Run Started | runId: \(event.runId)")

    }
    
    private func handleRunFinished(_ event: AIAssistantRunFinishedEvent) {
        let runId = event.runId
        CometChatLogger.debug("✅ Run Finished | runId: \(runId)")
    }
    
    private func handleToolCallEnd(_ event: AIAssistantToolEndedEvent) {
        let runId = event.runId
        if let messageId = CometChatAIStreamService.shared.getMessageIdForRun(runId: runId) {
            CometChatLogger.debug("🛠️ Tool Ended | runId: \(runId) for messageId: \(messageId)")
        }
    }
    
    
    // MARK: - Queue Completion
    public func onQueueCompleted(_ aiAssistantMessage: CometChatSDK.AIAssistantMessage?, _ aiToolResultMessage: CometChatSDK.AIToolResultMessage?, _ aiToolArgumentMessage: CometChatSDK.AIToolArgumentMessage?) {
        CometChatAIStreamService.shared.isAIBusy = false
        guard let assistantMessage = aiAssistantMessage else { return }
        
        let runId = assistantMessage.runId
        pendingAIMessages.removeValue(forKey: runId)
        completeStreaming(runId: runId, finalMessage: assistantMessage)
        CometChatAIStreamService.shared.clearBuffer(runId: runId)
    }
    
    
    // MARK: - Streaming Lifecycle
    
    func startStreaming(runId: Int, assistant: CometChatSDK.User, parentMessageId: Int? = nil) {
        guard !hasStreamPlaceholder(for: runId) else { return }
        
        DispatchQueue.main.async { [weak self] in
            guard let this = self else { return }
            
            self?.placeholder = StreamMessage(
                receiverUid: CometChatUIKit.getLoggedInUser()?.uid ?? "",
                receiverType: .user,
                text: "",
                runId: runId,
                threadId: ""
            )
            
            self?.placeholder?.runId = runId
            self?.placeholder?.muid = "stream_placeholder_\(runId)"
            self?.placeholder?.parentMessageId = parentMessageId ?? 0
            self?.placeholder?.sender = assistant
            self?.placeholder?.metaData = [
                "__streaming_placeholder__": true,
                "__show_thinking__": true,
                "runId": runId
            ]
            
            this.add(message: (self?.placeholder)!)
        }
    }
    
    // MARK: - Stream Completion / Failure
    func completeStreaming(runId: Int, finalMessage: CometChatSDK.BaseMessage) {

        DispatchQueue.main.async { [weak self] in
            guard let this = self else { return }

            // Ensure thinking is off
            if let final = finalMessage as? StreamMessage {
                final.metaData?["__show_thinking__"] = false
            }

            // Replace placeholder
            for (sectionIndex, group) in this.messages.enumerated() {
                if let rowIndex = group.messages.firstIndex(where: {
                    $0.metaData?["runId"] as? Int == runId &&
                    $0.metaData?["__streaming_placeholder__"] as? Bool == true
                }) {
                    this.messages[sectionIndex].messages[rowIndex] = finalMessage
                    this.updateAtIndex?(sectionIndex, rowIndex, finalMessage)
                    return
                }
            }

            // Fallback
            this.add(message: finalMessage)
        }
    }

    
    func failStreaming(runId: Int, error: Error) {
        
        DispatchQueue.main.async { [weak self] in
            guard let this = self else { return }
            for (sectionIndex, group) in this.messages.enumerated() {
                if let rowIndex = group.messages.firstIndex(where: {
                    $0.metaData?["runId"] as? Int == runId &&
                    $0.metaData?["__streaming_placeholder__"] as? Bool == true
                }), let placeholder = group.messages[rowIndex] as? StreamMessage {
                    
                    placeholder.metaData?["__streaming_error__"] = error.localizedDescription
                    placeholder.text = "ERROR".localize() + ": " + error.localizedDescription
                    
                    this.messages[sectionIndex].messages[rowIndex] = placeholder
                    this.updateAtIndex?(sectionIndex, rowIndex, placeholder)
                    break
                }
            }
        }
    }
    
    
    // MARK: - Utilities & Cleanup
    private func hasStreamPlaceholder(for runId: Int) -> Bool {
        return messages.contains { group in
            group.messages.contains {
                ($0.metaData?["runId"] as? Int == runId) &&
                ($0.metaData?["__streaming_placeholder__"] as? Bool == true)
            }
        }
    }
    
    public func setupStreamingSpeedIfNeeded() {
        guard let user = user, user.isAgentic, let speed = streamingSpeed else { return }
        // Lowered min delay to make streaming a bit faster
        let delay = max(0.01, min(Double(speed) / 1000.0, 0.5))
        CometChatAIStreamService.shared.streamProcessingDelay = delay
    }
    
    public func cleanupPendingMessages() {
        pendingAIMessages.removeAll()
    }
    
    /// Stops the AI streams this list owns and clears its pending AI messages. It no longer
    /// resets the whole stream service; for a full reset call `CometChatAIStreamService.shared.cleanupAll()`.
    public func cleanup() {
        stopOwnedStreams()
        pendingAIMessages.removeAll()
    }

    /// The stream bubble keeps a reply's state (buffered text) under the event's `runId`,
    /// which can differ from the id the placeholder and the service queue use (`event.id`).
    /// Remembers that id when the event belongs to a run this list owns, so teardown can
    /// free the state kept under it too. It never records another chat's runs.
    private func rememberBubbleRunId(of event: AIAssistantBaseEvent) {
        let placeholderRunId = event.id
        guard event.responds(to: NSSelectorFromString("runId")),
              let bubbleRunId = event.value(forKey: "runId") as? Int,
              bubbleRunId > 0, bubbleRunId != placeholderRunId else { return }
        // `messages` is UI state: read it on the main thread (SDK callbacks may arrive elsewhere).
        let record = { [weak self] in
            guard let self = self, self.ownedStreamRunIds().contains(placeholderRunId) else { return }
            self.bubbleStreamRunIds.insert(bubbleRunId)
        }
        if Thread.isMainThread { record() } else { DispatchQueue.main.async(execute: record) }
    }

    /// Run ids this list owns: its stream placeholders, its pending AI messages, the runs
    /// whose queue-completion callback is this view model, and the ids its stream bubbles
    /// buffer replies under.
    private func ownedStreamRunIds() -> Set<Int> {
        var runIds = Set(pendingAIMessages.keys).union(bubbleStreamRunIds)
        for group in messages {
            for message in group.messages where message.metaData?["__streaming_placeholder__"] as? Bool == true {
                if let runId = message.metaData?["runId"] as? Int { runIds.insert(runId) }
            }
        }
        runIds.formUnion(CometChatAIStreamService.shared.runIds(withCompletionCallback: self))
        return runIds
    }

    /// Stops only the runs this list owns. The stream service is process-wide, so
    /// `cleanupAll()` here would wipe the buffers, queues and controllers of a reply
    /// streaming in another chat, which then stops receiving chunks and its end event.
    /// A run of another chat that has queued events but no bubble bound yet is not owned
    /// by this list and is left alone. The stopped runs' late events are ignored by the
    /// service, so a closed chat leaves no queue behind.
    internal func stopOwnedStreams() {
        let service = CometChatAIStreamService.shared
        for runId in ownedStreamRunIds() {
            service.stopStreamingForClosedRun(runId: runId)
        }
        bubbleStreamRunIds.removeAll()
        // A list that owns no run yet (send in flight, send failed, no reply) still
        // set `isAIBusy` on send. Clear it unless a stream is actually being drained,
        // so closing the chat doesn't leave every composer's send button disabled.
        if !service.hasActiveStream() {
            service.isAIBusy = false
        }
    }
}


// MARK: - Connection Listener

extension MessageListViewModel: CometChatConnectionDelegate {
    
    public func connected() {
        if let user = user, user.isAgentic {
            CometChatStreamCallBackEvents.ccStreamCompleted(true)
            CometChatAIStreamService.shared.onConnected()
        }else{
            updateUserAndGroup()
            // Back online: older messages may be read again on scroll (set only on the offline path).
            // A blocked "Connect to load more" edge loads its page once by itself (D84 rule 9).
            OfflineSnapshotMain.run { [weak self] in
                guard let this = self else { return }
                let older = this.offline.needsConnectToLoadMore
                let newer = this.offline.newerReadsWaitForConnection
                this.offline.needsConnectToLoadMore = false
                this.offline.newerReadsWaitForConnection = false
                this.offlineLoadBlockedEdges(older: older, newer: newer)
            }
            // Offline ON: no kit message fetch on reconnect. The SDK's sweep delivers what was missed
            // on the normal received callbacks (source == .sync) and through the hub (UIK-SYNC-01).
            if OfflineGate.isOn() {
                offlineRedrawMediaRowsAfterConnect()
                // The first read failed for want of a connection and the offline state shows: read once more.
                OfflineSnapshotMain.run { [weak self] in self?.offlineReloadAfterErrorOnConnect() }
                return
            }
            // Offline is off now: rows sent on the offline path that never got an answer were dropped
            // by the SDK silently (kill switch). Show them failed, with Retry and Delete (UIK-LIFE-03, R162).
            offlineHandleKillSwitch()
            fetchActionMessages { success in
                if success { self.fetchMissedMessages() }
            }
        }
    }
    
    public func disconnected() {
        offlineKillSwitchCheck()
        if let user = user, user.isAgentic {
            CometChatStreamCallBackEvents.ccStreamInterrupted(true)
            CometChatAIStreamService.shared.onDisconnected()
            placeholder?.metaData?["__stream_error__"] = true
        }
    }
    
    public func connecting() { offlineKillSwitchCheck() }

    public func onConnectionError(_ error: CometChatException) {
        offlineKillSwitchCheck()
        if let user = user, user.isAgentic {
            CometChatStreamCallBackEvents.ccStreamInterrupted(true)
            CometChatAIStreamService.shared.onConnectionError(error)
        }
    }
    
    private func handleInterruptedRuns() {
        for index in messages.indices {
            messages[index].messages.removeAll { $0 is StreamMessage }
        }

        DispatchQueue.main.async { [weak self] in
            self?.reload?()
        }
    }


}
