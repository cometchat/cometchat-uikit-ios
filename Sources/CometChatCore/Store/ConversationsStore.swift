import Foundation
import Observation
import CometChatSDK

/// L2 — owns fetching, listeners and merge rules for the conversations list.
///
/// Everything the **UI renders** is a pure value type — that is what keeps the
/// pure component storybook-renderable with no session. SDK objects are retained
/// alongside, keyed by id, purely so public callbacks can hand them back
/// (Android parity, §5). They are never passed to the view layer.
///
/// ## Listener registration is a global, string-keyed registry
///
/// `CometChat.addMessageListener(_ id:_ observer:)` **silently replaces** any
/// existing observer with the same id. Two stores sharing an id means one of
/// them stops receiving events with no error anywhere. Each store therefore
/// takes a unique id at init and removes it on `deinit`.
///
/// ## Callbacks arrive on an unspecified queue
///
/// SDK callbacks are not guaranteed to be on main. SDK objects are also classes
/// and not `Sendable`, so they cannot be handed to a `@MainActor` closure under
/// Swift 6. Both problems have the same fix: **map to value types inside the
/// callback**, then send only those across. Mapping is pure, so doing it off the
/// main thread is free.
@MainActor
@Observable
/// **Not `final`** — deliberately. `ConversationsPolicy` covers the hooks Android
/// exposes as `open fun`, but subclassing stays available for anything it does
/// not, matching Android's escape hatch rather than narrowing it (§14.7 D1).
public class ConversationsStore {

    // MARK: - Published state

    public internal(set) var state: ConversationsState = .loading
    public private(set) var connectionNotice: ConnectionNotice?

    // MARK: - Internals

    private var conversations: [ChatConversation] = []
    /// SDK objects behind the rows, so callbacks can speak SDK types (Android parity).
    private var rawByID: [String: CometChatSDK.Conversation] = [:]
    /// Who is typing, per conversation. A set of ids would only answer
    /// *whether*; a group row needs the names.
    ///
    /// Keyed by the peer — the uid or guid a typing event names, with its kind — not by the row's
    /// `id`: that is the SDK's `conversationId` (`alice_user_bob`, `group_g`), which no typing event
    /// carries. Android keys its rows' typists the same way (`getConversationEntityId`, VM:1209).
    private var typists: [TypingPeer: [ChatUser]] = [:]
    private struct TypingPeer: Hashable {
        let id: String
        let isGroup: Bool
        init(id: String, isGroup: Bool) { self.id = id; self.isGroup = isGroup }
        init(_ conversation: ChatConversation) {
            switch conversation.kind {
            case .user(let u):  self.init(id: u.id, isGroup: false)
            case .group(let g): self.init(id: g.id, isGroup: true)
            }
        }
    }
    private var request: ConversationRequest?
    private var hasMore = true
    private var isFetching = false
    /// Who waits for the page in flight to land or fail (``refreshKeepingRows()``).
    private var pageWaiters: [CheckedContinuation<Void, Never>] = []

    /// Behaviour hooks (§14.7 D1). A value, not a subclass.
    public var policy: ConversationsPolicy

    /// The formatter chain a row's preview runs — Android's `textFormatters` on Conversations,
    /// which **replaces** the default rather than appending to it. `nil` is the default: one
    /// `CometChatMentionsFormatter`, configured by ``setMentionAllLabel(id:label:)``. `[]` runs
    /// nothing, so mention tokens stay raw, as Android does with an empty list.
    ///
    /// Every row is mapped through it — the fetch, a message arriving, a pin, a presence or
    /// unread change — so a re-mapped row cannot lose its `@Name`. Setting it re-maps the rows
    /// already loaded (ENG-40716 / ENG-40717).
    @ObservationIgnored
    public var textFormatters: [any CometChatTextFormatter]? {
        didSet { defaultTextFormatters = nil; remapAll() }
    }

    /// Android's `mentionAllLabelId` / `mentionAllLabel` pair: what `<@all:…>` reads as in a
    /// preview. A no-op unless both are non-empty, as Android's `setMentionAllLabel` is. It
    /// configures the default mentions formatter, so it does nothing once ``textFormatters`` has
    /// replaced the chain.
    public func setMentionAllLabel(id: String, label: String) {
        guard !id.isEmpty, !label.isEmpty,
              id != mentionAllLabelID || label != mentionAllLabel else { return }
        mentionAllLabelID = id
        mentionAllLabel = label
        defaultTextFormatters = nil
        if textFormatters == nil { remapAll() }
    }
    @ObservationIgnored private var mentionAllLabelID = ""
    @ObservationIgnored private var mentionAllLabel = ""
    @ObservationIgnored private var defaultTextFormatters: [any CometChatTextFormatter]?

    /// The chain the rows run: the integrator's, else the default, built once and rebuilt when its
    /// configuration changes.
    public var effectiveTextFormatters: [any CometChatTextFormatter] {
        if let textFormatters { return textFormatters }
        if let defaultTextFormatters { return defaultTextFormatters }
        let mentions = CometChatMentionsFormatter()
        mentions.setMentionAllLabel(mentionAllLabelID, mentionAllLabel)
        let chain: [any CometChatTextFormatter] = [mentions]
        defaultTextFormatters = chain
        return chain
    }

    /// Fired after every successful load, and when a load yields nothing.
    /// Android parity: `onLoad` / `onEmpty`, which L1 cannot own because a pure
    /// view has no lifecycle (§5) — so they live here, as §5 promised.
    public var onLoad: (([CometChatSDK.Conversation]) -> Void)?
    public var onEmpty: (() -> Void)?
    /// Every failure, fetch and mutation alike — see the note at the call site.
    public var onError: ((CometChatError) -> Void)?

    /// Sound on incoming messages. Android: `disableSoundForMessages` /
    /// `customSoundForMessages`.
    public var disableSoundForMessages = false
    public var customSoundForMessages: URL?

    /// Injectable so a test can assert the sound fired without listening to the
    /// speaker. Defaults to the shared manager.
    var playSound: @Sendable (URL?) -> Void = { CometChatSoundManager.shared.playIncomingMessage(custom: $0) }

    /// SDK seams for the Kit-event handlers, injectable for tests.
    var updateSettings: () -> UpdateSettings = { .live }
    var markAsDelivered: (BaseMessage) -> Void = { CometChat.markAsDelivered(baseMessage: $0) }
    var conversationFromMessage: (BaseMessage) -> CometChatSDK.Conversation? = {
        ConversationsStore.sdkConversation(from: $0)
    }

    /// The SDK's `getConversationFromMessage`, for a message it can answer. The SDK force-unwraps the conversation's
    /// counterpart — the receiver for a group message or one the logged-in user sent, the sender otherwise
    /// (`CometChatHelper.swift:44`, `baseMessage.receiver!`) — and traps on a message without it. The seam's contract is
    /// `Conversation?`: such a message has no conversation.
    static func sdkConversation(from message: BaseMessage) -> CometChatSDK.Conversation? {
        let sentByMe = message.sender?.uid == CometChat.getLoggedInUser()?.uid
        let counterpart: AppEntity? = (message.receiverType == .group || sentByMe) ? message.receiver : message.sender
        guard counterpart != nil else { return nil }
        return CometChat.getConversationFromMessage(message)
    }
    var fetchConversationForEvent: (String, CometChat.ConversationType) async -> SDKBox<CometChatSDK.Conversation?> = {
        await ConversationsStore.fetchConversation(with: $0, type: SDKBox($1))
    }
    /// The list endpoint, as a seam — the same shape `UsersStore` and `GroupsStore` use, so a
    /// test can hand the store pages and drive what happens across a page boundary.
    var fetchPage: (SDKBox<ConversationRequest>) async
        -> Result<SDKBox<[CometChatSDK.Conversation]>, CometChatError> = {
            await ConversationsStore.fetchNext($0)
        }

