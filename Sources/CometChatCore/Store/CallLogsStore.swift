import Foundation
import Observation
import CometChatSDK

/// L2 — the call log (plans/ios-uikit-v6-calls/CometChatCore.md §3.1). The Groups store's
/// shape, without search or selection. The behaviour, row by row of the ledger:
///
/// | | |
/// |---|---|
/// | CA1, CA2 | the query applies from page one; it is a value, so the caller's is never changed |
/// | CA7 | a failed **next page** puts the error state up, rows and all; Retry starts again from page one |
/// | CA8 | a failed **refresh** with rows on screen keeps them and reports through `onError` |
/// | CA10 | a refresh supersedes a page in flight: that page's rows are dropped |
/// | CA11, CA12 | refreshes on pull-to-refresh, when a call ends (the Kit bus and the Chat SDK), and on reconnect — never on a call arriving, never on re-appearing |
/// | CA22 | `.paginating` while the next page loads — the 44 pt footer spinner |
///
/// Paging: a fresh Calls SDK request for page one each time, because a failed request has
/// already advanced past the page it failed on (`CallLogsCursor`). An empty page ends the list.
@MainActor
@Observable
public final class CallLogsStore {

    public private(set) var state: CallLogsState = .loading
    public private(set) var query: CallLogsQuery

    /// The rows, each time a page or a refresh lands with some.
    @ObservationIgnored public var onLoad: (([ChatCallLog]) -> Void)?
    /// The list is empty after a successful load.
    @ObservationIgnored public var onEmpty: (() -> Void)?
    @ObservationIgnored public var onError: ((CometChatError) -> Void)?

    @ObservationIgnored private let backend: CallLogsBackend
    @ObservationIgnored private let events: CometChatEvents
    @ObservationIgnored private let listenerID: String
    @ObservationIgnored private let enableListeners: Bool
    @ObservationIgnored private let isSeeded: Bool
    @ObservationIgnored private var cursor: CallLogsCursor?
    /// Bumped by every page-one load; a page that lands for an older generation is dropped.
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var isPaging = false
    @ObservationIgnored private var hasStarted = false
    @ObservationIgnored private var sdkLogs: [String: SDKBox<AnyObject>] = [:]
    @ObservationIgnored private var proxy: SDKEventProxy?
    @ObservationIgnored private let busSubscriptions = TaskBag()

    /// - Parameters:
    ///   - query: what to list; the default is ringing calls, 30 a page.
    ///   - listenerID: must be unique per live store. Defaults to a fresh UUID.
    public convenience init(query: CallLogsQuery = CallLogsQuery(),
                            listenerID: String = "cometchat.uikit.callLogs.\(UUID().uuidString)",
                            enableListeners: Bool = true, events: CometChatEvents = .shared) {
        self.init(query: query, backend: .current, listenerID: listenerID,
                  enableListeners: enableListeners, events: events)
    }

    init(query: CallLogsQuery, backend: CallLogsBackend, listenerID: String = "test",
         enableListeners: Bool, events: CometChatEvents) {
        self.query = query
        self.backend = backend
        self.events = events
        self.listenerID = listenerID
        self.enableListeners = enableListeners
        self.isSeeded = false
    }

    /// A store pinned to a state: it fetches nothing, listens to nothing and never pages.
    public init(seeded state: CallLogsState) {
        self.state = state
        self.query = CallLogsQuery()
        self.backend = .unavailable
        self.events = CometChatEvents()
        self.listenerID = "cometchat.uikit.callLogs.seeded"
        self.enableListeners = false
        self.isSeeded = true
        self.hasStarted = true
    }

    deinit {
        guard !isSeeded, enableListeners else { return }
        CometChat.removeCallListener("\(listenerID).call")
        CometChat.removeConnectionListener("\(listenerID).connection")
    }

    // MARK: - Lifecycle

    /// Listeners, then page one. Idempotent, so it is safe from `.task` and `viewWillAppear`
    /// — the list does not reload when its screen comes back (ledger CA11).
    public func start() {
        guard !isSeeded, !hasStarted else { return }
        hasStarted = true
        if enableListeners { addListeners() }
        subscribeToKitEvents()
        Task { await loadFirstPage(keepingRows: false) }
    }

    /// A new query: the list starts again from page one with it.
    public func set(query: CallLogsQuery) {
        guard !isSeeded, query != self.query else { return }
        self.query = query
        guard hasStarted else { return }
        Task { await loadFirstPage(keepingRows: false) }
    }

