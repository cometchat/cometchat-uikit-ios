import Foundation
import Observation
import UIKit
import CometChatSDK

/// The pinned-messages screen's state — Android's `CometChatPinnedMessagesViewModel`
/// (`chatuikit-core/…/viewmodel/CometChatPinnedMessagesViewModel.kt` at ff3d94b42, "VM") with the
/// Kotlin View toolkit's screen logic (`chatuikit-kotlin/…/pinnedmessages/CometChatPinnedMessages.kt`,
/// "K"; `PinnedMessagesAdapter.kt`, "KA"), as rulings D1–D14 of
/// `plans/ios-uikit-v6-pinnedmessages/plan.md` §5 settle it.
///
/// **Built on what Saved Messages shipped for both** (message-list satellites,
/// `savedmessages/plan.md` §7): the screen state is ``PinnedSavedListUIState``, the fetch is
/// ``PinnedSavedPagingLoader``, the unpin is ``PinSaveSDK``, and the names are the
/// ``SavedMessagesStore``'s — `uiState` and `messages` side by side, `start()` then a load,
/// `on…Externally`, `pinSaveConfirmation`. Only the row differs: a pinned row is the whole bubble.
///
/// ## Android's, kept
///
/// * **Every page up front**, 30 at a time, with the message list's types and categories, until an
///   empty page or until **100 are held** — so up to 120 (VM `:92-139`; ledger PM3). The order is the
///   server's, newest pin first, as the loader delivers it (VM `:31`).
/// * **A failure on any page fails the load**; the pages already fetched are dropped (PM4).
/// * **Unpin and delete remove the row at once**, and a failure puts back that one row at its old
///   index, so a pin that arrived meanwhile survives (VM `:158-199`, `:235-252`; PM21). A success puts
///   `.messageUnpinned` / `.messageDeleted` on the Kit bus; no toast (D12).
/// * **Live upkeep from two sources**, its own SDK listener and the Kit bus, both idempotent
///   (VM `:318-372`; K `:145-146`), with Android's conversation test (VM `:388-408`).
///
/// ## Not Android's
///
/// * **A row deleted elsewhere leaves** (D9). Android ignores the delete.
/// * **Reconnect and pull-to-refresh refresh** (D13), keeping the rows up until the answer lands —
///   so this store also registers a connection listener, which Saved's does not.
/// * **Failures reach ``onError``** as well as the toast (D1).
/// * **The listeners go away with the store** (ledger PM5).
/// * **No Pin option** (D4; PM11).
@MainActor
@Observable
public final class PinnedMessagesStore {

    /// `DEFAULT_LIMIT` (VM `:42`).
    public static let defaultLimit = PinnedSavedPagingLoader.defaultLimit
    /// `MAX_LIMIT` (VM `:43`) — paging stops once this many are held.
    public static let maxLimit = PinnedSavedPagingLoader.maxLimit
    /// The menu's options, in order — Android's allowed list (KA `:71-84`) without Pin, which no
    /// pinned row can show (D4; PM11). Info opens Message Information, which each toolkit presents.
    public static let menuOptionIDs: [MessageOptionID] = [.messageInformation, .copy, .translate, .unpin, .delete]

    // MARK: - Published state

    /// The rows, newest pin first; a live pin goes on top. VM `messages`.
    public private(set) var messages: [ChatMessage] = []
    /// The screen state — `.loading` until the first load settles. VM `uiState`.
    public private(set) var uiState: PinnedSavedListUIState = .loading
    /// How many rows there are — exposed, never drawn (PM7). VM `count`.
    public private(set) var count = 0
    /// The toast to show — a failed action (K `:215-235`). A new value each time; the presenter
    /// calls ``clearToast()``.
    public private(set) var toast: CometChatToastMessage?
    /// The pending "Unpin" confirmation, from the menu or the swipe (K `:176-193`; D6).
    public private(set) var pinSaveConfirmation: PinSaveConfirmation?
    /// The pending "Delete" confirmation (K `:195-213`).
    public private(set) var deleteConfirmation: PinnedMessageDeleteConfirmation?
    /// A refresh is running with the rows still up — the toolkits' refresh control.
    public private(set) var isRefreshing = false
    /// The conversation.
    public private(set) var user: CometChatSDK.User?
    public private(set) var group: CometChatSDK.Group?