    /// Bumped when the list should return to the top — Android's
    /// `scrollToTopEvent`. A counter rather than a `Bool`, so two consecutive
    /// requests are two distinct events; a flag would coalesce them and the
    /// second scroll would silently not happen.
    public private(set) var scrollToTopToken = 0

    /// Return the list to the top.
    ///
    /// The token itself stays `private(set)`: an integrator incrementing it by hand
    /// could collide with the store's own bump on a new message and coalesce two
    /// scrolls into one. Asking for the scroll, rather than setting the counter, is
    /// the operation people actually mean — and it is the connected layer's
    /// equivalent of the `scrollToTopToken` parameter the pure component takes.
    public func scrollToTop() {
        scrollToTopToken += 1
    }

    private let listenerID: String
    private let pageSize: Int
    /// A **factory**, not a builder instance.
    ///
    /// `ConversationRequestBuilder`'s setters mutate and return the same object,
    /// so a stored builder accumulates state across searches — once
    /// `set(searchKeyword:)` has been applied there is no way to un-set it, and
    /// clearing the search box would keep filtering. Building fresh each time is
    /// the only way search can be turned off again.
    private let makeBuilder: () -> ConversationRequest.ConversationRequestBuilder

    /// Set by a soft refresh: the next successful page REPLACES the list rather
    /// than appending to it.
    private var replaceOnNextPage = false
    private var isSeeded = false

    /// **0-based** — verified against the server, not assumed.
    ///
    /// `set(page: 1)` returns the *second* page: with a 5-row limit it skipped
    /// the five most recent conversations entirely, so the list opened on
    /// three-month-old rows. Incremented only after a page actually yields rows.
    private var nextPage = 0
    private var proxy: SDKEventProxy?
    /// `internal` so tests can play the signed-in user without a session.
    var currentUserUID: String?

    /// The Kit event bus (plan F7): what this user did elsewhere in the Kit.
    private let events: CometChatEvents
    /// Cancelled when the store goes away, which ends its bus subscriptions.
    private let busSubscriptions = TaskBag()

    /// A store pinned to a fixed state, with no session and no network.
    ///
    /// Android ships `PreviewConversationListViewModel` for the same reason. Two
    /// uses here: previews, and the **cross-toolkit parity harness** — comparing
    /// the SwiftUI and UIKit renderings is only meaningful if both are handed
    /// byte-identical data, which a live fetch cannot guarantee.
    ///
    /// `start()` is a no-op on a seeded store: registering listeners would let
    /// real events overwrite the fixture mid-comparison.
    public convenience init(seeded state: ConversationsState) {
        self.init()
        self.state = state
        self.isSeeded = true
    }

    /// - Parameters:
    ///   - pageSize: conversations fetched per page. The default of 30 fills more
    ///     than a screenful on every supported device, so the first page renders
    ///     without an immediate second fetch.
    ///   - policy: behaviour hooks — unread counting, custom-message handling and
    ///     what counts as a threaded message. Android exposes these as `open fun`
    ///     overrides; here they are closures on a value, so they can be swapped in
    ///     a test without subclassing.
    ///   - listenerID: must be unique per live store. Defaults to a fresh UUID;
    ///     pass a stable value only if you intend to replace an earlier store.
    ///   - conversationsRequestBuilder: escape hatch for tags, conversation type and the
    ///     rest of the SDK's own request surface, passed through rather than
    ///     re-modelled. Called **fresh for every fetch**, so return a new builder.
    ///   - events: the Kit event bus this store listens to. Defaults to the shared
    ///     bus; a test or preview passes an isolated `CometChatEvents()`.
    public init(pageSize: Int = 30,
                listenerID: String = "cometchat.uikit.conversations.\(UUID().uuidString)",
                policy: ConversationsPolicy = .default,
                conversationsRequestBuilder: (() -> ConversationRequest.ConversationRequestBuilder)? = nil,
                events: CometChatEvents = .shared) {
        self.events = events
        self.pageSize = pageSize
        self.listenerID = listenerID
        self.policy = policy
        self.makeBuilder = conversationsRequestBuilder
            ?? { ConversationRequest.ConversationRequestBuilder(limit: pageSize) }
    }

    deinit {
        // Not MainActor-isolated, and these SDK calls are safe from any thread.
        CometChat.removeMessageListener("\(listenerID).message")
        CometChat.removeUserListener("\(listenerID).user")
        CometChat.removeGroupListener("\(listenerID).group")
        CometChat.removeConnectionListener("\(listenerID).connection")
        CometChat.removeCallListener("\(listenerID).call")
        CometChatLog.emit(.debug, .listeners, "removed 5 SDK listeners",
                          [.listenerID(listenerID)])
    }

    // MARK: - Lifecycle

    /// Idempotent: safe to call from `.task`, which re-runs on identity change.
    public func start() {
        guard !isSeeded else { return }
        guard proxy == nil else { return }

        currentUserUID = CometChat.getLoggedInUser()?.uid

        // `messageEvents: true`: this list builds its rows from the message itself (G2), so
        // it needs the message-level cases. `includesOwnTyping` stays false — a list that draws
        // a row per conversation must never light up its own row.
        let proxy = SDKEventProxy(currentUserUID: currentUserUID, messageEvents: true)
        proxy.onEvent = { [weak self] event in
            Task { @MainActor in self?.apply(event) }
        }
        self.proxy = proxy

        // ONE ID PER LISTENER TYPE — not one id for all four.
        //
        // The SDK's observer registry is keyed by id, and registering the same
        // id again REPLACES the previous entry. Passing `listenerID` to all four
        // registrations meant only the last (connection) survived: connection
        // events arrived, messages/typing/presence silently never did. It
        // compiles, the socket connects, the list loads — and nothing is ever
        // live. Cost a full diagnostic session to find; a raw control listener
        // is what finally isolated it.
        CometChat.addMessageListener("\(listenerID).message", proxy)
        CometChat.addUserListener("\(listenerID).user", proxy)
        CometChat.addGroupListener("\(listenerID).group", proxy)
        CometChat.addConnectionListener("\(listenerID).connection", proxy)
        // Android registers a call listener as well (VM:782). Without it a call the other
        // party starts never moves the row — the Kit bus only carries calls THIS app placed.
        CometChat.addCallListener("\(listenerID).call", proxy)

        // Logged because "realtime does not work" is indistinguishable from "the
        // account is quiet" without it — which is exactly how the one-id bug
        // above survived a full session.
        CometChatLog.emit(.info, .listeners, "registered 5 SDK listeners",
                          [.listenerID(listenerID), .count(5),
                           .flag("has_session", currentUserUID != nil)])
        if currentUserUID == nil {
            CometChatLog.emit(.warning, .listeners,
                              "no logged-in user at listener registration; realtime will stay silent",
                              [.listenerID(listenerID)])
        }

        subscribeToKitEvents()
        Task { await refresh() }
    }

    // MARK: - Fetching

    public func refresh() async {
        guard !isSeeded else { return }
        await refresh(showingLoadingState: true)
    }

    /// - Parameter showingLoadingState: when `false`, the current rows stay on
    ///   screen until the new page arrives and then swap in wholesale.
    ///
    ///   Search must not blank the list. `.loading` swaps the whole content
    ///   branch, which destroys and recreates the search `TextField` — so the
    ///   field loses focus the moment results land, the keyboard drops, and
    ///   everything typed after the debounce is silently discarded. Anyone
    ///   typing slower than 300 ms per keystroke loses the rest of their query.
    private func refresh(showingLoadingState: Bool) async {
        nextPage = 0
        hasMore = true
        if showingLoadingState {
            conversations = []
            rawByID = [:]
            state = .loading
        } else {
            replaceOnNextPage = true
        }
        await loadMore()
    }

