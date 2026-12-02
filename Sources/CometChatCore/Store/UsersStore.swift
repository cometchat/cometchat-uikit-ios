import Foundation
import Observation
import CometChatSDK

/// The users list's state — Android's `CometChatUsersViewModel`, rule for rule.
///
/// Cites are to `chatuikit-core/…/viewmodel/CometChatUsersViewModel.kt` (`VM`) and the Kotlin
/// View toolkit's `presentation/users/ui/CometChatUsers.kt` (`K`) at Android `fd4ae7b16`.
/// Android's defects are kept on purpose and pinned by tests named `"US<n> · …"`
/// (`plans/ios-uikit-v6-users-parity/android-bugs.md`).
///
/// ## Two streams
///
/// Android keeps the rows (`users`) and the screen (`uiState`) apart, and its toolkits draw the
/// list from one and choose the screen from the other. This store keeps both and publishes
/// `state` from the pair — so `.populated` can hold no rows (the list-operation API empties the
/// rows without touching the screen, US13), and `.empty` can stand over rows added by hand.
///
/// ## The view's part
///
/// Android's view model does not fetch on its own: the view fetches each time it enters the
/// window and clears the selection when it leaves (K:1096–1107). Both toolkits call
/// ``attachView()`` and ``detachView()`` for those two moments.
@MainActor
@Observable
/// **Not `final`** — v5's view model is `open`, as `GroupsStore` keeps it.
public class UsersStore {

    // MARK: - Published state

    public internal(set) var state: UsersState = .loading
    public private(set) var connectionNotice: ConnectionNotice?
    /// Android's `scrollToTopEvent` (VM:67–68): bumped when an online user moves to the top and
    /// after a refresh. The Kotlin View toolkit does not act on it, so neither toolkit does; a
    /// host can.
    public private(set) var scrollToTopToken = 0
    /// A search keyword is applied.
    public private(set) var isSearching = false
    /// Android's `selectedUsers` (VM:63–64), in the order they were picked. On a seeded store,
    /// the seeded ids.
    public private(set) var selectedIDs: [String] = []

    // MARK: - Callbacks — each on a transition into its state, as the Kotlin View delivers them

    /// The rows, when the screen becomes `Content` (K:528–540) — not for every page.
    public var onLoad: (([CometChatSDK.User]) -> Void)?
    /// When the screen becomes `Empty` (K:542–559).
    public var onEmpty: (() -> Void)?
    /// When the screen becomes `Error` (K:561–578). A later page that fails never gets here (US15).
    public var onError: ((CometChatError) -> Void)?
    /// Every change of the selection, and its current value each time the view enters the
    /// window (K:490–497).
    public var onSelectionChange: (([CometChatSDK.User]) -> Void)?

    // MARK: - Android's two streams

    /// `UsersUIState` (`state/UsersUIState.kt`).
    enum Screen: Equatable {
        case loading, empty, content
        case error(CometChatError)
    }

    private var screen: Screen = .loading
    /// `_users`.
    private var list: [CometChatSDK.User] = []
    /// The SDK objects behind the selection, by uid.
    private var selectedByID: [String: CometChatSDK.User] = [:]

    // MARK: - Fetch state (VM:51–81)

    private var usersRequest: UsersRequest?
    private var usersRequestBuilder: UsersRequest.UsersRequestBuilder?
    private var searchRequestBuilder: UsersRequest.UsersRequestBuilder?
    private var isFetching = false
    private var hasMoreData = true
    private var searchTask: Task<Void, Never>?
    /// The page a `fetchUsers` is waiting for — `.paginating` while it is.
    private var isFetchingPage = false
    private static let limit = 30

    // MARK: - Internals

    private let listenerID: String
    private let enableListeners: Bool
    private var isSeeded = false
    private var hasStarted = false
    private var proxy: SDKEventProxy?
    private var userListener: UsersUserListener?
    private let events: CometChatEvents
    private let busSubscriptions = TaskBag()
    /// The work the store launched, for `waitForIdle()`.
    private var inFlight: [Task<Void, Never>] = []

