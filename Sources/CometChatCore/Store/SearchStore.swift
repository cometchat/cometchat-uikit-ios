import Foundation
import CometChatSDK

/// Search's store — Android's `CometChatSearchViewModel`, and the thing v5's `SearchViewModel` is
/// replaced by.
///
/// **One store, two renderings.** It owns the state machine so the toolkits cannot disagree about
/// *what* to show — only about how.
///
/// **There is no realtime layer.** Search registers no message, user, group or connection
/// listener: a result row never updates after it is fetched. That is Android's behaviour in both
/// toolkits, and v5's effective behaviour too (its `reloadAtIndex` is never wired), so it is
/// copied deliberately rather than omitted. Every other component in this Kit has an
/// `SDKEventProxy`; this one has nothing to look for.
@MainActor
@Observable
public final class SearchStore {

    // MARK: - Published state

    /// The chrome state. Android's five cases unchanged.
    public private(set) var state: SearchState = .initial
    /// The rows and both `hasMore` flags.
    public private(set) var results = SearchResults()
    /// The rail.
    public private(set) var chips = SearchChipState()
    /// Which halves are fetching a further page.
    ///
    /// Plan §7a D22 — a spinner Android does not have, added deliberately. Android keeps its state
    /// at `Content` while a page is in flight and renders nothing at all, so this is a published
    /// flag rather than a sixth state case: the state enum stays Android's state machine.
    public private(set) var isPaginating: Set<SearchScope> = []

    // MARK: - Configuration

    /// Which halves may be searched. Gates the requests and the keyword; **not section order**.
    public var searchScopes: [SearchScope] = SearchScope.all
    /// Contextual search in a 1:1. Beats everything: the mode is always `.messages`.
    ///
    /// Setting it re-derives the rail at once, as Android's `setUid` calls
    /// `updateVisibleFiltersForContext` (VM `:542-583`): a search scoped to a chat shows only the
    /// message chips, and a conversation chip already selected is dropped. Without it the rail kept
    /// the global seven — Unread and Groups included — until the first search or chip tap.
    public var uid: String? {
        didSet { guard uid != oldValue else { return }; rebuildChips() }
    }
    /// The same for a group — Android's `setGuid`.
    public var guid: String? {
        didSet { guard guid != oldValue else { return }; rebuildChips() }
    }
    /// Which chips exist, and in what order — Android's `setSearchFilters`.
    public var searchFilters: [SearchFilter] = SearchFilter.defaultOrder {
        didSet { guard searchFilters != oldValue else { return }; rebuildChips() }
    }
    /// A chip pre-selected at birth — Android's `setInitialSearchFilter`. A no-op when it is
    /// absent from `searchFilters`.
    public var initialSearchFilter: SearchFilter? {
        didSet { guard initialSearchFilter != oldValue else { return }; rebuildChips() }
    }
    /// Caps, debounce and page sizes as values.
    public var policy: SearchPolicy = .default

    /// The formatter chain a text row's body runs through — Android's `setTextFormatters`, which
    /// **replaces** the default rather than appending to it. `nil` is the default chain: the
    /// mentions formatter, configured by ``setMentionAllLabel(id:label:)`` — the message list's
    /// own default.
    ///
    /// Markdown is not a formatter here: it is Search's presentation (``SearchMarkdown``),
    /// parsed from the chain's output, so it renders whatever the chain is — the message
    /// bubble's ordering, and plan §7 D7's reason for it (ENG-40701 / ENG-40702).
    public var textFormatters: [any CometChatTextFormatter]? {
        didSet { defaultFormatters = nil }
    }
    /// Android's `setMentionAllLabelId` / `setMentionAllLabel` pair. No-ops when either is empty,
    /// as Android does. Configures the default mentions formatter, and so does nothing once
    /// `textFormatters` has replaced it (plan D12, copied and registered).
    public private(set) var mentionAllLabelID: String = ""
    public private(set) var mentionAllLabel: String = ""

    public func setMentionAllLabel(id: String, label: String) {
        guard !id.isEmpty, !label.isEmpty else { return }
        mentionAllLabelID = id
        mentionAllLabel = label
        defaultFormatters = nil
    }

    /// The chain a row runs: the integrator's, else the default, built once and rebuilt when its
    /// configuration changes.
    var effectiveTextFormatters: [any CometChatTextFormatter] {
        if let textFormatters { return textFormatters }
        if let defaultFormatters { return defaultFormatters }
        let mentions = CometChatMentionsFormatter()
        mentions.setMentionAllLabel(mentionAllLabelID, mentionAllLabel)
        let chain: [any CometChatTextFormatter] = [mentions]
        defaultFormatters = chain
        return chain
    }