    public func loadMore() async {
        // A seeded store must never reach the network: it has no session, so a
        // fetch fails and replaces the fixture with `.error`. That is exactly how
        // the parity harness first failed — the UIKit screen rendered the seed,
        // then blanked itself a frame later.
        guard !isSeeded else { return }
        guard !isFetching, hasMore else { return }
        let request = makeRequest(page: nextPage)
        isFetching = true
        defer {
            isFetching = false
            let waiters = pageWaiters
            pageWaiters = []
            waiters.forEach { $0.resume() }
        }

        // Paginating means "we already have rows and are appending" — a distinct
        // state from `.loading`, which owns the whole screen.
        if !conversations.isEmpty { state = .paginating(entries(conversations)) }

        switch await fetchPage(SDKBox(request)) {
        case .success(let boxed):
            let page = boxed.value

            // A soft refresh swaps content only once the replacement exists, so
            // the list never flickers through an empty frame.
            if replaceOnNextPage {
                conversations = []
                rawByID = [:]
                replaceOnNextPage = false
            }
            let added = merge(page)
            onLoad?(page)
            if conversations.isEmpty { onEmpty?() }

            // Not `!page.isEmpty`: a non-empty page whose rows we have all seen
            // adds nothing, the load-more sentinel reappears, and it fetches the
            // same page forever. Exhausted means "this page grew the list".
            hasMore = added > 0
            if added > 0 { nextPage += 1 }
            CometChatLog.emit(.info, .data, "conversation page loaded",
                              [.page(nextPage), .count(page.count),
                               .flag("added_new_rows", added > 0),
                               .flag("has_more", hasMore)])
            publish()
        case .failure(let mapped):
            replaceOnNextPage = false
            CometChatLog.emit(.error, .data, "conversation fetch failed",
                              [.errorCode(mapped.code), .page(nextPage),
                               .flag("list_already_populated", !conversations.isEmpty)])
            onError?(mapped)
            // A failed *page* must not blank a list that is already populated.
            if conversations.isEmpty {
                state = .error(ConversationsError(mapped.localizedDescription))
            } else {
                publish()
            }
        }
    }

