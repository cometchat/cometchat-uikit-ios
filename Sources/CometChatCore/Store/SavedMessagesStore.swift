import Foundation
import Observation
import CometChatSDK

/// The Saved Messages screen's state — Android's `CometChatSavedMessagesViewModel`
/// (`chatuikit-core/…/viewmodel/CometChatSavedMessagesViewModel.kt`, "VM" below), shared by both
/// toolkits so they cannot disagree about what the screen shows (savedmessages/CometChatCore.md §3).
///
/// A user-level, cross-conversation, read-only list of the logged-in user's saved messages in the
/// server's order: fetched all at once (pages of 30 until an empty page or 100 accumulated),
/// unsaved optimistically with a silent rollback, and kept live by its **own** SDK message
/// listener and by the Kit bus — both idempotent, so a doubled delivery is harmless.
///
/// `final`, as `SearchStore` is: Android's view model is `open` but declares no `open fun`, so
/// there is no override seam to mirror.
///
/// ```swift
/// let store = SavedMessagesStore()
/// store.start()      // the listener and the bus; idempotent
/// store.reload()     // wipe, `.loading`, fetch all
/// ```
@MainActor
@Observable
public final class SavedMessagesStore {

    // MARK: - Published state

    /// The rows, in the server's order (SM-D2); live saves are prepended (SM-SV20). VM `messages`.
    public private(set) var messages: [SavedMessageItem] = []
    /// The screen state — `.loading` until the first load settles. VM `uiState`.
    public private(set) var uiState: PinnedSavedListUIState = .loading
    /// How many rows there are — exposed, never drawn (SM-D15, SM-SV6). VM `count`.
    public private(set) var count = 0
    /// "Message unsaved" after a successful unsave — VM `unsaveSuccess`, as the message list's
    /// toast slot. A new value each time; the presenter calls ``clearToast()``.
    public private(set) var toast: CometChatToastMessage?
    /// The pending "Unsave" confirmation, raised by the row's trailing swipe (SM-D4, §6.1 A13), so
    /// both toolkits present one alert.
    public private(set) var pinSaveConfirmation: PinSaveConfirmation?

    /// `DEFAULT_LIMIT` (VM `:42`).
    public static let defaultLimit = PinnedSavedPagingLoader.defaultLimit
    /// `MAX_LIMIT` (VM `:43`).
    public static let maxLimit = PinnedSavedPagingLoader.maxLimit

    // MARK: - Internals

    /// The SDK objects behind the rows, so callbacks speak SDK types. Kept for a removed row too,
    /// which a failed unsave puts back.
    @ObservationIgnored private var rawByID: [MessageID: BaseMessage] = [:]
    @ObservationIgnored private let enableListeners: Bool
    @ObservationIgnored private let pageSize: Int
    @ObservationIgnored private let listenerID: String
    @ObservationIgnored private let events: CometChatEvents
    @ObservationIgnored private let busSubscriptions = TaskBag()
    @ObservationIgnored private var proxy: SDKEventProxy?
    @ObservationIgnored private var started = false
    @ObservationIgnored private(set) var isSeeded = false
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var unsaveTasks: [Task<Void, Never>] = []

    /// The logged-in user — `internal` so tests play one without a session.
    @ObservationIgnored var currentUserUID: String?

    // MARK: - Seams (tests)