    @ObservationIgnored private var defaultFormatters: [any CometChatTextFormatter]?

    /// The integrator's conversations builder, as a **factory** (plan §7a D25).
    public var conversationsRequestBuilder: (() -> ConversationRequest.ConversationRequestBuilder)? {
        get { makeConversationsBuilder }
        set { makeConversationsBuilder = newValue }
    }
    /// The integrator's messages builder, as a factory.
    public var messagesRequestBuilder: (() -> MessagesRequest.MessageRequestBuilder)? {
        get { makeMessagesBuilder }
        set { makeMessagesBuilder = newValue }
    }

    // MARK: - Callbacks

    public var onError: ((CometChatError) -> Void)?
    /// Fires on **every** emission including the empty one from `clear()`, as the Kotlin View
    /// toolkit does — which is why they are raised explicitly at each publication point and never
    /// from a `didSet` on an equality-deduped property. A deduped `didSet` would swallow exactly
    /// the cleared-list call.
    public var onLoadConversations: (([ChatConversation]) -> Void)?
    public var onLoadMessages: (([SearchMessageEntry]) -> Void)?
    public var onEmpty: (() -> Void)?

    // MARK: - Internals

    var makeConversationsBuilder: (() -> ConversationRequest.ConversationRequestBuilder)?
    var makeMessagesBuilder: (() -> MessagesRequest.MessageRequestBuilder)?

    private let repository: any SearchRepository
    /// The mapper, whose `currentUserUID` the store keeps current (ENG-40703 / ENG-40704): it is
    /// set from ``loggedInUserUID`` when a search runs, unless the mapper the store was given
    /// already named who "me" is.
    @ObservationIgnored private var mapper: SearchMapper
    private let injectedUserUID: String?
    /// Who is signed in — the SDK's logged-in user, read when a search runs, as the
    /// Conversations store reads it when it loads. A seam for tests.
    @ObservationIgnored var loggedInUserUID: @MainActor () -> String? = {
        CometChat.getLoggedInUser()?.uid
    }
    /// The typing debounce's clock, as `NotificationFeedStore` takes its `sdk.sleep`. A seam for
    /// tests, which fire the delay by hand instead of timing it.
    @ObservationIgnored var sleep: @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    /// The query the last search actually committed — written **after** the debounce, which is
    /// register S12 and is easy to fix by accident.
    private var committedText = ""
    private var searchTask: Task<Void, Never>?
    /// Held so a page can be re-fetched with its cursor advanced, as Android re-invokes the same
    /// request object.
    private var conversationsRequest: ConversationRequest?
    private var messagesRequest: MessagesRequest?
    private var lastChipTap: ContinuousClock.Instant?
    /// The raw SDK objects behind the published rows, so a callback can hand one back.
    ///
    /// Rows are pure values and callbacks speak SDK types — `onConversationClick` gives a
    /// `CometChatSDK.Conversation`, as Android and v5 both do. A miss means the row left between
    /// render and tap, and doing nothing is correct.
    private var rawConversations: [String: CometChatSDK.Conversation] = [:]
    private var rawMessages: [MessageID: BaseMessage] = [:]
    private let isSeeded: Bool

    var isContextual: Bool { uid != nil || guid != nil }

    private var context: SearchContext {
        SearchContext(scopes: searchScopes, uid: uid, guid: guid)
    }

    // MARK: - Init

    public convenience init(repository: any SearchRepository = SearchRepositoryImpl()) {
        self.init(repository: repository, mapper: SearchMapper())
    }

    /// The same, with the SDK-to-pure mapper injected — the seam the tests use.
    package init(repository: any SearchRepository, mapper: SearchMapper) {
        self.repository = repository
        self.mapper = mapper
        self.injectedUserUID = mapper.currentUserUID
        self.isSeeded = false
        chips = SearchChipState(visible: SearchFilter.defaultOrder, selected: [])
    }

    /// A store that renders a fixture and does nothing else.
    ///
    /// **Inert, and that matters.** `search(_:)`, `toggleFilter(_:)` and both `fetchMore…` are
    /// no-ops on it and no debounce task is ever started. Left able to paginate it would fetch
    /// with no session, fail, and — because a failed search publishes `.error` — replace the
    /// fixture a frame after the gallery rendered it correctly. This is also what lets the
    /// Storybook render all 28 states with no login.
    public convenience init(seeded state: SearchState,
                            results: SearchResults = .init(),
                            chips: SearchChipState = .init()) {
        self.init(repository: SearchRepositoryImpl(dataSource: InertSearchDataSource()))
        self.state = state
        self.results = results
        self.chips = chips
        setSeeded()
    }

