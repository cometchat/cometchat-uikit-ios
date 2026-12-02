import Foundation
import Observation
import CometChatSDK

/// The message list's store — a port of Android's `CometChatMessageListViewModel`
/// (`chatuikit-core/…/viewmodel/CometChatMessageListViewModel.kt`, "VM") and the repository behind
/// it, at `ff3d94b42` (plan §7 `message-list/store`; CometChatCore.md §4).
///
/// **It mirrors the view model**, as ``MessageComposerStore`` mirrors the composer's: every state
/// flow an observable property under the same name, every public function a public method under
/// the same name, one-shot flows as ``events``. Both toolkits take it as `store:` (Android's
/// `viewModel:`), so they cannot disagree about what the view model does. Behaviour is Android's
/// line for line, **defects included** — each pinned by a test and listed in `android-bugs.md`:
///
/// * a failed reaction, a failed delete and a failed newer page change nothing and report
///   nothing (L1, L24, L21); a failed older page puts ``MessageListState/error(_:)`` over a
///   populated list (L25); one in-flight flag guards both directions (L20);
/// * every reaction event refetches the held message, `hideReactions` or not (L2, L26);
/// * the list's own delete emits no `MessageDeleted` (L3);
/// * a live message matching a held `muid` but no held id is dropped (L180);
/// * a group action from the Kit bus with no text gets a hard-coded English sentence (L181).
///
/// ## What it owns
///
/// * **The rows** — ``messages``, oldest first, and ``state``, the entries built from them
///   (``MessageListEntries/build(_:unreadAnchorID:inThread:calendar:labels:)``). The SDK object
///   behind each row is kept for callbacks (``sdkMessage(for:)``).
/// * **Paging** — ``fetchMessages()`` (older), ``fetchNextMessages()`` (newer),
///   ``fetchMessagesWithUnreadCount()``, ``goToMessage(_:highlight:)``, reconnect.
/// * **Live updates** — the SDK's message, group, call and connection listeners through one
///   ``SDKEventProxy`` (plan D3), and the Kit bus's message, group and call events.
/// * **Receipts and unread** — delivery on arrival, read on reaching the bottom, the unread anchor.
/// * **The server-first actions** — delete, reactions, flag, mark unread, translate (plan D8).
/// * **AI** — smart replies, the conversation starter and summary, and the agent chat's
///   ``CometChatAIStreamService`` (plan §2.3).
///
/// Thread subscription (plan D9) and the pin / save echo (D10) are applied by
/// `message-list/thread-subscription` and `message-list/pin-save`; the store carries both states
/// forward on every replace (CometChatCore.md §4.2).
///
/// ## Seeded
///
/// ``init(seeded:)`` pins ``state`` for the storybook and is **inert**: no fetch, no listener, no
/// mark-as-read, no SDK call (CometChatCore.md §4; traps.md).
///
/// **Not `final`** — ``MessageListPolicy`` carries the hooks; subclassing stays available, as
/// Android's view model is `open`.
@MainActor
@Observable
public class MessageListStore {

    // MARK: - State (VM `:233-450`)

    /// The rows, as the pure list renders them.
    public internal(set) var state: MessageListState = .loading
    /// `messages` (VM `:257`) — oldest first.
    public internal(set) var messages: [ChatMessage] = []
    /// `hasMorePreviousMessages` (VM `:275`).
    public internal(set) var hasMorePreviousMessages = true
    /// `hasMoreNewMessages` (VM `:284`).
    public internal(set) var hasMoreNewMessages = false
    /// `isInProgress` (VM `:293`) — **one** flag for both directions (android-bugs.md L20).
    public internal(set) var isInProgress = false
    /// `scrollToMessageId` (VM `:302`) — the jump's target, until ``clearScrollToMessage()``.
    public internal(set) var scrollToMessageID: MessageID?
    /// `highlightScroll` (VM `:608`).
    public internal(set) var highlightScroll = false
    /// `unreadMessageAnchor` (VM `:311`) — the message the "New" separator sits before.
    public internal(set) var unreadMessageAnchorID: MessageID?
    /// `unreadCount` (VM `:320`).
    public internal(set) var unreadCount = 0
    /// `typingUsers` (VM `:357`) — kept, as Android keeps it; neither Android list draws it
    /// (plan §4, state 22).
    public internal(set) var typingUsers: [ChatUser] = []
    /// `deleteState` (VM `:334`) — no toolkit reads it (android-bugs.md L24).
    public internal(set) var deleteState: MessageDeleteState = .idle
    /// `flagState` (VM `:348`).
    public internal(set) var flagState: MessageFlagState = .idle
    /// `idMap` (VM `:233`) — ``MessageComposerStore/MapId`` keys for this chat and, in a thread,
    /// its parent.
    public internal(set) var idMap: [String: String] = [:]
    /// The connection overlay, from the kit-wide scaffold (plan §4, state 28) — not Android's.
    public internal(set) var connectionNotice: ConnectionNotice?
    /// Bumped whenever Android emits `scrollToBottomEvent` (VM `:459`) — a counter, so two requests
    /// are two scrolls. The event is also on ``events``.
    public internal(set) var scrollToBottomToken = 0

    /// `smartReplies` / `smartRepliesUIState` (VM `:370-383`).
    public internal(set) var smartReplies: [String] = []
    public internal(set) var smartRepliesUIState: SmartRepliesUIState = .idle
    /// `conversationStarterReplies` / `conversationStarterUIState` (VM `:395-408`).
    public internal(set) var conversationStarterReplies: [String] = []
    public internal(set) var conversationStarterUIState: ConversationStarterUIState = .idle
    /// `conversationSummary` / `conversationSummaryUIState` (VM `:429-442`).
    public internal(set) var conversationSummary: String?
    public internal(set) var conversationSummaryUIState: ConversationSummaryUIState = .idle

    /// `isAgentChat()` (VM `:783`) — a one-to-one chat with a user whose role is `@agentic`.
    public internal(set) var isAgentChat = false
    /// The agent's greeting, from its `metadata` (state 38; `MessageListHelpers.kt:146-165`).
    public internal(set) var agentGreeting: AgentGreeting?
    /// `getAIStreamService()` (VM `:765`) — created for an agent chat, cleared otherwise.
    public internal(set) var aiStreamService: CometChatAIStreamService?