    /// Bridges the SDK's two-closure callback to `async`.
    ///
    /// `withCheckedContinuation` traps on double-resume, and a callback
    /// API that fires both paths — or the same path twice — would crash the app.
    /// The flag makes the first resume win.
    nonisolated private static func fetchNext(_ boxed: SDKBox<ConversationRequest>) async
        -> Result<SDKBox<[CometChatSDK.Conversation]>, CometChatError> {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            boxed.value.fetchNext { list in
                resumed.once { continuation.resume(returning: .success(SDKBox(list))) }
            } onError: { error in
                resumed.once { continuation.resume(returning: .failure(CometChatError(error))) }
            }
        }
    }

    private func makeRequest(page: Int) -> ConversationRequest {
        let b = makeBuilder()
        _ = b.set(page: page)
        return b.build()
    }

    // MARK: - Search
    //
    // `search(_:)` used to live here: a debounced server search that replaced the list in
    // place. It is gone with plan D3 — Android v6 and v5 both treat the field as a button that
    // opens `CometChatSearch`, so the list never filters itself and `searchKeyword`,
    // `searchTask` and the `.searchEmpty` state they produced have nothing to produce them.
    // The state case stays on `ConversationsState` for the Search screen to use when it is
    // built; nothing in this component emits it any more.

    // MARK: - Merge

    /// Append-only for pagination; ids already present win their existing slot
    /// so a page boundary cannot duplicate a row.
    /// - Returns: how many rows this page actually added.
    @discardableResult
    private func merge(_ page: [CometChatSDK.Conversation]) -> Int {
        var seen = Set(conversations.map(\.id))
        var added = 0
        for raw in page {
            guard let c = mapRow(raw),
                  !seen.contains(c.id) else { continue }
            conversations.append(c)
            rawByID[c.id] = raw
            seen.insert(c.id)
            added += 1
        }
        return added
    }

    /// The SDK object behind a row.
    ///
    /// Retained so the public API can hand back **SDK types**, matching Android's
    /// `CometChatConversations` callbacks — an integrator's tap handler needs the
    /// real `ChatConversation` to push a message screen with.
    public func sdkConversation(for id: String) -> CometChatSDK.Conversation? {
        rawByID[id]
    }

    /// Where a conversation surfacing on new activity goes: the first index past the pinned
    /// block at the head of the list (Android `firstUnpinnedIndex`, VM:1532–1535). Pinned rows
    /// sit above realtime reordering because that is how the backend's pinned-first fetch
    /// orders them.
    private var firstUnpinnedIndex: Int {
        conversations.firstIndex { !$0.isPinned } ?? conversations.count
    }

    /// A conversation that received activity surfaces — at the top of the **unpinned**
    /// section, so new activity never displaces the pinned block. A pinned row keeps its own
    /// slot: it is already above everything that moves.
    ///
    /// Android's ordering, verbatim (VM:1596–1620). It has no admin-versus-user tiering and no
    /// `pinnedAt` sort, which v5 did have — copied on purpose, plan D6 (android-bugs C3).
    private func upsertToTop(_ c: ChatConversation, raw: CometChatSDK.Conversation? = nil) {
        let existing = conversations.firstIndex { $0.id == c.id }
        if let existing { conversations.remove(at: existing) }
        let target = c.isPinned ? (existing ?? firstUnpinnedIndex) : firstUnpinnedIndex
        conversations.insert(c, at: min(target, conversations.count))
        if let raw { rawByID[c.id] = raw }
    }

    private func publish() {
        // Spelled out rather than `typists[c.id].map { ... } ?? c`: that chains
        // Optional.map into ?? and the element type is then inference-dependent —
        // Xcode 26.6 collapsed it to ChatConversation, 26.3 inferred
        // ChatConversation? and failed to build. Explicit beats clever here.
        let list: [ChatConversation] = conversations.map { c in
            guard let users = typists[TypingPeer(c)] else { return c }
            return c.settingTyping(.init(users: users))
        }
        guard !list.isEmpty else {
            state = .empty
            return
        }
        state = .populated(entries(list), hasMore: hasMore)
    }

    private func entries(_ cs: [ChatConversation]) -> [ConversationListEntry] {
        cs.map { .conversation($0) }
    }

    // MARK: - Events

    /// `internal` so tests can drive the event pipeline directly. Every branch
    /// here is reachable only from an SDK delegate otherwise, which would make
    /// them untestable without a live session.
    func apply(_ event: SDKEvent) {
        switch event {
        // Android `onTextMessageReceived` / `onMediaMessageReceived` /
        // `onCustomMessageReceived` / `onCardMessageReceived` /
        // `onAIAssistantMessageReceived` → `checkAndUpdateConversation(message, true)`
        // (VM:604–625). The row is built from the message; the sound belongs to this branch
        // and to no other.
        case .messageReceived(let message):
            checkAndUpdateConversation(message.value, markAsDeliver: true)

        // Android `onMessageEdited` / `onMessageDeleted` (VM:625–637) go straight to
        // `updateConversation`, which moves the row to the top and shows the edited message even
        // when it is an old one. Here an edit or delete only patches the row whose last message it
        // is, in place (uikit-ios#1483 F9).
        case .messageEdited(let message), .messageDeleted(let message):
            updateLastMessageInPlace(message.value)

        // Android `updateDeliveredReceipts` / `updateReadReceipts` (VM:981–1100): the row's
        // last message is patched where it stands. No fetch, no reorder, no sound.
        case .receipt(let receipt):
            switch receipt.kind {
            case .delivered, .deliveredToAll: updateDeliveredReceipts(receipt)
            case .read, .readByAll:           updateReadReceipts(receipt)
            }

        case .groupAction(let action, let group, let kind, let affectsMe, _):
            updateConversationForGroupAction(action.value, group.value, kind, affectsMe: affectsMe)

        // Android's SDK call listener (VM:782–811), gated per event as Android gates it. All
        // five callbacks land here and are treated alike; the kind is the message list's, which
        // acts on `.ended` alone.
        case .callActivity(let call, _):
            guard updateSettings().callActivities else { return }
            updateConversationWithCall(call.value)

        case .conversationPinned(let conversation):
            applyConversationPinned(conversation.value)

        case .conversationUnpinned(let conversation):
            applyConversationUnpinned(conversation.value)

        case .conversationUpdated(let c):
            // Same ordering guard as the fetch path below, for the same reason: a
            // response or event that is older than what we already show must not
            // overwrite it. The fetch path learned this from a flaky E2E test; this
            // path has no emitter yet, so it would have learned it from a customer.
            if let current = conversations.first(where: { $0.id == c.id }),
               c.updatedAt < current.updatedAt {
                return
            }
            upsertToTop(c)
            publish()

        case .typing(let conversationID, let user, let isTyping, let isGroup):
            let peer = TypingPeer(id: conversationID, isGroup: isGroup)
            var users = typists[peer] ?? []
            if let user {
                users.removeAll { $0.id == user.id }
                if isTyping { users.append(user) }
            } else if !isTyping {
                users.removeAll()
            }
            typists[peer] = users.isEmpty ? nil : users
            publish()

        // Android `onUserOnline` / `onUserOffline` → `updateUserStatus` (VM:663-669, 1227-1245):
        // the row's `conversationWith` becomes the event's user. Patching only the mapped row
        // left the SDK conversation holding the user as the list fetched it, so a chat opened
        // from a row that had since gone online said "Last seen …" (QA ENG-40646). The callback,
        // not the user, says which: on SDK 4.1.9 the `User` handed to `onUserOnline` does not
        // carry `.online` — `UsersStore.presence` sets it for the same reason.
        case .presence(let uid, let isOnline, _, let user):
            if let user {
                user.value.status = isOnline ? .online : .offline
                updateUser(user.value)
            } else {
                conversations = conversations.map { $0.settingPresence(uid: uid, isOnline: isOnline) }
                publish()
            }

        case .connection(let notice):
            connectionNotice = notice
            // Reconnected after being away: the list may have missed events. Keep the rows —
            // see `.reconnected` below.
            if notice == nil { Task { await refreshKeepingRows() } }

        // Android `onConnected` → `refreshList()` (VM:757–759), which keeps the rows on
        // screen until the new first page lands. The old branch here ran `refresh()`, which
        // blanks the list to `.loading` on every reconnect — a flash of empty state every
        // time the socket blinked (G24).
        case .reconnected:
            Task { await self.refreshKeepingRows() }

        case .groupChanged, .messageModerated, .pinSave, .reaction:
            // `groupChanged` is the message header's event — this list acts on the `groupAction`
            // sent alongside it. Moderation, message pin / save and reactions are the message
            // list's; listed so a new event case is a compile error here rather than a silent
            // drop.
            break
        }
    }

    // `refreshConversation(_:)` used to live here: every SDK event re-read its conversation
    // with `CometChat.getConversation`, one round trip per message, per receipt and per group
    // event, and a full `refresh()` when the id was unknown. Android builds the row from the
    // event instead (VM:1544), which is what the handlers below now do — the Kit-event path
    // was already doing it, and the two paths disagreeing was the bug (G2).

    // MARK: - Actions

    /// Optimistic delete.
    ///
    /// **Throws** rather than exposing a parallel `deleteState` the way Android
    /// does (§14.7 D3): in Swift, error handling *is* the state machine. The row
    /// is removed immediately and restored if the server refuses, and the caller
    /// learns why.
    public func delete(_ conversation: ChatConversation) async throws {
        let (with, type) = Self.target(of: conversation)

        // Optimistic: the row disappears immediately and comes back if the
        // server refuses. Waiting for a round trip makes deletion feel broken.
        let snapshot = conversations
        let snapshotRaw = rawByID
        conversations.removeAll { $0.id == conversation.id }
        rawByID[conversation.id] = nil
        publish()

        // The server's own error, not a generic one: what it refused and why is what the caller
        // (and whoever reads the log) needs.
        if let failure = await deleteConversation(with, type).value {
            conversations = snapshot
            rawByID = snapshotRaw
            publish()
            onError?(failure)
            throw failure
        }
    }

    // MARK: - v5's direct mutations
    //
    // v5 exposed these on its controller; they belong on the store, so the SwiftUI toolkit
    // sharing it sees the same list — which is the point of one store for both toolkits
    // (G19). Each routes through the handler the corresponding Kit event already uses, so a
    // mutation made by hand and one made by another screen land identically.

    /// Android's `refreshList` (VM:210): re-fetch the first page, keeping the rows on screen
    /// until it lands. v5's `isRefresh = true`.
    public func refreshList() {
        Task { await refreshKeepingRows() }
    }

    /// Put a conversation into the list, or move it if it is already there — v5's `insert`.
    public func insert(_ conversation: CometChatSDK.Conversation) {
        updateConversation(conversation, isActionMessage: false)
    }

    /// Merge a conversation's counts and last message into the row already shown — v5's
    /// `update`. A conversation the list does not hold is ignored, as Android's
    /// `mergeConversationUpdate` ignores it.
    public func update(_ conversation: CometChatSDK.Conversation) {
        mergeConversationUpdate(conversation)
    }

    /// Drop a conversation from the list, without calling the server — v5's `remove`. Use
    /// ``delete(_:)`` to delete it for real.
    public func remove(_ conversation: CometChatSDK.Conversation) {
        removeConversation(id: conversation.conversationId)
    }

    /// Empty the list — v5's `clearList`.
    public func clearList() {
        conversations = []
        rawByID = [:]
        publish()
    }

    // MARK: - Pinning

    /// Whether the app may pin conversations at all.
    ///
    /// The SDK answers from the app settings it fetched at login, so it is `false` until those
    /// have arrived **and** the flag is not part of the settings cache-busting hash (SDK doc
    /// comment). Read it at render time, never once at init, or an affordance that should be
    /// there is permanently missing.
    public var isPinConversationEnabled: Bool { pinEnabled() }

    /// Injectable so a test can decide without app settings.
    var pinEnabled: () -> Bool = { CometChat.isPinConversationEnabled() }

    /// The pin endpoints, as seams — a test drives the echo and the limit error without a
    /// session, exactly as it drives `fetchConversationForEvent`.
    var pinConversation: (String, CometChat.ConversationType) async
        -> SDKBox<Result<CometChatSDK.Conversation, CometChatError>> = {
            await ConversationsStore.pinConversation(with: $0, type: SDKBox($1))
        }
    var unpinConversation: (String, CometChat.ConversationType) async
        -> SDKBox<Result<CometChatSDK.Conversation, CometChatError>> = {
            await ConversationsStore.unpinConversation(with: $0, type: SDKBox($1))
        }
    /// The delete endpoint, as a seam: `nil` when the server deleted it, else its error.
    var deleteConversation: (String, CometChat.ConversationType) async -> SDKBox<CometChatError?> = {
        await ConversationsStore.deleteConversation(with: $0, type: SDKBox($1))
    }

    /// Pin a conversation — Android `pinConversation` (VM:272–293).
    ///
    /// Pinning is immediate on Android, with no confirmation, and the echo the server returns
    /// is what moves the row. A failure throws: the pin limit comes back as
    /// `ERR_PIN_CONVERSATION_LIMIT_REACHED` with the cap in `errorParams["limit"]`, which the
    /// toast reads (C:455–468, android-bugs C14).
    public func pin(_ conversation: ChatConversation) async throws {
        try await setPinned(conversation, pinned: true)
    }

    /// Unpin a conversation — Android `unpinConversation` (VM:299–315).
    public func unpin(_ conversation: ChatConversation) async throws {
        try await setPinned(conversation, pinned: false)
    }

    private func setPinned(_ conversation: ChatConversation, pinned: Bool) async throws {
        let (with, type) = Self.target(of: conversation)
        let result = pinned
            ? await pinConversation(with, type)
            : await unpinConversation(with, type)

        switch result.value {
        case .success(let updated):
            // The same helpers the SDK's own echo runs through, and they are idempotent — the
            // acting device gets both and lands in the same place twice (VM:583–588).
            if pinned { applyConversationPinned(updated) } else { applyConversationUnpinned(updated) }
        case .failure(let error):
            onError?(error)
            throw error
        }
    }

    /// Android `applyConversationPinned` (VM:325–331): the row moves to index 0 carrying the
    /// pin state from the response, and a conversation this list has not loaded is inserted as
    /// delivered — a pin made elsewhere has to surface it.
    private func applyConversationPinned(_ updated: CometChatSDK.Conversation) {
        guard let id = updated.conversationId else { return }
        let existing = conversations.firstIndex { $0.id == id }
        let raw: CometChatSDK.Conversation
        if existing != nil, let held = rawByID[id] {
            raw = withPinState(held, from: updated)
        } else {
            raw = updated
        }
        guard let mapped = mapRow(raw) else { return }
        if let existing { conversations.remove(at: existing) }
        conversations.insert(mapped, at: 0)
        rawByID[id] = raw
        publish()
    }

    /// Android `applyConversationUnpinned` (VM:338–349) moves the row out of the pinned block —
    /// leaving it would strand an unpinned row there — but to the **top** of the unpinned rows,
    /// above conversations with newer messages, until the next fetch. iOS puts it where that
    /// fetch would: its natural place by `updatedAt` (android-bugs C26, QA ENG-40696/40697).
    ///
    /// The server orders unpinned rows by the conversation's `updatedAt`, which a pin never
    /// touches (pins live in their own table), so the time the row already carries is the key.
    /// The unpin response carries the server's `updatedAt` as well; it is taken when newer. A
    /// realtime unpin carries none (0), so the row's own decides — and the acting device, which
    /// receives both the response and that echo, lands on the same index twice.
    ///
    /// A conversation the list does not hold is ignored — there is nothing to reposition.
    private func applyConversationUnpinned(_ updated: CometChatSDK.Conversation) {
        guard let id = updated.conversationId,
              let existing = conversations.firstIndex(where: { $0.id == id }),
              let held = rawByID[id] else { return }
        let raw = withPinState(held, from: updated)
        if updated.updatedAt > raw.updatedAt { raw.updatedAt = updated.updatedAt }
        guard let mapped = mapRow(raw) else { return }
        conversations.remove(at: existing)
        conversations.insert(mapped, at: unpinnedSlot(for: mapped.updatedAt))
        rawByID[id] = raw
        publish()
    }

    /// Where an unpinned row updated at `updatedAt` belongs: before the first unpinned row that
    /// is **strictly older**.
    ///
    /// The key is `updatedAt` — the time each row shows, and the only one the SDK exposes. It is
    /// the per-user `conversation_user.updatedAt`, while the server's default order is the shared
    /// `conversations.updatedAt`; both are written on every message, so they agree except where
    /// something touched only one. A row a live message moved up carries that message's time
    /// (`getConversationFromMessage`); a conversation with no last message still carries the
    /// server's.
    ///
    /// - A **tie** goes below the rows already shown with the same time. The server's default
    ///   order has no tiebreak, so a refresh could give either; this one moves nothing else.
    /// - When no loaded row is older, the natural place is **past the loaded page** and the row
    ///   is kept at the end of the loaded rows rather than dropped. The server pages by offset
    ///   and spends the pinned set first (chat-api `ConversationCore::getConversations`), so
    ///   after an unpin its next page starts one row later than before — it counts this row as
    ///   already delivered. Kept, the list and that offset agree; dropped, the next page would
    ///   start just past it and it would not come back until a refresh. A later page that
    ///   repeats it is deduplicated by `merge`.
    private func unpinnedSlot(for updatedAt: Date) -> Int {
        conversations[firstUnpinnedIndex...].firstIndex { !$0.isPinned && $0.updatedAt < updatedAt }
            ?? conversations.count
    }

    /// Android `withPinState` (VM:356–362): copy **only** the two pin fields onto the
    /// conversation already held.
    ///
    /// The response is built by the SDK from the pin endpoint's payload alone, so every field
    /// that endpoint omits comes back at its default rather than at the value the fetched
    /// conversation carried. Swapping it in wholesale silently drops state — most visibly a
    /// group's `hasJoined`, which defaults to false and makes an unpinned group open with the
    /// composer replaced by the "no longer a member" notice.
    private func withPinState(_ held: CometChatSDK.Conversation,
                              from response: CometChatSDK.Conversation) -> CometChatSDK.Conversation {
        held.pinnedAt = response.pinnedAt
        held.pinnedBy = response.pinnedBy
        return held
    }

    /// The uid or guid the pin, unpin and delete endpoints identify a conversation by.
    static func target(of conversation: ChatConversation)
        -> (String, CometChat.ConversationType) {
        switch conversation.kind {
        case .user(let u):  return (u.id, .user)
        case .group(let g): return (g.id, .group)
        }
    }
}