    private func setSeeded() { seededFlag = true }
    private var seededFlag = false
    private var inert: Bool { isSeeded || seededFlag }

    // MARK: - The one entry point

    /// Android's `searchConversationsAndMessages`, step for step — and the order **is** the
    /// behaviour (CometChatCore.md §3.1).
    public func search(_ text: String, filters: Set<SearchFilter>? = nil) {
        guard !inert else { return }
        let filters = filters ?? chips.selected

        // 1 — nothing typed and no chip: back to the initial state. **The text is NOT trimmed**
        //     (plan §7a D23): Android tests `text.isNotEmpty()`, so `"   "` is a real search, and
        //     trimming would make the same query find different results on the two platforms.
        if text.isEmpty, filters.isEmpty {
            state = .initial
            clear()
            return
        }

        // 2 — idempotence. Same text and same filters, with results already on screen, is a
        //     no-op: this is what keeps an expanded "See More" across a re-render. It deliberately
        //     does NOT guard `.loading` or `.error`, so retry works.
        if text == committedText, filters == chips.selected,
           state == .content || state == .empty {
            return
        }

        // 3 — cancel the search task. Pagination tasks are NOT cancelled (register S9): an
        //     in-flight page lands afterwards and appends to the cleared list. The SDK request is
        //     not abortable in any case, exactly as Android's missing `invokeOnCancellation`.
        searchTask?.cancel()

        let isFilterChange = filters != chips.selected
        chips = SearchChipState(visible: SearchChipRules.visible(
            for: filters, base: searchFilters, scope: context,
            restoresOnLastDeselect: policy.restoresChipsOnLastDeselect,
            previous: chips.visible), selected: filters)

        let sleep = self.sleep
        searchTask = Task { [policy] in
            // 5 — debounce 450 ms ONLY when typing. A chip tap and clearing the text with a chip
            //     still selected both fire immediately.
            if !isFilterChange, !text.isEmpty, policy.debounceDelay > .zero {
                try? await sleep(policy.debounceDelay)
                if Task.isCancelled { return }
            }
            await self.run(text: text, filters: filters)
        }
    }

    /// Android's routing table, public as it is there.
    public func searchMode(for text: String, filters: Set<SearchFilter>) -> SearchMode {
        // A uid or guid short-circuits everything: there are no conversations to search inside a
        // conversation.
        if isContextual { return .messages }
        let wantsMessages = filters.contains(where: \.isMessageFilter)
        let wantsConversations = filters.contains(where: \.isConversationFilter)
        if wantsMessages && wantsConversations { return .none }
        // A selected chip's family OVERRIDES the configured scopes.
        if wantsMessages { return .messages }
        if wantsConversations { return .conversations }
        switch (searchScopes.contains(.conversations), searchScopes.contains(.messages)) {
        case (true, true): return .both
        case (true, false): return .conversations
        case (false, true): return .messages
        case (false, false): return .none
        }
    }

    /// A chip tap. The family rules, the rail's collapse and the re-search are all here.
    public func toggleFilter(_ filter: SearchFilter) {
        guard !inert else { return }
        // Android's 50 ms lock. Compose has none; the View toolkit is the authority.
        let now = ContinuousClock.now
        if let last = lastChipTap, now - last < policy.chipTapInterval { return }
        lastChipTap = now

        let next = SearchChipRules.toggle(filter, in: chips, base: searchFilters, scope: context,
                                          restoresOnLastDeselect: policy.restoresChipsOnLastDeselect)
        // S12, copied, and easy to fix by accident: the search runs with the COMMITTED query, not
        // whatever the field currently shows. A chip tapped inside the 450 ms debounce window
        // therefore searches the previous query while the field still reads what was typed.
        // Passing the live text in here would silently diverge from Android.
        search(committedText, filters: next.selected)
    }

    // MARK: - Running a search

    /// Bumped by every search and by ``clear()``. A response is written only while it still
    /// belongs to the latest one: the SDK bridges finish even when their task is cancelled, so a
    /// slow earlier query could otherwise overwrite a newer query's rows (uikit-ios#1483 F10).
    private var generation = 0

