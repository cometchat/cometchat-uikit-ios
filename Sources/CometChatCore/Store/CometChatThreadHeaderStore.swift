import Foundation
import Observation
import CometChatSDK

/// The thread header's live data — Android's `CometChatThreadHeaderViewModel`
/// (`chatuikit-core/…/viewmodel/CometChatThreadHeaderViewModel.kt` at fd4ae7b16, "VM"), handler for
/// handler, shared by both toolkits. `open`, as the view model is, with its three `open` methods.
///
/// The parent is handed in (``setParentMessage(_:)``) — the store fetches nothing. It then tracks:
///
/// * **Replies** — the count is **v5's**, not Android's (batch plan §6.1 A6): a reply to this parent
///   of every kind counts, text, media, custom, card and the interactive kinds (form, scheduler,
///   custom-interactive); mine count too, including the echo of one I sent from another device; my
///   send on this device counts at the Kit's `messageSent(.success)`. Each reply id counts once, so a
///   reply heard on the bus and on the socket counts once (the list's `ReplyLedger`). A deleted reply
///   **stays counted**, and an AI-assistant reply never counts (android-bugs.md TH-A5, TH-A12,
///   TH-A13, TH-A21, TH-A22).
/// * **The parent** — its edits (pin and save carried forward), its deletion (a tombstone; nothing
///   closes the thread), its receipts and its pin / save echoes, each republished as a new value so
///   the bubble re-renders; a reaction republishes it unchanged (TH-A4).
/// * **The bell** — the thread's subscription, from the parent and then the Kit's thread events, and
///   ``toggleThreadSubscription()`` through ``CometChatThreadSubscription``.
///
/// It listens with **one** message listener, `"<id>.message"`, whose proxy also forwards the SDK's
/// interactive messages — the header's alone; no other store's stream changes.
@MainActor
@Observable
open class CometChatThreadHeaderStore {

    // MARK: - Published state

    /// The parent as the SDK holds it — Android's `getCurrentParentMessage()`.
    public internal(set) var parent: BaseMessage?
    /// What the header renders.
    public internal(set) var state: ThreadHeaderState
    /// Whether reaction events are ignored — Android's `hideReaction` (VM `:106`); the toolkits set
    /// it with their `hideReactions`.
    public var hideReaction: Bool = false
    /// The toggle's outcome, shown by each toolkit and cleared with ``clearToast()``.
    public internal(set) var toast: CometChatToastMessage?
    /// Called after a toggle the server accepted, with the new state — never on a failure or a refused
    /// tap (Compose `CometChatThreadHeader.kt:483`; Kotlin `setOnThreadSubscriptionChange`).
    @ObservationIgnored public var onSubscriptionToggle: ((Bool) -> Void)?

    // MARK: - Set by the toolkits

    /// The formatters the parent's text runs through; `nil` is one mentions formatter, the list's
    /// default (Compose `:174-176`; Kotlin `:185-193`). Changing them re-maps the parent.
    package var textFormatters: [any CometChatTextFormatter]? {
        didSet { remapParent() }
    }
    /// Whose strings the parent carries — the list's rule (android-bugs.md L19).
    package var toolkit: MessageListToolkit = .swiftUI {
        didSet { remapParent() }
    }

    // MARK: - Internals

    /// `countedReplyIds` — the list's ledger, so one reply id counts once (§6.1 A6).
    @ObservationIgnored var replyLedger = MessageListRules.ReplyLedger()
    /// The thread-subscription utility — the Kit's shared one; a test gives its own.
    @ObservationIgnored var threadSubscription: ThreadSubscriptionEngine = CometChatThreadSubscription.engine
    @ObservationIgnored var proxy: SDKEventProxy?
    @ObservationIgnored let busSubscriptions = TaskBag()
    /// Work the store launched — kept so tests can await it.
    @ObservationIgnored var inFlight: [Task<Void, Never>] = []
    @ObservationIgnored private var defaultFormatters: [any CometChatTextFormatter]?
    @ObservationIgnored let events: CometChatEvents
    @ObservationIgnored let sdk: ThreadHeaderSDK
    @ObservationIgnored let enableListeners: Bool
    @ObservationIgnored let listenerID: String
    @ObservationIgnored let isSeeded: Bool

    // MARK: - Init

