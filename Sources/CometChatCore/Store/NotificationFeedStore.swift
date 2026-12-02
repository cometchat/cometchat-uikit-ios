import Foundation
import Observation
import CometChatSDK

/// The notification feed's state — Android's `CometChatNotificationFeedViewModel`
/// (`chatuikit-core/…/viewmodel/CometChatNotificationFeedViewModel.kt`, "VM" below), shared by both
/// toolkits so they cannot disagree about what the feed shows (notificationfeed/plan.md §3).
///
/// One page at a time from a `NotificationFeedRequest` cursor; filter chips from the server's
/// categories; every fetched or received item reported **delivered** once; an item on screen for
/// one second reported **read**; new items over the SDK's feed listener; the total unread count
/// polled every 30 seconds.
///
/// ```swift
/// let store = NotificationFeedStore()
/// store.start()     // listener, categories, first page, polling — VM `init`
/// ```
@MainActor
@Observable
public final class NotificationFeedStore {

    // MARK: - Published state (VM `:63-117`)

    /// The screen — `.loading` until the first load settles. VM `uiState`.
    public private(set) var uiState: NotificationFeedUIState = .loading
    /// The rows, ungrouped, in arrival order. VM `feedItems`.
    public private(set) var feedItems: [ChatNotificationFeedItem] = []
    /// The server's categories; empty when they failed (VM `:166-170`). VM `categories`.
    public private(set) var categories: [ChatNotificationCategory] = []
    /// The active chip's category — `nil` is "All". VM `activeCategory`.
    public private(set) var activeCategory: String?
    /// "All" plus one per category. VM `filterChips`.
    public private(set) var filterChips: [NotificationFeedFilterChip] = NotificationFeedMapper.filterChips(
        categories: [], activeCategory: nil, unreadCounts: [:], totalUnreadCount: 0)
    /// The polled total — "All"'s badge. VM `totalUnreadCount`.
    public private(set) var totalUnreadCount = 0
    /// Per category, moved only by realtime arrivals and local reads (NF-B2). VM `categoryUnreadCounts`.
    public private(set) var categoryUnreadCounts: [String: Int] = [:]
    /// VM `hasMorePages`.
    public private(set) var hasMorePages = true
    /// A next page is in flight — the footer spinner. VM `isLoadingMore`.
    public private(set) var isLoadingMore = false
    /// A pull-to-refresh is in flight. VM `isRefreshing`.
    public private(set) var isRefreshing = false
    /// The last next page failed — the footer's retry. VM `isPaginationError`.
    public private(set) var isPaginationError = false
    /// Bumped for every item shown from the listener — Android's `newItemEvent`. Neither Android
    /// toolkit scrolls on it, so neither does the Kit (NF-B11); a host may.
    public private(set) var newItemRevision = 0

    /// The feed's page size when the host gives no builder (VM `:121`).
    nonisolated public static let defaultLimit = 20
    /// The categories request's limit (VM `:155`).
    nonisolated public static let defaultCategoriesLimit = 50
    /// VM `pollingIntervalMs`.
    nonisolated public static let defaultPollingInterval: Duration = .seconds(30)
    /// How long an item must stay on screen to count as read (VM `:354`).
    nonisolated public static let readDwell: Duration = .seconds(1)

    // MARK: - Internals

    /// The SDK objects behind the rows — callbacks speak SDK types, and read / delivered take them.
    @ObservationIgnored private var rawByID: [String: NotificationFeedItem] = [:]
    @ObservationIgnored let sdk: NotificationFeedSDK
    @ObservationIgnored private let enableListeners: Bool
    @ObservationIgnored private let pollingInterval: Duration
    @ObservationIgnored private let listenerID: String
    @ObservationIgnored private var proxy: NotificationFeedEventProxy?
    @ObservationIgnored private var pager: NotificationFeedSDK.FeedPage?
    @ObservationIgnored private var isFetching = false
    @ObservationIgnored private var started = false
    @ObservationIgnored private(set) var isSeeded = false
    /// VM `visibleItems` — the moment each unread item came on screen.
    @ObservationIgnored private var visibleItems: [String: Date] = [:]
    /// The running read dwell of each visible item, so a dwell belongs to one stay on screen:
    /// hiding the item cancels it, and showing it again starts a new one.
    @ObservationIgnored private var dwellTasks: [String: Task<Void, Never>] = [:]
    /// VM `deliveredItemIds` / `readItemIds`.
    @ObservationIgnored private var deliveredItemIDs: Set<String> = []
    @ObservationIgnored private var readItemIDs: Set<String> = []
    @ObservationIgnored private let pollingTasks = TaskBag()
    @ObservationIgnored private let workTasks = TaskBag()
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var pageTask: Task<Void, Never>?
    @ObservationIgnored private var categoriesTask: Task<Void, Never>?
    @ObservationIgnored private var sideTasks: [Task<Void, Never>] = []
    @ObservationIgnored private var pollingTask: Task<Void, Never>?