    /// The chat — `user` / `group` (VM `:627-630`).
    public internal(set) var user: User?
    public internal(set) var group: Group?
    /// `getParentMessageId()` (VM `:1520`) — `-1` in the main list.
    public internal(set) var parentMessageID: Int = -1
    /// `getParentMessage()` (VM `:1534`).
    public internal(set) var parentMessage: BaseMessage?
    /// The toast showing now — the list's feedback (plan §4, state 44), a value both toolkits present
    /// (`.cometChatToast` / `CometChatToast`). Android shows it from the list itself (Compose
    /// `CometChatMessageList.kt:1008`); here the store publishes it. Set by ``showToast(_:)``.
    public internal(set) var toast: CometChatToastMessage?

    /// A thread (`parentMessageID > 0`).
    public var isThreadView: Bool { parentMessageID > 0 }
    /// Android's `isAtLatestPosition` (VM `:4871`): no rows, or the last row is the latest message.
    public var isAtLatestPosition: Bool {
        MessageListRules.isAtLatestPosition(lastMessageID: rows.last?.message.id, latestMessageID: latestMessageID)
    }
    /// The first unread message after the last read one — `getFirstUnreadMessage` (VM `:3659-3672`).
    public var firstUnreadMessageID: MessageID? { firstUnreadMessage()?.message.id }

    /// The store's one-shot outputs — Android's `SharedFlow`s. Each read is a new subscription; an
    /// event with no subscriber is dropped, as a `SharedFlow` without replay drops it.
    public var events: AsyncStream<MessageListStoreEvent> { eventChannel.subscribe() }

    /// Compose's `pinSaveConfirmation` (`CometChatMessageList.kt:868`): the unpin / unsave
    /// confirmation to present (state 43) — ``confirmPinSave(_:)`` or ``dismissPinSaveConfirmation()``
    /// answers it (`MessageListStore+PinSave.swift`).
    public internal(set) var pinSaveConfirmation: PinSaveConfirmation?

    // MARK: - Configuration (VM `:681-731`)

    /// `setDisableReceipt` (VM `:1446`).
    public var disableReceipt = false
    /// `setHideDeleteMessage` (VM `:1472`) — Compose always passes `false` (ML `:1244`).
    public var hideDeleteMessage = false
    /// `setStartFromUnreadMessages` (VM `:1484`).
    public var startFromUnreadMessages = false
    /// `setUnreadThreshold` (VM `:1493`) — default 30.
    public var unreadThreshold = 30
    /// `setLoadLastAgentConversation` (VM `:1510`).
    public var loadLastAgentConversation = false
    /// `setDisableSoundForMessages` (VM `:1541`) — wins over ``customSoundForMessages``.
    public var disableSoundForMessages = false
    /// `setCustomSoundForMessages` (VM `:1548`).
    public var customSoundForMessages: URL?
    /// `setEnableConversationStarter` (VM `:1563-1568`): turning it off clears the starters.
    public var enableConversationStarter = false {
        didSet { if !enableConversationStarter { clearConversationStarter() } }
    }
    /// `setEnableSmartReplies` (VM `:1581-1586`): turning it off clears the replies.
    public var enableSmartReplies = false {
        didSet { if !enableSmartReplies { clearSmartReplies() } }
    }
    /// `setEnableConversationSummary` (VM `:1868-1873`) — **on** by default, as Android's.
    public var enableConversationSummary = true {
        didSet { if !enableConversationSummary { dismissConversationSummary() } }
    }
    /// `setSmartRepliesDelay` (VM `:1597`), milliseconds — default 10 000.
    public var smartRepliesDelay = 10_000
    /// `setSmartReplyKeywords` (VM `:1610`) — empty means every message.
    public var smartRepliesKeywords: [String] = []
    /// The list's text formatters — the quoted message runs them (`DefaultReplyView`).
    public var textFormatters: [any CometChatTextFormatter] = [] { didSet { remapAll() } }
    /// The mention-all id the mapper matches; `nil` when mention-all is disabled.
    public var mentionAllID: String? = "all" { didSet { remapAll() } }
    /// The behaviour hooks (plan D5).
    public var policy: MessageListPolicy

    /// The calendar and clock the date separators are built with.
    public var calendar: Calendar = .current { didSet { publish() } }

    // MARK: - Internals

    /// One held message: the value the list renders and the SDK object behind it.
    struct Row {
        var message: ChatMessage
        var raw: BaseMessage
    }

    @ObservationIgnored var rows: [Row] = []
    @ObservationIgnored var phase: Phase = .loading
    /// The direction of the fetch in flight, for ``MessageListState/paginating(_:direction:)``.
    @ObservationIgnored var inFlightDirection: PaginationDirection?
    /// `latestMessageId` (VM `:589`).
    @ObservationIgnored var latestMessageID: MessageID = -1
    /// `lastReadMessageId` (VM `:599`).
    @ObservationIgnored var lastReadMessageID: MessageID = -1
    /// `gotoMessageId` (VM `:620`).
    @ObservationIgnored var gotoMessageID: MessageID = 0
    /// `firstFetch` (VM `:737`).
    @ObservationIgnored var firstFetch = true
    /// `messagesTypes` / `messagesCategories` (VM `:743-749`) — the request's, read back.
    @ObservationIgnored var messagesTypes: [String] = MessageListStore.defaultMessagesTypes
    @ObservationIgnored var messagesCategories: [String] = MessageListStore.defaultMessagesCategories
    /// `countedReplyIds` (VM `:710`).
    @ObservationIgnored var replyLedger = MessageListRules.ReplyLedger()
    /// Moderation verdicts that reached the list before their send's SUCCESS, by server id — applied
    /// again once SUCCESS has replaced the row (``updateMessageOnSuccess(_:)``; android-bugs.md L310).
    @ObservationIgnored var earlyModerationVerdicts: [MessageID: BaseMessage] = [:]
    /// `initializedId` (VM `:637`).
    @ObservationIgnored public internal(set) var initializedID: String?
    /// `agentChatParentMessageIdSet` (VM `:791`).
    @ObservationIgnored var agentChatParentMessageIDSet = false
    /// `activeStreamMessages` (VM `:794`), by run id.
    @ObservationIgnored var activeStreamMessages: [Int: StreamMessage] = [:]
    /// `processedStreamingRunIds` (VM `:799`).
    @ObservationIgnored var processedStreamingRunIDs: Set<Int> = []
    /// Each streaming run's block list — what the AI bubble draws (plan §2.3).
    @ObservationIgnored var streamBlocks: [Int: AIAssistantStream] = [:]
    /// The listener the store registers on each activated run.
    @ObservationIgnored var streamListeners: [Int: StreamRunListener] = [:]
    /// The streaming-states observation; `false` stops it.
    @ObservationIgnored var observingStreams = false
    /// The current observation's number — a pass from an earlier one does nothing.
    @ObservationIgnored var streamObservation = 0
    /// `smartRepliesJob` (VM `:728`).
    @ObservationIgnored var smartRepliesTimer: MessageListTimerToken?
    /// `listenersTag` (VM `:703`).
    @ObservationIgnored var listenersTag: String?
    @ObservationIgnored var proxy: SDKEventProxy?
    @ObservationIgnored let busSubscriptions = TaskBag()
    @ObservationIgnored let eventChannel = EventChannel<MessageListStoreEvent>(capacity: 64)
    /// Work the store launched — Android's `viewModelScope.launch`. Kept so tests can await it.
    @ObservationIgnored var inFlight: [Task<Void, Never>] = []
    @ObservationIgnored var isSeeded = false
    /// The pin / save calls (`MessageListStore+PinSave.swift`) — tests replace it.
    @ObservationIgnored var pinSaveSDK = MessageListPinSaveSDK.live
    /// This list's pin / save actions awaiting their own realtime frame (``PinSaveEchoRegistry``).
    @ObservationIgnored var pinSaveEchoes = PinSaveEchoRegistry()
    /// The polls extension's vote (`MessageListStore+Connected.swift`) — tests replace it.
    @ObservationIgnored var pollVoteCall: @MainActor (PollVote) async -> Void = MessageListStore.livePollVote
    /// The formatters Copy and Share run — Compose hands the view model its `textFormatters`
    /// parameter as it was given, `nil` meaning the raw text (`CometChatMessageList.kt:944-950`;
    /// android-bugs.md L195). `nil` here: ``textFormatters``, the store's own rule.
    public var copyTextFormatters: [any CometChatTextFormatter]?