    /// The live store.
    ///
    /// - Parameters:
    ///   - enableListeners: Android's constructor flag (VM `:80`): `false` registers no SDK listener
    ///     and no Kit-bus subscription.
    ///   - events: the bus the store listens on; a test passes an isolated one.
    ///   - sdk: the SDK seam.
    public init(enableListeners: Bool = true, events: CometChatEvents = .shared, sdk: ThreadHeaderSDK = .live) {
        self.state = ThreadHeaderState()
        self.enableListeners = enableListeners
        self.events = events
        self.sdk = sdk
        self.listenerID = "ThreadHeader.\(UUID().uuidString)"
        self.isSeeded = false
    }

    /// A store pinned to `state`, with no session and no network — the Storybook's and the
    /// matrices'. **Inert**: no listener, no bus task, no toggle, and a parent handed in later
    /// changes nothing — a connected header over it shows the seeded state.
    public init(seeded state: ThreadHeaderState) {
        self.state = state
        self.enableListeners = false
        self.events = CometChatEvents()
        self.sdk = .inert
        self.listenerID = "ThreadHeader.seeded"
        self.isSeeded = true
    }

    deinit {
        // Android's `onCleared` (VM `:528-533`) removes the listener again — idempotent here
        // (android-bugs.md TH-A19). Not main-actor isolated; the SDK's removal is safe from any thread.
        if enableListeners && !isSeeded {
            CometChat.removeMessageListener("\(listenerID).message")
        }
    }

    // MARK: - Listeners (VM `:286-417`)

    /// Android's `addListener` (VM `:291-376`): the previous registration removed first, then **one**
    /// message listener, `"ThreadHeader.<uuid>.message"`. Its proxy forwards the SDK's interactive
    /// messages (`interactiveMessages: true`) so form, scheduler and custom-interactive replies count
    /// (batch plan §6.1 A6) — the header's proxy alone; every other store's stream is unchanged.
    open func addListener() {
        removeSDKListener()
        guard enableListeners, !isSeeded else { return }
        let proxy = SDKEventProxy(currentUserUID: sdk.loggedInUser()?.uid, messageEvents: true,
                                  interactiveMessages: true)
        proxy.onEvent = { [weak self] event in
            Task { @MainActor in self?.apply(event) }
        }
        self.proxy = proxy
        sdk.registerListeners(listenerID, proxy)
    }

    /// Android's `addLocalEventListeners` (VM `:380-402`): the Kit's message events — and the thread
    /// events, which Android's views collect themselves, so the parent is stamped whichever toolkit
    /// renders and whether or not the bell shows. Re-adding replaces the previous subscriptions.
    open func addLocalEventListeners() {
        busSubscriptions.cancelAll()
        guard enableListeners, !isSeeded else { return }
        let messageEvents = events.messageEvents
        let threadEvents = events.threadEvents
        busSubscriptions.add(Task { [weak self] in
            for await event in messageEvents {
                guard !Task.isCancelled, let self else { return }
                self.handle(event)
            }
        })
        busSubscriptions.add(Task { [weak self] in
            for await event in threadEvents {
                guard !Task.isCancelled, let self else { return }
                self.handle(event)
            }
        })
    }

    /// Android's `removeListener` (VM `:411-417`): the SDK listener and the bus subscriptions.
    /// Idempotent — a second call, and the release that follows, do nothing more (TH-A19).
    open func removeListener() {
        removeSDKListener()
        busSubscriptions.cancelAll()
    }

    func removeSDKListener() {
        guard proxy != nil else { return }
        sdk.registerListeners(listenerID, nil)
        proxy = nil
    }

    // MARK: - The parent (VM `:172-230`)

    /// Android's `setParentMessage` (VM `:172-182`): `nil` changes nothing; otherwise the parent is
    /// replaced (never accumulated), the count seeded from its `replyCount`, the bell from its flag
    /// and the gate. A parent with a different id starts a new reply ledger; the same parent handed in
    /// again (a refetch) keeps it, so a late echo of a reply already counted is not counted again.
    public func setParentMessage(_ message: BaseMessage?) {
        guard !isSeeded, let message else { return }
        if message.id != parent?.id { replyLedger.reset() }
        parent = message
        state.replyCount = message.replyCount
        state.parent = map(message)
        // Compose's bell seed (`:453-455`) and Kotlin's `refreshThreadSubscriptionControl`
        // (`:420-424`) — in the store, because both toolkits need it. A seed during an in-flight
        // toggle re-reads the message; the bus echo then corrects it (TH-A20).
        state.threadSubscribed = message.threadSubscribed
        state.isSubscriptionAvailable = threadSubscription.isAvailableForThread(message)
    }

