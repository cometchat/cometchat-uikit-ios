import Foundation
import Observation
import CometChatSDK

/// The reaction list's state — Android's `CometChatReactionListViewModel`
/// (`chatuikit-core/…/viewmodel/CometChatReactionListViewModel.kt`, `VM`), method for method,
/// shared by both toolkits. `open`, as the view model is.
///
/// Android's six `StateFlow`s are `@Observable` properties: ``uiState``, ``reactionHeaders``,
/// ``reactedUsers``, ``selectedReaction``, ``activeTabIndex`` and ``baseMessage``.
///
/// ## Android's behaviour, defects included
///
/// Every one is copied and pinned by a test named after `android-bugs.md`:
///
/// - **RL1** ``setSelectedReaction(_:)`` moves the underline and never fetches — the rows change on
///   the next ``fetchReactedUsers(reactionFilter:customBuilder:)``.
/// - **RL2** ``setBaseMessage(_:)`` always resets to the All tab, so a selection made before it is
///   lost.
/// - **RL3** my removal is handled twice — directly, then again when this store hears its own
///   `.messageEdited` on the bus — so the All count drops twice when my emoji had other reactors.
/// - **RL5** a fetch requested while one is in flight is dropped. **RL8** there is no
///   end-of-list gate. **RL9** an empty page is `content`, never `empty`.
/// - **RL6** realtime is the bus only: no SDK listener, `.reactionAdded` ignored.
/// - **RL7** another user's removal can leave ``activeTabIndex`` past a removed earlier tab.
/// - **RL20** a shared custom builder keeps the last tab's filter. **RL23** a failed removal is
///   silent. **RL24** loading replaces the list on every uncached tab switch.
///
/// ## Where it is not the view model
///
/// The view model subscribes in `init` (`VM:88-92`); the store subscribes in ``start()``, so a
/// ``init(seeded:tabs:users:activeTabIndex:)`` store can exist with no session and stay as it was
/// built. Android's Kotlin view model is Activity-scoped and its caches survive from one sheet to
/// the next (RL4); both toolkits create **one store per open**, so that cannot happen —
/// ``clearCache()`` is still public for a host that shares a store.
@MainActor
@Observable
open class CometChatReactionListStore {

    // MARK: - Published state (VM:47-68)

    /// `loading` until a page arrives (`VM:47`).
    public private(set) var uiState: ReactionListUIState = .loading
    /// The strip: All first, then one per emoji in the message's order; empty when the message
    /// has no reactions (`VM:51-52`).
    public private(set) var reactionHeaders: [ReactionTab] = []
    /// The **displayed** tab's rows (`VM:55-56`).
    public private(set) var reactedUsers: [ReactedUser] = []
    /// ``ReactionTab/allKey`` or the selected emoji; `nil` until ``setBaseMessage(_:)``
    /// (`VM:59-60`).
    public private(set) var selectedReaction: String?
    /// The underlined tab. Can become `-1` when the headers run out (`VM:394`); the toolkits draw
    /// no underline for an index out of range.
    public private(set) var activeTabIndex = 0
    /// The message whose reactions these are (`VM:67-68`).
    public private(set) var baseMessage: BaseMessage?

    /// The two behaviour values. Read when a request is built and when a fetch fails.
    @ObservationIgnored public var policy: ReactionListPolicy

    // MARK: - Internals (VM:70-86)

    @ObservationIgnored private let fetchReactionsUseCase: FetchReactionsUseCase
    @ObservationIgnored private let removeReactionUseCase: RemoveReactionUseCase
    @ObservationIgnored private let events: CometChatEvents
    @ObservationIgnored private let enableListeners: Bool

    /// Keyed by tab: ``ReactionTab/allKey`` or the emoji (`VM:71`).
    @ObservationIgnored private(set) var reactionRequestCache: [String: ReactionsRequest] = [:]
    /// Mapped rows per tab (`VM:72`) — values, so the pure layer stays SDK-free.
    @ObservationIgnored private(set) var reactedUserCache: [String: [ReactedUser]] = [:]
    /// The SDK objects behind the rows, by reaction id, for the toolkits' SDK-typed callbacks.
    @ObservationIgnored private var sdkReactions: [String: Reaction] = [:]