    @ObservationIgnored let toolkit: MessageListToolkit
    @ObservationIgnored let repository: any MessageListRepository
    @ObservationIgnored let bus: CometChatEvents
    @ObservationIgnored let sdk: MessageListSDK
    @ObservationIgnored let enableListeners: Bool
    @ObservationIgnored let listenerID: String
    @ObservationIgnored let makeStreamService: @MainActor () -> CometChatAIStreamService
    /// The thread-subscription utility the list calls (plan D9) — the Kit's shared one; a test gives
    /// its own, over an isolated bus and a stubbed server.
    @ObservationIgnored var threadSubscription: ThreadSubscriptionEngine = CometChatThreadSubscription.engine
    /// `threadEventsJob` (VM `:565`) — the `SubscriptionChanged` consumer, started with the listeners.
    @ObservationIgnored var threadEventsTask: Task<Void, Never>?

    /// Android's `MessageListUIState`, which the published ``state`` is built from.
    enum Phase: Equatable {
        case loading, loaded, empty
        case error(MessageListError)
    }

    /// Android's defaults (`MessageListDefaults.kt:22-66`).
    public static let defaultMessagesTypes = ["text", "image", "video", "audio", "file", "custom", "groupMember",
                                              "meeting", "extension_poll", "extension_sticker",
                                              "extension_document", "extension_whiteboard", "card", "assistant"]
    public static let defaultMessagesCategories = ["message", "action", "call", "custom", "interactive", "card",
                                                   "agentic"]

    // MARK: - Init

    /// The shipping store, over the Kit's repository.
    ///
    /// - Parameters:
    ///   - toolkit: whose strings the rows carry — Compose's for the SwiftUI toolkit, Kotlin's for
    ///     the UIKit one (android-bugs.md L19).
    ///   - events: the bus the store listens and emits on; a test or preview passes an isolated one.
    public convenience init(toolkit: MessageListToolkit = .swiftUI, policy: MessageListPolicy = .default,
                            events: CometChatEvents = .shared) {
        self.init(repository: MessageListRepositoryImpl(), toolkit: toolkit, policy: policy, events: events)
    }

    /// A store over your own ``MessageListRepository`` — Android's factory with a custom repository.
    public convenience init(repository: any MessageListRepository, toolkit: MessageListToolkit = .swiftUI,
                            policy: MessageListPolicy = .default, events: CometChatEvents = .shared) {
        self.init(repository: repository, toolkit: toolkit, policy: policy, events: events, sdk: .live,
                  enableListeners: true, listenerID: "cometchat.uikit.messagelist.\(UUID().uuidString)",
                  makeStreamService: { CometChatAIStreamService() })
    }

    /// Every seam — for tests. `enableListeners: false` is Android's constructor flag
    /// (VM `:212`): no SDK listener and no Kit-bus subscription is made.
    init(repository: any MessageListRepository, toolkit: MessageListToolkit, policy: MessageListPolicy,
         events: CometChatEvents, sdk: MessageListSDK, enableListeners: Bool, listenerID: String,
         makeStreamService: @escaping @MainActor () -> CometChatAIStreamService) {
        self.repository = repository
        self.toolkit = toolkit
        self.policy = policy
        self.bus = events
        self.sdk = sdk
        self.enableListeners = enableListeners
        self.listenerID = listenerID
        self.makeStreamService = makeStreamService
    }

    /// A store pinned to `state`, with no session and no network — for previews and the parity
    /// harness. Inert: every fetch, listener, mark-as-read and SDK call does nothing.
    public convenience init(seeded state: MessageListState, toolkit: MessageListToolkit = .swiftUI) {
        self.init(repository: InertMessageListRepository(), toolkit: toolkit, policy: .default,
                  events: CometChatEvents(), sdk: .inert, enableListeners: false,
                  listenerID: "cometchat.uikit.messagelist.seeded", makeStreamService: { CometChatAIStreamService() })
        self.isSeeded = true
        self.state = state
        self.messages = state.entries.compactMap(\.message)
    }

    deinit {
        // Not main-actor isolated; the SDK's removals are safe from any thread. A seeded store and a
        // test store never registered (`enableListeners` is false for both).
        if enableListeners {
            CometChat.removeMessageListener("\(listenerID).message")
            CometChat.removeGroupListener("\(listenerID).group")
            CometChat.removeCallListener("\(listenerID).call")
            CometChat.removeConnectionListener("\(listenerID).connection")
        }
    }

    // MARK: - Setup (VM `:1148-1262`)

