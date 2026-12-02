import Foundation

/// The Kit's event bus — Android's `CometChatEvents` (`core/events/CometChatEvents.kt`).
///
/// The SDK reports what *other* people did; it does not echo this user's own
/// actions back. So the Kit component that performed an action announces it here,
/// and every other component that shows the same data reacts. The same bus is open
/// to integrators, who emit the events their own screens cause (a block from a
/// profile screen, a member added from a group-details screen).
///
/// Seven families, each a stream per subscriber:
///
/// ```swift
/// for await event in CometChatEvents.messageEvents {
///     if case .messageSent(let message, .success) = event { … }
/// }
/// ```
///
/// Leaving the loop, or cancelling its task, unsubscribes.
///
/// **Delivery.** As on Android, each subscriber buffers at most a fixed number of
/// undelivered events per family — message 64, user 16, group 32, call 8,
/// conversation 16, UI 16, thread 16 — and one that falls further behind loses the
/// oldest. Events reach every subscriber in the order they were emitted, on the
/// main actor.
///
/// **Isolation.** `shared` is the bus the Kit uses. A store takes the bus it should
/// use in its initialiser, so a test or a preview can pass an isolated
/// `CometChatEvents()` and see only its own events.
@MainActor
public final class CometChatEvents {

    /// The bus every Kit component uses unless given another.
    public static let shared = CometChatEvents()

    /// An isolated bus — for tests and previews. Events emitted on it never reach
    /// ``shared``, and the reverse.
    public init() {}

    // Android's `extraBufferCapacity` per family (CometChatEvents.kt:52–166).
    let message = EventChannel<CometChatMessageEvent>(capacity: 64)
    let user = EventChannel<CometChatUserEvent>(capacity: 16)
    let group = EventChannel<CometChatGroupEvent>(capacity: 32)
    let call = EventChannel<CometChatCallEvent>(capacity: 8)
    let conversation = EventChannel<CometChatConversationEvent>(capacity: 16)
    let ui = EventChannel<CometChatUIEvent>(capacity: 16)
    let thread = EventChannel<CometChatThreadEvent>(capacity: 16)

    // MARK: Streams — each read is a new subscription

    public var messageEvents: AsyncStream<CometChatMessageEvent> { message.subscribe() }
    public var userEvents: AsyncStream<CometChatUserEvent> { user.subscribe() }
    public var groupEvents: AsyncStream<CometChatGroupEvent> { group.subscribe() }
    public var callEvents: AsyncStream<CometChatCallEvent> { call.subscribe() }
    public var conversationEvents: AsyncStream<CometChatConversationEvent> { conversation.subscribe() }
    public var uiEvents: AsyncStream<CometChatUIEvent> { ui.subscribe() }
    public var threadEvents: AsyncStream<CometChatThreadEvent> { thread.subscribe() }

    // MARK: Emitting

    public func emitMessageEvent(_ event: CometChatMessageEvent) { message.deliver(event) }
    public func emitUserEvent(_ event: CometChatUserEvent) { user.deliver(event) }
    public func emitGroupEvent(_ event: CometChatGroupEvent) { group.deliver(event) }
    public func emitCallEvent(_ event: CometChatCallEvent) { call.deliver(event) }
    public func emitConversationEvent(_ event: CometChatConversationEvent) { conversation.deliver(event) }
    public func emitUIEvent(_ event: CometChatUIEvent) { ui.deliver(event) }
    public func emitThreadEvent(_ event: CometChatThreadEvent) { thread.deliver(event) }

    // MARK: The shared bus, spelled as on Android

    public static var messageEvents: AsyncStream<CometChatMessageEvent> { shared.messageEvents }
    public static var userEvents: AsyncStream<CometChatUserEvent> { shared.userEvents }
    public static var groupEvents: AsyncStream<CometChatGroupEvent> { shared.groupEvents }
    public static var callEvents: AsyncStream<CometChatCallEvent> { shared.callEvents }
    public static var conversationEvents: AsyncStream<CometChatConversationEvent> { shared.conversationEvents }
    public static var uiEvents: AsyncStream<CometChatUIEvent> { shared.uiEvents }
    public static var threadEvents: AsyncStream<CometChatThreadEvent> { shared.threadEvents }

    public static func emitMessageEvent(_ event: CometChatMessageEvent) { shared.emitMessageEvent(event) }
    public static func emitUserEvent(_ event: CometChatUserEvent) { shared.emitUserEvent(event) }
    public static func emitGroupEvent(_ event: CometChatGroupEvent) { shared.emitGroupEvent(event) }
    public static func emitCallEvent(_ event: CometChatCallEvent) { shared.emitCallEvent(event) }
    public static func emitConversationEvent(_ event: CometChatConversationEvent) { shared.emitConversationEvent(event) }
    public static func emitUIEvent(_ event: CometChatUIEvent) { shared.emitUIEvent(event) }
    public static func emitThreadEvent(_ event: CometChatThreadEvent) { shared.emitThreadEvent(event) }
}

/// One family's subscribers.
///
/// Each subscriber gets its own `AsyncStream`, buffered to the family's capacity
/// with the oldest dropped on overflow — Android's `DROP_OLDEST`. Delivery walks a
/// copy of the subscriber list, so a subscriber that emits or subscribes while
/// handling an event cannot disturb the walk.
@MainActor
final class EventChannel<Event> {
    let capacity: Int
    private var subscribers: [(id: Int, continuation: AsyncStream<Event>.Continuation)] = []
    private var nextID = 0

    init(capacity: Int) {
        self.capacity = capacity
    }

    func subscribe() -> AsyncStream<Event> {
        let (stream, continuation) = AsyncStream.makeStream(
            of: Event.self, bufferingPolicy: .bufferingNewest(capacity))
        let id = nextID
        nextID += 1
        subscribers.append((id, continuation))
        // Fires when the subscriber's task is cancelled, or when the stream is
        // released — which, for `for await e in bus.messageEvents`, is when the
        // loop ends. It may run on any thread, so it hops back before touching
        // the list.
        continuation.onTermination = { [weak self] _ in
            Task { @MainActor in self?.remove(id) }
        }
        return stream
    }

    func deliver(_ event: Event) {
        // One event, many subscribers: Swift 6 treats each `yield` as sending the
        // value away, which a non-Sendable SDK payload cannot be more than once.
        // The payloads are SDK classes, as on Android, and the bus is used from
        // the main actor (plan D2), so the same object is handed to each
        // subscriber and read there. This is the one place that is asserted
        // rather than checked.
        nonisolated(unsafe) let shared = event
        for subscriber in subscribers {
            subscriber.continuation.yield(shared)
        }
    }

    /// The number of live subscribers. For tests.
    var subscriberCount: Int { subscribers.count }

    private func remove(_ id: Int) {
        subscribers.removeAll { $0.id == id }
    }
}
