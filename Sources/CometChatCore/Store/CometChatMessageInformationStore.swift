import Foundation
import Observation
import CometChatSDK

/// The message-information sheet's state — Android's `CometChatMessageInformationViewModel`
/// (`chatuikit-core/…/viewmodel/CometChatMessageInformationViewModel.kt`, 309 lines at fd4ae7b16),
/// member for member, shared by both toolkits. `open`, as the view model is.
///
/// - A **one-to-one** message's single receipt is synthesised from the message — no SDK call
///   (``MessageReceiptMapper/receipt(from:)``); `loaded` when it was delivered, else `empty`.
/// - A **group** message's receipts come from `CometChat.getMessageReceipts`, in the server's
///   order — no sort, no "Sent" row, no "You".
/// - While listening, the store's **own** SDK message listener (Android's
///   `MessageReceiptEventListener`; batch plan §6.1 C4) merges each `onMessagesDelivered` /
///   `onMessagesRead` for this message: a known sender (uid ignoring case) takes every non-zero
///   stamp; a new sender is inserted at the top.
///
/// Android's quirks, copied and pinned (android-bugs.md): a receiver type that is neither user
/// nor group stays ``MessageInformationUIState/initial`` (MI1); the listener is registered by
/// `init` **and** by the view on appear, and ``removeListener()`` cancels only the last (MI3);
/// ``exception`` is never cleared (MI7); ``fetchMessageReceipt()`` with no message stays
/// `loading` (MI17).
///
/// Not copied, structural (§6.1 A5): Android's conflated update index (MI5) and Compose's
/// deduplicated list (MI6) — ``updatedReceiptIndex`` republishes on every merge; and the
/// listener leak (MI3's other half) — `deinit` removes every registration.
@MainActor
@Observable
open class CometChatMessageInformationStore {

    // MARK: - Published state

    /// Starts at Android's `null` (`:44-45`).
    public private(set) var uiState: MessageInformationUIState = .initial
    /// The receipts, in the server's order; live arrivals at the top (`:50-51`; MI-D8).
    public private(set) var receipts: [ChatReceipt] = []
    /// The index just merged (`:56-57`) — republished on **every** merge, the same index twice
    /// included (MI-D5): Android's `StateFlow<Int?>` conflates a repeat (MI5), and so would
    /// `@Observable`, which skips a set of an equal value — so this one notifies by hand.
    public private(set) var updatedReceiptIndex: Int? {
        get { access(keyPath: \.updatedReceiptIndex); return _updatedReceiptIndex }
        set { withMutation(keyPath: \.updatedReceiptIndex) { _updatedReceiptIndex = newValue } }
    }
    /// The index just inserted — always `0` (`:62-63`, `:298`); republished on every insert.
    public private(set) var addedReceiptIndex: Int? {
        get { access(keyPath: \.addedReceiptIndex); return _addedReceiptIndex }
        set { withMutation(keyPath: \.addedReceiptIndex) { _addedReceiptIndex = newValue } }
    }
    @ObservationIgnored private var _updatedReceiptIndex: Int?
    @ObservationIgnored private var _addedReceiptIndex: Int?
    /// The last failure — **never cleared** (`:68-69`; MI7): a store reused for another sheet
    /// reports it again.
    public private(set) var exception: CometChatError?
    /// The SDK message, for the toolkits' callbacks (`:82`, `:140`).
    public private(set) var message: BaseMessage?
    /// The message's chat kind; `nil` before a message, or for an unknown receiver type (MI1).
    public private(set) var conversationKind: MessageInformationConversationKind?

    // MARK: - Internals

    @ObservationIgnored private let repository: any MessageInformationRepository
    /// The prefix of every SDK listener id this store registers — `"<listenerID>.message"` first,
    /// then `"<listenerID>.<n>.message"`. A `let`, so the `nonisolated deinit` can read it.
    @ObservationIgnored let listenerID: String
    @ObservationIgnored let registry: MessageReceiptListenerRegistry
    @ObservationIgnored let ledger = MessageReceiptListenerLedger()
    /// A `let`, so the `nonisolated deinit` can read it.
    @ObservationIgnored private let isSeeded: Bool
    /// The group fetch in flight, so a test can await it.
    @ObservationIgnored private(set) var fetchTask: Task<Void, Never>?