    /// `setUser` (VM `:1148-1196`): the chat, the thread, the jump target and the request; the
    /// listeners; agent-chat detection, which creates the ``aiStreamService`` and publishes it as
    /// the shared instance (VM `:1183-1194`).
    public func setUser(_ user: User, parentMessageID: Int = -1, gotoMessageID: Int = 0,
                        messagesRequestBuilder: (() -> MessagesRequest.MessageRequestBuilder)? = nil) {
        guard !isSeeded else { return }
        self.user = user
        self.group = nil
        self.parentMessageID = parentMessageID
        self.gotoMessageID = gotoMessageID
        replyLedger.reset()
        updateIdMap()
        repository.configureForUser(user, types: Self.defaultMessagesTypes, categories: Self.defaultMessagesCategories,
                                    parentMessageID: parentMessageID, builder: messagesRequestBuilder)
        adoptEffectiveFilter()
        if enableListeners {
            removeLocalEventListeners()
            addLocalEventListeners()
            removeListeners()
            addListeners()
        }
        isAgentChat = UserMapper.isAgentic(user.role)
        agentGreeting = isAgentChat
            ? AgentGreeting(name: user.name ?? "", avatarURL: UserMapper.url(user.avatar), metadata: user.metadata)
            : nil
        agentChatParentMessageIDSet = false
        if isAgentChat {
            let service = makeStreamService()
            service.attachListener(listenersTag ?? "")
            CometChatAIStreamService.setInstance(service)
            aiStreamService = service
            setupAIStreamListener()
        }
        initializedID = user.uid
        publish()
    }

    /// `setGroup` (VM `:1217-1262`): a group is never an agent chat, so the stream service is
    /// dropped and the shared instance cleared (VM `:1229-1237`).
    public func setGroup(_ group: Group, parentMessageID: Int = -1, gotoMessageID: Int = 0,
                         messagesRequestBuilder: (() -> MessagesRequest.MessageRequestBuilder)? = nil) {
        guard !isSeeded else { return }
        self.group = group
        self.user = nil
        self.parentMessageID = parentMessageID
        self.gotoMessageID = gotoMessageID
        replyLedger.reset()
        isAgentChat = false
        agentGreeting = nil
        agentChatParentMessageIDSet = false
        stopStreamObservation()
        activeStreamMessages.removeAll()
        processedStreamingRunIDs.removeAll()
        aiStreamService = nil
        CometChatAIStreamService.setInstance(nil)
        updateIdMap()
        repository.configureForGroup(group, types: Self.defaultMessagesTypes, categories: Self.defaultMessagesCategories,
                                     parentMessageID: parentMessageID, builder: messagesRequestBuilder)
        adoptEffectiveFilter()
        if enableListeners {
            removeLocalEventListeners()
            addLocalEventListeners()
            removeListeners()
            addListeners()
        }
        initializedID = group.guid
        publish()
    }

    /// `setParentMessage` (VM `:1528-1531`): the thread's root, the authority for its thread's
    /// subscription state; its id becomes the parent id.
    public func setParentMessage(_ message: BaseMessage?) {
        parentMessage = message
        if let message { parentMessageID = message.id }
    }

    /// `setUIStateEmpty` (VM `:651-653`) — the agent chat's greeting, without a fetch.
    public func setUIStateEmpty() {
        phase = .empty
        publish()
    }

    /// `adoptEffectiveFilter` (VM `:1276-1279`): the filter the repository actually configured —
    /// a caller's builder wins over the defaults (ENG-38259).
    func adoptEffectiveFilter() {
        messagesTypes = repository.effectiveTypes.isEmpty ? Self.defaultMessagesTypes : repository.effectiveTypes
        messagesCategories = repository.effectiveCategories.isEmpty
            ? Self.defaultMessagesCategories : repository.effectiveCategories
    }

    /// `generateIdMap` (VM `:3701-3721`).
    func updateIdMap() {
        var map: [String: String] = [:]
        if let user {
            map[MessageComposerStore.MapId.receiverId] = user.uid ?? ""
            map[MessageComposerStore.MapId.receiverType] = "user"
        } else if let group {
            map[MessageComposerStore.MapId.receiverId] = group.guid
            map[MessageComposerStore.MapId.receiverType] = "group"
        }
        if parentMessageID > 0 { map[MessageComposerStore.MapId.parentMessageId] = String(parentMessageID) }
        idMap = map
    }

    /// `matchesIdMap` (VM `:3772-3798`): the receiver and its type match, and a thread's parent
    /// matches — or, in the main list, the event names no thread.
    public func matchesIdMap(_ eventIDMap: [String: String]) -> Bool {
        typealias Key = MessageComposerStore.MapId
        guard idMap[Key.receiverId] == eventIDMap[Key.receiverId],
              idMap[Key.receiverType] == eventIDMap[Key.receiverType] else { return false }
        let current = idMap[Key.parentMessageId]
        let incoming = eventIDMap[Key.parentMessageId]
        if let current, (Int(current) ?? 0) > 0 { return current == incoming }
        guard let incoming else { return true }
        return (Int(incoming)).map { $0 <= 0 } ?? true
    }

    /// The configured types (VM `getTypes`, `:3743`).
    public var types: [String] { messagesTypes }
    /// The configured categories (VM `getCategories`, `:3753`).
    public var categories: [String] { messagesCategories }

    // MARK: - Fetching (VM `:2014-2410`)

    /// `fetchMessages` (VM `:2104-2187`): the next older page. Nothing while a fetch is in flight
    /// or nothing older is left. The first fetch marks the conversation read, asks for conversation
    /// starters and scrolls to the bottom; in an agent thread it also puts the parent on top. A
    /// failure publishes ``MessageListState/error(_:)`` over whatever is showing (L25).
    public func fetchMessages() {
        guard !isSeeded, hasMorePreviousMessages, !isInProgress else { return }
        isInProgress = true
        inFlightDirection = .older
        // Android's `viewModelScope` runs on `Dispatchers.Main.immediate`: a launched body runs at
        // once up to its first suspension. Each such prefix runs here before the task.
        if rows.isEmpty { phase = .loading }
        publish()
        launch {
            do {
                let page = try await self.repository.fetchPreviousMessages()
                self.hasMorePreviousMessages = !page.isEmpty
                self.rows = MessageListRules.prependOlder(page.map(self.row), to: self.rows, id: { $0.message.id })
                if self.firstFetch, self.isAgentChat, self.parentMessageID > 0,
                   !self.rows.contains(where: { $0.message.id == self.parentMessageID }) {
                    // Best effort, as Android's (VM `:2124-2146`).
                    if let parent = try? await self.repository.getMessage(self.parentMessageID) {
                        self.rows.insert(self.row(parent), at: 0)
                    }
                }
                self.phase = self.rows.isEmpty ? .empty : .loaded
                if let last = self.rows.last { self.latestMessageID = last.message.id }
                if self.firstFetch {
                    self.firstFetch = false
                    let firstUnread = self.firstUnreadMessage()
                    if self.gotoMessageID <= 0 || (firstUnread.map { $0.message.id > -1 } ?? false) {
                        self.markConversationRead()
                    }
                    self.checkAndFetchConversationStarter()
                    self.emitScrollToBottom()
                }
            } catch {
                self.phase = .error(MessageListError(source: .olderPage, error: Self.error(error)))
            }
            self.isInProgress = false
            self.inFlightDirection = nil
            self.publish()
        }
    }