    // MARK: - Seams (replaced by tests)

    var fetchPage: (SDKBox<UsersRequest>) async -> Result<SDKBox<[CometChatSDK.User]>, CometChatError> = {
        await UsersStore.fetchNext($0)
    }
    /// The search field's wait (VM:226).
    var searchDelay: (Duration) async throws -> Void = { try await Task.sleep(for: $0) }

    // MARK: - Init

    /// - Parameters:
    ///   - listenerID: must be unique per live store. Defaults to a fresh UUID.
    ///   - usersRequestBuilder: the request every page comes from. Kept as the instance, as
    ///     Android keeps it: a search writes its keyword into it (US3).
    ///   - searchRequestBuilder: the request a search comes from; the list's when `nil`.
    ///   - enableListeners: `false` registers no SDK listener and no Kit-bus subscription.
    ///   - events: the Kit event bus the store listens to.
    public init(listenerID: String = "cometchat.uikit.users.\(UUID().uuidString)",
                usersRequestBuilder: UsersRequest.UsersRequestBuilder? = nil,
                searchRequestBuilder: UsersRequest.UsersRequestBuilder? = nil,
                enableListeners: Bool = true,
                events: CometChatEvents = .shared) {
        self.listenerID = listenerID
        self.enableListeners = enableListeners
        self.events = events
        if let usersRequestBuilder { setUsersRequestBuilder(usersRequestBuilder) }
        self.searchRequestBuilder = searchRequestBuilder
    }

    /// A store pinned to a fixed state, with no session and no network. Every method that would
    /// fetch, listen, change the rows or change the selection is a no-op on it.
    public convenience init(seeded state: UsersState, selectedIDs: [String] = []) {
        self.init(enableListeners: false, events: CometChatEvents())
        self.state = state
        self.selectedIDs = selectedIDs
        self.isSeeded = true
    }

    deinit {
        guard enableListeners else { return }
        CometChat.removeUserListener("\(listenerID).user")
        CometChat.removeConnectionListener("\(listenerID).connection")
        CometChatLog.emit(.debug, .listeners, "removed 2 SDK listeners", [.listenerID(listenerID)])
    }

    // MARK: - Lifecycle

    /// The listeners (VM:83–97). Fetches nothing: the first page is the view's to ask for, once
    /// the builders are in (VM:94–96). Idempotent.
    public func start() {
        guard !isSeeded, !hasStarted else { return }
        hasStarted = true
        guard enableListeners else { return }
        addListeners()
    }

    /// The view entered the window (K:1096–1100): the current screen and selection are delivered
    /// again, as a collector that starts over receives them, and the next page is asked for —
    /// on the first entry page one, and on every later one **the page after** (US23).
    public func attachView() {
        guard !isSeeded else { return }
        start()
        deliver(screen)
        onSelectionChange?(selectedUsers)
        fetchUsers()
    }

    /// The view left the window (K:1102–1104): the selection is cleared (US22).
    public func detachView() {
        guard !isSeeded else { return }
        clearSelection()
    }

    private func addListeners() {
        let listener = UsersUserListener()
        listener.onPresence = { [weak self] box, isOnline in
            Task { @MainActor in self?.presence(box.value, isOnline: isOnline) }
        }
        userListener = listener
        let proxy = SDKEventProxy(currentUserUID: CometChat.getLoggedInUser()?.uid)
        proxy.onEvent = { [weak self] event in
            Task { @MainActor in self?.apply(event) }
        }
        self.proxy = proxy

        // ONE ID PER LISTENER TYPE (see ConversationsStore.start for the story). The user
        // listener is the store's own: Android replaces the row with the event's `User`
        // (VM:441–451), which the shared proxy does not carry.
        CometChat.addUserListener("\(listenerID).user", listener)
        CometChat.addConnectionListener("\(listenerID).connection", proxy)
        CometChatLog.emit(.info, .listeners, "registered 2 SDK listeners",
                          [.listenerID(listenerID), .count(2)])
        subscribeToKitEvents()
    }

