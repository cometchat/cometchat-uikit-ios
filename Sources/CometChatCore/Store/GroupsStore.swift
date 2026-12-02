import Foundation
import Observation
import CometChatSDK

/// The groups list's state — iOS v5's `GroupsViewModel`, rule for rule.
///
/// Cites are to master's `Groups/GroupsViewModel.swift` (`V5VM`), its event listener file
/// (`V5EV`) and its controller (`V5`), at `06a8de25d`.
///
/// ## Two lists
///
/// `list` is what paging has loaded; `filtered` is one page of search results. While a search
/// is on, the screen shows `filtered` and events update it; `list` is kept, so clearing the
/// field shows it again without a request (V5:331–341).
///
/// ## What is not master's
///
/// * **Refresh keeps the integrator's builder.** Master swaps it for the default one on every
///   refresh, which drops a custom builder the first time the screen appears (V5VM `fetchGroups`).
/// * **A search does not leave its keyword on the list builder.** Master writes it there and
///   never removes it.
/// * **A tap on a joined group does not announce a join** on the Kit bus (V5:563–567).
/// * **A guid is listed once**, and `.paginating` drives the footer spinner.
@MainActor
@Observable
/// **Not `final`** — v5's view model is `open`.
public class GroupsStore {

    // MARK: - Published state

    public internal(set) var state: GroupsState = .loading
    public private(set) var connectionNotice: ConnectionNotice?
    /// Bumped when the list should return to the top: on reconnect (V5 `connected()`).
    public private(set) var scrollToTopToken = 0
    /// `true` while the field holds a search (`V5VM.isSearching`).
    public private(set) var isSearching = false
    /// Where a join started from a tap stands — the "Joining Group" alert is drawn from this.
    public private(set) var joinStatus: GroupsJoinStatus = .idle

    // MARK: - Callbacks

    /// Called with the loaded list (not the search result) each time either list changes
    /// (V5 `viewModel.reload`).
    public var onLoad: (([CometChatSDK.Group]) -> Void)?
    /// Called when the screen becomes empty.
    public var onEmpty: (() -> Void)?
    /// Called for **every** failure — a page, a search, a refresh, a join (V5 `viewModel.failure`).
    public var onError: ((CometChatError) -> Void)?
    /// `V5VM.hasJoined`: a join succeeded.
    public var onGroupJoined: ((CometChatSDK.Group) -> Void)?
    /// A group was created elsewhere in the Kit.
    public var onGroupCreated: ((CometChatSDK.Group) -> Void)?

    // MARK: - Fields

    /// `V5VM.groups`. SDK objects, so the public API can speak SDK types.
    private var list: [CometChatSDK.Group] = []
    /// `V5VM.filteredGroups`.
    private var filtered: [CometChatSDK.Group] = []
    /// Nothing has answered yet.
    private var isLoadingFirst = true
    /// The last request failed, and the error screen is up: always when nothing is loaded,
    /// and for a failed **page** with rows loaded too (Android's rule).
    private var failure: GroupsError?
    private var failureReplacesRows = false
    /// The server said there is nothing. Removing the last row does not say that: the list
    /// then stays up, blank (Android's rule).
    private var isConfirmedEmpty = false

    private var groupsRequest: GroupsRequest?
    private var groupsRequestBuilder: GroupsRequest.GroupsRequestBuilder?
    private var searchRequestBuilder: GroupsRequest.GroupsRequestBuilder?
    private var isFetching = false
    private var isFetchedAll = false
    private var isRefreshing = false
    /// Tells a search's answer from a newer search's.
    private var searchToken = 0
    /// Tells a page's answer from a refresh that replaced its request.
    private var requestToken = 0

    // MARK: - Internals

    private let listenerID: String
    private let enableListeners: Bool
    private var isSeeded = false
    private var hasStarted = false
    private var proxy: SDKEventProxy?
    private let events: CometChatEvents
    /// Cancelled when the store goes away, which ends its bus subscription.
    private let busSubscriptions = TaskBag()
    /// The work the store launched, for `waitForIdle()`.
    private var inFlight: [Task<Void, Never>] = []

    // MARK: - Seams (replaced by tests)

    var fetchPage: (SDKBox<GroupsRequest>) async -> Result<SDKBox<[CometChatSDK.Group]>, CometChatError> = {
        await GroupsStore.fetchNext($0)
    }
    var joinGroup: (String, SDKBox<CometChat.groupType>, String?) async
        -> Result<SDKBox<CometChatSDK.Group>, CometChatError> = {
        await GroupsStore.join(guid: $0, type: $1, password: $2)
    }
    var loggedInUser: () -> CometChatSDK.User? = { CometChat.getLoggedInUser() }