    /// Pull-to-refresh, and every refresh trigger: page one again, replacing the rows.
    public func refresh() async {
        guard !isSeeded, hasStarted else { return }
        await loadFirstPage(keepingRows: true)
    }

    /// The error state's Retry: page one, from the loading state.
    public func retry() {
        guard !isSeeded, hasStarted else { return }
        Task { await loadFirstPage(keepingRows: false) }
    }

    /// The next page, when there is one and none is loading. The sentinel row calls this.
    public func fetchNext() async {
        guard !isSeeded, !isPaging, case .populated(let rows, true) = state, let cursor else { return }
        isPaging = true
        state = .paginating(rows)
        let issued = generation
        let result = await cursor.next()
        isPaging = false
        guard issued == generation else { return }
        switch result {
        case .success(let items):
            let page = remember(items)
            let ids = Set(rows.map(\.id))
            let merged = rows + page.filter { !ids.contains($0.id) }
            state = .populated(merged, hasMore: !items.isEmpty)
            if !page.isEmpty { onLoad?(merged) }
        case .failure(let error):
            state = .error(CallLogsError(error.message))
            onError?(error)
        }
    }

    /// The Calls SDK's `CallLog` behind a row — `Any`, so this signature names no Calls SDK
    /// type (plan D12). `nil` once the row has gone.
    public func sdkCallLog(for id: String) -> Any? { sdkLogs[id]?.value }

    // MARK: - Loading

    private func loadFirstPage(keepingRows: Bool) async {
        generation += 1
        let issued = generation
        let previous = state
        // No Calls SDK: Android logs it and shows the empty list, with no `onError` (ENG-39311,
        // VM:116-124, 178-185) — a missing optional module is not an error to the host.
        guard backend.isAvailable else {
            CometChatLog.emit(.warning, .data, "call logs skipped: the Calls SDK is not linked")
            if previous.logs.isEmpty { state = .empty }
            return
        }
        if !keepingRows || previous.logs.isEmpty { state = .loading }
        let cursor = backend.makeCursor(query)
        self.cursor = cursor
        let result = await cursor.next()
        guard issued == generation else { return }
        switch result {
        case .success(let items):
            sdkLogs = [:]
            let rows = remember(items)
            if rows.isEmpty {
                state = .empty
                onEmpty?()
            } else {
                state = .populated(rows, hasMore: true)
                onLoad?(rows)
            }
        case .failure(let error):
            if keepingRows, !previous.logs.isEmpty {
                state = .populated(previous.logs, hasMore: hasMore(previous))
            } else {
                state = .error(CallLogsError(error.message))
            }
            onError?(error)
        }
    }

    private func hasMore(_ state: CallLogsState) -> Bool {
        if case .populated(_, let more) = state { return more }
        return true
    }

    private func remember(_ items: [CallLogsPageItem]) -> [ChatCallLog] {
        let me = backend.loggedInUID()
        return items.map { item in
            let log = CallLogsMapper.map(item.raw, loggedInUID: me)
            if let sdk = item.sdk { sdkLogs[log.id] = sdk }
            return log
        }
    }

    // MARK: - Refresh triggers

    private func addListeners() {
        let proxy = SDKEventProxy(currentUserUID: backend.loggedInUID())
        proxy.onEvent = { [weak self] event in
            Task { @MainActor in self?.apply(event) }
        }
        self.proxy = proxy
        // ONE ID PER LISTENER TYPE (see ConversationsStore.start for the story).
        CometChat.addCallListener("\(listenerID).call", proxy)
        CometChat.addConnectionListener("\(listenerID).connection", proxy)
        CometChatLog.emit(.info, .listeners, "registered 2 SDK listeners",
                          [.listenerID(listenerID), .count(2)])
    }

    private func subscribeToKitEvents() {
        let callEvents = events.callEvents
        busSubscriptions.add(Task { [weak self] in
            for await event in callEvents { self?.handle(event) }
        })
    }

    /// This device's own calls ending, from the Kit bus (ledger CA12: Android ignores them).
    func handle(_ event: CometChatCallEvent) {
        switch event {
        case .callEnded, .callRejected: Task { await refresh() }
        case .outgoingCall, .callAccepted: break
        }
    }

    /// The Chat SDK's call endings and a reconnect. A call arriving or being accepted does not
    /// refresh (ledger CA11).
    func apply(_ event: SDKEvent) {
        switch event {
        case .callActivity(_, let activity):
            switch activity {
            case .ended, .rejected, .cancelled: Task { await refresh() }
            case .received, .accepted: break
            }
        case .reconnected:
            Task { await refresh() }
        default:
            break
        }
    }
}