    func subscribeToKitEvents() {
        let userEvents = events.userEvents
        busSubscriptions.add(Task { [weak self] in
            for await event in userEvents { self?.handle(event) }
        })
    }

    // MARK: - Request builders (VM:311–323)

    /// Keeps the builder and builds the paging request from it — nothing is cleared or fetched
    /// (US24): a builder set after the first page applies from the next page on.
    public func setUsersRequestBuilder(_ builder: UsersRequest.UsersRequestBuilder) {
        guard !isSeeded else { return }
        usersRequestBuilder = builder
        usersRequest = builder.build()
    }

    /// The builder a search uses instead of the list's; `nil` returns to the list's.
    public func setSearchRequestBuilder(_ builder: UsersRequest.UsersRequestBuilder?) {
        guard !isSeeded else { return }
        searchRequestBuilder = builder
    }

    private func listBuilder() -> UsersRequest.UsersRequestBuilder {
        usersRequestBuilder ?? UsersRequest.UsersRequestBuilder(limit: Self.limit)
    }

    // MARK: - Fetching (VM:105–151)

    /// The next page. Nothing happens while one is in flight, or once a page came back empty —
    /// the only way the end is known (US16). A failure with rows loaded changes nothing and is
    /// reported to no one (US15).
    public func fetchUsers() {
        guard !isSeeded, !isFetching, hasMoreData else { return }
        // Set before the task, as Android sets it before launching (VM:110).
        isFetching = true
        isFetchingPage = true
        if list.isEmpty { setScreen(.loading) }
        if usersRequest == nil { usersRequest = listBuilder().build() }
        guard let request = usersRequest else { isFetching = false; isFetchingPage = false; return }
        publish()

        let fetchPage = self.fetchPage
        track(Task { [weak self] in
            let result = await fetchPage(SDKBox(request))
            guard let self else { return }
            switch result {
            case .success(let page):
                if !page.value.isEmpty {
                    self.addList(page.value)
                    self.setScreen(.content)
                } else {
                    self.hasMoreData = false
                    if self.list.isEmpty { self.setScreen(.empty) }
                }
            case .failure(let error):
                if self.list.isEmpty { self.setScreen(.error(error)) }
            }
            self.isFetching = false
            self.isFetchingPage = false
            self.publish()
        })
    }

    /// The error state's Retry: the next page, not a refresh (K:388–390).
    public func retry() { fetchUsers() }

    // MARK: - Refresh (VM:157–194)

    /// Page one again: on reconnect (US18), pull to refresh, and `refreshUsers()`. The rows are
    /// cleared **before** the request, with no shimmer when rows were showing (US17).
    /// - Returns: the request's task, for a caller that waits for it (a refresh control).
    @discardableResult
    public func refreshList() -> Task<Void, Never>? {
        guard !isSeeded else { return nil }
        hasMoreData = true
        isFetching = false
        isFetchingPage = false
        if list.isEmpty { setScreen(.loading) }
        let request = listBuilder().build()
        usersRequest = request
        clearItems()

        let fetchPage = self.fetchPage
        return track(Task { [weak self] in
            let result = await fetchPage(SDKBox(request))
            guard let self else { return }
            switch result {
            case .success(let page):
                self.addList(page.value)
                self.setScreen(page.value.isEmpty ? .empty : .content)
                self.scrollToTopToken += 1
            case .failure(let error):
                if self.list.isEmpty { self.setScreen(.error(error)) }
            }
            self.publish()
        })
    }

    // MARK: - Search (VM:206–263)