    private func run(text: String, filters: Set<SearchFilter>) async {
        generation += 1
        let gen = generation
        let mode = searchMode(for: text, filters: filters)
        // "Me", for "You" and "You: ". Nothing set it before ENG-40703 / ENG-40704, so a hit I
        // sent read my own username where every reference reads "You".
        mapper.currentUserUID = injectedUserUID ?? loggedInUserUID()

        // 6 — `.loading` replaces whatever was showing, so the shimmer returns on every keystroke,
        //     as v5 does. Both lists empty, both `hasMore` optimistic again.
        state = .loading
        results = SearchResults()
        publishLists()
        committedText = text
        (repository as? SearchRepositoryImpl)?.reset()
        conversationsRequest = nil
        messagesRequest = nil

        guard mode != .none else {
            // No request issued at all — straight to empty, as Android.
            state = .empty
            onEmpty?()
            return
        }

        // The two halves overlap: each `load…` suspends on its SDK call, so `.both` issues both
        // requests before either answers — Android's `coroutineScope { launch; launch }`. The
        // terminal state is computed only once neither is pending, which is its
        // `updateFinalStateIfCompleted` early return.
        async let conversationsOK = (mode == .both || mode == .conversations)
            ? loadConversations(text: text, filters: filters, gen: gen) : true
        async let messagesOK = (mode == .both || mode == .messages)
            ? loadMessages(text: text, filters: filters, gen: gen) : true
        let conversationsFailed = await !conversationsOK
        let messagesFailed = await !messagesOK

        guard !Task.isCancelled, gen == generation else { return }

        // `.error` means **both** halves failed. One half failing shows the other half's rows with
        // the failed section absent, and that is `.content`, not an error.
        let bothRan = mode == .both
        if (bothRan && conversationsFailed && messagesFailed)
            || (!bothRan && (conversationsFailed || messagesFailed)) {
            state = .error(lastError ?? CometChatError(code: "SEARCH_FAILED", message: ""))
            if let lastError { onError?(lastError) }
            return
        }
        if results.isEmpty {
            state = .empty
            onEmpty?()
        } else {
            state = .content
        }
    }

    private var lastError: CometChatError?

    private func loadConversations(text: String, filters: Set<SearchFilter>, gen: Int) async -> Bool {
        let request = conversationsRequest(text: text, filters: filters)
        conversationsRequest = request
        do {
            let page = try await repository.conversations(request)
            guard gen == generation else { return true }
            for raw in page where raw.conversationId != nil {
                rawConversations[raw.conversationId!] = raw
            }
            let formatters = effectiveTextFormatters
            results.conversations = page.compactMap { mapper.conversation($0, textFormatters: formatters) }
            results.hasMoreConversations = repository.hasMoreConversations
            publishConversations()
            return true
        } catch {
            guard gen == generation else { return true }
            lastError = error as? CometChatError ?? CometChatError(code: "ERROR",
                                                                   message: "\(error)")
            return false
        }
    }

    private func loadMessages(text: String, filters: Set<SearchFilter>, gen: Int) async -> Bool {
        let request = messagesRequest(text: text, filters: filters)
        messagesRequest = request
        do {
            let page = try await repository.messages(request)
            guard gen == generation else { return true }
            // Each page is REVERSED before appending — plan §7 D11, register S20. Android fetches
            // with `fetchPrevious` and reverses, sawtooth across page boundaries included if that
            // is what it produces. Copied exactly.
            for raw in page { rawMessages[raw.id] = raw }
            let formatters = effectiveTextFormatters
            results.messages = page.reversed().compactMap {
                mapper.entry($0, scope: context, formatters: formatters)
            }
            results.hasMoreMessages = repository.hasMoreMessages
            publishMessages()
            return true
        } catch {
            guard gen == generation else { return true }
            lastError = error as? CometChatError ?? CometChatError(code: "ERROR",
                                                                   message: "\(error)")
            return false
        }
    }

    // MARK: - Pagination

    /// The next conversations page. **Failures are silent** — no state change, no `onError`, the
    /// pending flag clears (register S15, copied).
    public func fetchMoreConversations() async {
        guard !inert, results.hasMoreConversations,
              !isPaginating.contains(.conversations),
              let request = conversationsRequest else { return }
        isPaginating.insert(.conversations)
        defer { isPaginating.remove(.conversations) }
        let gen = generation
        guard let page = try? await repository.conversations(request), gen == generation else { return }
        for raw in page where raw.conversationId != nil {
            rawConversations[raw.conversationId!] = raw
        }
        let formatters = effectiveTextFormatters
        results.conversations += page.compactMap { mapper.conversation($0, textFormatters: formatters) }
        results.hasMoreConversations = repository.hasMoreConversations
        publishConversations()
    }