    /// The loader for one load, given the page size. The live one pages a fresh
    /// ``requestParameters(pageSize:)`` request — a `MessagesRequest` is a cursor.
    @ObservationIgnored var makeLoader: @MainActor (Int) -> PinnedSavedPagingLoader = { pageSize in
        PinnedSavedPagingLoader(fetchNext: PinnedSavedPagingLoader.live(
            SavedMessagesStore.makeRequest(SavedMessagesStore.requestParameters(pageSize: pageSize))))
    }
    /// `CometChat.unsaveMessage`, through the shared ``PinSaveSDK`` seam.
    @ObservationIgnored var unsaveSDK: @MainActor (Int) async -> Result<SDKBox<BaseMessage>, PinSaveUtils.Failure> = {
        await PinSaveSDK.perform(.unsave, messageID: $0)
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
    ///   - pageSize: rows per page — VM `DEFAULT_LIMIT`.
    ///   - listenerID: unique per live store; the message listener is `"<id>.message"`.
    ///   - events: the Kit bus; a test passes an isolated `CometChatEvents()`.
    public init(enableListeners: Bool = true,
                pageSize: Int = SavedMessagesStore.defaultLimit,
                listenerID: String = "cometchat.uikit.savedmessages.\(UUID().uuidString)",
                events: CometChatEvents = .shared) {
        self.enableListeners = enableListeners
        self.pageSize = pageSize
        self.listenerID = listenerID
        self.events = events
    }

    /// A store pinned to `state` and `messages`, with no session and no network — the
    /// storybook's and the parity harness's. **Inert**: ``start()``, ``reload()``, ``unsave(_:)``
    /// and ``confirmUnsave(_:)`` do nothing and ``sdkMessage(for:)`` answers `nil`. The
    /// confirmation still moves (``requestUnsave(_:)`` / ``dismissUnsaveConfirmation()``), which is
    /// what lets the "confirmation up" state render from a fixture.
    public convenience init(seeded state: PinnedSavedListUIState, messages: [SavedMessageItem] = []) {
        self.init(enableListeners: false)
        self.isSeeded = true
        self.uiState = state
        self.messages = messages
        self.count = messages.count
    }

    deinit {
        // SM-SV1 / SV2 are not reproducible: the listener goes with the store (§6.1 A5).
        if enableListeners { Self.removeMessageListener("\(listenerID).message") }
        busSubscriptions.cancelAll()
    }

    // MARK: - Lifecycle

    /// Registers **one** SDK message listener under `"<listenerID>.message"` and subscribes to
    /// the Kit bus (VM `addListeners`, `:90-102`; the toolkits' bus half, CSM `:106-114`).
    /// Idempotent, a no-op when seeded, and does not load — call ``reload()`` after it, as both
    /// Android toolkits do.
    public func start() {
        guard !isSeeded, !started else { return }
        started = true
        currentUserUID = CometChat.getLoggedInUser()?.uid ?? currentUserUID
        guard enableListeners else { return }

        // `messageEvents: true`, so the SDK's `onMessageSaved` / `onMessageUnsaved` arrive as
        // `.pinSave` (`SDKEventProxy.swift:215-219`). One id, one delegate type (traps.md).
        let proxy = SDKEventProxy(currentUserUID: currentUserUID, messageEvents: true)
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

    /// VM `reload()` (`:115-128`): a fresh request, the rows wiped, `count` 0, `.loading`, the
    /// in-flight load cancelled — it can then never publish — and the whole list fetched again.
    /// The wipe is copied (SM-SV15): every reload shows the loading state.
    public func reload() {
        guard !isSeeded else { return }
        messages = []
        rawByID = [:]
        count = 0
        uiState = .loading
        loadTask?.cancel()
        let loader = makeLoader(pageSize)
        loadTask = Task { [weak self] in
            do {
                let boxes = try await loader.loadAll()
                guard !Task.isCancelled else { return }
                self?.publish(boxes)
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                self?.uiState = .error(error as? CometChatError ?? .unknown)
            }
        }
    }

    /// The load settled (VM `:144-149`): the rows replaced wholesale, once — so a live save that
    /// landed during the load is overwritten here (SM-SV13, copied).
    private func publish(_ boxes: [SDKBox<BaseMessage>]) {
        let raws = boxes.map(\.value)
        rawByID = Dictionary(raws.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        messages = raws.map { SavedMessagesMapper.item($0, currentUserUID: currentUserUID) }
        count = messages.count
        uiState = messages.isEmpty ? .empty : .content
    }

    // MARK: - Unsave

    /// VM `unsave(message)` (`:170-186`): the row leaves at once (`.empty` when it was the last),
    /// then `CometChat.unsaveMessage`. Success → the "Message unsaved" toast and
    /// `.messageUnsaved` with the **server's** message on the bus. Failure → only that row goes
    /// back at its old index (a save that landed meanwhile survives), and **nothing else** — no
    /// toast, no error, no callback (SM-SV9).
    public func unsave(_ message: BaseMessage) {
        guard !isSeeded else { return }
        let index = messages.firstIndex { $0.id == message.id } ?? -1
        let item = index >= 0 ? messages[index] : SavedMessagesMapper.item(message, currentUserUID: currentUserUID)
        rawByID[message.id] = message
        removeRow(message.id)

        let call = unsaveSDK
        let events = self.events
        let id = message.id
        unsaveTasks.append(Task { [weak self] in
            switch await call(id) {
            case .success(let updated):
                self?.toast = CometChatToastMessage(CometChatStrings.messageUnsaved)
                events.emitMessageEvent(.messageUnsaved(message: updated.value))
            case .failure:
                // VM `restoreRow` (`:195-211`). The full-screen error is for loads only.
                self?.restoreRow(item, at: index)
            }
        })
    }

    /// The trailing swipe — the only unsave trigger (SM-D4, §6.1 A13) — asks first: the
    /// confirmation is published for the toolkit to present.
    public func requestUnsave(_ item: SavedMessageItem) {
        pinSaveConfirmation = PinSaveConfirmation(kind: .unsave, message: item.message)
    }

    /// "Unsave" on the confirmation (`onPositiveClick`): the optimistic ``unsave(_:)``, then the
    /// confirmation cleared. Pass the confirmation the alert presented — a system alert may clear
    /// its binding before the action runs; `nil` answers the published one.
    public func confirmUnsave(_ presented: PinSaveConfirmation? = nil) {
        guard let confirmation = presented ?? pinSaveConfirmation else { return }
        pinSaveConfirmation = nil
        guard !isSeeded, let raw = sdkMessage(for: confirmation.message.id) else { return }
        unsave(raw)
    }

    /// Cancel: cleared, nothing called.
    public func dismissUnsaveConfirmation() {
        pinSaveConfirmation = nil
    }

    /// The toast has been shown — the presenter clears it.
    public func clearToast() {
        toast = nil
    }

    // MARK: - Live upkeep (VM `:217-232`)

    /// Saved elsewhere — on this device's message list or another device: prepended if absent
    /// (SM-SV20), and the screen shows content. Idempotent.
    public func onMessageSavedExternally(_ message: BaseMessage) {
        guard !messages.contains(where: { $0.id == message.id }) else { return }
        rawByID[message.id] = message
        messages.insert(SavedMessagesMapper.item(message, currentUserUID: currentUserUID), at: 0)
        count = messages.count
        uiState = .content
    }

    /// Unsaved elsewhere: removed if present, `.empty` when it was the last. Idempotent — the
    /// store's own `.messageUnsaved` comes back to it and finds nothing to remove.
    public func onMessageUnsavedExternally(_ message: BaseMessage) {
        guard messages.contains(where: { $0.id == message.id }) else { return }
        removeRow(message.id)
    }

    /// The SDK message behind a row on screen — callbacks speak SDK types. `nil` when the row has
    /// gone, and always on a seeded store.
    public func sdkMessage(for id: MessageID) -> BaseMessage? {
        guard messages.contains(where: { $0.id == id }) else { return nil }
        return rawByID[id]
    }

    // MARK: - Private

    /// VM `removeRow` (`:189-193`).
    private func removeRow(_ id: MessageID) {
        messages.removeAll { $0.id == id }
        count = messages.count
        if messages.isEmpty { uiState = .empty }
    }

    /// VM `restoreRow` (`:195-211`): only the removed row, at `min(index, count)`, unless it is
    /// already back. After a racing reload it lands in the new list (SM-SV14, copied).
    private func restoreRow(_ item: SavedMessageItem, at index: Int) {
        if index >= 0, !messages.contains(where: { $0.id == item.id }) {
            messages.insert(item, at: min(index, messages.count))
        }
        count = messages.count
        uiState = messages.isEmpty ? .empty : .content
    }

    /// The SDK listener's events: saved and unsaved only; everything else is ignored.
    func apply(_ event: SDKEvent) {
        guard case .pinSave(let echo) = event else { return }
        switch echo.kind {
        case .saved: onMessageSavedExternally(echo.message.value)
        case .unsaved: onMessageUnsavedExternally(echo.message.value)
        case .pinned, .unpinned: break
        }
    }

    /// The Kit bus: a message list's saves and unsaves (and this store's own unsave, a no-op).
    func handle(_ event: CometChatMessageEvent) {
        switch event {
        case .messageSaved(let message): onMessageSavedExternally(message)
        case .messageUnsaved(let message): onMessageUnsavedExternally(message)
        default: break
        }
    }

    // MARK: - The request (VM `:115-123`)

    /// What the request asks for: saved, 30 a page, the message list's full types and categories
    /// (so custom-category saves come back), and no uid / guid — user-level.
    struct RequestParameters: Equatable {
        var saved: Bool
        var limit: Int
        var types: [String]
        var categories: [String]
        var uid: String?
        var guid: String?
    }

    static func requestParameters(pageSize: Int) -> RequestParameters {
        RequestParameters(saved: true, limit: pageSize,
                          types: MessageListStore.defaultMessagesTypes,
                          categories: MessageListStore.defaultMessagesCategories,
                          uid: nil, guid: nil)
    }

    static func makeRequest(_ p: RequestParameters) -> MessagesRequest {
        let builder = MessagesRequest.MessageRequestBuilder()
            .set(saved: p.saved)
            .set(limit: p.limit)
            .set(types: p.types)
            .set(categories: p.categories)
        if let uid = p.uid { _ = builder.set(uid: uid) }
        if let guid = p.guid { _ = builder.set(guid: guid) }
        return builder.build()
    }

    // MARK: - Test seams

    /// Waits for the load in flight, if any.
    func waitForLoad() async { await loadTask?.value }
    /// Waits for every unsave call made so far.
    func waitForUnsaves() async {
        for task in unsaveTasks { await task.value }
    }
    var isListening: Bool { proxy != nil }
    var proxyForTesting: SDKEventProxy? { proxy }
}