    // MARK: - Configuration

    /// Called for every failure — a load, a refresh, an unpin, a delete, a translation (D1).
    @ObservationIgnored public var onError: ((CometChatError) -> Void)?

    /// The formatters every row runs, and Copy (KA `:86-119`). The toolkits pass the mentions
    /// formatter when the integrator gives none, as the message list does.
    @ObservationIgnored public var textFormatters: [any CometChatTextFormatter] = [] { didSet { remapAll() } }

    // MARK: - Internals

    /// The SDK objects behind the rows, so callbacks speak SDK types. Kept for a removed row too,
    /// which a failed unpin or delete puts back.
    @ObservationIgnored private var rawByID: [MessageID: BaseMessage] = [:]
    @ObservationIgnored private let enableListeners: Bool
    @ObservationIgnored private let pageSize: Int
    @ObservationIgnored private let listenerID: String
    @ObservationIgnored private let events: CometChatEvents
    @ObservationIgnored let toolkit: MessageListToolkit
    @ObservationIgnored private let busSubscriptions = TaskBag()
    @ObservationIgnored private var proxy: SDKEventProxy?
    @ObservationIgnored private var started = false
    @ObservationIgnored private(set) var isSeeded = false
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var actionTasks: [Task<Void, Never>] = []

    /// The logged-in user — `internal` so tests play one without a session.
    @ObservationIgnored var currentUserUID: String?

    // MARK: - Seams (tests)

    /// The loader for one load. The live one pages a fresh request — a `MessagesRequest` is a cursor.
    @ObservationIgnored var makeLoader: @MainActor (RequestParameters) -> PinnedSavedPagingLoader = { parameters in
        PinnedSavedPagingLoader(fetchNext: PinnedSavedPagingLoader.live(PinnedMessagesStore.makeRequest(parameters)))
    }
    /// `CometChat.unpinMessage`, through the shared ``PinSaveSDK`` seam.
    @ObservationIgnored var unpinSDK: @MainActor (Int) async -> Result<SDKBox<BaseMessage>, PinSaveUtils.Failure> = {
        await PinSaveSDK.perform(.unpin, messageID: $0)
    }
    @ObservationIgnored var deleteCall: (SDKBox<BaseMessage>) async -> Result<SDKBox<BaseMessage>, CometChatError> = {
        await PinnedMessagesStore.delete($0)
    }
    @ObservationIgnored var translateCall: (SDKBox<[String: Any]>) async throws -> [String: Any]? = {
        try await MessageListSDK.liveTranslate($0).value
    }
    @ObservationIgnored var copyToClipboard: (String) -> Void = { UIPasteboard.general.string = $0 }
    @ObservationIgnored var isPinMessageEnabled: () -> Bool = { CometChatSession.isPinMessageEnabled() }

    // MARK: - Init

    /// - Parameters:
    ///   - enableListeners: register the SDK listeners and the bus subscription in ``start()`` —
    ///     VM `enableListeners`; `false` for tests and previews.
    ///   - pageSize: rows per page — VM `DEFAULT_LIMIT`.
    ///   - listenerID: unique per live store; the listeners are `"<id>.message"` and `"<id>.connection"`.
    ///   - toolkit: which toolkit renders the rows — the mapper's per-toolkit bubble rules.
    ///   - events: the Kit bus; a test passes an isolated `CometChatEvents()`.
    public init(enableListeners: Bool = true,
                pageSize: Int = PinnedMessagesStore.defaultLimit,
                listenerID: String = "cometchat.uikit.pinnedmessages.\(UUID().uuidString)",
                toolkit: MessageListToolkit = .swiftUI,
                events: CometChatEvents = .shared) {
        self.enableListeners = enableListeners
        self.pageSize = pageSize
        self.listenerID = listenerID
        self.toolkit = toolkit
        self.events = events
    }