    /// `fetchNextMessages` (VM `:2200-2231`): messages newer than the last row. **No failure
    /// branch** — a failed page is dropped silently, `hasMoreNewMessages` untouched (L21).
    public func fetchNextMessages() {
        guard !isSeeded, let last = rows.last, !isInProgress else { return }
        let lastID = last.message.id
        isInProgress = true
        inFlightDirection = .newer
        publish()
        launch {
            if let page = try? await self.repository.fetchNextMessages(from: lastID) {
                self.hasMoreNewMessages = !page.isEmpty
                self.rows = MessageListRules.appendNewer(page.map(self.row), to: self.rows, id: { $0.message.id })
                if let newest = self.rows.last { self.latestMessageID = newest.message.id }
                if let firstUnread = self.firstUnreadMessage(), firstUnread.message.id > -1 {
                    self.markConversationRead()
                }
            }
            self.isInProgress = false
            self.inFlightDirection = nil
            self.publish()
        }
    }

    /// `fetchMessagesWithUnreadCount` (VM `:2251-2294`): the conversation's unread count, latest and
    /// last-read ids; then the jump target, else the last read message (with `startFromUnreadMessages`
    /// and something unread), else ``fetchMessages()``; then the summary check.
    public func fetchMessagesWithUnreadCount() {
        guard !isSeeded else { return }
        guard let id = user?.uid ?? group?.guid else { return }
        let type: CometChat.ConversationType = user != nil ? .user : .group
        launch {
            do {
                let conversation = try await self.repository.getConversation(id: id, type: type)
                self.unreadCount = conversation.unreadMessageCount
                self.latestMessageID = conversation.latestMessageId
                self.lastReadMessageID = conversation.lastReadMessageId
                if self.gotoMessageID > 0 {
                    self.goToMessage(self.gotoMessageID)
                } else if self.startFromUnreadMessages, self.lastReadMessageID > 0, conversation.unreadMessageCount > 0 {
                    self.goToMessage(self.lastReadMessageID, highlight: false)
                } else {
                    self.fetchMessages()
                }
                self.checkAndFetchConversationSummary(conversation.unreadMessageCount)
            } catch {
                if self.gotoMessageID > 0 { self.goToMessage(self.gotoMessageID) } else { self.fetchMessages() }
            }
        }
    }

    /// `goToMessage` (VM `:2318-2387`): loading; the target and the pages around it, which
    /// replace the rows; the unread anchor; both paging flags from the result, and `latestMessageID`
    /// realigned when nothing newer is left (ENG-38259); the scroll target; the request rebuilt from
    /// the oldest row. Either failure publishes ``MessageListState/error(_:)``.
    public func goToMessage(_ messageID: MessageID, highlight: Bool = true) {
        guard !isSeeded else { return }
        phase = .loading
        publish()
        launch {
            // No `getMessage` of its own first: `fetchSurroundingMessages` fetches the target itself, so a
            // second request for it only added a round trip to the loading state (ENG-41365). A missing
            // target still fails the jump, from there.
            do {
                let result = try await self.repository.fetchSurroundingMessages(messageID)
                let combined = result.older + [result.target] + result.newer
                self.rows = combined.map(self.row)
                self.handleUnreadMessageState()
                self.hasMorePreviousMessages = result.hasMorePrevious
                self.hasMoreNewMessages = result.hasMoreNext
                if !result.hasMoreNext, let last = self.rows.last { self.latestMessageID = last.message.id }
                self.scrollToMessageID = messageID
                if highlight { self.highlightScroll = true }
                if let oldest = self.rows.first { self.repository.rebuildRequest(fromMessageID: oldest.message.id) }
                self.phase = self.rows.isEmpty ? .empty : .loaded
            } catch {
                self.phase = .error(MessageListError(source: .jump, error: Self.error(error)))
            }
            self.publish()
        }
    }

    /// `clearScrollToMessage` (VM `:2396`).
    public func clearScrollToMessage() { scrollToMessageID = nil }
    /// `clearHighlightScroll` (VM `:2408`).
    public func clearHighlightScroll() { highlightScroll = false }
    /// `clearGoToMessageId` (VM `:3445`).
    public func clearGoToMessageID() { gotoMessageID = 0 }

    /// `fetchLastAgentConversation` (VM `:2014-2086`): the latest session starter (a parent-level
    /// message with no parent) becomes the thread; the repository is scoped to it, the composer
    /// told (`AgentChatThreadResolved`), and its messages fetched. None, or any failure, shows the
    /// greeting (empty).
    public func fetchLastAgentConversation() {
        guard !isSeeded else { return }
        guard let user else {
            phase = .empty
            publish()
            return
        }
        phase = .loading
        publish()
        launch {
            do {
                let fetched = try await self.sdk.fetchAgentConversations(user.uid ?? "", self.messagesTypes,
                                                                        self.messagesCategories)
                if let latest = fetched.filter({ $0.parentMessageId == 0 }).max(by: { $0.id < $1.id }) {
                    self.parentMessageID = latest.id
                    self.agentChatParentMessageIDSet = true
                    self.repository.configureForUser(user, types: self.messagesTypes, categories: self.messagesCategories,
                                                     parentMessageID: self.parentMessageID, builder: nil)
                    self.updateIdMap()
                    self.bus.emitUIEvent(.agentChatThreadResolved(receiverId: user.uid ?? "",
                                                                      parentMessageId: latest.id))
                    self.fetchMessages()
                } else {
                    self.phase = .empty
                    self.publish()
                }
            } catch {
                self.phase = .empty
                self.publish()
            }
        }
    }

    // MARK: - The rows (VM `:2429-2924`)

    /// `addItem` (VM `:2429-2432`): appended; the list is loaded.
    public func addItem(_ message: BaseMessage) {
        rows.append(row(message))
        phase = .loaded
        publish()
    }