    // MARK: - Init

    /// - Parameters:
    ///   - listenerID: must be unique per live store. Defaults to a fresh UUID.
    ///   - enableListeners: `false` registers no SDK listener and no Kit-bus subscription.
    ///   - events: the Kit event bus this store listens to and announces joins on.
    public init(listenerID: String = "cometchat.uikit.groups.\(UUID().uuidString)",
                enableListeners: Bool = true,
                events: CometChatEvents = .shared) {
        self.listenerID = listenerID
        self.enableListeners = enableListeners
        self.events = events
    }

    /// A store pinned to a fixed state, with no session and no network. Every method that
    /// would fetch, listen or change the rows is a no-op on it.
    public convenience init(seeded state: GroupsState) {
        self.init(enableListeners: false, events: CometChatEvents())
        self.state = state
        self.isSeeded = true
    }

    deinit {
        // Not MainActor-isolated, and these SDK calls are safe from any thread.
        guard enableListeners else { return }
        CometChat.removeGroupListener("\(listenerID).group")
        CometChat.removeConnectionListener("\(listenerID).connection")
        CometChatLog.emit(.debug, .listeners, "removed 2 SDK listeners", [.listenerID(listenerID)])
    }

    // MARK: - Lifecycle

    /// Listeners, then the first page — from the builder set **before** this call, or the
    /// default one (limit 30). Idempotent, so it is safe from `.task`.
    public func start() {
        guard !isSeeded, !hasStarted else { return }
        hasStarted = true
        if enableListeners { addListeners() }
        launchRefresh()
    }

    private func addListeners() {
        let uid = loggedInUser()?.uid
        let proxy = SDKEventProxy(currentUserUID: uid)
        proxy.onEvent = { [weak self] event in
            Task { @MainActor in self?.apply(event) }
        }
        self.proxy = proxy

        // ONE ID PER LISTENER TYPE (see ConversationsStore.start for the story).
        CometChat.addGroupListener("\(listenerID).group", proxy)
        CometChat.addConnectionListener("\(listenerID).connection", proxy)
        CometChatLog.emit(.info, .listeners, "registered 2 SDK listeners",
                          [.listenerID(listenerID), .count(2), .flag("has_session", uid != nil)])

        subscribeToKitEvents()
    }

    func subscribeToKitEvents() {
        let groupEvents = events.groupEvents
        busSubscriptions.add(Task { [weak self] in
            for await event in groupEvents { self?.handle(event) }
        })
    }

    // MARK: - Request builders

    /// Keeps the builder and builds the paging request from it. Set before `start()` it is
    /// what page one comes from; set later it replaces the list with its own first page, as
    /// v5's setter replaces the view model (V5P:14–17).
    public func setGroupsRequestBuilder(_ builder: GroupsRequest.GroupsRequestBuilder) {
        guard !isSeeded else { return }
        groupsRequestBuilder = builder
        groupsRequest = builder.build()
        if hasStarted { launchRefresh() }
    }

    /// The builder a search uses instead of the list's.
    public func setSearchRequestBuilder(_ builder: GroupsRequest.GroupsRequestBuilder) {
        guard !isSeeded else { return }
        searchRequestBuilder = builder
    }

    private func builder() -> GroupsRequest.GroupsRequestBuilder {
        groupsRequestBuilder ?? GroupsRequest.GroupsRequestBuilder(limit: 30)
    }

    // MARK: - Fetching

    /// The next page (V5VM `fetchGroups`, not refreshing). Nothing happens while a page is in
    /// flight or after the server has answered with an empty one.
    public func fetchGroups() async {
        guard !isSeeded else { return }
        await launchFetch()?.value
    }

    @discardableResult
    private func launchFetch() -> Task<Void, Never>? {
        guard !isFetching, !isFetchedAll else { return nil }
        let request: GroupsRequest
        if let current = groupsRequest {
            request = current
        } else {
            request = builder().build()
            groupsRequest = request
        }
        isFetching = true
        publish()

        let token = requestToken
        let fetchPage = self.fetchPage
        return track(Task { [weak self] in
            let result = await fetchPage(SDKBox(request))
            guard let self, token == self.requestToken else { return }
            self.isFetching = false
            self.isLoadingFirst = false
            var addedNothing = false
            switch result {
            case .success(let page):
                if page.value.isEmpty { self.isFetchedAll = true }
                let fresh = self.unique(page.value, excluding: Set(self.list.map(\.guid)))
                addedNothing = fresh.isEmpty && !page.value.isEmpty
                self.failure = nil
                self.failureReplacesRows = false
                self.setList(self.list + fresh)
                if self.list.isEmpty { self.isConfirmedEmpty = true }
            case .failure(let error):
                // A failed page puts the error screen up, rows loaded or not.
                self.fail(error, replacesRows: true)
            }
            self.publish()
            // A page of rows already listed grew nothing, so nothing would ask again.
            if addedNothing { self.launchFetch() }
        })
    }