    /// The next messages page, each page reversed before appending.
    ///
    /// **No dedup**, as Android has none. With overlapping pages that can hand `ForEach` two rows
    /// with one id — a SwiftUI hazard Android does not have — so it is logged rather than fixed,
    /// because fixing it would be a behaviour change.
    public func fetchMoreMessages() async {
        guard !inert, results.hasMoreMessages,
              !isPaginating.contains(.messages),
              let request = messagesRequest else { return }
        isPaginating.insert(.messages)
        defer { isPaginating.remove(.messages) }
        let gen = generation
        guard let page = try? await repository.messages(request), gen == generation else { return }
        for raw in page { rawMessages[raw.id] = raw }
        let formatters = effectiveTextFormatters
        let entries = page.reversed().compactMap {
            mapper.entry($0, scope: context, formatters: formatters)
        }
        let existing = Set(results.messages.map(\.id))
        if entries.contains(where: { existing.contains($0.id) }) {
            CometChatLog.emit(.warning, .data,
                              "an overlapping message page repeated ids; Android has no dedup "
                              + "either, so this is copied behaviour (register S20)")
        }
        results.messages += entries
        results.hasMoreMessages = repository.hasMoreMessages
        publishMessages()
    }

    /// Returns once the running search, debounce included, has finished. A seam for tests, which
    /// join the search instead of waiting out a delay.
    func awaitSearch() async { await searchTask?.value }

    // MARK: - Clear

    /// Cancels, empties both lists, restores the configured chip set and nils both requests.
    ///
    /// **It does not touch `state`** — Android's `clear()` does not either; the caller sets it.
    public func clear() {
        searchTask?.cancel()
        searchTask = nil
        generation += 1
        results = SearchResults()
        rawConversations.removeAll()
        rawMessages.removeAll()
        chips = SearchChipState(visible: SearchChipRules.configuredSet(searchFilters,
                                                                      scope: context),
                                selected: [])
        conversationsRequest = nil
        messagesRequest = nil
        committedText = ""
        (repository as? SearchRepositoryImpl)?.reset()
        publishLists()
    }

    // MARK: - SDK objects behind the rows

    /// The `CometChatSDK.Conversation` a row was mapped from; `nil` once the row has left.
    public func sdkConversation(for id: String) -> CometChatSDK.Conversation? {
        rawConversations[id]
    }

    /// The `BaseMessage` a row was mapped from; `nil` once the row has left.
    ///
    /// **Register S27 is fixed by construction here**: v5 indexed a second, unfiltered array on
    /// tap and could open a different message. The lookup is by the row's own id, so there is no
    /// index to get wrong.
    public func sdkMessage(for id: MessageID) -> BaseMessage? { rawMessages[id] }

    /// Applies the chip rules without running a search, so a seeded store can be driven through a
    /// collapse and a restore.
    ///
    /// `toggleFilter` is a no-op on a seeded store — it ends in `search`, which an inert store
    /// refuses — so a test that needs the rail to actually move has no other way in. Internal, so
    /// only a `@testable` build can reach it.
    func seedChipToggle(_ filter: SearchFilter) {
        chips = SearchChipRules.toggle(filter, in: chips, base: searchFilters, scope: context,
                                       restoresOnLastDeselect: policy.restoresChipsOnLastDeselect)
    }

    /// Seeds the raw-object maps a seeded store would otherwise have empty.
    ///
    /// `init(seeded:)` fills `results` with value types and never goes near the SDK, so
    /// `sdkConversation(for:)` and `sdkMessage(for:)` answer `nil` — which is correct for the
    /// screen (a row whose raw object is gone is not tappable and gets no custom view) and makes
    /// the row slots and the two tap callbacks untestable from a seeded store. Internal, so only
    /// a `@testable` build can reach it.
    func seedRaw(conversations: [CometChatSDK.Conversation] = [],
                 messages: [BaseMessage] = []) {
        for raw in conversations where raw.conversationId != nil {
            rawConversations[raw.conversationId!] = raw
        }
        for raw in messages { rawMessages[raw.id] = raw }
    }

    // MARK: - Publication

    private func publishLists() {
        publishConversations()
        publishMessages()
    }

    private func publishConversations() { onLoadConversations?(results.conversations) }
    private func publishMessages() { onLoadMessages?(results.messages) }

    private func rebuildChips() {
        guard !inert else { return }
        chips = SearchChipRules.initial(initialSearchFilter, base: searchFilters, scope: context)
    }
}

/// A data source that never answers — what a seeded store is given, so nothing it is asked for can
/// reach the network.
private final class InertSearchDataSource: SearchDataSource {
    func fetchConversations(_ request: ConversationRequest) async throws -> [CometChatSDK.Conversation] { [] }
    func fetchMessages(_ request: MessagesRequest) async throws -> [BaseMessage] { [] }
}