    /// `addItems` (VM `:2441-2446`).
    public func addItems(_ messages: [BaseMessage]) {
        rows += messages.map(row)
        if !messages.isEmpty { phase = .loaded }
        publish()
    }

    /// `removeItem` (VM `:2456-2462`): the first row with the message's id; empty afterwards is empty.
    @discardableResult
    public func removeItem(_ message: BaseMessage) -> Bool {
        guard let index = rows.firstIndex(where: { isRow($0, for: message) }) else {
            if rows.isEmpty { phase = .empty; publish() }
            return false
        }
        rows.remove(at: index)
        if rows.isEmpty { phase = .empty }
        publish()
        return true
    }

    /// `removeItemAt` (VM `:2472-2478`).
    @discardableResult
    public func removeItem(at index: Int) -> BaseMessage? {
        guard rows.indices.contains(index) else {
            if rows.isEmpty { phase = .empty; publish() }
            return nil
        }
        let removed = rows.remove(at: index).raw
        if rows.isEmpty { phase = .empty }
        publish()
        return removed
    }

    /// `updateItem` (VM `:2489-2491`): the first row `matching` is replaced; `false` when none is.
    @discardableResult
    public func updateItem(_ message: BaseMessage, where matching: (BaseMessage) -> Bool) -> Bool {
        replaceFirst(row(message)) { matching($0.raw) }
    }

    /// `clearItems` (VM `:2502-2505`): no rows; the list is empty.
    public func clearItems() {
        rows.removeAll()
        phase = .empty
        publish()
    }

    /// `getItems` (VM `:2514`).
    public var items: [BaseMessage] { rows.map(\.raw) }

    /// `moveItemToTop` (VM `:2546-2549`): the message goes first, replacing its row if held.
    public func moveItemToTop(_ message: BaseMessage) {
        rows.removeAll { isRow($0, for: message) }
        rows.insert(row(message), at: 0)
        phase = .loaded
        publish()
    }

    /// `addMessage` (VM `:2603-2643`): only a message for this chat and thread. An interrupted
    /// stream placeholder at the end goes first. A message whose `muid` or id is held **updates**
    /// instead of adding — by id, so a `muid` match whose id is not held is dropped (L180).
    public func addMessage(_ message: BaseMessage) {
        guard isMessageForCurrentChat(message), isThreadedMessageForCurrentChat(message) else { return }
        removeInterruptedStreamMessage()
        if !message.muid.isEmpty, rows.contains(where: { $0.raw.muid == message.muid }) {
            updateMessage(message)
            return
        }
        if message.id > 0, rows.contains(where: { $0.message.id == message.id }) {
            updateMessage(message)
            return
        }
        addItem(message)
        if !conversationStarterReplies.isEmpty { clearConversationStarter() }
    }

    /// `updateMessage` (VM `:2689-2692`): replaced by id, with pin / save, subscription, receipts and
    /// the quote carried forward from the held copy (CometChatCore.md §4.2).
    ///
    /// **Deviation, L182 (ENG-41354).** The row is the message's own: by id once it has one, by `muid`
    /// while it is a pending send (``isRow(_:for:)``). Android matches by id alone, so a failed send's
    /// ERROR (id 0) replaced the *first* unsent row — another send's — and left its own row beside it:
    /// two rows, one `muid`, and the UIKit table's diffable data source traps on the repeated identifier.
    public func updateMessage(_ message: BaseMessage) {
        let held = rows.first { isRow($0, for: message) }
        if let held { MessageCarryForward.quote(held: held.raw, payload: message) }
        let payload = row(message)
        let reconciled = MessageCarryForward.update(held: held?.message, payload: payload.message)
        replaceFirst(Row(message: reconciled, raw: message)) { isRow($0, for: message) }
    }

    /// Whether `row` is the row an update for `message` belongs to: by its server id once it has one,
    /// by its `muid` while it is still a pending send (id 0). Never "the first row with id 0" — that is
    /// whichever pending send is first, not this one (ENG-41354). A message with neither matches nothing.
    func isRow(_ row: Row, for message: BaseMessage) -> Bool {
        if message.id > 0 { return row.message.id == message.id }
        return !message.muid.isEmpty && row.raw.muid == message.muid
    }

    /// `replaceMessageAuthoritative` (VM `:2699-2704`): the payload's pin / save state wins.
    func replaceMessageAuthoritative(_ message: BaseMessage) {
        let held = rows.first { isRow($0, for: message) }
        if let held { MessageCarryForward.quote(held: held.raw, payload: message) }
        let payload = row(message)
        let reconciled = MessageCarryForward.authoritative(held: held?.message, payload: payload.message)
        replaceFirst(Row(message: reconciled, raw: message)) { isRow($0, for: message) }
    }

    /// `updateModeratedMessage` (VM `:2792-2812`): matched by `muid` or id; a disapproved message
    /// stays disapproved; pin / save and subscription carried, receipts not — unless
    /// `keepingReceipts`, when SUCCESS applies a verdict that beat it.
    ///
    /// **Deviation, L310 (ENG-40727 / ENG-40728).** The server hands a message to moderation before
    /// it answers the send, so the verdict can arrive while the row is still the optimistic one.
    /// Android then loses it either way: matched by `muid`, it is applied and SUCCESS — which
    /// carries the `pending` status the message was sent with — writes over it; with no `muid`,
    /// it matches no row (the optimistic one has no server id) and is dropped. Here a verdict that
    /// arrives before SUCCESS is also remembered by id, and SUCCESS applies it again.
    func updateModeratedMessage(_ message: BaseMessage, keepingReceipts: Bool = false) {
        let matches: (Row) -> Bool = { current in
            (!message.muid.isEmpty && current.raw.muid == message.muid) || (message.id > 0 && current.message.id == message.id)
        }
        guard let held = rows.first(where: matches) else {
            // No row yet carries its id: its send may still be in flight.
            if message.muid.isEmpty, isThreadedMessageForCurrentChat(message),
               rows.contains(where: { $0.message.receipt == .sending }) {
                rememberEarlyModerationVerdict(message)
            }
            return
        }
        if held.message.moderation == .disapproved { return }
        // Matched before SUCCESS: the optimistic row, or one an earlier early verdict replaced.
        if held.message.id == 0 || earlyModerationVerdicts[message.id] != nil {
            rememberEarlyModerationVerdict(message)
        }
        MessageCarryForward.quote(held: held.raw, payload: message)
        var moderated = MessageCarryForward.moderation(held: held.message, payload: row(message).message)
        if keepingReceipts { moderated = MessageCarryForward.receipts(held: held.message, payload: moderated) }
        replaceFirst(Row(message: moderated, raw: message), where: matches)
    }