    // MARK: - Refresh

    /// Page one again, replacing the list when it lands (V5VM `isRefresh`). Pull-to-refresh
    /// and reconnecting come here.
    public func refreshList() async {
        guard !isSeeded else { return }
        await launchRefresh().value
    }

    @discardableResult
    private func launchRefresh() -> Task<Void, Never> {
        isFetchedAll = false
        requestToken += 1
        isRefreshing = true
        let request = builder().build()
        groupsRequest = request
        isFetching = true
        publish()

        let token = requestToken
        let fetchPage = self.fetchPage
        return track(Task { [weak self] in
            let result = await fetchPage(SDKBox(request))
            guard let self, token == self.requestToken else { return }
            self.isFetching = false
            self.isRefreshing = false
            self.isLoadingFirst = false
            switch result {
            case .success(let page):
                if page.value.isEmpty { self.isFetchedAll = true }
                self.failure = nil
                self.failureReplacesRows = false
                self.setList(self.unique(page.value, excluding: []))
                self.isConfirmedEmpty = self.list.isEmpty
            case .failure(let error):
                self.fail(error)
            }
            self.publish()
        })
    }

    /// The error state's Retry.
    public func retry() {
        guard !isSeeded else { return }
        failure = nil
        failureReplacesRows = false
        isLoadingFirst = list.isEmpty
        launchRefresh()
    }

    /// Every failure is reported. The error state is for a screen with nothing loaded — and,
    /// when `replacesRows`, for one with rows too.
    private func fail(_ error: CometChatError, replacesRows: Bool = false) {
        CometChatLog.emit(.error, .data, "groups request failed",
                          [.errorCode(error.code), .flag("list_already_populated", !list.isEmpty)])
        onError?(error)
        if list.isEmpty || replacesRows {
            failure = GroupsError(error.message)
            failureReplacesRows = replacesRows
        }
    }

    // MARK: - Search

    /// `V5VM.filterGroups`: one page for the keyword, shown instead of the list. An empty or
    /// `nil` keyword ends the search and shows the loaded list again, with no request
    /// (V5:331–341). The wait while typing is the caller's (600 ms).
    public func search(_ query: String?) {
        guard !isSeeded else { return }
        searchToken += 1
        guard let query, !query.isEmpty else {
            isSearching = false
            filtered = []
            publish()
            return
        }
        isSearching = true

        let request: GroupsRequest
        if let searchRequestBuilder {
            request = searchRequestBuilder.set(searchKeyword: query).build()
        } else {
            let listBuilder = builder()
            request = listBuilder.set(searchKeyword: query).build()
            _ = listBuilder.set(searchKeyword: "")
        }

        let token = searchToken
        let fetchPage = self.fetchPage
        track(Task { [weak self] in
            let result = await fetchPage(SDKBox(request))
            guard let self, token == self.searchToken else { return }
            switch result {
            case .success(let page):
                self.filtered = self.unique(page.value, excluding: [])
                self.onLoad?(self.list)
            case .failure(let error):
                self.fail(error)
            }
            self.publish()
        })
    }

    // MARK: - Join

    /// `V5VM.joinGroup`. Success calls `onGroupJoined`, replaces the row and announces the
    /// join on the Kit bus (when someone is logged in); failure calls `onError`.
    @discardableResult
    public func join(_ group: CometChatSDK.Group, password: String? = nil) async -> CometChatSDK.Group? {
        guard !isSeeded else { return nil }
        let result = await joinGroup(group.guid, SDKBox(group.groupType), password)
        switch result {
        case .success(let joined):
            joined.value.hasJoined = true
            onGroupJoined?(joined.value)
            update(joined.value)
            if let user = loggedInUser() {
                events.emitGroupEvent(.memberJoined(user: user, group: joined.value))
            }
            return joined.value
        case .failure(let error):
            // Handed to `onError`, and nothing else: no alert, no state.
            CometChatLog.emit(.error, .data, "group join failed", [.errorCode(error.code)])
            onError?(error)
            return nil
        }
    }