    // MARK: - Init

    /// - Parameters:
    ///   - feedRequestBuilder: the feed's request for "All" — VM `feedRequestBuilder`; `nil` is
    ///     Android's limit of 20. A chip's request is Android's default with `set(category:)` (the
    ///     iOS builder cannot be read back — see ``NotificationFeedSDK``).
    ///   - categoriesRequestBuilder: VM `categoriesRequestBuilder`; `nil` is a limit of 50.
    ///   - enableListeners: whether ``start()`` registers, fetches and polls — VM `enableListeners`;
    ///     `false` for tests and previews.
    ///   - pollingInterval: VM `pollingIntervalMs`.
    ///   - listenerID: unique per live store; the listener is `"<id>.notificationFeed"`.
    public convenience init(
        feedRequestBuilder: NotificationFeedRequest.NotificationFeedRequestBuilder? = nil,
        categoriesRequestBuilder: NotificationCategoriesRequest.NotificationCategoriesRequestBuilder? = nil,
        enableListeners: Bool = true,
        pollingInterval: Duration = NotificationFeedStore.defaultPollingInterval,
        listenerID: String = "cometchat.uikit.notificationfeed.\(UUID().uuidString)"
    ) {
        self.init(sdk: .live(feedRequestBuilder: feedRequestBuilder,
                             categoriesRequestBuilder: categoriesRequestBuilder),
                  enableListeners: enableListeners, pollingInterval: pollingInterval, listenerID: listenerID)
    }

    /// The test seam: any SDK.
    init(sdk: NotificationFeedSDK, enableListeners: Bool = true,
         pollingInterval: Duration = NotificationFeedStore.defaultPollingInterval,
         listenerID: String = "cometchat.uikit.notificationfeed.\(UUID().uuidString)") {
        self.sdk = sdk
        self.enableListeners = enableListeners
        self.pollingInterval = pollingInterval
        self.listenerID = listenerID
    }

    /// A store pinned to a state, with no session and no network — the storybook's, the parity
    /// harness's and the toolkits' tests'. **Inert**: nothing fetches, reports, polls or listens,
    /// and ``sdkItem(for:)`` answers `nil`. Chip taps still move ``activeCategory`` so a seeded
    /// screen shows the chip it was given.
    public convenience init(seeded state: NotificationFeedUIState,
                            categories: [ChatNotificationCategory] = [],
                            activeCategory: String? = nil,
                            totalUnreadCount: Int = 0,
                            categoryUnreadCounts: [String: Int] = [:],
                            hasMorePages: Bool = true,
                            isLoadingMore: Bool = false,
                            isPaginationError: Bool = false) {
        self.init(sdk: .inert, enableListeners: false)
        isSeeded = true
        uiState = state
        feedItems = state.items
        self.categories = categories
        self.activeCategory = activeCategory
        self.totalUnreadCount = totalUnreadCount
        self.categoryUnreadCounts = categoryUnreadCounts
        self.hasMorePages = hasMorePages
        self.isLoadingMore = isLoadingMore
        self.isPaginationError = isPaginationError
        updateFilterChips()
    }

    deinit {
        // NF-A6: the listener and the polling go with the store.
        if enableListeners { sdk.removeListener("\(listenerID).notificationFeed") }
        pollingTasks.cancelAll()
        workTasks.cancelAll()
    }

    // MARK: - Lifecycle (VM `init`, `:126-134`)