// MARK: - Kit events

/// Android's `addLocalEventListeners` (`CometChatConversationsViewModel.kt:819`):
/// what this user did elsewhere in the Kit, which the SDK does not report back.
/// Each reaction is Android's; the line cited is the handler it copies.
extension ConversationsStore {

    /// SDK conversation settings, read per event as Android reads them
    /// (`CometChatUIKit.getConversationUpdateSettings().shouldUpdateOn…`).
    struct UpdateSettings: Sendable {
        var callActivities: Bool
        var groupActions: Bool
        var customMessages: Bool
        var messageReplies: Bool

        static var live: UpdateSettings {
            let settings = CometChat.getConversationUpdateSettings()
            return UpdateSettings(callActivities: settings.callActivities,
                                  groupActions: settings.groupActions,
                                  customMessages: settings.customMessages,
                                  messageReplies: settings.messageReplies)
        }
    }

    func subscribeToKitEvents() {
        let conversationEvents = events.conversationEvents
        let groupEvents = events.groupEvents
        let userEvents = events.userEvents
        let messageEvents = events.messageEvents
        let callEvents = events.callEvents
        busSubscriptions.add(Task { [weak self] in
            for await event in conversationEvents { self?.handle(event) }
        })
        busSubscriptions.add(Task { [weak self] in
            for await event in groupEvents { self?.handle(event) }
        })
        busSubscriptions.add(Task { [weak self] in
            for await event in userEvents { self?.handle(event) }
        })
        busSubscriptions.add(Task { [weak self] in
            for await event in messageEvents { self?.handle(event) }
        })
        busSubscriptions.add(Task { [weak self] in
            for await event in callEvents { self?.handle(event) }
        })
    }

    func handle(_ event: CometChatConversationEvent) {
        switch event {
        case .conversationDeleted(let conversation):
            removeConversation(id: conversation.conversationId)
        case .conversationUpdated(let conversation):
            mergeConversationUpdate(conversation)
        }
    }

    func handle(_ event: CometChatGroupEvent) {
        switch event {
        case .groupDeleted(let group), .groupLeft(_, _, let group):
            removeGroup(guid: group.guid)
        case .memberJoined(_, let group), .ownershipChanged(let group, _):
            updateGroup(group)
        case .membersAdded(_, _, let group, _), .memberKicked(_, _, _, let group),
             .memberBanned(_, _, _, let group), .memberUnbanned(_, _, _, let group),
             .memberScopeChanged(_, _, _, _, let group):
            // Android refetches because a locally built action has no id or text.
            updateGroup(group)
            let guid = group.guid
            Task { await self.refreshFromServer(with: guid, type: .group) }
        case .groupCreated:
            Task { await self.refreshKeepingRows() }
        }
    }

    func handle(_ event: CometChatUserEvent) {
        switch event {
        case .userBlocked(let user):
            removeUser(uid: user.uid)
        case .userUnblocked(let user):
            updateUser(user)
        }
    }