    /// A tap on a public group the user has not joined (V5:545–560): the "Joining Group" alert
    /// goes up, the join runs, and the alert comes down. Returns the joined group, which the
    /// caller then opens; a failure is `onError`'s.
    @discardableResult
    public func joinFromTap(_ group: CometChatSDK.Group) async -> CometChatSDK.Group? {
        guard !isSeeded, joinStatus != .joining else { return nil }
        joinStatus = .joining
        let joined = await join(group, password: "")
        joinStatus = .idle
        return joined
    }

    // MARK: - The rows (V5P:114–146, V5VM `add`…`size`)

    /// `add(group:)`: appended, unless it is already listed.
    public func addItem(_ group: CometChatSDK.Group) {
        insertItem(group, at: list.count)
    }

    public func addItems(_ groups: [CometChatSDK.Group]) {
        groups.forEach(addItem)
    }

    /// `insert(group:at:)`: nothing if it is already listed.
    public func insertItem(_ group: CometChatSDK.Group, at index: Int) {
        guard !isSeeded, !list.contains(where: { $0.guid == group.guid }) else { return }
        var next = list
        next.insert(group, at: min(max(index, 0), next.count))
        setList(next)
        publish()
    }

    /// `remove(group:)`; `false` when it is not listed.
    @discardableResult
    public func removeItem(_ group: CometChatSDK.Group) -> Bool {
        guard !isSeeded, let index = list.firstIndex(where: { $0.guid == group.guid }) else { return false }
        return removeItem(at: index) != nil
    }

    @discardableResult
    public func removeItem(at index: Int) -> CometChatSDK.Group? {
        guard !isSeeded, list.indices.contains(index) else { return nil }
        var next = list
        let removed = next.remove(at: index)
        filtered.removeAll { $0.guid == removed.guid }
        setList(next)
        publish()
        return removed
    }

    /// `update(group:)`: the row with this guid is replaced — in the search result while a
    /// search is on, in the list otherwise (V5VM `update`). `false` when it is not there.
    @discardableResult
    public func updateItem(_ group: CometChatSDK.Group) -> Bool {
        guard !isSeeded else { return false }
        return update(group)
    }

    /// `clearList()`.
    public func clearItems() {
        guard !isSeeded else { return }
        setList([])
        publish()
    }

    /// The loaded list (`V5VM.groups`).
    public var items: [CometChatSDK.Group] { list }

    /// What is on screen: the search result while a search is on.
    public var visibleItems: [CometChatSDK.Group] { isSearching ? filtered : list }

    public func item(at index: Int) -> CometChatSDK.Group? {
        visibleItems.indices.contains(index) ? visibleItems[index] : nil
    }

    /// `size()`.
    public var itemCount: Int { list.count }

    /// The group goes first, replacing its row if it is listed.
    public func moveItemToTop(_ group: CometChatSDK.Group) {
        guard !isSeeded else { return }
        setList([group] + list.filter { $0.guid != group.guid })
        publish()
    }

    /// The SDK object behind a row, so a tap handler can be given a real `Group`.
    public func sdkGroup(for id: String) -> CometChatSDK.Group? {
        visibleItems.first { $0.guid == id } ?? list.first { $0.guid == id }
    }

    // MARK: - SDK events (V5EV:13–72)

    /// `internal` so tests can drive the event pipeline directly.
    func apply(_ event: SDKEvent) {
        guard !isSeeded else { return }
        switch event {
        case .groupAction(_, let box, let kind, let affectsMe, _):
            let group = box.value
            let isPrivate = group.groupType == .private
            switch kind {
            case .joined, .added:
                // A private group appears when it is the viewer who got in; any other group
                // is only refreshed in place.
                if isPrivate {
                    if affectsMe { insertItem(group, at: 0) }
                } else {
                    update(group)
                }
            case .left:
                if isPrivate {
                    if affectsMe { removeItem(group) }
                } else {
                    update(group)
                }
            case .unbanned:
                if affectsMe { addItem(group) } else { update(group) }
            case .kicked, .banned, .scopeChanged:
                // A group the viewer is banned from keeps its row (Android's rule).
                update(group)
            }

        // V5 `connected()`: back to the top, and page one again.
        case .reconnected:
            scrollToTopToken += 1
            launchRefresh()

        case .connection(let notice):
            connectionNotice = notice

        case .groupChanged:
            // The message header's twin of `groupAction`, sent for the same callback; acting
            // on both would apply every event twice.
            break

        case .messageReceived, .messageEdited, .messageDeleted, .messageModerated, .pinSave,
             .receipt, .reaction, .callActivity, .conversationPinned, .conversationUnpinned,
             .conversationUpdated, .typing, .presence:
            // Never registered for; listed so the switch stays exhaustive and a new event case
            // is a compile error here rather than a silent drop.
            break
        }
    }