    /// Keeps `verdict` for its send's SUCCESS (L310) — the latest, except that disapproved stays.
    private func rememberEarlyModerationVerdict(_ verdict: BaseMessage) {
        guard verdict.id > 0 else { return }
        if let kept = earlyModerationVerdicts[verdict.id], MessageMapper.moderationVerdict(kept) == .disapproved { return }
        earlyModerationVerdicts[verdict.id] = verdict
    }

    /// `removeMessage` (VM `:2840-2842`).
    public func removeMessage(_ message: BaseMessage) {
        removeItem(message)
    }

    /// `updateReplyCount` (VM `:2879-2898`): the parent's count, once per reply id
    /// (``MessageListRules/ReplyLedger``). Android raises the count on the held SDK object in place;
    /// so does this, and the row's value follows.
    public func updateReplyCount(parentMessageID: MessageID, replyMessageID: MessageID = 0) {
        guard replyLedger.shouldCount(replyID: replyMessageID) else { return }
        guard let index = rows.firstIndex(where: { $0.message.id == parentMessageID }) else { return }
        rows[index].raw.replyCount += 1
        let count = rows[index].message.replyCount + 1
        rows[index].message = restrung(rows[index].message.replacing { $0.replyCount = count })
        publish()
    }

    /// `clear` (VM `:2913-2924`): no rows, the request reset to the latest message, both paging flags
    /// to their start, and the first-fetch work armed again.
    public func clear() {
        clearItems()
        replyLedger.reset()
        earlyModerationVerdicts.removeAll()
        repository.resetRequest()
        hasMorePreviousMessages = true
        hasMoreNewMessages = false
        firstFetch = true
    }

    /// The row's SDK object — for callbacks that speak SDK types (Android parity), as
    /// `ConversationsStore.sdkConversation(for:)`.
    public func sdkMessage(for message: ChatMessage) -> BaseMessage? {
        let key = MessageListEntry.message(message).id
        return rows.first { MessageListEntry.message($0.message).id == key }?.raw
    }

    /// `currentMessage` (VM `:873-874`): the list's own copy of `message`, matched by a non-zero id
    /// — the menu reads it, so its labels are never stale (plan D5). `message` itself when not held.
    public func currentMessage(_ message: ChatMessage) -> ChatMessage {
        rows.first { $0.message.id != 0 && $0.message.id == message.id }?.message ?? message
    }

    // MARK: - Helpers

    /// `isMessageForCurrentChat` (VM `:3524-3536`).
    func isMessageForCurrentChat(_ message: BaseMessage) -> Bool {
        guard let id = user?.uid ?? group?.guid else { return false }
        switch message.receiverType {
        case .user:
            return id == message.sender?.uid || (id == message.receiverUid && message.sender?.uid == loggedInUID)
        case .group:
            return id == message.receiverUid
        @unknown default:
            return false
        }
    }

    /// `isThreadedMessageForCurrentChat` (VM `:3550-3557`).
    func isThreadedMessageForCurrentChat(_ message: BaseMessage) -> Bool {
        parentMessageID == -1
            ? (message.parentMessageId == 0 || message.parentMessageId == -1)
            : message.parentMessageId == parentMessageID
    }

    /// `matchesConfiguredFilter` (VM `:3294-3299`): the request's categories and types, empty meaning
    /// no restriction; agent chats are exempt.
    func matchesConfiguredFilter(_ message: BaseMessage) -> Bool {
        if isAgentChat { return true }
        let category = MessageMapper.wireCategory(message)
        let type = MessageMapper.wireType(message)
        return (messagesCategories.isEmpty || messagesCategories.contains(category))
            && (messagesTypes.isEmpty || messagesTypes.contains(type))
    }

    /// `getFirstUnreadMessage` (VM `:3659-3672`), through ``MessageListPolicy/countsAsUnread``.
    func firstUnreadMessage() -> Row? {
        guard lastReadMessageID >= 0 else { return nil }
        let me = loggedInUID
        return rows.first { $0.message.id > lastReadMessageID && policy.countsAsUnread($0.message, me) }
    }

    /// `handleUnreadMessageState` (VM `:3822-3832`): the anchor in the main list once something was
    /// read; none otherwise.
    func handleUnreadMessageState() {
        unreadMessageAnchorID = (lastReadMessageID > 0 && parentMessageID == -1) ? firstUnreadMessage()?.message.id : nil
    }

    /// The logged-in user's uid — `getLoggedInUserUid` (VM `:3682-3689`).
    var loggedInUID: String? { sdk.loggedInUser()?.uid }

    /// The mapper's context for this store.
    var mapContext: MessageMapper.ListContext {
        MessageMapper.ListContext(currentUserUID: loggedInUID, toolkit: toolkit, formatters: textFormatters,
                                  mentionAllID: mentionAllID, streams: streamBlocks)
    }

    /// A row for `message`.
    ///
    /// A row is known by its server id, or by its `muid` before it has one
    /// (``MessageListEntry/id``). A message built on the device with neither — the "added" action a
    /// group-details screen puts on the Kit bus is Android's `getGroupActionMessage`
    /// (`GroupDetailsViewModel.kt:376-390`), which sets no muid — is given a muid of its own here,
    /// once, on the SDK object. Without it every such message was the same row id, `"u"`: the
    /// second "added" in a chat (add, ban, unban, add the same member again) handed the UIKit
    /// list's diffable data source one identifier twice, which it traps on (ENG-40687).
    func row(_ message: BaseMessage) -> Row {
        if message.id == 0, message.muid.isEmpty { message.muid = "local-\(UUID().uuidString)" }
        return Row(message: MessageMapper.chatMessage(message, mapContext), raw: message)
    }

    /// `message` with its strings built again — after a field they depend on changed.
    func restrung(_ message: ChatMessage) -> ChatMessage {
        let action = message.kind.category == "action" ? message.strings.action : nil
        return message.replacing { $0.strings = MessageMapper.strings(for: message, actionText: action, mapContext) }
    }

    /// Every row mapped again — after the formatters or the mention-all id changed.
    func remapAll() {
        guard !rows.isEmpty else { return }
        rows = rows.map { held in
            let fresh = row(held.raw).message
            return Row(message: MessageCarryForward.update(held: held.message, payload: fresh), raw: held.raw)
        }
        publish()
    }