    /// A search for `keyword`, 300 ms after the last call; an empty or `nil` keyword returns to
    /// the list at once, from page one. The keyword is written into the list's own builder when
    /// there is no search builder, and stays there (US3); a search takes no part in the paging
    /// guard (US6); a failed search keeps the rows it replaces.
    public func search(_ keyword: String?) {
        guard !isSeeded else { return }
        searchTask?.cancel()
        hasMoreData = true

        guard let keyword, !keyword.isEmpty else {
            isSearching = false
            searchTask = nil
            list = []
            usersRequest = listBuilder().build()
            isFetching = false
            isFetchingPage = false
            fetchUsers()
            publish()
            return
        }
        isSearching = true
        let delay = searchDelay
        let fetchPage = self.fetchPage
        searchTask = track(Task { [weak self] in
            do { try await delay(.milliseconds(300)) } catch { return }
            guard !Task.isCancelled, let self else { return }
            if self.list.isEmpty, self.screen != .empty { self.setScreen(.loading); self.publish() }
            let builder = self.searchRequestBuilder ?? self.listBuilder()
            let request = builder.set(searchKeyword: keyword).build()
            let result = await fetchPage(SDKBox(request))
            // A newer keystroke cancelled this search: its answer is dropped. (On Android the
            // cancellation reaches the result as a failure, and with no rows it crashes — US7.)
            guard !Task.isCancelled else { return }
            switch result {
            case .success(let page):
                self.list = page.value
                self.setScreen(page.value.isEmpty ? .empty : .content)
                self.usersRequest = builder.set(searchKeyword: keyword).build()
            case .failure(let error):
                if self.list.isEmpty { self.setScreen(.error(error)) }
            }
            self.publish()
        })
    }

    // MARK: - Rows (VM:331–402)

    /// `addList`: a listed uid is replaced in place, a new one appended.
    private func addList(_ users: [CometChatSDK.User]) {
        var next = list
        for user in users {
            if let index = next.firstIndex(where: { $0.uid == user.uid }) {
                next[index] = user
            } else {
                next.append(user)
            }
        }
        list = next
    }

    /// The row with this uid goes first, replaced by `user`; a user not listed is not added.
    public func moveUserToTop(_ user: CometChatSDK.User) {
        guard !isSeeded, let index = list.firstIndex(where: { $0.uid == user.uid }) else { return }
        var next = list
        next.remove(at: index)
        next.insert(user, at: 0)
        list = next
        scrollToTopToken += 1
        publish()
    }

    /// The row with this uid is replaced, where it is.
    public func updateUser(_ user: CometChatSDK.User) {
        guard !isSeeded, let index = list.firstIndex(where: { $0.uid == user.uid }) else { return }
        list[index] = user
        publish()
    }

    /// The row goes; with none left the screen is empty.
    public func removeUser(_ user: CometChatSDK.User) {
        guard !isSeeded, let index = list.firstIndex(where: { $0.uid == user.uid }) else { return }
        list.remove(at: index)
        if list.isEmpty { setScreen(.empty) }
        publish()
    }

    /// A user not listed goes first.
    public func addUserToTop(_ user: CometChatSDK.User) {
        guard !isSeeded, !list.contains(where: { $0.uid == user.uid }) else { return }
        list.insert(user, at: 0)
        scrollToTopToken += 1
        publish()
    }

    // MARK: - List operations (Android's `ListOperations`) — the screen is left as it is (US13)

    /// Appended — or, when the uid is listed, replaced: a list keyed by uid cannot hold a user
    /// twice (US12 is not copied).
    public func addItem(_ user: CometChatSDK.User) { addItems([user]) }

    public func addItems(_ users: [CometChatSDK.User]) {
        guard !isSeeded else { return }
        addList(users)
        publish()
    }

    /// `false` when the uid is not listed.
    @discardableResult
    public func removeItem(_ user: CometChatSDK.User) -> Bool {
        guard !isSeeded, let index = list.firstIndex(where: { $0.uid == user.uid }) else { return false }
        list.remove(at: index)
        publish()
        return true
    }