    func handle(_ event: CometChatMessageEvent) {
        switch event {
        case .messageSent(let message, .success):
            checkAndUpdateConversation(message, markAsDeliver: false)
        case .messageEdited(let message, .success), .messageDeleted(let message):
            updateLastMessageInPlace(message)
        case .messageRead(let message):
            setUnreadCount(0, conversationID: message.conversationId)
        case .textMessageReceived(let message):
            checkAndUpdateConversation(message, markAsDeliver: true)
        case .mediaMessageReceived(let message):
            checkAndUpdateConversation(message, markAsDeliver: true)
        case .customMessageReceived(let message):
            checkAndUpdateConversation(message, markAsDeliver: true)
        default:
            break
        }
    }

    func handle(_ event: CometChatCallEvent) {
        guard updateSettings().callActivities else { return }
        switch event {
        case .outgoingCall(let call), .callAccepted(let call), .callRejected(let call), .callEnded(let call):
            updateConversationWithCall(call)
        }
    }

    // MARK: Android's helpers

    /// Android `checkAndUpdateConversation` → `handleMessageUpdate` →
    /// `updateMessageDeliveryStatus` (VM:1430–1455). One entry point for both the SDK
    /// delegates and the Kit bus, so the two can no longer disagree.
    func checkAndUpdateConversation(_ message: BaseMessage, markAsDeliver: Bool) {
        if policy.isThreadedMessage(message), !updateSettings().messageReplies { return }
        if let custom = message as? CustomMessage,
           !shouldUpdateForCustomMessage(custom) { return }
        if markAsDeliver {
            // Android `processMessage` (VM:1480): mark delivered, rebuild the row, sound.
            markAsDeliveredInternally(message)
            if let conversation = conversationFromMessage(message) {
                updateConversation(conversation, isActionMessage: false)
            }
            // Android plays the sound here and nowhere else — not on receipts, edits,
            // deletes, group actions or calls (G1). It does not check the sender either, so
            // our own message echoed from another device sounds on iOS too (android-bugs C1).
            if !disableSoundForMessages { playSound(customSoundForMessages) }
        } else if let conversation = conversationFromMessage(message) {
            updateConversation(conversation, isActionMessage: false)
        }
    }

    /// Android `shouldUpdateConversationForCustomMessage` (VM:445–448): the policy hook, OR
    /// the SDK's custom-message setting. The policy's own default answers the first half
    /// (Android's `willUpdateIncrementUnreadCount`), which is why the two are combined here
    /// rather than inside the policy — the setting is a seam a test can replace (G21).
    private func shouldUpdateForCustomMessage(_ message: CustomMessage) -> Bool {
        policy.shouldIncrementUnreadCount(message)
            || updateSettings().customMessages
            || policy.shouldUpdateForCustomMessage(message)
    }

    /// Android `markAsDeliverInternally` (VM:1500–1507): never for our own message.
    private func markAsDeliveredInternally(_ message: BaseMessage) {
        guard let currentUserUID, let sender = message.sender?.uid,
              sender.lowercased() != currentUserUID.lowercased() else { return }
        markAsDelivered(message)
    }

    /// Android `updateDeliveredReceipts` (VM:981–1019): patch `deliveredAt` on the row whose
    /// last message the receipt names, in place. A 1:1 row matches on the receipt's sender; a
    /// group row only on `deliveredToAll`, because a single member's delivery says nothing
    /// about the group.
    private func updateDeliveredReceipts(_ receipt: MessageReceiptEvent) {
        patchReceipts(receipt,
                      clearsUnreadWhenFromMe: false,
                      groupReceiptMatches: { receipt.kind == .deliveredToAll },
                      patch: { last in
            guard last.deliveredAt == 0 else { return false }
            last.deliveredAt = receipt.deliveredAt
            return true
        })
    }

    /// Android `updateReadReceipts` (VM:1031–1100): patch `readAt` the same way and, when the
    /// receipt is our own (we read the chat on another device), clear the unread count.
    private func updateReadReceipts(_ receipt: MessageReceiptEvent) {
        patchReceipts(receipt,
                      clearsUnreadWhenFromMe: true,
                      groupReceiptMatches: { receipt.kind == .readByAll },
                      patch: { last in
            guard last.readAt == 0 else { return false }
            last.readAt = receipt.readAt
            return true
        })
    }

    /// The shape both receipt handlers share.
    ///
    /// - Parameters:
    ///   - patch: stamps the timestamp on the row's last message; `false` when it was already
    ///     stamped, which leaves the row alone.
    ///   - groupReceiptMatches: the per-receipt-type gate for a group row.
    ///   - clearsUnreadWhenFromMe: clears the unread count on our own READ receipt, on the
    ///     row the receipt names **and on no other**.
    ///
    ///     **Deliberate divergence from Android (android-bugs C16).** Android's `else if
    ///     (isReceiptFromLoggedInUser)` hangs off the OUTER branch of the group case
    ///     (VM:1089–1093), so reading one group chat on another device blanked the badge of
    ///     every row that was *not* that group — every unrelated 1:1 chat included — while
    ///     leaving the group's own badge where it was. Exactly inverted, and visible to anyone
    ///     signed in on two devices. v5 scopes the clear to the matching row
    ///     (`ConversationViewModel + MessageEventListener.swift:168–172`), which is what this
    ///     does; Ashfaq took the divergence on 2026-10-05 after seeing it rendered.
    ///
    ///     Two details where v5 is deliberately *not* followed to the letter: v5 clears on any
    ///     `.read` receipt whatever its sender, which would let the other party's read receipt
    ///     blank our own badge, so Android's `isReceiptFromLoggedInUser` guard is kept; and v5
    ///     gates the clear on `receiptType == .read` alone, which never fires for a group and
    ///     would leave a group we just read elsewhere still badged — which is the case this
    ///     fix exists for.
    private func patchReceipts(_ receipt: MessageReceiptEvent,
                               clearsUnreadWhenFromMe: Bool,
                               groupReceiptMatches: () -> Bool,
                               patch: (BaseMessage) -> Bool) {
        let fromMe = currentUserUID != nil
            && receipt.senderUID?.lowercased() == currentUserUID?.lowercased()
        var changed = false

        for (index, row) in conversations.enumerated() {
            guard let raw = rawByID[row.id] else { continue }
            let last = raw.lastMessage
            // Compared as NUMBERS. The SDK hands out `messageId` as a string, so a string
            // comparison would miss on any zero-padded id ("007" != "7").
            let namesLastMessage = last != nil && last!.id == receipt.messageID

            let matchesRow: Bool
            if !receipt.receiverIsGroup {
                // **Either end identifies the row (android-bugs C17, fixed).** A receipt from
                // the counterparty names us as the receiver and the row by its sender; our
                // own — sent when we read the chat on another device — names the row by its
                // RECEIVER. Android matches only the first, which is what made its "clear the
                // unread count" step dead code for 1:1 chats: the badge sat there until the
                // next fetch. v5 matches both ends (`ConversationViewModel +
                // MessageEventListener.swift:138–147`), and so do we.
                //
                // The widened match also lets the tick patch run on our own receipt, stamping
                // `readAt`/`deliveredAt` on the row's last message. That is inert when the
                // last message is theirs, because a receipt only renders for ours.
                let uid = (raw.conversationWith as? CometChatSDK.User)?.uid
                matchesRow = raw.conversationType == .user && uid != nil
                    && (receipt.senderUID == uid || receipt.receiverID == uid)
            } else {
                // The group gate reads the event's KIND, not the SDK object's `receiptType`:
                // `deliveredToAll` / `readByAll` now arrive on their own callbacks.
                matchesRow = raw.conversationType == .group && groupReceiptMatches()
                    && receipt.receiverID == (raw.conversationWith as? CometChatSDK.Group)?.guid
            }

            // One shape for both receiver types, and every step scoped to the row the
            // receipt names — a row it does not name is never touched. See
            // `clearsUnreadWhenFromMe` above for what Android does here instead, and why.
            var touched = false
            if matchesRow {
                if let last, namesLastMessage, patch(last) {
                    raw.lastMessage = last
                    touched = true
                }
                if clearsUnreadWhenFromMe, fromMe, raw.unreadMessageCount != 0 {
                    raw.unreadMessageCount = 0
                    touched = true
                }
            }

            if touched {
                replace(at: index, with: raw, publishing: false)
                changed = true
            }
        }
        // One publish for the pass, and **no scroll token**: a receipt changes a tick, it does
        // not resurface the row (G3).
        if changed { publish() }
    }