    @ObservationIgnored private(set) var isFetching = false
    @ObservationIgnored private(set) var isRemovingReaction = false
    /// The emoji of my removal, left set after success for the bus echo (RL3, `VM:79`).
    @ObservationIgnored private(set) var currentRemovedReaction: String?
    @ObservationIgnored private(set) var currentSelectedReactionTab: String?
    @ObservationIgnored private(set) var reactionsRequestBuilder: ReactionsRequestBuilder?

    @ObservationIgnored private var isSeeded = false
    @ObservationIgnored private var hasStarted = false
    @ObservationIgnored private let busSubscriptions = TaskBag()

    /// The fetch and the removal in flight, so a test can await them.
    @ObservationIgnored private(set) var fetchTask: Task<Void, Never>?
    @ObservationIgnored private(set) var removeTask: Task<Void, Never>?

    /// The logged-in user's uid — `CometChatUIKit.getLoggedInUser()` (`VM:510-516`). Tests
    /// replace it so no session is needed.
    @ObservationIgnored var loggedInUID: @MainActor () -> String? = { CometChatSession.loggedInUser?.uid }

    // MARK: - Construction (VM:34-38)

    /// Creates a store over `repository` — Android's view model constructor, with the factory's
    /// defaults (`CometChatReactionListViewModelFactory.kt:19-23`) as default arguments.
    ///
    /// - Parameters:
    ///   - repository: where reactions come from; by default the SDK.
    ///   - events: the bus the store listens to and emits its removal on.
    ///   - policy: the page size and the error codes that are not shown.
    ///   - enableListeners: `false` keeps ``start()`` from subscribing to the bus — Android's
    ///     switch for tests.
    public init(repository: any ReactionListRepository = ReactionListRepositoryImpl(),
                events: CometChatEvents = .shared,
                policy: ReactionListPolicy = .init(),
                enableListeners: Bool = true) {
        self.fetchReactionsUseCase = FetchReactionsUseCase(repository: repository)
        self.removeReactionUseCase = RemoveReactionUseCase(repository: repository)
        self.events = events
        self.policy = policy
        self.enableListeners = enableListeners
    }

    /// A store pinned to a fixed state, with no session and no network — the Storybook's and the
    /// matrix screens'.
    ///
    /// ``start()``, ``setBaseMessage(_:)``, ``fetchReactedUsers(reactionFilter:customBuilder:)``
    /// and ``removeReaction(_:emoji:)`` do nothing on it; left able to fetch, it would fail with
    /// no session and replace the fixture with an error a frame after rendering it.
    /// ``setSelectedReaction(_:)`` still moves the underline — it touches no data.
    public convenience init(seeded uiState: ReactionListUIState,
                            tabs: [ReactionTab] = [],
                            users: [ReactedUser] = [],
                            activeTabIndex: Int = 0) {
        self.init(repository: SeededReactionListRepository(), events: CometChatEvents(),
                  enableListeners: false)
        isSeeded = true
        self.uiState = uiState
        self.reactionHeaders = tabs
        self.reactedUsers = users
        self.activeTabIndex = activeTabIndex
        if tabs.indices.contains(activeTabIndex) {
            selectedReaction = tabs[activeTabIndex].id
            currentSelectedReactionTab = tabs[activeTabIndex].id
        }
    }

    deinit {
        // `onCleared` (VM:576-580): the subscription ends with the store. The caches go with it.
        busSubscriptions.cancelAll()
    }

    // MARK: - Lifecycle

    /// Subscribes to the bus — Android's `addListeners()`, which its `init` runs (`VM:88-92`).
    /// Idempotent; does nothing on a seeded store or with `enableListeners: false`.
    public func start() {
        guard !isSeeded, enableListeners, !hasStarted else { return }
        hasStarted = true
        // Subscribed now, synchronously, so the store hears its own removal's echo (RL3).
        let messageEvents = events.messageEvents
        busSubscriptions.add(Task { [weak self] in
            for await event in messageEvents { self?.handle(event) }
        })
    }

    /// Ends the subscription — Android's `removeListeners()` (`VM:571-574`).
    public func stop() {
        busSubscriptions.cancelAll()
        hasStarted = false
    }