    @discardableResult
    public func removeItem(at index: Int) -> CometChatSDK.User? {
        guard !isSeeded, list.indices.contains(index) else { return nil }
        let removed = list.remove(at: index)
        publish()
        return removed
    }

    /// Replaces the first row `matching` accepts; `false` when none does.
    @discardableResult
    public func updateItem(_ user: CometChatSDK.User,
                           matching: (CometChatSDK.User) -> Bool) -> Bool {
        guard !isSeeded, let index = list.firstIndex(where: matching) else { return false }
        list[index] = user
        publish()
        return true
    }

    public func clearItems() {
        guard !isSeeded else { return }
        list = []
        publish()
    }

    /// The rows, in order.
    public var items: [CometChatSDK.User] { list }

    public func item(at index: Int) -> CometChatSDK.User? {
        list.indices.contains(index) ? list[index] : nil
    }

    public var itemCount: Int { list.count }

    /// The user goes first, replacing its row, or added there when not listed.
    public func moveItemToTop(_ user: CometChatSDK.User) {
        guard !isSeeded else { return }
        list = [user] + list.filter { $0.uid != user.uid }
        publish()
    }

    /// Several changes, published once.
    public func batch(_ changes: (inout [CometChatSDK.User]) -> Void) {
        guard !isSeeded else { return }
        var next = list
        changes(&next)
        var seen = Set<String>()
        list = next.filter { seen.insert($0.uid ?? "").inserted }
        publish()
    }

    /// The SDK object behind a row or a selection, so callbacks can be handed a real `User`.
    public func sdkUser(for id: String) -> CometChatSDK.User? {
        list.first { $0.uid == id } ?? selectedByID[id]
    }

    // MARK: - Selection (VM:268–304)

    /// The selected users, in the order they were picked.
    public var selectedUsers: [CometChatSDK.User] { selectedIDs.compactMap { selectedByID[$0] } }

    /// A tap in a selection mode: single replaces the selection and **never deselects** (US19);
    /// multiple toggles; none does nothing. There is no limit.
    public func select(_ user: CometChatSDK.User, mode: SelectionMode) {
        guard !isSeeded, let uid = user.uid else { return }
        selectedByID[uid] = user
        setSelection(UsersSelectionRule.tapped(selectedIDs, id: uid, mode: mode))
    }

    /// Replaces the selection with these ids, in this order — the pure list's report of a tap.
    public func setSelection(_ ids: [String]) {
        guard !isSeeded, ids != selectedIDs else { return }
        for id in ids where selectedByID[id] == nil {
            if let user = list.first(where: { $0.uid == id }) { selectedByID[id] = user }
        }
        selectedIDs = ids.filter { selectedByID[$0] != nil }
        selectedByID = selectedByID.filter { selectedIDs.contains($0.key) }
        onSelectionChange?(selectedUsers)
    }

    public func clearSelection() { setSelection([]) }

    public func isSelected(_ user: CometChatSDK.User) -> Bool {
        selectedIDs.contains(user.uid ?? "")
    }

    // MARK: - Events

    /// The store's own user listener (VM:440–452): presence for a blocked relationship either
    /// way is ignored; coming online moves the row to the top (US9); going offline updates it
    /// in place. A user not listed is never added.
    ///
    /// The callback, not the user, says which: on SDK 4.1.9 the `User` handed to `onUserOnline`
    /// does not carry `.online`, so the status is set from the callback — as v5 does
    /// (`UsersViewModel+UsersEventListener.swift:13–21`). Without it a user who came online moved
    /// to the top with no dot (found by `UsersRealtimeE2ETests`).
    func presence(_ user: CometChatSDK.User, isOnline: Bool) {
        guard !isSeeded, !(user.blockedByMe || user.hasBlockedMe) else { return }
        user.status = isOnline ? .online : .offline
        if isOnline { moveUserToTop(user) } else { updateUser(user) }
    }