    /// Android `updateConversationForGroupAction` (VM:1312–1336) with the per-callback
    /// preparation its listeners do before calling it (VM:674–758).
    private func updateConversationForGroupAction(_ action: ActionMessage,
                                                  _ group: CometChatSDK.Group,
                                                  _ kind: SDKEvent.GroupAction,
                                                  affectsMe: Bool) {
        // Android's conversations listener does not override `onGroupMemberUnbanned`
        // (VM:674–758 has no such callback); the event exists for the groups list.
        if case .unbanned = kind { return }

        // Android's null-safety guard: `getConversationFromMessage` can crash on an action
        // with no receiver (VM:1316).
        guard !action.receiverUid.isEmpty else { return }

        switch kind {
        case .added:
            // Android prefers the group already in the list, which carries the fuller object;
            // otherwise it marks the group joined as a participant (VM:700–722).
            if affectsMe {
                group.scope = .participant
                group.hasJoined = true
                action.actionFor = group
            } else {
                action.actionFor = joinedGroup(guid: group.guid) ?? {
                    group.scope = .participant
                    group.hasJoined = true
                    return group
                }()
            }
        case .scopeChanged(let scope):
            // Our own promotion also rewrites the group held behind the row (VM:733–737).
            if affectsMe {
                group.scope = Self.scope(scope) ?? group.scope
                group.hasJoined = true
                updateGroup(group)
            }
        case .joined, .left, .kicked, .banned, .unbanned:
            break
        }

        // Only leaving, being kicked or being banned removes the row, and only when it is us
        // (VM:684–754: `onGroupMemberJoined` passes `false` even for our own join).
        let removesMe: Bool
        switch kind {
        case .left, .kicked, .banned: removesMe = affectsMe
        case .joined, .added, .scopeChanged, .unbanned: removesMe = false
        }

        guard let conversation = conversationFromMessage(action) else { return }
        if removesMe {
            removeConversation(id: conversation.conversationId)
        } else if updateSettings().groupActions {
            updateConversation(conversation, isActionMessage: true)
        }
    }

    /// The SDK's scope type from the string the delegate reports. Android compares against
    /// `CometChatConstants.SCOPE_*`, which are these same three words.
    private static func scope(_ raw: String) -> CometChatSDK.CometChat.GroupMemberScopeType? {
        switch raw.lowercased() {
        case "admin":       return .admin
        case "moderator":   return .moderator
        case "participant": return .participant
        default:            return nil
        }
    }

    /// The group behind a row, when the list already holds it (Android
    /// `getGroupFromConversation`).
    private func joinedGroup(guid: String) -> CometChatSDK.Group? {
        for row in conversations {
            guard case .group(let g) = row.kind, g.id == guid else { continue }
            return rawByID[row.id]?.conversationWith as? CometChatSDK.Group
        }
        return nil
    }

    /// Android `updateConversationWithCall` (VM:1344–1360).
    private func updateConversationWithCall(_ call: Call) {
        guard !call.receiverUid.isEmpty else { return }
        guard let conversation = conversationFromMessage(call) else { return }
        updateConversation(conversation, isActionMessage: false)
    }

    /// An edited or deleted message: the row whose last message it is shows the new version where
    /// it stands — no move, no scroll, no unread change, no sound. An edit or delete of any older
    /// message changes no row (uikit-ios#1483 F9; Android moves the row and shows the old message).
    func updateLastMessageInPlace(_ message: BaseMessage) {
        guard let id = conversationFromMessage(message)?.conversationId,
              let index = conversations.firstIndex(where: { $0.id == id }),
              let raw = rawByID[id], let last = raw.lastMessage, last.id == message.id else { return }
        raw.lastMessage = message
        replace(at: index, with: raw, publishing: true)
    }

    /// Android `updateConversation` (:1544): replace-and-move-to-top, or insert.
    func updateConversation(_ conversation: CometChatSDK.Conversation, isActionMessage: Bool) {
        guard let lastMessage = conversation.lastMessage, let id = conversation.conversationId else { return }
        let sentByMe = currentUserUID != nil
            && lastMessage.sender?.uid?.lowercased() == currentUserUID?.lowercased()

        let unread: Int
        if let index = conversations.firstIndex(where: { $0.id == id }) {
            let old = conversations[index]
            let oldRaw = rawByID[id]
            // Android keeps the row's counterparty and recomputes only the count.
            if let with = oldRaw?.conversationWith { conversation.conversationWith = with }
            // `getConversationFromMessage` never carries per-user pin state, so without this
            // the pin is lost the moment a message arrives (VM:1573–1576).
            if let oldRaw {
                conversation.pinnedAt = oldRaw.pinnedAt
                conversation.pinnedBy = oldRaw.pinnedBy
            }
            if isActionMessage || sentByMe {
                unread = old.unreadCount
            } else if oldRaw?.lastMessage?.id != lastMessage.id && lastMessage.readAt == 0 {
                unread = old.unreadCount + 1
            } else {
                unread = old.unreadCount
            }
        } else {
            guard isAddToConversationList(conversation) else { return }
            unread = (!sentByMe && !isActionMessage && !(lastMessage is ActionMessage)) ? 1 : 0
        }
        conversation.unreadMessageCount = unread
        guard let mapped = mapRow(conversation) else { return }
        upsertToTop(mapped, raw: conversation)
        publish()
        // A pinned row updating in place does not resurface, so it does not ask for a scroll
        // (VM:1597–1598).
        if !mapped.isPinned { scrollToTopToken += 1 }
    }

    /// Android `isAddToConversationList`: the request's conversation-type filter.
    private func isAddToConversationList(_ conversation: CometChatSDK.Conversation) -> Bool {
        let filter = makeBuilder().build().conversationType
        switch filter {
        case .user: return conversation.conversationType == .user
        case .group: return conversation.conversationType == .group
        default: return true
        }
    }

    /// Android `refreshConversationFromServer`.
    private func refreshFromServer(with id: String, type: CometChat.ConversationType) async {
        guard let conversation = await fetchConversationForEvent(id, type).value,
              conversation.lastMessage != nil else { return }
        updateConversation(conversation, isActionMessage: true)
    }

    /// Android `refreshList`: the rows stay until the new list arrives. Returns once the reload's
    /// first page has landed or failed, which is when pull to refresh ends its indicator.
    ///
    /// A page already in flight (a load-more, a reconnect's refresh) is waited out first:
    /// `loadMore()` would otherwise return at once, ending the pull straight away, and that page,
    /// fetched for the old cursor, would replace the list instead of the first one.
    package func refreshKeepingRows() async {
        guard !isSeeded else { return }
        while isFetching {
            await withCheckedContinuation { pageWaiters.append($0) }
        }
        await refresh(showingLoadingState: conversations.isEmpty)
        scrollToTopToken += 1
    }

    /// Android `updateConversationInList` + `mergeConversationUpdate` (:1170, :1860):
    /// in place, only for a row already shown.
    func mergeConversationUpdate(_ update: CometChatSDK.Conversation) {
        guard let id = update.conversationId,
              let index = conversations.firstIndex(where: { $0.id == id }),
              let existing = rawByID[id] else { return }
        existing.unreadMessageCount = update.unreadMessageCount
        existing.unreadMentionsCount = update.unreadMentionsCount
        existing.lastReadMessageId = update.lastReadMessageId
        existing.latestMessageId = update.latestMessageId
        if let with = update.conversationWith { existing.conversationWith = with }
        if let last = update.lastMessage { existing.lastMessage = last }
        if let tags = update.tags { existing.tags = tags }
        if update.updatedAt > 0 { existing.updatedAt = update.updatedAt }
        replace(at: index, with: existing)
    }

