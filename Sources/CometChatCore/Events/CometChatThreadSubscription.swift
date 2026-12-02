import Foundation
import CometChatSDK

/// Following a thread — Android's `object CometChatThreadSubscription`
/// (`core/utils/CometChatThreadSubscription.kt`), ported one-to-one.
///
/// **State lives on the message.** A surface reads `message.threadSubscribed`, which
/// the server sets on fetched messages, and applies
/// ``CometChatThreadEvent/subscriptionChanged(parentMessageId:subscribed:)`` after
/// that. Messages delivered in realtime arrive without the flag, so this utility
/// stamps them. Where a stamp and a later fetch disagree, the fetch wins.
///
/// It is the thread family's only emitter. It holds no subscription state of its
/// own — only the toggle guard: one toggle in flight per thread, none within 400 ms
/// of the last.
public enum CometChatThreadSubscription {

    /// How a ``toggle(_:currentlySubscribed:)`` ended — Android's `ToggleResult`.
    public enum ToggleResult: Equatable, Sendable {
        case success(parentMessageId: Int, subscribed: Bool)
        case failure(parentMessageId: Int, error: CometChatError)
    }

    /// Whether the feature is on — Android's `isSupported()`, which reads
    /// `CometChatUIKit.isThreadSubscriptionEnabled()`. On unless the app opted out
    /// at initialisation; on before initialisation too.
    @MainActor
    public static func isSupported() -> Bool { engine.isSupported() }

    /// Whether a subscription control can be shown for `parentMessage`'s thread:
    /// the feature is on and the parent has been sent. In one-to-one and group chats
    /// alike.
    @MainActor
    public static func isAvailableForThread(_ parentMessage: BaseMessage?) -> Bool {
        engine.isAvailableForThread(parentMessage)
    }

    /// The id of the thread `message` belongs to: its parent's id for a reply, its
    /// own id for a root.
    public static func threadRootId(_ message: BaseMessage) -> Int {
        message.parentMessageId != 0 ? message.parentMessageId : message.id
    }

    /// Flip the subscription for `message`'s thread — the only server write.
    ///
    /// The new state is published at once, then the server is called; on failure
    /// the old state is published back. Returns `nil`, and publishes nothing, when
    /// the call is refused: a toggle for this thread is in flight, ran less than
    /// 400 ms ago, or the thread has no id yet.
    @MainActor
    public static func toggle(_ message: BaseMessage, currentlySubscribed: Bool) async -> ToggleResult? {
        await engine.toggle(message, currentlySubscribed: currentlySubscribed)
    }

    /// Publish a subscription state that has already happened on the server.
    @MainActor
    public static func mirrorSubscribed(parentMessageId: Int, subscribed: Bool = true) {
        engine.mirrorSubscribed(parentMessageId: parentMessageId, subscribed: subscribed)
    }

    /// Case 2 and 4: this user sent `sentMessage`. Sending a reply subscribes the
    /// sender to its thread, so the reply is stamped and the thread published. A
    /// sent root is stamped only — its thread cannot be open anywhere yet.
    @MainActor
    public static func applyOwnMessageSent(_ sentMessage: BaseMessage) {
        engine.applyOwnMessageSent(sentMessage)
    }

    /// A message arrived in realtime. Called by every surface that shows messages.
    ///
    /// - this user's own root, relayed from another device: stamped;
    /// - this user's own reply, relayed: the reply and the held parent stamped, the
    ///   thread published;
    /// - a reply that mentions this user: the same;
    /// - any other reply: takes the held parent's flag, and nothing is published.
    @MainActor
    public static func applyIncomingMessageSubscription(
        _ message: BaseMessage,
        parentMessage: BaseMessage?,
        loggedInUserUID: String? = CometChat.getLoggedInUser()?.uid
    ) {
        engine.applyIncomingMessageSubscription(message, parentMessage: parentMessage,
                                                loggedInUserUID: loggedInUserUID)
    }