    /// Android's `getCurrentParentMessage()` (VM `:187`).
    public func getCurrentParentMessage() -> BaseMessage? { parent }

    /// Android's `updateParentMessageInList` (VM `:205-230`): for the parent itself, the payload
    /// takes the held pin and save state when it lacks them (`PinSaveUtils.carryPinSaveForward`) and
    /// the held quote (``MessageCarryForward/quote(held:payload:)``),
    /// becomes the held parent, and is republished; for a reply, the held parent is republished
    /// unchanged. `nil`, or no parent yet, does nothing.
    public func updateParentMessageInList(_ message: BaseMessage?) {
        guard !isSeeded, let message, let held = parent else { return }
        if message.parentMessageId > 0 && message.parentMessageId == held.id {
            state.parent = map(held)
        }
        if message.id == held.id {
            if message !== held {
                // The carry-forward rule on the SDK objects (`MessageCarryForward.pinSave`): the held
                // pin travels when the payload is not pinned, the held save likewise.
                if held.pinnedAt > 0 && message.pinnedAt <= 0 {
                    message.pinnedAt = held.pinnedAt
                    message.pinnedBy = held.pinnedBy
                }
                if held.savedAt > 0 && message.savedAt <= 0 { message.savedAt = held.savedAt }
                // The quote travels too: an edited or reacted parent arrives without it.
                MessageCarryForward.quote(held: held, payload: message)
            }
            parent = message
            state.parent = map(message)
            state.threadSubscribed = message.threadSubscribed
        }
    }

    /// Whether a subscription control can show for `parent`'s thread — the feature is on and the
    /// parent has been sent (``CometChatThreadSubscription/isAvailableForThread(_:)``).
    public static func isAvailableForThread(_ parent: BaseMessage?) -> Bool {
        CometChatThreadSubscription.isAvailableForThread(parent)
    }

    /// Writes the bell's state over the parent's — Compose's `isSubscribed` seed (`:453-455`); a
    /// thread event then overrides it.
    package func seedSubscription(_ subscribed: Bool) {
        guard !isSeeded, state.threadSubscribed != subscribed else { return }
        state.threadSubscribed = subscribed
    }

    // MARK: - Toast

    /// Shows `text` as the header's toast — a new value each time, so the same text twice restarts.
    func showToast(_ text: String) {
        toast = CometChatToastMessage(text)
    }

    /// The toast has been shown — the presenter clears it.
    public func clearToast() {
        toast = nil
    }

    // MARK: - Helpers

    /// The parent as the list would map it, with the effective formatters.
    func map(_ message: BaseMessage) -> ChatMessage {
        let (formatters, mentionAllID) = effectiveFormatters()
        return MessageMapper.bubbleMessage(message, currentUserUID: sdk.loggedInUser()?.uid, formatters: formatters,
                                           mentionAllID: mentionAllID, toolkit: toolkit)
    }

    private func remapParent() {
        guard let parent else { return }
        state.parent = map(parent)
    }

    /// The list's rule: the given formatters with their mentions formatter's mention-all id; else
    /// one mentions formatter.
    private func effectiveFormatters() -> ([any CometChatTextFormatter], String?) {
        if let textFormatters {
            let mentions = textFormatters.lazy.compactMap { $0 as? CometChatMentionsFormatter }.first
            return (textFormatters, mentions.map { $0.disableMentionAll ? nil : $0.mentionAllId } ?? "all")
        }
        let formatters = defaultFormatters ?? [CometChatMentionsFormatter()]
        defaultFormatters = formatters
        let mentions = formatters.first as? CometChatMentionsFormatter
        return (formatters, mentions?.mentionAllId ?? "all")
    }

    /// Android's `viewModelScope.launch`.
    func launch(_ body: @escaping @MainActor () async -> Void) {
        inFlight.append(Task { @MainActor in await body() })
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
