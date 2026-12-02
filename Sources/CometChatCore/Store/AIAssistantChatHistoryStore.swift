import Foundation
import Observation
import CometChatSDK

/// The AI assistant chat history's state — Android's `CometChatAIAssistantChatHistoryViewModel`
/// (`chatuikit-core/…/viewmodel/CometChatAIAssistantChatHistoryViewModel.kt`, "VM" below), shared
/// by both toolkits so they cannot disagree about what the panel shows
/// (plans/ios-uikit-v6-aiassistantchathistory/plan.md §5).
///
/// The agent's past conversations: its top-level text messages, 20 a page through
/// `fetchPrevious`, newest first, grouped by day, deletable, and kept current by the SDK's
/// `onMessageDeleted` and the Kit bus. Android's defects are copied and pinned (android-bugs.md
/// H1–H13): `setGroup` fetches nothing, the request is built once, a failed page blanks the list,
/// nothing new is added live.
///
/// `final`, as `SavedMessagesStore` is: Android's view model declares no `open fun`.
///
/// ```swift
/// let store = AIAssistantChatHistoryStore()
/// store.start()          // the listener and the bus; idempotent
/// store.setUser(agent)   // builds the request and fetches the first page
/// ```
@MainActor
@Observable
public final class AIAssistantChatHistoryStore {

    // MARK: - Published state

    /// The screen state — **`.empty` until a fetch starts** (VM `:48`, H6). VM `uiState`.
    public private(set) var uiState: ChatHistoryUIState = .empty
    /// The rows, newest first across pages (VM `:126-129`). VM `messages`.
    public private(set) var entries: [ChatHistoryEntry] = [] {
        didSet { sections = ChatHistoryMapper.sections(entries, calendar: calendar) }
    }
    /// ``entries`` under their date headers — decided here so both toolkits draw the same groups.
    public private(set) var sections: [ChatHistorySection] = []
    /// "The last page was not empty" (VM `:63-64`, `:124`, H5). Starts `true`.
    public private(set) var hasMore = true
    /// A page is in flight (VM `:116-117`) — the paging guard; nothing is drawn for it (plan D6).
    public private(set) var isInProgress = false
    /// The pending "Delete this conversation?", raised by the row's Delete option, so both
    /// toolkits present one alert (K `:639-656`).
    public private(set) var deleteConfirmation: ChatHistoryDeleteConfirmation?
    /// "Unable to delete conversation" after a failed delete (K `:514-520`, H16). A new value each
    /// time; the presenter calls ``clearToast()``.
    public private(set) var toast: CometChatToastMessage?

    /// `setLimit(20)` (VM `:254`).
    nonisolated public static let pageSize = 20

    // MARK: - Internals

    /// The SDK objects behind the rows, so callbacks speak SDK types.
    @ObservationIgnored private var rawByID: [MessageID: BaseMessage] = [:]
    @ObservationIgnored private var user: User?
    @ObservationIgnored private var group: Group?
    /// v5's `set(messagesRequestBuilder:)` (UIKit only — Android has none, plan D12). Read once,
    /// when the request is built.
    @ObservationIgnored private var customRequestBuilder: MessagesRequest.MessageRequestBuilder?
    @ObservationIgnored private var request: SDKBox<MessagesRequest>?
    /// What the request was built with — `nil` until it is (H2). Tests read it.
    @ObservationIgnored private(set) var requestParameters: RequestParameters?
    @ObservationIgnored private let enableListeners: Bool
    @ObservationIgnored private let listenerID: String
    @ObservationIgnored private let events: CometChatEvents
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let busSubscriptions = TaskBag()
    @ObservationIgnored private var proxy: SDKEventProxy?
    @ObservationIgnored private(set) var isSeeded = false
    @ObservationIgnored private var fetchTask: Task<Void, Never>?
    @ObservationIgnored private var deleteTasks: [Task<Void, Never>] = []

    // MARK: - Seams (tests)