    /// `internal` so tests can drive the event pipeline directly.
    func apply(_ event: SDKEvent) {
        guard !isSeeded else { return }
        switch event {
        case .reconnected:
            // Every connect refreshes (VM:455–458; US18).
            refreshList()
        case .connection(let notice):
            connectionNotice = notice
        case .presence:
            // The store's own listener carries presence with the SDK `User`.
            break
        case .messageReceived, .messageEdited, .messageDeleted, .messageModerated, .pinSave,
             .receipt, .reaction, .groupAction, .callActivity, .conversationPinned,
             .conversationUnpinned, .conversationUpdated, .typing, .groupChanged:
            // Never registered for; listed so a new case is a compile error here.
            break
        }
    }

    /// The Kit bus (VM:485–498): a block or unblock replaces the row in place.
    func handle(_ event: CometChatUserEvent) {
        guard !isSeeded else { return }
        switch event {
        case .userBlocked(let user), .userUnblocked(let user):
            updateUser(user)
        }
    }

    // MARK: - Publishing

    private func setScreen(_ next: Screen) {
        guard next != screen || next.isError else { return }
        screen = next
        deliver(next)
    }

    /// The callback for a screen, as the Kotlin View's `handleUIState` makes it.
    private func deliver(_ screen: Screen) {
        switch screen {
        case .content:          onLoad?(list)
        case .empty:            onEmpty?()
        case .error(let error): onError?(error)
        case .loading:          break
        }
    }

    private func publish() {
        let next: UsersState
        switch screen {
        case .loading:          next = .loading
        case .empty:            next = .empty
        case .error(let error): next = .error(UsersError(error.message))
        case .content:
            let sections = UserSectioner.sections(list.map(UserMapper.map))
            next = isFetchingPage && !list.isEmpty ? .paginating(sections)
                                                    : .populated(sections, hasMore: hasMoreData)
        }
        if next != state { state = next }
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

private extension UsersStore.Screen {
    /// Every failure is a new `Error` value on Android, so it is delivered even after another.
    var isError: Bool { if case .error = self { true } else { false } }
}

// MARK: - The selection rule

/// What a tap does to the users list's selection (VM:268–286) — one rule for the store and the
/// pure list, so the two toolkits cannot disagree.
public enum UsersSelectionRule {
    /// `single` → just this user, and a second tap keeps it (US19); `multiple` → toggled, order
    /// kept, a new one last; `disabled` → unchanged.
    public static func tapped(_ current: [String], id: String, mode: SelectionMode) -> [String] {
        switch mode {
        case .single:   return [id]
        case .multiple: return current.contains(id) ? current.filter { $0 != id } : current + [id]
        case .disabled: return current
        }
    }
}

// MARK: - The user listener

/// Presence with the SDK `User`, as Android's listener receives it. The SDK calls back on its
/// own queue; the store hops to the main actor.
final class UsersUserListener: NSObject, CometChatUserDelegate, @unchecked Sendable {
    var onPresence: ((SDKBox<CometChatSDK.User>, Bool) -> Void)?

    func onUserOnline(user: CometChatSDK.User) { onPresence?(SDKBox(user), true) }
    func onUserOffline(user: CometChatSDK.User) { onPresence?(SDKBox(user), false) }
}

// MARK: - SDK bridge
//
// `nonisolated`, resuming exactly once with a boxed result: an SDK callback must never resume a
// continuation on the main actor directly (see ConversationsStore's bridges). The request is held
// by its own callbacks — one released before it answers never answers (traps.md).

extension UsersStore {
    nonisolated static func fetchNext(
        _ request: SDKBox<UsersRequest>
    ) async -> Result<SDKBox<[CometChatSDK.User]>, CometChatError> {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            let held = request.value
            held.fetchNext { users in
                _ = held
                resumed.once { continuation.resume(returning: .success(SDKBox(users))) }
            } onError: { exception in
                _ = held
                resumed.once { continuation.resume(returning: .failure(CometChatError(exception))) }
            }
        }
    }
}