    // MARK: - Public API (VM:102-239)

    /// Stores the message and builds the strip from its reactions; if it has any, **selects
    /// All** (`VM:102-115`). Does not clear the caches and does not fetch.
    public func setBaseMessage(_ message: BaseMessage) {
        guard !isSeeded else { return }
        baseMessage = message
        let counts = message.reactions
        setReactionHeaders(counts)
        if !counts.isEmpty {
            currentSelectedReactionTab = ReactionTab.allKey
            set(\.selectedReaction, ReactionTab.allKey)
            set(\.activeTabIndex, 0)
        }
    }

    /// The builder the next new tab's request starts from (`VM:122-124`). A tab already fetched
    /// keeps its request.
    public func setReactionsRequestBuilder(_ builder: ReactionsRequestBuilder) {
        reactionsRequestBuilder = builder
    }

    /// Selects a tab by its id — `nil` is All — and moves ``activeTabIndex`` when the emoji is
    /// among the headers (`VM:132-145`). **Never fetches** (RL1): the rows change on the next
    /// ``fetchReactedUsers(reactionFilter:customBuilder:)``.
    public func setSelectedReaction(_ reaction: String?) {
        let reactionToSet = reaction ?? ReactionTab.allKey
        set(\.selectedReaction, reactionToSet)
        currentSelectedReactionTab = reactionToSet
        if !reactionHeaders.isEmpty, let found = reactionHeaders.firstIndex(where: { $0.id == reactionToSet }) {
            set(\.activeTabIndex, found)
        }
    }

    /// Fetches the next page of the current tab, or of `reactionFilter`'s (`VM:154-199`).
    ///
    /// Dropped while a fetch is in flight (RL5) and with no message. A filter becomes the current
    /// tab and empties the displayed rows (RL24); a cached tab is shown at once; `loading` only
    /// when nothing is displayed. **No end-of-list gate** — every call fetches (RL8).
    public func fetchReactedUsers(reactionFilter: String? = nil,
                                  customBuilder: ReactionsRequestBuilder? = nil) {
        guard !isSeeded, !isFetching, let message = baseMessage else { return }

        if let reactionFilter {
            currentSelectedReactionTab = reactionFilter
            set(\.selectedReaction, reactionFilter)
            set(\.reactedUsers, [])
        }

        let tabKey = currentSelectedReactionTab ?? ReactionTab.allKey
        if let cached = reactedUserCache[tabKey] {
            set(\.reactedUsers, cached)
        }
        if reactedUsers.isEmpty {
            set(\.uiState, .loading)
        }

        let request = getOrCreateRequest(tabKey: tabKey, messageID: message.id, customBuilder: customBuilder)
        isFetching = true
        let fetch = fetchReactionsUseCase
        fetchTask = Task { [weak self] in
            let result: Result<[Reaction], CometChatError>
            do { result = .success(try await fetch(request)) }
            catch { result = .failure(error as? CometChatError ?? .unknown) }
            guard let self else { return }
            switch result {
            case .success(let reactions): self.handleFetchSuccess(tabKey: tabKey, reactions: reactions)
            case .failure(let error): self.handleFetchError(error)
            }
            self.isFetching = false
        }
    }

    /// Removes my `emoji` from `message` (`VM:208-230`). After the SDK succeeds the strip and the
    /// caches are edited and `.messageEdited(.success)` is emitted on the bus — which this store
    /// hears and handles **again** (RL3). A failure changes nothing and reports nothing (RL23).
    public func removeReaction(_ message: BaseMessage, emoji: String) {
        guard !isSeeded, !isRemovingReaction else { return }
        isRemovingReaction = true
        currentRemovedReaction = emoji

        let remove = removeReactionUseCase
        let messageID = message.id
        removeTask = Task { [weak self] in
            let updated: SDKBox<BaseMessage>?
            do { updated = SDKBox(try await remove(messageID: messageID, emoji: emoji)) }
            catch { updated = nil }
            guard let self else { return }
            if let updated {
                self.handleReactionRemovedByMe(emoji)
                // So the message list refreshes the bubble's chips (VM:219-222).
                self.events.emitMessageEvent(.messageEdited(message: updated.value, status: .success))
            } else {
                CometChatLog.emit(.warning, .data, "reaction removal failed")
            }
            self.isRemovingReaction = false
        }
    }