    func removeConversation(id: String?) {
        guard let id else { return }
        conversations.removeAll { $0.id == id }
        rawByID[id] = nil
        publish()
    }

    private func removeGroup(guid: String) {
        let ids = conversations.filter { if case .group(let g) = $0.kind { g.id == guid } else { false } }.map(\.id)
        ids.forEach { rawByID[$0] = nil }
        conversations.removeAll { ids.contains($0.id) }
        publish()
    }

    private func removeUser(uid: String?) {
        guard let uid else { return }
        let ids = conversations.filter { if case .user(let u) = $0.kind { u.id == uid } else { false } }.map(\.id)
        ids.forEach { rawByID[$0] = nil }
        conversations.removeAll { ids.contains($0.id) }
        publish()
    }

    /// Android `updateGroupInConversation`.
    private func updateGroup(_ group: CometChatSDK.Group) {
        for (index, row) in conversations.enumerated() {
            guard case .group(let g) = row.kind, g.id == group.guid, let raw = rawByID[row.id] else { continue }
            raw.conversationWith = group
            replace(at: index, with: raw)
        }
    }

    /// Android `updateUserStatus` (VM:1227-1245) — presence, and an unblock from the Kit bus.
    private func updateUser(_ user: CometChatSDK.User) {
        for (index, row) in conversations.enumerated() {
            guard case .user(let u) = row.kind, u.id == user.uid, let raw = rawByID[row.id] else { continue }
            raw.conversationWith = user
            replace(at: index, with: raw)
        }
    }

    /// Android `clearUnreadCountForMessage`.
    private func setUnreadCount(_ count: Int, conversationID: String) {
        guard let index = conversations.firstIndex(where: { $0.id == conversationID }),
              let raw = rawByID[conversationID] else { return }
        raw.unreadMessageCount = count
        replace(at: index, with: raw)
    }

    /// Re-maps a held SDK conversation into its row, in place, keeping who is typing.
    ///
    /// - Parameter publishing: `false` when the caller is walking the whole list and will
    ///   publish once at the end — a receipt pass over 30 rows would otherwise publish 30
    ///   times, and every one of them rebuilds the rendered list.
    private func replace(at index: Int, with raw: CometChatSDK.Conversation,
                         publishing: Bool = true) {
        guard let mapped = mapRow(raw) else { return }
        conversations[index] = mapped
        rawByID[mapped.id] = raw
        if publishing { publish() }
    }

    /// The one way an SDK conversation becomes a row here: the mapper, with this list's formatter
    /// chain — so the fetch and every realtime re-map agree about what a mention reads as.
    func mapRow(_ raw: CometChatSDK.Conversation) -> ChatConversation? {
        ConversationMapper.map(raw, currentUserUID: currentUserUID,
                               textFormatters: effectiveTextFormatters)
    }

    /// Every loaded row re-mapped through the current chain — the formatters changed. Android's
    /// adapter re-binds with the new list (`setTextFormatters`, K:1190–1192). A seeded row has no
    /// SDK conversation behind it and keeps what it was given.
    func remapAll() {
        guard !conversations.isEmpty else { return }
        for index in conversations.indices {
            guard let raw = rawByID[conversations[index].id] else { continue }
            replace(at: index, with: raw, publishing: false)
        }
        publish()
    }
}

/// Tasks cancelled together when their owner goes away.
final class TaskBag: @unchecked Sendable {
    private let lock = NSLock()
    private var tasks: [Task<Void, Never>] = []

    func add(_ task: Task<Void, Never>) { lock.withLock { tasks.append(task) } }

    /// Cancel every task now, and forget them.
    func cancelAll() {
        let cancelled = lock.withLock { () -> [Task<Void, Never>] in
            defer { tasks = [] }
            return tasks
        }
        cancelled.forEach { $0.cancel() }
    }

    deinit { tasks.forEach { $0.cancel() } }
}

// MARK: - SDK bridges

/// All of these are `nonisolated` **deliberately**.
///
/// The SDK calls back on a background queue. A continuation closure written
/// inside a `@MainActor` type inherits that isolation, Swift 6 emits an executor
/// check, and the process traps with
/// `BUG IN CLIENT OF LIBDISPATCH: Block was expected to execute on queue
/// [com.apple.main-thread]`. It is a crash, not a warning, and it only appears
/// when the callback actually lands off-main — so it survives every compile and
/// dies on first run against a real server.
///
/// Keep every SDK bridge non-isolated, return a `Sendable` box, and let the
/// caller hop back.
extension ConversationsStore {

    nonisolated static func fetchConversation(
        with: String, type: SDKBox<CometChat.ConversationType>
    ) async -> SDKBox<CometChatSDK.Conversation?> {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.getConversation(conversationWith: with, conversationType: type.value) { conversation in
                resumed.once { continuation.resume(returning: SDKBox(conversation)) }
            } onError: { _ in
                resumed.once { continuation.resume(returning: SDKBox(nil)) }
            }
        }
    }

    /// The pin endpoints answer with the updated conversation or an exception; the result is
    /// boxed because neither crosses an actor boundary on its own.
    nonisolated static func pinConversation(
        with: String, type: SDKBox<CometChat.ConversationType>
    ) async -> SDKBox<Result<CometChatSDK.Conversation, CometChatError>> {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.pinConversation(conversationWith: with, conversationType: type.value) { updated in
                resumed.once { continuation.resume(returning: SDKBox(.success(updated))) }
            } onError: { error in
                resumed.once { continuation.resume(returning: SDKBox(.failure(CometChatError(error)))) }
            }
        }
    }

    nonisolated static func unpinConversation(
        with: String, type: SDKBox<CometChat.ConversationType>
    ) async -> SDKBox<Result<CometChatSDK.Conversation, CometChatError>> {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.unpinConversation(conversationWith: with, conversationType: type.value) { updated in
                resumed.once { continuation.resume(returning: SDKBox(.success(updated))) }
            } onError: { error in
                resumed.once { continuation.resume(returning: SDKBox(.failure(CometChatError(error)))) }
            }
        }
    }

    nonisolated static func deleteConversation(
        with: String, type: SDKBox<CometChat.ConversationType>
    ) async -> SDKBox<CometChatError?> {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.deleteConversation(conversationWith: with, conversationType: type.value) { _ in
                resumed.once { continuation.resume(returning: SDKBox(nil)) }
            } onError: { error in
                resumed.once { continuation.resume(returning: SDKBox(CometChatError(error))) }
            }
        }
    }
}

// MARK: - Value-type conveniences

private extension ChatConversation {
    func settingTyping(_ typing: TypingState?) -> Self {
        Self(id: id, kind: kind, title: title, avatarURL: avatarURL,
             lastMessage: lastMessage, unreadCount: unreadCount, updatedAt: updatedAt,
             typing: typing, receipt: receipt, isMuted: isMuted,
             pinnedAt: pinnedAt, pinnedBy: pinnedBy)
    }

    func settingPresence(uid: String, isOnline: Bool) -> Self {
        guard case .user(let u) = kind, u.id == uid else { return self }
        let updated = ChatUser(id: u.id, name: u.name,
                                       avatarURL: u.avatarURL, isOnline: isOnline)
        return Self(id: id, kind: .user(updated), title: title, avatarURL: avatarURL,
                    lastMessage: lastMessage, unreadCount: unreadCount, updatedAt: updatedAt,
                    typing: typing, receipt: receipt, isMuted: isMuted,
                    pinnedAt: pinnedAt, pinnedBy: pinnedBy)
    }
}

/// Guards a continuation against a callback API that fires twice.
/// `withCheckedContinuation` traps on double-resume — that is a crash, not a warning.
final class ResumeOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false

    func once(_ body: () -> Void) {
        lock.lock()
        let shouldRun = !done
        done = true
        lock.unlock()
        if shouldRun { body() }
    }
}