    /// A store pinned to `state` and `messages`, with no session and no network — the storybook's.
    /// **Inert**: loading, unpinning and deleting do nothing and ``sdkMessage(for:)`` answers `nil`;
    /// the confirmations still move, so the "confirmation up" state renders from a fixture.
    public convenience init(seeded state: PinnedSavedListUIState, messages: [ChatMessage] = [],
                            toolkit: MessageListToolkit = .swiftUI) {
        self.init(enableListeners: false, toolkit: toolkit)
        self.isSeeded = true
        self.uiState = state
        self.messages = messages
        self.count = messages.count
    }

    deinit {
        // Android never removes its listener (PM5).
        if enableListeners {
            CometChat.removeMessageListener("\(listenerID).message")
            CometChat.removeConnectionListener("\(listenerID).connection")
        }
        busSubscriptions.cancelAll()
    }

    // MARK: - Lifecycle

    /// Registers the SDK message listener, a connection listener for the reconnect refresh (D13),
    /// one id each, and subscribes to the Kit bus. Idempotent, a no-op when seeded, and loads
    /// nothing — ``setUser(_:)`` / ``setGroup(_:)`` load, as Android's `configure` does.
    public func start() {
        guard !isSeeded, !started else { return }
        started = true
        currentUserUID = CometChat.getLoggedInUser()?.uid ?? currentUserUID
        guard enableListeners else { return }

        let proxy = SDKEventProxy(currentUserUID: currentUserUID, messageEvents: true)
        proxy.onEvent = { [weak self] event in
            Task { @MainActor in self?.apply(event) }
        }
        self.proxy = proxy
        // ONE ID PER LISTENER TYPE (traps.md).
        CometChat.addMessageListener("\(listenerID).message", proxy)
        CometChat.addConnectionListener("\(listenerID).connection", proxy)
        CometChatLog.emit(.info, .listeners, "registered 2 SDK listeners", [.listenerID(listenerID), .count(2)])

        let messageEvents = events.messageEvents
        busSubscriptions.add(Task { [weak self] in
            for await event in messageEvents { self?.handle(event) }
        })
    }

    /// A 1-1 conversation, and a load — Android's `setUser` → `configure(uid:)` (K `:89-94`, VM `:86-90`).
    public func setUser(_ user: CometChatSDK.User) {
        guard !isSeeded else { return }
        self.user = user
        self.group = nil
        reload()
    }

    /// A group conversation, and a load — Android's `setGroup` → `configure(guid:)` (K `:97-102`).
    public func setGroup(_ group: CometChatSDK.Group) {
        guard !isSeeded else { return }
        self.group = group
        self.user = nil
        reload()
    }

    // MARK: - Loading (VM `:92-152`)

    /// VM `reload()` (`:93-109`): the rows wiped, `count` 0, `.loading`, the load in flight cancelled
    /// — it can then never publish — and every page fetched again. Retry calls it (D3).
    public func reload() {
        guard !isSeeded, user != nil || group != nil else { return }
        messages = []
        rawByID = [:]
        count = 0
        uiState = .loading
        isRefreshing = false
        load(replacingRowsOnFailure: true)
    }

    /// The error state's Retry (D3).
    public func retry() { reload() }

    /// Every page again with the rows kept up until the answer lands — pull-to-refresh and the
    /// socket reconnecting (D13). With nothing loaded yet it is ``reload()``.
    public func refresh() {
        guard !isSeeded, user != nil || group != nil else { return }
        guard !messages.isEmpty else { reload(); return }
        isRefreshing = true
        load(replacingRowsOnFailure: false)
    }

    /// ``refresh()``, returning when its answer has landed — what a pull-to-refresh control waits on.
    public func refreshAndWait() async {
        refresh()
        await loadTask?.value
    }