    /// Empties both caches (`VM:236-239`).
    public func clearCache() {
        reactionRequestCache.removeAll()
        reactedUserCache.removeAll()
        sdkReactions.removeAll()
    }

    /// The SDK `Reaction` behind a row, for the toolkits' SDK-typed callbacks; `nil` for a row
    /// that has left the cache or came from a seeded store.
    public func sdkReaction(for user: ReactedUser) -> Reaction? {
        sdkReactions[user.id]
    }

    // MARK: - Headers and requests (VM:247-296)

    private func setReactionHeaders(_ counts: [ReactionCount]) {
        set(\.reactionHeaders, ReactionListMapper.tabs(counts))
    }

    /// The tab's cached request, else one built from `customBuilder ?? reactionsRequestBuilder ??
    /// a new builder with the policy's limit`, pointed at the message and — unless All — the
    /// emoji (`VM:273-296`). A shared builder is mutated and never reset (RL20).
    func getOrCreateRequest(tabKey: String, messageID: Int,
                            customBuilder: ReactionsRequestBuilder?) -> ReactionsRequest {
        if let cached = reactionRequestCache[tabKey] { return cached }
        let builder = customBuilder ?? reactionsRequestBuilder
            ?? ReactionsRequestBuilder().set(limit: policy.pageLimit)
        _ = builder.set(messageId: messageID)
        if tabKey != ReactionTab.allKey {
            _ = builder.set(reaction: tabKey)
        }
        let request = builder.build()
        reactionRequestCache[tabKey] = request
        return request
    }

    // MARK: - Results (VM:301-325)

    private func handleFetchSuccess(tabKey: String, reactions: [Reaction]) {
        if !reactions.isEmpty {
            let me = loggedInUID()
            for reaction in reactions { sdkReactions[reaction.id] = reaction }
            let page = reactions.map { ReactionListMapper.user($0, loggedInUID: me) }
            reactedUserCache[tabKey, default: []].append(contentsOf: page)
            set(\.reactedUsers, reactedUserCache[tabKey] ?? [])
        }
        set(\.uiState, .content)
        CometChatLog.emit(.info, .data, "reactions page loaded", [.count(reactions.count)])
    }

    private func handleFetchError(_ error: CometChatError) {
        CometChatLog.emit(.error, .data, "reactions fetch failed", [.errorCode(error.code)])
        guard !policy.requestInProgressErrorCodes.contains(error.code) else { return }
        set(\.uiState, .error(error))
    }

    // MARK: - Removal (VM:331-505)

    /// `VM:331-407`, line for line. Runs twice per removal (RL3).
    private func handleReactionRemovedByMe(_ removedReaction: String) {
        guard let loggedInUserID = loggedInUID() else { return }
        var newActiveTab = -2
        var headers = reactionHeaders
        if headers.isEmpty { return }

        if let index = headers.firstIndex(where: { $0.id == removedReaction }) {
            let tab = headers[index]
            if tab.reactedByMe {
                if tab.count == 1 {
                    newActiveTab = 0
                    headers.remove(at: index)
                } else {
                    if currentSelectedReactionTab != ReactionTab.allKey {
                        newActiveTab = index
                    }
                    headers[index] = ReactionTab(id: tab.id, count: tab.count - 1, reactedByMe: false)
                }
            }
            if !headers.isEmpty {
                let all = headers[0]
                if all.count == 1 {
                    newActiveTab = -1
                    headers.remove(at: 0)
                } else {
                    headers[0] = ReactionTab(id: ReactionTab.allKey, count: all.count - 1, reactedByMe: false)
                }
            }
        }

        if newActiveTab == -1 {
            reactedUserCache.removeAll()
        } else {
            removeUserFromCache(removedReaction, uid: loggedInUserID, isAllTab: false)
            removeUserFromCache(removedReaction, uid: loggedInUserID, isAllTab: true)
        }

        set(\.reactionHeaders, headers)

        if newActiveTab == -1 || newActiveTab == 0 {
            set(\.activeTabIndex, headers.isEmpty ? -1 : 0)
            set(\.selectedReaction, ReactionTab.allKey)
            currentSelectedReactionTab = ReactionTab.allKey
        } else if newActiveTab > 0 {
            set(\.selectedReaction, removedReaction)
        }

        if headers.isEmpty {
            set(\.uiState, .empty)
        }
    }