    /// `ListOperationsDelegate.updateItem` (`ListOperationsDelegate.kt:41-52`): the first match only.
    @discardableResult
    func replaceFirst(_ replacement: Row, where matching: (Row) -> Bool) -> Bool {
        guard let index = rows.firstIndex(where: matching) else { return false }
        rows[index] = replacement
        publish()
        return true
    }

    /// Builds ``state`` and ``messages`` from the rows (plan §4). Android's `Loaded` with rows, while a
    /// fetch is in flight, is ``MessageListState/paginating(_:direction:)``.
    func publish() {
        let values = rows.map(\.message)
        let keys = values.map { MessageListEntry.message($0).id }
        if Set(keys).count != keys.count { reportDuplicateRows(keys) }
        if values != messages { messages = values }
        let next: MessageListState
        switch phase {
        case .loading: next = .loading
        case .error(let error): next = .error(error)
        case .empty: next = .empty
        case .loaded:
            if values.isEmpty {
                next = .empty
            } else {
                let entries = MessageListEntries.build(values, unreadAnchorID: unreadMessageAnchorID, inThread: isThreadView,
                                                       calendar: calendar, labels: DateSeparatorLabels(now: sdk.now()))
                if isInProgress, let direction = inFlightDirection {
                    next = .paginating(entries, direction: direction)
                } else {
                    next = .populated(entries, hasOlder: hasMorePreviousMessages, hasNewer: hasMoreNewMessages)
                }
            }
        }
        if next != state { state = next }
    }

    /// Two rows with one identifier trap the UIKit table's diffable data source (ENG-40687, ENG-41354). The
    /// list carries on — a SwiftUI list survives it — and says so in the log, in every build, so a crash
    /// report from a QA or release build has its cause beside it. The identifier goes out hashed, as every
    /// ``CometChatLogEvent/Field/id(_:)`` does, and never any message content.
    private func reportDuplicateRows(_ keys: [String]) {
        for (key, held) in Dictionary(grouping: keys, by: { $0 }) where held.count > 1 {
            CometChatLog.emit(.error, .state, "message list holds rows with one identifier",
                              [.id(key), .count(held.count), .state(key.hasPrefix("u") ? "unsent" : "sent")])
        }
    }

    /// Android's `viewModelScope.launch`.
    func launch(_ body: @escaping @MainActor () async -> Void) {
        let task = Task { @MainActor in await body() }
        inFlight.append(task)
    }

    /// Waits for the work the store launched — for tests.
    func waitForIdle() async {
        while !inFlight.isEmpty {
            let pending = inFlight
            inFlight.removeAll()
            for task in pending { await task.value }
        }
    }

    func emit(_ event: MessageListStoreEvent) { eventChannel.deliver(event) }

    func emitScrollToBottom() {
        scrollToBottomToken += 1
        emit(.scrollToBottom)
    }

    static func error(_ error: Error) -> CometChatError {
        error as? CometChatError ?? CometChatError(code: CometChatError.unknown.code, message: error.localizedDescription)
    }
}

// MARK: - Outputs

/// The store's one-shot outputs — Android's view model `SharedFlow`s (VM `:416-553`, `:902-928`).
public enum MessageListStoreEvent {
    /// `scrollToBottomEvent` (VM `:459`).
    case scrollToBottom
    /// `playSoundEvent` (VM `:467`) — the store has played the sound itself.
    case playSound
    /// `messageReadEvent` (VM `:506`).
    case messageRead(BaseMessage)
    /// `messageDeleted` (VM `:517`) — a `MessageDeleted` from the Kit bus, for the popup to close.
    case messageDeleted(BaseMessage)
    /// `messageSenderFetched` (VM `:539`) — "Message privately".
    case messageSenderFetched(User)
    /// `deleteConfirmationRequest` (VM `:902`).
    case deleteConfirmationRequest(BaseMessage)
    /// `messageTranslated` (VM `:914`).
    case messageTranslated(BaseMessage)
    /// `removeConversationStarter` (VM `:416`).
    case removeConversationStarter
    /// `removeConversationSummary` (VM `:449`).
    case removeConversationSummary
    /// `processMessageData` (VM `:552`).
    case processMessageData(BaseMessage)
}

/// `MessageDeleteState` (`MessageListUIState.kt:44-73`) — no toolkit reads it (L24).
public enum MessageDeleteState {
    case idle
    case inProgress
    case success(BaseMessage)
    case error(CometChatError)
}

/// `MessageFlagState` (`MessageListUIState.kt:75-100`).
public enum MessageFlagState: Equatable, Sendable {
    case idle
    case inProgress
    case success
    case error(CometChatError)
}

/// A repository that answers nothing — the seeded store's.
@MainActor
final class InertMessageListRepository: MessageListRepository {
    func configureForUser(_ user: User, types: [String], categories: [String], parentMessageID: Int,
                          builder: (() -> MessagesRequest.MessageRequestBuilder)?) {}
    func configureForGroup(_ group: Group, types: [String], categories: [String], parentMessageID: Int,
                           builder: (() -> MessagesRequest.MessageRequestBuilder)?) {}
    var effectiveTypes: [String] { [] }
    var effectiveCategories: [String] { [] }
    func fetchPreviousMessages() async throws -> [BaseMessage] { [] }
    func fetchNextMessages(from messageID: Int) async throws -> [BaseMessage] { [] }
    func getConversation(id: String, type: CometChat.ConversationType) async throws -> Conversation { throw CometChatError.unknown }
    func getMessage(_ id: Int) async throws -> BaseMessage { throw CometChatError.unknown }
    func fetchSurroundingMessages(_ id: Int) async throws -> SurroundingMessages { throw CometChatError.unknown }
    func fetchActionMessages(from messageID: Int) async throws -> [BaseMessage] { [] }
    func rebuildRequest(fromMessageID messageID: Int) {}
    func resetRequest() {}
    func deleteMessage(_ message: BaseMessage) async throws -> BaseMessage { message }
    func flagMessage(_ id: Int, reason: String, remark: String) async throws {}
    func addReaction(_ id: Int, emoji: String) async throws -> BaseMessage { throw CometChatError.unknown }
    func removeReaction(_ id: Int, emoji: String) async throws -> BaseMessage { throw CometChatError.unknown }
    func markAsDelivered(_ message: BaseMessage) {}
    func markAsRead(_ message: BaseMessage) async throws {}
    func markAsUnread(_ message: BaseMessage) async throws -> Conversation { throw CometChatError.unknown }
}