    /// One page of `fetchPrevious`, reversed — newest first (VM `:125`). Shared with Saved and
    /// Pinned (`PinnedSavedPagingLoader.fetchPage`).
    @ObservationIgnored var fetchPage: (SDKBox<MessagesRequest>) async throws -> [SDKBox<BaseMessage>] = {
        try await PinnedSavedPagingLoader.fetchPage($0)
    }
    /// `CometChat.deleteMessage`, answering the server's message (VM `:160-183`).
    @ObservationIgnored var deleteCall: (SDKBox<BaseMessage>) async -> Result<SDKBox<BaseMessage>, CometChatError> = {
        await PinnedMessagesStore.delete($0)
    }
    /// The SDK's listener registry — a seam so a test can see what was registered and removed.
    nonisolated(unsafe) static var addMessageListener: (String, SDKEventProxy) -> Void = {
        CometChat.addMessageListener($0, $1)
    }
    nonisolated(unsafe) static var removeMessageListener: (String) -> Void = {
        CometChat.removeMessageListener($0)
    }

    // MARK: - Init

    /// - Parameters:
    ///   - enableListeners: register the SDK listener and the bus subscription in ``start()`` —
    ///     VM `enableListeners`; `false` for tests and previews.
    ///   - listenerID: unique per live store; the message listener is `"<id>.message"`.
    ///   - events: the Kit bus; a test passes an isolated `CometChatEvents()`.
    ///   - calendar: the day boundaries the sections are cut on.
    public init(enableListeners: Bool = true,
                listenerID: String = "cometchat.uikit.aiassistantchathistory.\(UUID().uuidString)",
                events: CometChatEvents = .shared,
                calendar: Calendar = .current) {
        self.enableListeners = enableListeners
        self.listenerID = listenerID
        self.events = events
        self.calendar = calendar
    }

    /// A store pinned to `state` and `entries`, with no session and no network — the storybook's
    /// and the parity harness's. **Inert**: ``start()``, ``setUser(_:)``, ``setGroup(_:)``,
    /// ``fetchMessages()``, ``deleteChatHistoryItem(_:)`` and ``remove(_:)`` do nothing, and
    /// ``sdkMessage(for:)`` answers `nil`. The confirmation still moves, so the "confirm" story
    /// renders from a fixture.
    public convenience init(seeded state: ChatHistoryUIState, entries: [ChatHistoryEntry] = [],
                            calendar: Calendar = .current) {
        self.init(enableListeners: false, calendar: calendar)
        self.isSeeded = true
        self.uiState = state
        self.entries = entries
        self.hasMore = false
    }

    deinit {
        if enableListeners { Self.removeMessageListener("\(listenerID).message") }
        busSubscriptions.cancelAll()
    }

    // MARK: - Lifecycle

    /// VM `addListeners` (`:211-230`): **one** SDK message listener under
    /// `"<listenerID>.message"` for `onMessageDeleted`, and the Kit bus for `MessageDeleted`.
    /// Idempotent and a no-op when seeded. Fetches nothing — ``setUser(_:)`` does.
    ///
    /// The listener lives until ``stop()`` or the store goes; Compose removes it on dispose and
    /// re-adds it on the next composition, and both toolkits here do the same through
    /// ``stop()`` and this.
    public func start() {
        guard !isSeeded, enableListeners, proxy == nil else { return }
        // `messageEvents: true`, so the SDK's `onMessageDeleted` arrives as `.messageDeleted`.
        let proxy = SDKEventProxy(currentUserUID: CometChat.getLoggedInUser()?.uid, messageEvents: true)
        proxy.onEvent = { [weak self] event in
            Task { @MainActor in self?.apply(event) }
        }
        self.proxy = proxy
        Self.addMessageListener("\(listenerID).message", proxy)
        CometChatLog.emit(.info, .listeners, "registered 1 SDK listener",
                          [.listenerID(listenerID), .count(1)])
        let messageEvents = events.messageEvents
        busSubscriptions.add(Task { [weak self] in
            for await event in messageEvents { self?.handle(event) }
        })
    }

    /// VM `removeListeners` (`:232-238`): the listener and the bus subscription go.
    public func stop() {
        guard proxy != nil else { return }
        Self.removeMessageListener("\(listenerID).message")
        proxy = nil
        busSubscriptions.cancelAll()
    }