    /// A message was edited. An edit arrives without the flag, so it never clears
    /// what is already known; and an edited *reply* that now mentions this user
    /// subscribes them. A mention added to a root subscribes nobody.
    @MainActor
    public static func applyEditedMessageSubscription(
        _ editedMessage: BaseMessage,
        heldMessage: BaseMessage?,
        parentMessage: BaseMessage?,
        loggedInUserUID: String? = CometChat.getLoggedInUser()?.uid
    ) {
        engine.applyEditedMessageSubscription(editedMessage, heldMessage: heldMessage,
                                              parentMessage: parentMessage,
                                              loggedInUserUID: loggedInUserUID)
    }

    /// The instance behind the static API. Tests build their own; the UIKit
    /// toolkit's `withToggleSlot` shares its guard.
    @MainActor
    package static let engine = ThreadSubscriptionEngine()
}

/// The server calls the utility makes. Stubbed in tests.
struct ThreadSubscriptionServer: Sendable {
    var subscribe: @Sendable (_ parentMessageId: Int) async throws -> Void
    var unsubscribe: @Sendable (_ parentMessageId: Int) async throws -> Void

    /// A server that is never called — a seeded composer's.
    static let inert = ThreadSubscriptionServer(subscribe: { _ in }, unsubscribe: { _ in })

    static let live = ThreadSubscriptionServer(
        subscribe: { try await sdkCall($0, subscribing: true) },
        unsubscribe: { try await sdkCall($0, subscribing: false) })

    /// `nonisolated` for the reason `CometChatSession` gives: the SDK calls back on
    /// a background queue, and a main-actor continuation there traps.
    nonisolated private static func sdkCall(_ parentMessageId: Int, subscribing: Bool) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let resumed = ResumeOnce()
            let success: (String) -> Void = { _ in resumed.once { continuation.resume() } }
            let failure: (CometChatException) -> Void = { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            }
            if subscribing {
                CometChat.subscribeToThread(parentMessageId: parentMessageId, onSuccess: success, onError: failure)
            } else {
                CometChat.unsubscribeFromThread(parentMessageId: parentMessageId, onSuccess: success, onError: failure)
            }
        }
    }
}