    /// Registers the feed listener, fetches the categories and the first page and starts polling —
    /// what Android's view model does on creation when `enableListeners` is on. Idempotent; a no-op
    /// when seeded or with listeners off.
    public func start() {
        guard !isSeeded, !started else { return }
        started = true
        guard enableListeners else { return }
        registerListener()
        fetchCategories()
        fetchInitialItems()
        startUnreadCountPolling()
    }

    /// The reverse of ``start()`` — v5's `disconnect()` (V5F `:226-229`): the listener removed and
    /// the polling stopped. A later ``start()`` registers again and refetches.
    public func stop() {
        guard started else { return }
        started = false
        stopUnreadCountPolling()
        visibleItems = [:]
        dwellTasks.values.forEach { $0.cancel() }
        dwellTasks = [:]
        guard enableListeners, proxy != nil else { return }
        sdk.removeListener("\(listenerID).notificationFeed")
        proxy = nil
    }

    private func registerListener() {
        let proxy = NotificationFeedEventProxy()
        proxy.onItem = { [weak self] box in
            Task { @MainActor in self?.onNewFeedItemReceived(box.value) }
        }
        self.proxy = proxy
        sdk.addListener("\(listenerID).notificationFeed", proxy)
        CometChatLog.emit(.info, .listeners, "registered 1 SDK listener", [.listenerID(listenerID), .count(1)])
    }

    // MARK: - Data (VM `:150-292`)

    /// The categories (VM `fetchCategories`): "All" plus the server's; a failure is silent and
    /// leaves "All" alone (VM `:166-170`).
    public func fetchCategories() {
        guard !isSeeded else { return }
        let fetch = sdk.fetchCategories
        categoriesTask = Task { [weak self] in
            let result = try? await fetch()
            guard let self else { return }
            self.categories = (result ?? []).map { NotificationFeedMapper.category($0.value) }
            self.updateFilterChips()
        }
    }

    /// The first page (VM `fetchInitialItems`, `:186-215`): `.loading`, then `.empty` / `.content`
    /// / `.error`. Ignored while a first load is in flight — so a chip switched mid-load keeps the
    /// old load's rows (NF-B13).
    public func fetchInitialItems() {
        guard !isSeeded, !isFetching else { return }
        isFetching = true
        uiState = .loading
        let pager = sdk.makeFeedPager(activeCategory)
        self.pager = pager
        loadTask = Task { [weak self] in
            do {
                let page = try await pager()
                self?.isFetching = false
                self?.replaceItems(page)
            } catch {
                self?.isFetching = false
                self?.uiState = .error(error as? CometChatError ?? .unknown)
            }
        }
    }

    /// The next page (VM `fetchNextPage`, `:221-243`) — the list asks near its end. Appends; an
    /// empty page ends paging; a failure raises the footer's retry and nothing else (NF-B8).
    public func fetchNextPage() {
        guard !isSeeded, !isFetching, hasMorePages, !isLoadingMore, let pager else { return }
        isLoadingMore = true
        isPaginationError = false
        pageTask = Task { [weak self] in
            do {
                let page = try await pager()
                guard let self else { return }
                self.isLoadingMore = false
                if page.isEmpty {
                    self.hasMorePages = false
                } else {
                    self.append(page)
                }
            } catch {
                self?.isLoadingMore = false
                self?.isPaginationError = true
            }
        }
    }

    /// Pull-to-refresh (VM `refresh`, `:248-275`): a fresh cursor, the first page again; returns
    /// when it settles, so a refresh control can end with it. The categories are not refetched
    /// (NF-B5); a failure shows the full-screen error over the rows (NF-B9).
    public func refresh() async {
        guard !isSeeded, !isRefreshing else { return }
        isRefreshing = true
        let pager = sdk.makeFeedPager(activeCategory)
        self.pager = pager
        do {
            let page = try await pager()
            isRefreshing = false
            replaceItems(page)
        } catch {
            isRefreshing = false
            uiState = .error(error as? CometChatError ?? .unknown)
        }
    }

    /// A chip (VM `switchCategory`, `:285-292`): the same one does nothing; otherwise the rows are
    /// cleared and the first page of `category` (`nil` = "All") is fetched.
    public func switchCategory(_ category: String?) {
        guard activeCategory != category else { return }
        activeCategory = category
        updateFilterChips()
        guard !isSeeded else { return }
        feedItems = []
        hasMorePages = true
        pager = nil
        fetchInitialItems()
    }