    // MARK: - Scope

    /// VM `setUser` (`:89-93`): stores the agent, builds the request **if none was built** (H2),
    /// and fetches — the next page, when the store already holds rows (H3).
    public func setUser(_ user: User) {
        guard !isSeeded else { return }
        self.user = user
        initializeMessagesRequest()
        fetchMessages()
    }

    /// VM `setGroup` (`:101-104`): stores the group and builds the request if none was built —
    /// and **fetches nothing** (H1). Call ``fetchMessages()`` for the first page.
    public func setGroup(_ group: Group) {
        guard !isSeeded else { return }
        self.group = group
        initializeMessagesRequest()
    }

    /// v5's `set(messagesRequestBuilder:)` (V5P `:34-38`): the builder the request is made from,
    /// in place of Android's defaults; the agent's uid (or the group's guid) is still applied.
    /// Read once, when the request is built — so set it before ``setUser(_:)``.
    public func setMessagesRequestBuilder(_ builder: MessagesRequest.MessageRequestBuilder?) {
        customRequestBuilder = builder
    }

    // MARK: - Paging

    /// VM `fetchMessages` (`:113-150`): one `fetchPrevious` page, reversed and **appended**, so the
    /// list reads newest first. No request, no more pages, or a page in flight → nothing.
    /// `.loading` only while nothing is listed; an empty page ends paging (H5); **any** failure
    /// is `.error`, rows or no rows (H4).
    public func fetchMessages() {
        guard !isSeeded, let request, hasMore, !isInProgress else { return }
        isInProgress = true
        if entries.isEmpty { uiState = .loading }
        let fetch = fetchPage
        fetchTask = Task { [weak self] in
            do {
                let page = try await fetch(request)
                self?.append(page)
            } catch {
                guard let self else { return }
                self.isInProgress = false
                self.uiState = .error(error as? CometChatError ?? .unknown)
            }
        }
    }

    private func append(_ page: [SDKBox<BaseMessage>]) {
        hasMore = !page.isEmpty
        if !page.isEmpty {
            for box in page { rawByID[box.value.id] = box.value }
            entries += page.map { ChatHistoryMapper.entry($0.value) }
        }
        isInProgress = false
        uiState = entries.isEmpty ? .empty : .content
    }

    // MARK: - Delete

    /// The row's Delete option asks first: the confirmation is published for the toolkit to
    /// present (K `:582-605`, `:639-656`).
    public func requestDelete(_ entry: ChatHistoryEntry) {
        deleteConfirmation = ChatHistoryDeleteConfirmation(entry: entry)
    }

    /// "Delete" on the confirmation: ``deleteChatHistoryItem(_:)``, then the confirmation
    /// cleared. Pass the confirmation the alert presented — a system alert may clear its binding
    /// before the action runs; `nil` answers the published one.
    public func confirmDelete(_ presented: ChatHistoryDeleteConfirmation? = nil) {
        guard let confirmation = presented ?? deleteConfirmation else { return }
        deleteConfirmation = nil
        guard !isSeeded, let raw = sdkMessage(for: confirmation.entry.id) else { return }
        deleteChatHistoryItem(raw)
    }

    /// Cancel: cleared, nothing called.
    public func dismissDeleteConfirmation() {
        deleteConfirmation = nil
    }

    /// VM `deleteChatHistoryItem` (`:160-183`): `CometChat.deleteMessage`; success removes the row
    /// and announces `MessageDeleted` with the **server's** message on the Kit bus — which this
    /// store then hears and finds nothing to remove (H12). Failure keeps the row and toasts the
    /// View toolkit's "Unable to delete conversation" (K `:514-520`, H16).
    public func deleteChatHistoryItem(_ message: BaseMessage) {
        guard !isSeeded else { return }
        rawByID[message.id] = rawByID[message.id] ?? message
        let call = deleteCall
        let events = self.events
        let id = message.id
        deleteTasks.append(Task { [weak self] in
            switch await call(SDKBox(message)) {
            case .success(let deleted):
                self?.remove(id: id)
                events.emitMessageEvent(.messageDeleted(message: deleted.value))
            case .failure:
                self?.toast = CometChatToastMessage(CometChatStrings.deleteConversationError)
            }
        })
    }