    // MARK: - Kit bus (V5EV:79–117)

    /// `internal` for tests.
    func handle(_ event: CometChatGroupEvent) {
        guard !isSeeded else { return }
        switch event {
        case .groupCreated(let group):
            onGroupCreated?(group)
            insertItem(group, at: 0)

        case .groupDeleted(let group):
            removeItem(group)

        case .groupLeft(_, _, let group):
            // v5's two callbacks for leaving, as one: a private group goes, any other stays
            // and reads as not joined.
            if group.groupType == .private {
                removeItem(group)
            } else {
                group.hasJoined = false
                update(group)
            }

        case .memberJoined(_, let group),
             .memberKicked(_, _, _, let group),
             .memberBanned(_, _, _, let group),
             .ownershipChanged(let group, _):
            update(group)

        case .membersAdded, .memberUnbanned, .memberScopeChanged:
            // v5's list has no handler for these.
            break
        }
    }

    @discardableResult
    private func update(_ group: CometChatSDK.Group) -> Bool {
        if isSearching {
            guard let index = filtered.firstIndex(where: { $0.guid == group.guid }) else { return false }
            filtered[index] = group
            onLoad?(list)
        } else {
            guard let index = list.firstIndex(where: { $0.guid == group.guid }) else { return false }
            var next = list
            next[index] = group
            setList(next)
        }
        publish()
        return true
    }

    // MARK: - Publishing

    private func setList(_ next: [CometChatSDK.Group]) {
        list = next
        if !next.isEmpty {
            isConfirmedEmpty = false
            if !failureReplacesRows { failure = nil }
        }
        onLoad?(next)
    }

    private func publish() {
        let visible = visibleItems
        let next: GroupsState
        if let failure, list.isEmpty || failureReplacesRows {
            next = .error(failure)
        } else if isLoadingFirst, visible.isEmpty {
            next = .loading
        } else if visible.isEmpty, isSearching || isConfirmedEmpty {
            next = .empty
        } else if visible.isEmpty {
            // The last row was removed: the list stays up, blank.
            next = .populated([], hasMore: false)
        } else {
            let rows = visible.map(ConversationMapper.map)
            if isSearching {
                next = .populated(rows, hasMore: false)
            } else {
                // A refresh keeps the rows up without the footer spinner; a next page shows it.
                next = isFetching && !isRefreshing ? .paginating(rows)
                                                   : .populated(rows, hasMore: !isFetchedAll)
            }
        }
        let becameEmpty = next == .empty && state != .empty
        if next != state { state = next }
        if becameEmpty { onEmpty?() }
    }

    /// `groups` without a guid twice, and without any in `listed`. The first one wins.
    private func unique(_ groups: [CometChatSDK.Group], excluding listed: Set<String>) -> [CometChatSDK.Group] {
        var seen = listed
        return groups.filter { seen.insert($0.guid).inserted }
    }

    // MARK: - Idle

    @discardableResult
    private func track(_ task: Task<Void, Never>) -> Task<Void, Never> {
        inFlight.append(task)
        return task
    }

    /// Waits for the work the store launched — for tests.
    func waitForIdle() async {
        while !inFlight.isEmpty {
            let pending = inFlight
            inFlight.removeAll()
            for task in pending { await task.value }
        }
    }
}

/// Where a join started from a tap stands.
public enum GroupsJoinStatus: Equatable, Sendable {
    case idle
    /// The request is running: the "Joining Group" alert is up.
    case joining
}

// MARK: - SDK bridges
//
// `nonisolated`, each resuming exactly once with a boxed result: an SDK callback must never
// resume a continuation on the main actor directly (see ConversationsStore's bridges).

extension GroupsStore {

    nonisolated static func fetchNext(
        _ request: SDKBox<GroupsRequest>
    ) async -> Result<SDKBox<[CometChatSDK.Group]>, CometChatError> {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            request.value.fetchNext { groups in
                resumed.once { continuation.resume(returning: .success(SDKBox(groups))) }
            } onError: { exception in
                resumed.once { continuation.resume(returning: .failure(CometChatError(exception))) }
            }
        }
    }

    nonisolated static func join(
        guid: String, type: SDKBox<CometChat.groupType>, password: String?
    ) async -> Result<SDKBox<CometChatSDK.Group>, CometChatError> {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.joinGroup(GUID: guid, groupType: type.value, password: password) { group in
                resumed.once { continuation.resume(returning: .success(SDKBox(group))) }
            } onError: { exception in
                resumed.once { continuation.resume(returning: .failure(CometChatError(exception))) }
            }
        }
    }
}