    /// Another user's removal (`VM:412-421`).
    private func handleReactionRemoved(_ removedReaction: String, uid: String) {
        let tabIndex = reactionHeaders.firstIndex { $0.id == (currentSelectedReactionTab ?? ReactionTab.allKey) } ?? -1
        let removedIndex = reactionHeaders.firstIndex { $0.id == removedReaction } ?? -1
        updateReactionHeaderList(tabIndex: tabIndex, removedReactionIndex: removedIndex)
        removeUserFromCache(removedReaction, uid: uid, isAllTab: false)
        removeUserFromCache(removedReaction, uid: uid, isAllTab: true)
    }

    /// `VM:433-482`. The new active index can still point past a removed earlier tab (RL7).
    private func updateReactionHeaderList(tabIndex: Int, removedReactionIndex: Int) {
        if removedReactionIndex == -1 { return }
        var headers = reactionHeaders
        if headers.isEmpty { return }
        var newActiveTab = tabIndex

        let removed = headers[removedReactionIndex]
        let newCount = removed.count - 1
        if newCount < 1 {
            if currentSelectedReactionTab == removed.id { newActiveTab = 0 }
            headers.remove(at: removedReactionIndex)
        } else {
            headers[removedReactionIndex] = ReactionTab(id: removed.id, count: newCount,
                                                        reactedByMe: removed.reactedByMe)
        }

        if !headers.isEmpty {
            let allCount = headers[0].count - 1
            if allCount < 1 {
                headers.remove(at: 0)
            } else {
                headers[0] = ReactionTab(id: ReactionTab.allKey, count: allCount, reactedByMe: false)
            }
        }

        set(\.reactionHeaders, headers)
        set(\.activeTabIndex, newActiveTab)
        if headers.isEmpty {
            set(\.uiState, .empty)
        }
    }

    /// Drops the **first** `(emoji, uid)` row from one cache, and republishes the rows if that
    /// cache is the current tab's (`VM:487-505`).
    private func removeUserFromCache(_ removedReaction: String, uid: String, isAllTab: Bool) {
        let key = isAllTab ? ReactionTab.allKey : removedReaction
        if var users = reactedUserCache[key],
           let index = users.firstIndex(where: { $0.emoji == removedReaction && $0.uid == uid }) {
            users.remove(at: index)
            reactedUserCache[key] = users
        }
        if currentSelectedReactionTab == key {
            set(\.reactedUsers, reactedUserCache[key] ?? [])
        }
    }

    // MARK: - The bus (VM:530-566)

    func handle(_ event: CometChatMessageEvent) {
        switch event {
        case .messageEdited(let message, let status):
            guard let base = baseMessage, base.id == message.id else { return }
            if status == .success, let removed = currentRemovedReaction {
                if loggedInUID() != nil {
                    handleReactionRemovedByMe(removed)
                }
                currentRemovedReaction = nil
            }
        case .reactionRemoved(let event):
            guard let base = baseMessage, let reaction = event.reaction,
                  base.id == reaction.messageId else { return }
            handleReactionRemoved(reaction.reaction, uid: reaction.uid)
        default:
            // `.reactionAdded` included — counts never rise while the sheet is open (RL6).
            break
        }
    }

    // MARK: - Writes

    /// A `StateFlow` emits only a new value; an `@Observable` property notifies on every set, so
    /// equal writes are skipped (traps.md).
    private func set<T: Equatable>(_ keyPath: ReferenceWritableKeyPath<CometChatReactionListStore, T>, _ value: T) {
        if self[keyPath: keyPath] != value { self[keyPath: keyPath] = value }
    }
}

/// The seeded store's repository. Never called: a seeded store does not fetch or remove.
@MainActor
private final class SeededReactionListRepository: ReactionListRepository {
    func fetchReactions(_ request: ReactionsRequest) async throws -> [Reaction] { [] }
    func removeReaction(messageID: Int, emoji: String) async throws -> BaseMessage {
        throw CometChatError.unknown
    }
}