    /// The toast has been shown — the presenter clears it.
    public func clearToast() {
        toast = nil
    }

    // MARK: - Removal

    /// VM `remove` (`:186-201`): by id; a message not listed changes nothing. The last row going
    /// is `.empty`, with `hasMore` left as it was and no fetch (H7).
    public func remove(_ message: BaseMessage) {
        guard !isSeeded else { return }
        remove(id: message.id)
    }

    private func remove(id: MessageID) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        entries.remove(at: index)
        rawByID[id] = nil
        uiState = entries.isEmpty ? .empty : .content
    }

    /// The SDK message behind a row on screen — callbacks speak SDK types. `nil` when the row has
    /// gone, and always on a seeded store.
    public func sdkMessage(for id: MessageID) -> BaseMessage? {
        guard entries.contains(where: { $0.id == id }) else { return nil }
        return rawByID[id]
    }

    // MARK: - Live upkeep (VM `:216-228`)

    /// The SDK listener: `onMessageDeleted` only. **Nothing joins the list live** (H10).
    func apply(_ event: SDKEvent) {
        guard case .messageDeleted(let box) = event else { return }
        remove(box.value)
    }

    /// The Kit bus: `MessageDeleted` only — this store's own delete included (H12).
    func handle(_ event: CometChatMessageEvent) {
        guard case .messageDeleted(let message) = event else { return }
        remove(message)
    }

    // MARK: - The request (VM `:251-266`)

    /// What the request was built with: Android's defaults, or v5's custom builder, plus the uid
    /// or the guid.
    struct RequestParameters: Equatable {
        var limit: Int?
        var categories: [String]?
        var types: [String]?
        var hideDeletedMessages: Bool?
        var hideReplies: Bool?
        var isCustom: Bool
        var uid: String?
        var guid: String?
    }

    /// VM `initializeMessagesRequest`: **once** — the guard is on the request, so a second
    /// `setUser` or a `setGroup` after it keeps the first scope (H2). The user wins over the group
    /// when both are set, as the VM's `if/else if`; with neither nothing is built.
    private func initializeMessagesRequest() {
        guard request == nil else { return }
        let uid = user?.uid, guid = uid == nil ? group?.guid : nil
        guard uid != nil || guid != nil else { return }
        var parameters: RequestParameters
        let builder: MessagesRequest.MessageRequestBuilder
        if let customRequestBuilder {
            builder = customRequestBuilder
            parameters = RequestParameters(isCustom: true)
        } else {
            builder = MessagesRequest.MessageRequestBuilder()
                .set(limit: Self.pageSize)
                .set(categories: [MessageCategoryConstants.message])
                .set(types: [MessageTypeConstants.text])
                .hideDeletedMessages(hide: true)
                .hideReplies(hide: true)
            parameters = RequestParameters(limit: Self.pageSize,
                                           categories: [MessageCategoryConstants.message],
                                           types: [MessageTypeConstants.text],
                                           hideDeletedMessages: true, hideReplies: true, isCustom: false)
        }
        if let uid {
            _ = builder.set(uid: uid)
            parameters.uid = uid
        } else if let guid {
            _ = builder.set(guid: guid)
            parameters.guid = guid
        }
        requestParameters = parameters
        request = SDKBox(builder.build())
    }

    // MARK: - Test seams

    /// Waits for the page in flight, if any.
    func waitForFetch() async { await fetchTask?.value }
    /// Waits for every delete made so far.
    func waitForDeletes() async {
        for task in deleteTasks { await task.value }
    }
    var isListening: Bool { proxy != nil }
    var proxyForTesting: SDKEventProxy? { proxy }
}

/// `UIKitConstants.MessageCategory.MESSAGE` / `MessageType.TEXT` — the request's two filters.
enum MessageCategoryConstants { static let message = "message" }
enum MessageTypeConstants { static let text = "text" }