    // MARK: - Visibility (VM `:353-385`)

    /// An item came on screen: an unread one starts its one-second read dwell.
    public func onItemBecameVisible(_ item: ChatNotificationFeedItem) {
        guard !isSeeded else { return }
        let current = feedItems.first { $0.id == item.id } ?? item
        guard !current.isRead, !readItemIDs.contains(item.id) else { return }
        let id = item.id
        visibleItems[id] = Date()
        dwellTasks[id]?.cancel()
        let sleep = sdk.sleep
        let dwell = Task { [weak self] in
            do { try await sleep(Self.readDwell) } catch { return }
            // Cancelled: the item left the screen (or came back, which starts its own dwell).
            guard !Task.isCancelled, let self, self.visibleItems[id] != nil else { return }
            self.reportRead(id)
            self.visibleItems[id] = nil
            self.dwellTasks[id] = nil
        }
        dwellTasks[id] = dwell
        workTasks.add(dwell)
        sideTasks.append(dwell)
    }

    /// An item left the screen: its dwell, if running, is cancelled and no longer counts.
    public func onItemBecameHidden(_ item: ChatNotificationFeedItem) {
        visibleItems[item.id] = nil
        dwellTasks.removeValue(forKey: item.id)?.cancel()
    }

    // MARK: - Engagement (VM `:301-342`)

    /// Delivered, once per item, for every item whose `deliveredAt` is unset — fire-and-forget.
    private func reportDelivered(_ raws: [NotificationFeedItem]) {
        for raw in raws where raw.deliveredAt == 0 && !deliveredItemIDs.contains(raw.id) {
            deliveredItemIDs.insert(raw.id)
            let mark = sdk.markDelivered
            let box = SDKBox(raw)
            sideTasks.append(Task { await mark(box) })
        }
    }

    private func reportRead(_ id: String) {
        guard let raw = rawByID[id], !readItemIDs.contains(id), !raw.isRead else { return }
        readItemIDs.insert(id)
        let mark = sdk.markRead
        let box = SDKBox(raw)
        sideTasks.append(Task { [weak self] in
            let ok = await mark(box)
            if ok { self?.updateItemReadState(id) } else { self?.readItemIDs.remove(id) }
        })
    }

    /// VM `updateItemReadState` (`:639-668`): `readAt` now, the total and the item's category each
    /// down one, floored at 0.
    private func updateItemReadState(_ id: String) {
        guard let index = feedItems.firstIndex(where: { $0.id == id }), !feedItems[index].isRead else { return }
        let now = Date()
        feedItems[index].readAt = now
        rawByID[id]?.readAt = now.timeIntervalSince1970
        updateUIStateFromItems()
        if totalUnreadCount > 0 { totalUnreadCount -= 1 }
        let category = feedItems[index].category
        if let count = categoryUnreadCounts[category], count > 0 { categoryUnreadCounts[category] = count - 1 }
        updateFilterChips()
    }

    // MARK: - Realtime (VM `:391-415`)

    /// An item from the listener. With a chip active and the item in another category, only the
    /// counts move (NF-B10); otherwise it is prepended, reported delivered, counted and announced
    /// through ``newItemRevision``.
    public func onNewFeedItemReceived(_ raw: NotificationFeedItem) {
        guard !isSeeded else { return }
        if let activeCategory, raw.category != activeCategory {
            updateUnreadCountForNewItem(raw)
            return
        }
        rawByID[raw.id] = raw
        feedItems.insert(NotificationFeedMapper.item(raw), at: 0)
        updateUIStateFromItems()
        reportDelivered([raw])
        updateUnreadCountForNewItem(raw)
        newItemRevision &+= 1
    }

    private func updateUnreadCountForNewItem(_ raw: NotificationFeedItem) {
        guard !raw.isRead else { return }
        totalUnreadCount += 1
        if !raw.category.isEmpty { categoryUnreadCounts[raw.category, default: 0] += 1 }
        updateFilterChips()
    }

    // MARK: - Unread polling (VM `:421-455`)