    private func load(replacingRowsOnFailure: Bool) {
        loadTask?.cancel()
        let loader = makeLoader(Self.requestParameters(pageSize: pageSize, uid: group == nil ? user?.uid : nil,
                                                       guid: group?.guid))
        loadTask = Task { [weak self] in
            do {
                let boxes = try await loader.loadAll()
                guard !Task.isCancelled else { return }
                self?.publish(boxes)
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                self?.loadFailed(error as? CometChatError ?? .unknown)
            }
        }
    }

    /// The load settled (VM `:131-134`): the rows replaced wholesale, once — so a live pin that landed
    /// during the load is overwritten here, as Android's.
    private func publish(_ boxes: [SDKBox<BaseMessage>]) {
        let raws = boxes.map(\.value)
        rawByID = Dictionary(raws.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        messages = raws.map(row)
        count = messages.count
        uiState = messages.isEmpty ? .empty : .content
        isRefreshing = false
    }

    /// The error state for a screen with nothing loaded (VM `:135-137`); with rows up — a refresh —
    /// they stay. Either way ``onError``.
    private func loadFailed(_ error: CometChatError) {
        CometChatLog.emit(.error, .data, "pinned messages request failed",
                          [.errorCode(error.code), .flag("list_already_populated", !messages.isEmpty)])
        isRefreshing = false
        if messages.isEmpty { uiState = .error(error) }
        onError?(error)
    }

    // MARK: - The menu (KA `:291-323`; K `:149-162`)

    /// The long-press options for a row: the message list's rules (`MessageOptionsPolicy`), kept to
    /// ``menuOptionIDs`` in that order (KA `:302-305`). Delete takes `destructiveColor` (KA `:308`).
    public func options(for message: ChatMessage, destructiveColor: CometChatPalette.RGBA? = nil) -> [MessageOption] {
        let all = MessageOptionsPolicy.default.resolve(message, context: optionContext, destructiveColor: destructiveColor)
        return Self.menuOptionIDs.compactMap { id in all.first { $0.id == id } }
    }

    /// Whether the row offers Unpin — the menu's rule, which the swipe action follows too (D6).
    public func canUnpin(_ message: ChatMessage) -> Bool {
        options(for: message).contains { $0.id == .unpin }
    }

    /// An option chosen from the menu (K `:153-162`). Info is the toolkit's: it opens
    /// Message Information with ``sdkMessage(for:)``.
    public func select(_ optionID: MessageOptionID, message: ChatMessage) {
        switch optionID {
        case .copy: copy(message)
        case .translate: translate(message)
        case .unpin: requestUnpin(message)
        case .delete: requestDelete(message)
        default: break
        }
    }

    /// What the option rules read — the conversation, who is looking, and the pin flag.
    var optionContext: MessageContext {
        let me = currentUserUID
        let scope: MessageContext.GroupScope
        switch group?.scope {
        case .admin?: scope = .admin
        case .moderator?: scope = .moderator
        default: scope = .participant
        }
        return MessageContext(currentUserID: me, isGroup: group != nil, groupScope: scope,
                              isGroupOwner: group.map { $0.owner == me } ?? false,
                              isPinMessageEnabled: isPinMessageEnabled())
    }

    // MARK: - Unpin (VM `:154-211`; K `:176-193`)

    /// Asks first — the message list's confirmation (`PinSaveConfirmation`).
    public func requestUnpin(_ message: ChatMessage) {
        pinSaveConfirmation = PinSaveConfirmation(kind: .unpin, message: message)
    }

    /// The confirmation's Unpin. Pass the confirmation the alert presented — a system alert may
    /// clear its binding before it runs the action; `nil` answers the published one.
    public func confirmUnpin(_ presented: PinSaveConfirmation? = nil) {
        guard let confirmation = presented ?? pinSaveConfirmation else { return }
        pinSaveConfirmation = nil
        unpin(confirmation.message)
    }

    /// Cancel: cleared, nothing called.
    public func dismissUnpinConfirmation() { pinSaveConfirmation = nil }

    /// `unpin` (VM `:158-174`): the row leaves now; success announces it with the **server's** message,
    /// failure puts that one row back and toasts. No confirmation — ``requestUnpin(_:)`` is the
    /// confirmed path.
    public func unpin(_ message: ChatMessage) {
        guard !isSeeded, let index = messages.firstIndex(where: { $0.id == message.id }) else { return }
        let held = messages[index]
        removeRow(message.id)
        let call = unpinSDK
        let events = self.events
        actionTasks.append(Task { [weak self] in
            switch await call(message.id) {
            case .success(let updated):
                events.emitMessageEvent(.messageUnpinned(message: updated.value))
            case .failure(let failure):
                // The full-screen error is for loads only (VM `:167-171`).
                guard let self else { return }
                self.restoreRow(held, at: index)
                self.showToast(Self.unpinFailureText(failure))
                self.onError?(Self.error(failure))
            }
        })
    }

    /// The toast for a failed unpin (K `:215-229`): the limit, named from the app's settings only —
    /// which iOS SDK 4.1.9 does not serve, so always the number-less copy (PM18); the permission
    /// copy; else "Something went wrong."
    static func unpinFailureText(_ failure: PinSaveUtils.Failure) -> String {
        switch failure {
        case .limitReached:
            PinSaveUtils.pinnedMessagesLimit().map(CometChatStrings.pinLimitReached) ?? CometChatStrings.pinLimitReachedUnknown
        case .permissionDenied:
            CometChatStrings.actionPermissionDenied
        case .other:
            CometChatStrings.somethingWentWrong
        }
    }

    /// The Kit's error for a classified failure — what ``onError`` is handed.
    static func error(_ failure: PinSaveUtils.Failure) -> CometChatError {
        switch failure {
        case .limitReached:
            CometChatError(code: PinSaveUtils.pinnedMessagesLimitExceeded, message: CometChatStrings.pinLimitReachedUnknown)
        case .permissionDenied:
            CometChatError(code: PinSaveUtils.permissionDenied, message: CometChatStrings.actionPermissionDenied)
        case .other(let code):
            CometChatError(code: code ?? CometChatError.unknown.code, message: CometChatStrings.somethingWentWrong)
        }
    }

    // MARK: - Delete (VM `:231-252`; K `:195-213`)

    public func requestDelete(_ message: ChatMessage) {
        deleteConfirmation = PinnedMessageDeleteConfirmation(message: message)
    }

    public func confirmDelete(_ presented: PinnedMessageDeleteConfirmation? = nil) {
        guard let confirmation = presented ?? deleteConfirmation else { return }
        deleteConfirmation = nil
        delete(confirmation.message)
    }

    public func dismissDeleteConfirmation() { deleteConfirmation = nil }

    /// `delete` (VM `:235-252`): the row leaves now; success puts `.messageDeleted` on the bus — the
    /// event the list, Conversations and the thread header consume; failure puts it back and toasts.
    public func delete(_ message: ChatMessage) {
        guard !isSeeded, let index = messages.firstIndex(where: { $0.id == message.id }),
              let raw = rawByID[message.id] else { return }
        let held = messages[index]
        removeRow(message.id)
        let call = deleteCall
        let events = self.events
        actionTasks.append(Task { [weak self] in
            switch await call(SDKBox(raw)) {
            case .success(let deleted):
                events.emitMessageEvent(.messageDeleted(message: deleted.value))
            case .failure(let error):
                guard let self else { return }
                self.restoreRow(held, at: index)
                self.showToast(CometChatStrings.somethingWentWrong)
                self.onError?(error)
            }
        })
    }

    // MARK: - Copy, translate

    /// A text message's text as the formatters render it — the message list's Copy
    /// (`MessageListStore+Actions.swift`), so both surfaces paste the same thing (PM10). Nothing for
    /// any other message.
    public func copy(_ message: ChatMessage) {
        guard !isSeeded, let text = rawByID[message.id] as? TextMessage else { return }
        let formatted = FormatterUtils.getFormattedText(text, formattingType: .messageBubble, alignment: .right,
                                                        text: text.text, formatters: textFormatters)
        copyToClipboard(String(formatted.characters))
    }

    /// `translate` (VM `:261-316`): into the device language; the first translation, when not empty,
    /// goes into the message's `translated_message` metadata and the row is drawn again. A failure
    /// toasts (K `:219-220`).
    public func translate(_ message: ChatMessage) {
        guard !isSeeded, let text = rawByID[message.id] as? TextMessage else { return }
        let body: [String: Any] = ["msgId": text.id, "text": text.text,
                                   "languages": [Locale.current.language.languageCode?.identifier ?? "en"]]
        let call = translateCall
        actionTasks.append(Task { [weak self] in
            do {
                let data = try await call(SDKBox(body))
                guard let self,
                      let first = (data?["translations"] as? [[String: Any]])?.first,
                      let translated = MessageMapper.nonEmptyString(first["message_translated"]) else { return }
                // The iOS SDK's message has no `clone()`; the held object takes it, as the list's does.
                var metadata = text.metaData ?? [:]
                metadata[MessageMapper.translatedMessageKey] = translated
                text.metaData = metadata
                guard let index = self.messages.firstIndex(where: { $0.id == text.id }) else { return }
                self.messages[index] = self.row(text)
            } catch {
                guard let self else { return }
                self.showToast(CometChatStrings.somethingWentWrong)
                self.onError?(error as? CometChatError ?? .unknown)
            }
        })
    }

    // MARK: - Toast

    public func showToast(_ text: String) { toast = CometChatToastMessage(text) }
    public func clearToast() { toast = nil }

    // MARK: - Rows

    /// The SDK message behind a row on screen — callbacks speak SDK types. `nil` when the row has
    /// gone, and always on a seeded store.
    public func sdkMessage(for id: MessageID) -> BaseMessage? {
        guard messages.contains(where: { $0.id == id }) else { return nil }
        return rawByID[id]
    }

    /// The same, for a row's value.
    public func sdkMessage(for message: ChatMessage) -> BaseMessage? { sdkMessage(for: message.id) }

    /// The logged-in user's uid — what the toolkits tell own rows by.
    public var currentUserID: String? { currentUserUID }

    /// The row for `message` — the message list's mapping, without the receipt: this screen draws
    /// none (D11; ledger PM9).
    func row(_ message: BaseMessage) -> ChatMessage {
        let context = MessageMapper.ListContext(currentUserUID: currentUserUID, toolkit: toolkit,
                                                formatters: textFormatters)
        return MessageMapper.chatMessage(message, context).replacing { $0.receipt = nil }
    }

    /// A row with no SDK object behind it — every row of a seeded store — keeps its value.
    private func remapAll() {
        guard !messages.isEmpty else { return }
        messages = messages.map { message in rawByID[message.id].map(row) ?? message }
    }

    /// VM `removeRow` (`:177-181`): `.empty` at once when it was the last.
    private func removeRow(_ id: MessageID) {
        messages.removeAll { $0.id == id }
        count = messages.count
        if messages.isEmpty { uiState = .empty }
    }

    /// VM `restoreRow` (`:189-199`): only the removed row, at `min(index, count)`, unless it is already
    /// back — not in pin order when a pin landed above it meanwhile (PM21, copied).
    private func restoreRow(_ row: ChatMessage, at index: Int) {
        if !messages.contains(where: { $0.id == row.id }) {
            messages.insert(row, at: min(index, messages.count))
        }
        count = messages.count
        uiState = messages.isEmpty ? .empty : .content
    }

    // MARK: - Live upkeep (VM `:318-372`)

    /// Pinned elsewhere — this device's message list or another device: on top, if this
    /// conversation's and absent (VM `:356-365`). Idempotent.
    public func onMessagePinnedExternally(_ message: BaseMessage) {
        guard !isSeeded, belongsToThisConversation(message),
              !messages.contains(where: { $0.id == message.id }) else { return }
        rawByID[message.id] = message
        messages.insert(row(message), at: 0)
        count = messages.count
        uiState = .content
    }

    /// Unpinned elsewhere: removed by id alone (VM `:368-372`). Idempotent — the store's own
    /// `.messageUnpinned` comes back to it and finds nothing to remove.
    public func onMessageUnpinnedExternally(_ message: BaseMessage) {
        guard !isSeeded, messages.contains(where: { $0.id == message.id }) else { return }
        removeRow(message.id)
    }

    /// Deleted anywhere: removed by id alone (D9).
    public func onMessageDeletedExternally(_ message: BaseMessage) {
        guard !isSeeded, messages.contains(where: { $0.id == message.id }) else { return }
        removeRow(message.id)
    }

    /// The SDK listener's events: pin, unpin, delete and the reconnect; everything else is ignored —
    /// saves (VM `:331-339`), and edits and moderation (D9).
    func apply(_ event: SDKEvent) {
        switch event {
        case .pinSave(let echo):
            switch echo.kind {
            case .pinned: onMessagePinnedExternally(echo.message.value)
            case .unpinned: onMessageUnpinnedExternally(echo.message.value)
            case .saved, .unsaved: break
            }
        case .messageDeleted(let box): onMessageDeletedExternally(box.value)
        case .reconnected: refresh()
        default: break
        }
    }

    /// The Kit bus — the acting device's own pins, unpins and deletes (K `:144-146`).
    func handle(_ event: CometChatMessageEvent) {
        switch event {
        case .messagePinned(let message): onMessagePinnedExternally(message)
        case .messageUnpinned(let message): onMessageUnpinnedExternally(message)
        case .messageDeleted(let message): onMessageDeletedExternally(message)
        default: break
        }
    }

    /// `belongsToThisConversation` (VM `:388-408`). A 1-1 message belongs only when it runs between
    /// the peer and the logged-in user; with nobody logged in, the looser test.
    func belongsToThisConversation(_ message: BaseMessage) -> Bool {
        if let guid = group?.guid {
            return message.receiverType == .group && message.receiverUid == guid
        }
        guard let uid = user?.uid, message.receiverType == .user else { return false }
        guard let me = currentUserUID else {
            return message.receiverUid == uid || message.sender?.uid == uid
        }
        return (message.receiverUid == uid && message.sender?.uid == me)
            || (message.sender?.uid == uid && message.receiverUid == me)
    }

    // MARK: - The request (VM `:97-104`)

    /// What the request asks for: pinned, 30 a page, the message list's full types and categories
    /// (without them custom-category pins are missing, VM `:94-96`), and the conversation.
    struct RequestParameters: Equatable {
        var pinned: Bool
        var limit: Int
        var types: [String]
        var categories: [String]
        var uid: String?
        var guid: String?
    }

    static func requestParameters(pageSize: Int, uid: String?, guid: String?) -> RequestParameters {
        RequestParameters(pinned: true, limit: pageSize,
                          types: MessageListStore.defaultMessagesTypes,
                          categories: MessageListStore.defaultMessagesCategories,
                          uid: uid, guid: guid)
    }

    static func makeRequest(_ p: RequestParameters) -> MessagesRequest {
        let builder = MessagesRequest.MessageRequestBuilder()
            .set(pinned: p.pinned)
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
    /// Waits for every action made so far — unpins, deletes, translations.
    func waitForActions() async {
        for task in actionTasks { await task.value }
    }
    /// Both.
    func waitForIdle() async {
        await waitForLoad()
        await waitForActions()
    }
    var isListening: Bool { proxy != nil }
}

// MARK: - SDK bridges
//
// `nonisolated`, resumed once: an SDK callback must never resume a continuation on the main actor
// directly (traps.md).

extension PinnedMessagesStore {

    nonisolated static func delete(_ box: SDKBox<BaseMessage>) async -> Result<SDKBox<BaseMessage>, CometChatError> {
        do {
            let deleted = try await MessageListRepositoryImpl.delete(box.value.id)
            return .success(SDKBox(deleted.value ?? box.value))
        } catch {
            return .failure(error as? CometChatError ?? .unknown)
        }
    }
}