    // MARK: - Construction

    /// Android's view model constructor (`:29-33`), with the factory's default repository
    /// (`CometChatMessageInformationViewModelFactory.kt:19-37`) as the default argument.
    ///
    /// - Parameters:
    ///   - enableListeners: registers the SDK listener at once — the **first** of the two
    ///     registrations (`:101-105`; MI3).
    ///   - listenerID: the prefix of the store's SDK listener ids; unique per live store.
    public init(
        repository: any MessageInformationRepository = MessageInformationRepositoryImpl(
            dataSource: MessageInformationDataSourceImpl()),
        enableListeners: Bool = true,
        listenerID: String = "MessageInformation.\(UUID().uuidString)"
    ) {
        self.repository = repository
        self.listenerID = listenerID
        self.registry = .live
        self.isSeeded = false
        if enableListeners { addListener() }
    }

    /// The tests' initialiser: an injected SDK registration.
    init(repository: any MessageInformationRepository, enableListeners: Bool, listenerID: String,
         registry: MessageReceiptListenerRegistry, seeded: Bool = false) {
        self.repository = repository
        self.listenerID = listenerID
        self.registry = registry
        self.isSeeded = seeded
        if enableListeners { addListener() }
    }

    /// A store pinned to a fixed state, with no session and no network.
    ///
    /// Inert: ``setMessage(_:)``, ``fetchMessageReceipt()`` and ``addListener()`` do nothing on it —
    /// left live, it would fetch with no session and replace the fixture with an error a frame
    /// after rendering it.
    public convenience init(seeded state: MessageInformationUIState, receipts: [ChatReceipt] = [],
                            kind: MessageInformationConversationKind? = nil) {
        self.init(repository: SeededMessageInformationRepository(), enableListeners: false,
                  listenerID: "MessageInformation.seeded", registry: .inert, seeded: true)
        self.uiState = state
        self.receipts = receipts
        self.conversationKind = kind
        if case .error(let error) = state { self.exception = error }
    }

    deinit {
        // Every registration this store made — MI3's leak is structural on iOS (`deinit` runs;
        // Android's `onCleared` never does, `CometChatMessageInformation.kt:276-277`).
        let ids = ledger.removeAll()
        for id in ids { registry.remove(id) }
    }

    // MARK: - Public API

    /// Android's `setMessage` (`:115-135`): `nil` is ignored; a one-to-one message synthesises its
    /// receipt; a group message fetches; any other receiver type changes nothing (MI1).
    public func setMessage(_ message: BaseMessage?) {
        guard let message else { return }
        setMessage(message, receiverType: MessageReceiptMapper.wireReceiverType(message))
    }

    /// `setMessage` over the receiver type as Android's string — the seam MI1 is pinned through:
    /// the iOS SDK's receiver type has only `user` and `group`.
    func setMessage(_ message: BaseMessage, receiverType: String?) {
        guard !isSeeded else { return }
        self.message = message
        conversationKind = MessageReceiptMapper.kind(receiverType: receiverType)
        switch conversationKind {
        case .user: handleUserConversation(message)
        case .group: fetchMessageReceipt()
        case nil: break
        }
    }

    /// Android's `fetchMessageReceipt` (`:151-180`): `loading`, then the receipts replace the
    /// list — `empty` when there are none, else `loaded`; a failure is kept in ``exception`` and
    /// shown as `error`. With no message it sets `loading` and returns — forever (MI17).
    public func fetchMessageReceipt() {
        guard !isSeeded else { return }
        guard let message else {
            uiState = .loading
            return
        }
        uiState = .loading
        let repository = repository
        let id = message.id
        fetchTask = Task { [weak self] in
            let result = await repository.fetchReceipts(messageID: id)
            guard let self else { return }
            switch result {
            case .success(let receipts):
                self.setList(receipts)
                self.uiState = receipts.isEmpty ? .empty : .loaded
                CometChatLog.emit(.info, .data, "message receipts loaded", [.count(receipts.count)])
            case .failure(let error):
                self.exception = error
                self.uiState = .error(error)
                CometChatLog.emit(.error, .data, "message receipts failed", [.errorCode(error.code)])
            }
        }
    }