    /// Polls the total every interval — the first count **after** one interval (NF-B1).
    public func startUnreadCountPolling() {
        stopUnreadCountPolling()
        guard !isSeeded else { return }
        let sleep = sdk.sleep, count = sdk.unreadCount, interval = pollingInterval
        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                do { try await sleep(interval) } catch { return }
                guard let value = await count() else { continue }
                guard let self, !Task.isCancelled else { return }
                self.totalUnreadCount = value
                self.updateFilterChips()
            }
        }
        if let pollingTask { pollingTasks.add(pollingTask) }
    }

    public func stopUnreadCountPolling() {
        pollingTasks.cancelAll()
    }

    // MARK: - v5's list operations (V5P `:65-107`)

    /// Inserts an item (v5 `insert(feedItem:at:)`), once by id.
    public func insert(_ raw: NotificationFeedItem, at index: Int = 0) {
        guard !feedItems.contains(where: { $0.id == raw.id }) else { return }
        rawByID[raw.id] = raw
        feedItems.insert(NotificationFeedMapper.item(raw), at: min(max(index, 0), feedItems.count))
        updateUIStateFromItems()
    }

    /// Removes an item by id (v5 `remove(feedItemId:)`).
    public func remove(id: String) {
        guard feedItems.contains(where: { $0.id == id }) else { return }
        feedItems.removeAll { $0.id == id }
        rawByID[id] = nil
        updateUIStateFromItems()
    }

    /// Empties the list (v5 `clearList()`).
    public func clearList() {
        feedItems = []
        rawByID = [:]
        updateUIStateFromItems()
    }

    /// The SDK item behind a row — `nil` when it has gone, and always on a seeded store.
    public func sdkItem(for id: String) -> NotificationFeedItem? {
        guard feedItems.contains(where: { $0.id == id }) else { return nil }
        return rawByID[id]
    }

    /// Every SDK item on screen, in order (v5 `getFeedItems()`).
    public var sdkFeedItems: [NotificationFeedItem] {
        feedItems.compactMap { rawByID[$0.id] }
    }

    // MARK: - Private

    private func replaceItems(_ page: [SDKBox<NotificationFeedItem>]) {
        let raws = page.map(\.value)
        if raws.isEmpty {
            hasMorePages = false
            feedItems = []
            rawByID = [:]
            uiState = .empty
            return
        }
        rawByID = Dictionary(raws.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        feedItems = raws.map(NotificationFeedMapper.item)
        hasMorePages = true
        updateUIStateFromItems()
        reportDelivered(raws)
    }

    private func append(_ page: [SDKBox<NotificationFeedItem>]) {
        let raws = page.map(\.value)
        for raw in raws where rawByID[raw.id] == nil { rawByID[raw.id] = raw }
        feedItems += raws.map(NotificationFeedMapper.item)
        updateUIStateFromItems()
        reportDelivered(raws)
    }

    /// VM `updateUIStateFromItems` (`:598-606`).
    private func updateUIStateFromItems() {
        uiState = feedItems.isEmpty ? .empty : .content(NotificationFeedMapper.groupByTimestamp(feedItems))
    }

    private func updateFilterChips() {
        filterChips = NotificationFeedMapper.filterChips(categories: categories, activeCategory: activeCategory,
                                                         unreadCounts: categoryUnreadCounts,
                                                         totalUnreadCount: totalUnreadCount)
    }

    // MARK: - Test seams

    func waitForLoad() async { await loadTask?.value }
    func waitForPage() async { await pageTask?.value }
    func waitForCategories() async { await categoriesTask?.value }
    /// Waits for every delivered / read call and read dwell started so far, including the ones
    /// they start.
    func waitForSideEffects() async {
        var waited = 0
        while waited < sideTasks.count {
            await sideTasks[waited].value
            waited += 1
        }
    }
    var pollingTaskForTesting: Task<Void, Never>? { pollingTask }
    var isListening: Bool { proxy != nil }
    var proxyForTesting: NotificationFeedEventProxy? { proxy }
}

extension NotificationFeedSDK {
    /// Answers nothing and never calls the SDK — the seeded store's.
    static let inert = NotificationFeedSDK(
        makeFeedPager: { _ in { [] } }, fetchCategories: { [] }, markDelivered: { _ in },
        markRead: { _ in false }, unreadCount: { nil }, addListener: { _, _ in }, removeListener: { _ in },
        sleep: { try await Task.sleep(for: $0) })
}