/// Android's `CometChatThreadSubscription`, as an instance so a test can give it an
/// isolated bus, a stubbed server and a clock.
@MainActor
package final class ThreadSubscriptionEngine {

    /// Android's `TOGGLE_DEBOUNCE_MS`.
    static let toggleDebounceMilliseconds: Int64 = 400

    private let events: CometChatEvents
    private let server: ThreadSubscriptionServer
    private let now: () -> Int64
    private let enabled: () -> Bool

    private var inFlight: Set<Int> = []
    private var lastToggleAt: [Int: Int64] = [:]

    init(events: CometChatEvents = .shared,
         server: ThreadSubscriptionServer = .live,
         now: @escaping () -> Int64 = { Int64(Date().timeIntervalSince1970 * 1000) },
         enabled: @escaping () -> Bool = { CometChatSession.isThreadSubscriptionEnabled() }) {
        self.events = events
        self.server = server
        self.now = now
        self.enabled = enabled
    }

    func isSupported() -> Bool { enabled() }

    func isAvailableForThread(_ parentMessage: BaseMessage?) -> Bool {
        guard isSupported(), let parentMessage else { return false }
        return parentMessage.id > 0
    }

    // MARK: Case 1 — the toggle

    func toggle(_ message: BaseMessage, currentlySubscribed: Bool) async
        -> CometChatThreadSubscription.ToggleResult? {
        let rootId = CometChatThreadSubscription.threadRootId(message)
        guard beginToggle(rootId) else { return nil }

        let desired = !currentlySubscribed
        // Optimistic, as on Android: every surface flips now; undone below if the
        // server refuses.
        publish(rootId, desired)
        do {
            try await (desired ? server.subscribe : server.unsubscribe)(rootId)
            endToggle(rootId)
            return .success(parentMessageId: rootId, subscribed: desired)
        } catch {
            endToggle(rootId)
            publish(rootId, currentlySubscribed)
            return .failure(parentMessageId: rootId, error: error as? CometChatError ?? .unknown)
        }
    }

    /// Android's guard, in Android's order: refuse within the debounce of the last
    /// toggle's start, then refuse while one is in flight; otherwise prune and
    /// record. Shared with the UIKit toolkit's `withToggleSlot`.
    package func beginToggle(_ rootId: Int) -> Bool {
        guard rootId > 0 else { return false }
        let time = now()
        if time - (lastToggleAt[rootId] ?? 0) < Self.toggleDebounceMilliseconds { return false }
        guard inFlight.insert(rootId).inserted else { return false }
        lastToggleAt = lastToggleAt.filter { time - $0.value < Self.toggleDebounceMilliseconds }
        lastToggleAt[rootId] = time
        return true
    }

    package func endToggle(_ rootId: Int) {
        inFlight.remove(rootId)
    }

    /// The guard's debounce table. For tests.
    var recordedToggleTimes: [Int: Int64] { lastToggleAt }

    // MARK: Cases 2–5 — mirrors of what the server already did

    func mirrorSubscribed(parentMessageId: Int, subscribed: Bool = true) {
        guard parentMessageId > 0 else { return }
        publish(parentMessageId, subscribed)
    }

    func applyOwnMessageSent(_ sentMessage: BaseMessage) {
        let parentId = sentMessage.parentMessageId
        if parentId > 0 {
            sentMessage.threadSubscribed = true
            mirrorSubscribed(parentMessageId: parentId)
            return
        }
        if sentMessage.id > 0 { sentMessage.threadSubscribed = true }
    }

    func applyIncomingMessageSubscription(_ message: BaseMessage, parentMessage: BaseMessage?,
                                          loggedInUserUID: String?) {
        let senderUID = message.sender?.uid
        let fromMe = senderUID != nil && senderUID == loggedInUserUID
        let parentId = message.parentMessageId

        if parentId <= 0 {
            // Case 2, relayed: my own root, arriving on this device without the flag.
            if fromMe && message.id > 0 { message.threadSubscribed = true }
            return
        }
        if fromMe {
            // Case 4, relayed: my own reply — replying subscribed me.
            message.threadSubscribed = true
            parentMessage?.threadSubscribed = true
            mirrorSubscribed(parentMessageId: parentId)
            return
        }
        if senderUID != nil && mentions(message, uid: loggedInUserUID) {
            // Case 3: a reply that mentions me.
            message.threadSubscribed = true
            parentMessage?.threadSubscribed = true
            mirrorSubscribed(parentMessageId: parentId)
            return
        }
        // Not a mention: nothing changed, so the reply takes the thread's state.
        if let parentMessage { message.threadSubscribed = parentMessage.threadSubscribed }
    }

    func applyEditedMessageSubscription(_ editedMessage: BaseMessage, heldMessage: BaseMessage?,
                                        parentMessage: BaseMessage?, loggedInUserUID: String?) {
        let parentId = editedMessage.parentMessageId

        // Preserve: an edit carries no flag, so it never undoes what is known.
        let alreadySubscribed = heldMessage?.threadSubscribed == true
            || (parentId > 0 && parentMessage?.threadSubscribed == true)
        if alreadySubscribed { editedMessage.threadSubscribed = true }

        // Upgrade, replies only: a mention on a root subscribes nobody.
        guard parentId > 0, mentions(editedMessage, uid: loggedInUserUID) else { return }
        editedMessage.threadSubscribed = true
        parentMessage?.threadSubscribed = true
        mirrorSubscribed(parentMessageId: parentId)
    }

    // MARK: -

    private func publish(_ parentMessageId: Int, _ subscribed: Bool) {
        events.emitThreadEvent(.subscriptionChanged(parentMessageId: parentMessageId, subscribed: subscribed))
    }

    /// Android's `mentionsUser`.
    private func mentions(_ message: BaseMessage, uid: String?) -> Bool {
        if message.mentionedMe { return true }
        guard let uid, !uid.isEmpty else { return false }
        return message.mentionedUsers.contains { $0.uid == uid }
    }
}