    /// Android's `addListener` (`:186-195`): a **fresh** SDK listener under a fresh id each call —
    /// an earlier one is not removed (MI3). The first id is `"<listenerID>.message"`, the n-th
    /// after it `"<listenerID>.<n>.message"`.
    public func addListener() {
        guard !isSeeded else { return }
        let listener = MessageReceiptEventListener { [weak self] receipt in
            Task { @MainActor in self?.receive(receipt) }
        }
        let prefix = listenerID
        let id = ledger.append(listener) { $0 == 0 ? "\(prefix).message" : "\(prefix).\($0).message" }
        registry.add(id, listener)
        CometChatLog.emit(.info, .listeners, "registered the receipt listener", [.listenerID(id)])
    }

    /// Android's `removeListener` (`:201-204`): cancels the **last** registration only (MI3).
    public func removeListener() {
        guard let id = ledger.popLast() else { return }
        registry.remove(id)
        CometChatLog.emit(.info, .listeners, "removed the receipt listener", [.listenerID(id)])
    }

    // MARK: - Realtime

    /// A receipt from the store's listener (`:188-193`): this message's only, then merged.
    /// `internal` so tests drive the pipeline directly.
    func receive(_ receipt: ChatReceipt) {
        guard let message, receipt.messageID == message.id else { return }
        setOrUpdate(receipt)
    }

    // MARK: - The merge rules (`:212-300`)

    /// `:212-227` — the one-to-one receipt, added only when delivered.
    private func handleUserConversation(_ message: BaseMessage) {
        receipts.removeAll()
        let receipt = repository.createReceiptFromMessage(message)
        if receipt.deliveredAt != nil {
            addToTop(receipt)
            uiState = .loaded
        } else {
            uiState = .empty
        }
    }

    /// `:232-236` — clear and replace, the server's order kept.
    private func setList(_ list: [ChatReceipt]) {
        receipts = list
    }

    /// `:242-249`.
    private func setOrUpdate(_ receipt: ChatReceipt) {
        if let index = index(of: receipt) {
            update(receipt, at: index)
        } else {
            addToTop(receipt)
        }
    }

    /// `:255-259` — the first receipt whose sender uid equals this one's ignoring case (MI22).
    private func index(of receipt: ChatReceipt) -> Int? {
        receipts.firstIndex { $0.senderUID.caseInsensitiveCompare(receipt.senderUID) == .orderedSame }
    }

    /// `:265-285` — a non-zero incoming stamp overwrites; a zero one keeps the old.
    private func update(_ new: ChatReceipt, at index: Int) {
        var old = receipts[index]
        old.deliveredAt = new.deliveredAt ?? old.deliveredAt
        old.readAt = new.readAt ?? old.readAt
        receipts[index] = old
        uiState = .loaded
        updatedReceiptIndex = index
    }

    /// `:291-300` — inserted at the top; `loaded` when it is the first.
    private func addToTop(_ receipt: ChatReceipt) {
        receipts.insert(receipt, at: 0)
        if receipts.count == 1 { uiState = .loaded }
        addedReceiptIndex = 0
    }

    // MARK: - Errors

    /// Android's wrap for a failure that is not a `CometChatException` (`:171-175`).
    nonisolated static func unknownError(_ message: String?) -> CometChatError {
        CometChatError(code: "UNKNOWN_ERROR", message: message ?? "Unknown error occurred")
    }
}

/// The seeded store's repository. Never called: a seeded store does not fetch.
private final class SeededMessageInformationRepository: MessageInformationRepository {
    func fetchReceipts(messageID: MessageID) async -> Result<[ChatReceipt], CometChatError> { .success([]) }
    func createReceiptFromMessage(_ message: BaseMessage) -> ChatReceipt {
        ChatReceipt(messageID: message.id, senderUID: "", sender: nil, deliveredAt: nil, readAt: nil)
    }
}
