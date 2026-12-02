import Foundation
import Observation
import CometChatSDK

/// Queues, paces and dispatches an AI assistant's streamed events, per run —
/// Android's `CometChatAIStreamService` (`chatuikit-core/…/CometChatAIStreamService.kt`),
/// ported one-to-one, defects included.
///
/// The message list creates one for an agent chat, attaches it to the SDK and
/// publishes it as the shared instance (``getInstance()``); the composer registers
/// an ``OnStreamCallback`` on it; the AI assistant bubble reads a run's events with
/// ``startStreamingForRunId(_:listener:)``.
///
/// ## How a run flows
///
/// Every SDK event is queued under its run id (`event.id`) and the run is marked
/// ``StreamingState/streaming``. Once a listener is registered for the run, the
/// queue is drained one event at a time, ``setStreamDelay(_:)`` apart (30 ms by
/// default). When the queue has drained **and** `run_finished` has been received,
/// the run's ``QueueCompletionCallback`` fires once with the final messages that
/// have arrived, the run becomes ``StreamingState/completed`` and
/// ``OnStreamCallback/onStreamCompleted()`` fires. A disconnection interrupts every
/// queued run.
///
/// ## Observing
///
/// Android's `StateFlow`s are `@Observable` properties here: ``streamingStates``
/// and ``connectionState``, and one ``AccumulatedText`` per run from
/// ``accumulatedText(_:)``. Like a `StateFlow`, each publishes only when its value
/// actually changes. SwiftUI tracks them by reading them; UIKit code uses
/// `withObservationTracking`.
///
/// Main-actor only. SDK callbacks are hopped to the main actor in their arrival
/// order before they touch any state.
@MainActor
@Observable
public final class CometChatAIStreamService {

    // MARK: - Callback interfaces

    /// Receives one run's events in order — Android's `AIStreamListener`.
    ///
    /// A class, because a listener is removed by identity
    /// (``stopStreamingForRunId(_:listener:)``).
    @MainActor
    public protocol AIStreamListener: AnyObject {
        /// One event of the run, in arrival order.
        func onAIAssistantEventReceived(_ event: AIAssistantBaseEvent)
        /// The run could not be streamed, was interrupted, or a tool call failed.
        /// Does nothing by default, as on Android.
        func onError(_ error: CometChatError)
    }

    /// Called once when a run's queue has drained after `run_finished` — Android's
    /// `QueueCompletionCallback`.
    public typealias QueueCompletionCallback = @MainActor (QueueCompletionResult) -> Void

    /// Stream lifecycle at the instance level, for every run — Android's
    /// `OnStreamCallback`. The composer uses it to leave its generating state.
    @MainActor
    public protocol OnStreamCallback: AnyObject {
        func onStreamCompleted()
        func onStreamInterrupted()
    }

    /// A tool the assistant can call by name, given the call's arguments as JSON
    /// text — Android's `ToolCallListener`. A thrown error is reported to the run's
    /// listeners as `TOOL_CALL_ERROR`.
    public typealias ToolCallListener = @MainActor (_ args: String) throws -> Void

    /// One run's text so far — Android's `StateFlow<String>` from
    /// `accumulatedText(runId)`.
    @MainActor
    @Observable
    public final class AccumulatedText {
        /// Every `text_message_content` delta queued for the run, concatenated.
        public internal(set) var value: String

        init(_ value: String = "") { self.value = value }
    }

    // MARK: - Observable state

    /// The WebSocket state — Android's `connectionState`. Starts
    /// ``ConnectionState/connected``.
    public private(set) var connectionState: ConnectionState = .connected

    /// Each run's lifecycle, by run id — Android's `streamingStates`. A run the
    /// service has not seen is absent.
    public private(set) var streamingStates: [Int: StreamingState] = [:]

    /// The run's accumulated text — Android's `accumulatedText(runId)`. Created
    /// empty if the run has none yet; ``cleanupRunId(_:)`` drops it, and a later
    /// event for the run starts a new one.
    public func accumulatedText(_ runId: Int) -> AccumulatedText {
        accumulatedTextHolder(runId)
    }

    // MARK: - Internal state (per instance)

    @ObservationIgnored private var eventQueues: [Int: EventQueue] = [:]
    @ObservationIgnored private var runIdListeners: [Int: ListenerList] = [:]
    @ObservationIgnored private var storedAssistantMessages: [Int: AIAssistantMessage] = [:]
    @ObservationIgnored private var storedToolResultMessages: [Int: AIToolResultMessage] = [:]
    @ObservationIgnored private var storedToolArgumentMessages: [Int: AIToolArgumentMessage] = [:]
    @ObservationIgnored private var queueCompletionCallbacks: [Int: QueueCompletionCallback] = [:]
    /// Android's `AtomicBoolean` per run: `true` once completion has fired.
    @ObservationIgnored private var completionGuards: [Int: Bool] = [:]
    @ObservationIgnored private var disconnectedRunIds: Set<Int> = []
    @ObservationIgnored private var processingJobs: [Int: ProcessingJob] = [:]
    @ObservationIgnored private var accumulatedTexts: [Int: AccumulatedText] = [:]
    /// Runs whose `run_finished` has been queued.
    @ObservationIgnored private var runFinishedReceived: Set<Int> = []

    // MARK: - Configuration

    @ObservationIgnored private var streamDelayMillis: Int = 30
    @ObservationIgnored private var maxQueueSize: Int = 1000
    @ObservationIgnored private var maxConcurrentQueues: Int = 10
    @ObservationIgnored private var onStreamCallback: (any OnStreamCallback)?
    @ObservationIgnored private var toolCallListeners: [String: ToolCallListener] = [:]

    // MARK: - Seams

    @ObservationIgnored private let sdk: AIStreamSDK
    @ObservationIgnored private let sleep: @Sendable (Int) async throws -> Void
    @ObservationIgnored private var sdkProxy: AIStreamSDKProxy?

    /// A service with no run and no SDK registration. Call
    /// ``attachListener(_:)`` to start receiving events.
    public convenience init() {
        self.init(sdk: .live, sleep: CometChatAIStreamService.liveSleep)
    }

    /// For tests: stubbed SDK registrations and a controllable pause.
    init(sdk: AIStreamSDK, sleep: @escaping @Sendable (Int) async throws -> Void) {
        self.sdk = sdk
        self.sleep = sleep
    }

    /// Android's `delay(ms)`: a non-positive delay returns at once, without
    /// suspending and without a cancellation check; a positive one throws when
    /// cancelled.
    nonisolated static let liveSleep: @Sendable (Int) async throws -> Void = { milliseconds in
        guard milliseconds > 0 else { return }
        try await Task.sleep(for: .milliseconds(milliseconds))
    }

    /// Android cancels every processing job when the owner's scope ends
    /// (`CometChatAIStreamService.kt:95-110`). Releasing the service is that end
    /// here. As on Android, this does not remove the SDK registrations —
    /// ``detachListener(_:)`` does; the SDK side holds the service weakly.
    deinit {
        for job in processingJobs.values { job.cancel() }
    }

    // MARK: - Configuration methods

    /// The pause between two dispatched events — Android's `setStreamDelay`.
    /// Default 30 ms. Not validated; a non-positive delay dispatches without pausing.
    public func setStreamDelay(_ delayMillis: Int) {
        streamDelayMillis = delayMillis
    }

    /// The most events one run's queue holds — Android's `setMaxQueueSize`. Default
    /// 1000. When full, the **oldest** queued event is dropped to make room.
    ///
    /// Not validated, as on Android: with `0` or less, the first event of a run
    /// removes from an empty queue, which throws on Android and traps here
    /// (`CometChatAIStreamService.kt:155-157`, `:220-221`).
    public func setMaxQueueSize(_ maxSize: Int) {
        maxQueueSize = maxSize
    }

    /// The most runs queued at once — Android's `setMaxConcurrentQueues`. Default
    /// 10; a value of `0` or less means 10. Events of a new run are dropped while
    /// this many runs have queues.
    public func setMaxConcurrentQueues(_ maxQueues: Int) {
        maxConcurrentQueues = maxQueues > 0 ? maxQueues : 10
    }

    /// The instance-level lifecycle callback — Android's `setOnStreamCallback`.
    /// Held strongly; one at a time; `nil` removes it.
    public func setOnStreamCallback(_ callback: (any OnStreamCallback)?) {
        onStreamCallback = callback
    }

    /// The tools the assistant may call, by name — Android's `setAiAssistantTools`.
    /// Replaces any set before.
    public func setAiAssistantTools(_ tools: [String: ToolCallListener]) {
        toolCallListeners = tools
    }

    /// The names registered through ``setAiAssistantTools(_:)`` — the seam a test uses to prove who
    /// did, and did not, hand this service its tools.
    var registeredToolCallNames: Set<String> { Set(toolCallListeners.keys) }

    // MARK: - Queries

    /// Whether ``connectionState`` is ``ConnectionState/connected`` — Android's
    /// `isConnected()`.
    public func isConnected() -> Bool { connectionState == .connected }

    /// Whether the run has no queued event — Android's `isQueueEmpty`.
    public func isQueueEmpty(_ runId: Int) -> Bool {
        eventQueues[runId]?.isEmpty ?? true
    }

    /// The number of runs with a queue — Android's `getCurrentQueueCount()`.
    public func getCurrentQueueCount() -> Int { eventQueues.count }

    // MARK: - Incoming events

    /// Queues one SDK event — Android's `handleIncomingEvent`
    /// (`CometChatAIStreamService.kt:199-248`).
    func handleIncomingEvent(_ event: AIAssistantBaseEvent) {
        let runId = event.id

        // 1. Not connected: discard.
        guard connectionState == .connected else { return }
        // 2. A run interrupted by a disconnection: discard.
        guard !disconnectedRunIds.contains(runId) else { return }
        // 3. A new run while the concurrent-queue limit is reached: reject.
        if eventQueues[runId] == nil && eventQueues.count >= maxConcurrentQueues {
            CometChatLog.emit(.warning, .realtime, "AI stream event rejected: concurrent queue limit reached",
                              [.id(String(runId)), .count(maxConcurrentQueues)])
            return
        }
        // 4. The run's queue.
        let queue: EventQueue
        if let existing = eventQueues[runId] {
            queue = existing
        } else {
            queue = EventQueue()
            eventQueues[runId] = queue
        }
        // 5. Full: drop the oldest event.
        if queue.count >= maxQueueSize {
            queue.removeFirst()
        }
        // 6. Enqueue.
        queue.append(event)
        // 7. The run is streaming — even one already completed.
        setStreamingState(.streaming, for: runId)

        if AIAssistantEventType.matches(AIAssistantEventType.runFinished, event.type) {
            runFinishedReceived.insert(runId)
        }
        // 8. Text is accumulated as it is queued, not as it is dispatched.
        if let content = event as? AIAssistantContentReceivedEvent {
            let text = accumulatedTextHolder(runId)
            let updated = text.value + content.delta
            if updated != text.value { text.value = updated }
        }
        // 9. Listeners are waiting and nothing is draining: start draining.
        let hasListeners = runIdListeners[runId]?.isEmpty == false
        let jobActive = processingJobs[runId]?.isActive == true
        if hasListeners && !jobActive {
            processQueueSequentially(runId)
        }
    }

    /// Drains the run's queue on the main actor, one event per pause — Android's
    /// `processQueueSequentially` (`CometChatAIStreamService.kt:251-313`). Replaces
    /// any drain already running for the run.
    func processQueueSequentially(_ runId: Int) {
        processingJobs[runId]?.cancel()

        let job = ProcessingJob()
        let sleep = self.sleep
        // The service is held weakly and never across a pause, so releasing it
        // ends the drain.
        job.attach(Task { @MainActor [weak self] in
            defer { job.finish() }
            // A cancelled coroutine that has not started never runs; a cancelled
            // Task does, so it checks first.
            guard !Task.isCancelled, let queue = self?.eventQueues[runId] else { return }

            // Keep draining until the queue stays empty for one pause: events may
            // arrive while the last ones are dispatched.
            while true {
                guard let event = queue.popFirst() else {
                    guard let delay = self?.streamDelayMillis else { return }
                    do { try await sleep(delay) } catch { return }
                    if queue.isEmpty { break }
                    continue
                }
                guard let delay = self?.dispatch(event, runId: runId) else { return }
                do { try await sleep(delay) } catch { return }
            }
            self?.checkAndTriggerQueueCompletion(runId)
        })
        processingJobs[runId] = job
    }

    /// One event to every listener of the run, then its tool call. Returns the
    /// pause before the next event.
    private func dispatch(_ event: AIAssistantBaseEvent, runId: Int) -> Int {
        let listeners = runIdListeners[runId]
        for listener in listeners?.snapshot ?? [] {
            listener.onAIAssistantEventReceived(event)
        }

        // Android's check (`CometChatAIStreamService.kt:287`) with the SDK's own type,
        // `tool_call_end`: Android's `tool_call_ended` never matches, so no tool runs there.
        if AIAssistantEventType.matches(AIAssistantEventType.toolCallEnd, event.type),
           let ended = event as? AIAssistantToolEndedEvent,
           let tool = toolCallListeners[ended.toolCallName] {
            do {
                try tool(ended.arguments)
            } catch {
                let failure = CometChatError(
                    code: "TOOL_CALL_ERROR",
                    message: "Tool call '\(ended.toolCallName)' failed: \(error.localizedDescription)")
                for listener in listeners?.snapshot ?? [] {
                    listener.onError(failure)
                }
            }
        }
        return streamDelayMillis
    }

    // MARK: - Streaming a run

    /// Registers `listener` for the run and starts draining its queue — Android's
    /// `startStreamingForRunId`.
    ///
    /// Refused with `STREAM_ERROR` through `listener.onError` when the run was
    /// interrupted by a disconnection, or is ``StreamingState/completed``. The same
    /// listener may be registered twice, and then hears every event twice.
    public func startStreamingForRunId(_ runId: Int, listener: any AIStreamListener) {
        // 1. Interrupted by a disconnection.
        if disconnectedRunIds.contains(runId) {
            listener.onError(CometChatError(
                code: "STREAM_ERROR",
                message: "Cannot start streaming for disconnected session (runId: \(runId))"))
            return
        }
        // 2. Already completed.
        if streamingStates[runId] == .completed {
            listener.onError(CometChatError(
                code: "STREAM_ERROR",
                message: "Run already completed (runId: \(runId))"))
            return
        }
        // 3. Register.
        let listeners: ListenerList
        if let existing = runIdListeners[runId] {
            listeners = existing
        } else {
            listeners = ListenerList()
            runIdListeners[runId] = listeners
        }
        listeners.append(listener)
        // 4. Events are waiting and nothing is draining: start draining.
        let hasQueuedEvents = eventQueues[runId]?.isEmpty == false
        let jobActive = processingJobs[runId]?.isActive == true
        if hasQueuedEvents && !jobActive {
            processQueueSequentially(runId)
        }
    }

    /// Removes one listener; the run's other listeners keep receiving — Android's
    /// `stopStreamingForRunId(runId, listener)`.
    public func stopStreamingForRunId(_ runId: Int, listener: any AIStreamListener) {
        runIdListeners[runId]?.remove(listener)
    }

    /// Stops the run's drain and removes all its listeners — Android's
    /// `stopStreamingForRunId(runId)`. Its queue and state are kept.
    public func stopStreamingForRunId(_ runId: Int) {
        processingJobs[runId]?.cancel()
        processingJobs.removeValue(forKey: runId)
        runIdListeners.removeValue(forKey: runId)
    }

    // MARK: - Completion

    /// Registers the run's completion callback and re-arms its at-most-once guard —
    /// Android's `setQueueCompletionCallback`.
    ///
    /// Re-arming is Android's: registering again after completion fired lets it
    /// fire again (`CometChatAIStreamService.kt:368-371`).
    public func setQueueCompletionCallback(_ runId: Int, callback: @escaping QueueCompletionCallback) {
        queueCompletionCallbacks[runId] = callback
        completionGuards[runId] = false
    }

    /// Removes the run's completion callback and guard — Android's
    /// `removeQueueCompletionCallback`.
    public func removeQueueCompletionCallback(_ runId: Int) {
        queueCompletionCallbacks.removeValue(forKey: runId)
        completionGuards.removeValue(forKey: runId)
    }

    /// Fires the run's completion once its queue is empty and `run_finished` was
    /// received — Android's `checkAndTriggerQueueCompletion`
    /// (`CometChatAIStreamService.kt:384-435`).
    ///
    /// The guard is taken even with no callback registered, and the result holds
    /// only the final messages that arrived before it fired.
    func checkAndTriggerQueueCompletion(_ runId: Int) {
        // 1. The queue must be empty or absent.
        if let queue = eventQueues[runId], !queue.isEmpty { return }
        // 1b. And run_finished must have been queued.
        guard runFinishedReceived.contains(runId) else { return }
        // 2. At most once.
        if completionGuards[runId] == true { return }
        completionGuards[runId] = true

        // 3–5. The final messages that have arrived, to the callback if there is one.
        let callback = queueCompletionCallbacks[runId]
        let result = QueueCompletionResult(
            aiAssistantMessage: storedAssistantMessages[runId],
            aiToolResultMessage: storedToolResultMessages[runId],
            aiToolArgumentMessage: storedToolArgumentMessages[runId])
        callback?(result)

        // 6. Completed. The run is not cleaned up here: the list observes this
        //    state and calls cleanupRunId itself.
        setStreamingState(.completed, for: runId)

        // 7. The instance-level callback.
        onStreamCallback?.onStreamCompleted()
    }

    // MARK: - SDK listeners

    /// Registers with the SDK for AI events, final messages and the connection —
    /// Android's `attachListener`. Use the same `listenerId` with
    /// ``detachListener(_:)``.
    ///
    /// Android registers all three under `listenerId + "CometChatAIStreamService"`.
    /// The iOS SDK replaces a registration that reuses an id even across listener
    /// types (see `ConversationsStore.start()`), so each gets its own suffix (`.ai`,
    /// `.message`, `.connection`).
    public func attachListener(_ listenerId: String) {
        let tag = listenerId + Self.tag
        let proxy = AIStreamSDKProxy(service: self)
        sdkProxy = proxy
        sdk.addAIAssistantListener(tag + ".ai", proxy)
        sdk.addMessageListener(tag + ".message", proxy)
        sdk.addConnectionListener(tag + ".connection", proxy)
        CometChatLog.emit(.info, .listeners, "AI stream service registered 3 SDK listeners",
                          [.listenerID(tag), .count(3)])
    }

    /// Removes the SDK registrations and clears every run — Android's
    /// `detachListener`.
    public func detachListener(_ listenerId: String) {
        let tag = listenerId + Self.tag
        // 1. SDK listeners.
        sdk.removeAIAssistantListener(tag + ".ai")
        sdk.removeMessageListener(tag + ".message")
        sdk.removeConnectionListener(tag + ".connection")
        sdkProxy = nil
        CometChatLog.emit(.debug, .listeners, "AI stream service removed 3 SDK listeners",
                          [.listenerID(tag)])
        // 2. Every drain.
        for job in processingJobs.values { job.cancel() }
        // 3. Every run.
        clearAllState()
    }

    /// Android's `AIAssistantListener.onAIAssistantEventReceived`
    /// (`CometChatAIStreamService.kt:442-455`).
    ///
    /// The completion check after `run_finished` runs only when the run's queue is
    /// empty, which it cannot be: `handleIncomingEvent` has just queued the event.
    /// It is reached only when that event was dropped. Kept as Android has it.
    func onAIAssistantEventReceived(_ event: AIAssistantBaseEvent) {
        handleIncomingEvent(event)
        if AIAssistantEventType.matches(AIAssistantEventType.runFinished, event.type) {
            let queue = eventQueues[event.id]
            if queue == nil || queue?.isEmpty == true {
                checkAndTriggerQueueCompletion(event.id)
            }
        }
    }

    /// Android's `onAIAssistantMessageReceived`. Ignored for an interrupted run.
    func onAIAssistantMessageReceived(_ message: AIAssistantMessage) {
        let runId = message.runId
        guard !disconnectedRunIds.contains(runId) else { return }
        storedAssistantMessages[runId] = message
        checkAndTriggerQueueCompletion(runId)
    }

    /// Android's `onAIToolResultReceived`. Unlike the assistant message, stored
    /// even for an interrupted run (`CometChatAIStreamService.kt:467-472`).
    func onAIToolResultReceived(_ message: AIToolResultMessage) {
        let runId = message.runId
        storedToolResultMessages[runId] = message
        checkAndTriggerQueueCompletion(runId)
    }

    /// Android's `onAIToolArgumentsReceived`. Stored even for an interrupted run
    /// (`CometChatAIStreamService.kt:474-479`).
    func onAIToolArgumentsReceived(_ message: AIToolArgumentMessage) {
        let runId = message.runId
        storedToolArgumentMessages[runId] = message
        checkAndTriggerQueueCompletion(runId)
    }

    /// Android's `ConnectionListener.onConnected`. Interrupted runs stay
    /// interrupted.
    func onConnected() {
        if connectionState != .connected { connectionState = .connected }
    }

    /// Marks every queued run interrupted, tells its listeners and stops its drain —
    /// Android's `handleDisconnection` (`CometChatAIStreamService.kt:531-559`).
    ///
    /// Every run with a queue is interrupted, a completed one included, and
    /// ``OnStreamCallback/onStreamInterrupted()`` fires even with no run at all.
    func handleDisconnection() {
        // 1. The connection.
        if connectionState != .disconnected { connectionState = .disconnected }

        let error = CometChatError(code: "CONNECTION_ERROR", message: "WebSocket disconnected")

        // 2. Every queued run.
        for runId in Array(eventQueues.keys) {
            disconnectedRunIds.insert(runId)

            processingJobs[runId]?.cancel()
            processingJobs.removeValue(forKey: runId)

            for listener in runIdListeners[runId]?.snapshot ?? [] {
                listener.onError(error)
            }

            setStreamingState(.interrupted(error), for: runId)
        }

        // 3. The instance-level callback.
        onStreamCallback?.onStreamInterrupted()
    }

    // MARK: - Cleanup

    /// Forgets everything about the run — Android's `cleanupRunId`.
    public func cleanupRunId(_ runId: Int) {
        processingJobs.removeValue(forKey: runId)?.cancel()
        eventQueues.removeValue(forKey: runId)
        runIdListeners.removeValue(forKey: runId)
        queueCompletionCallbacks.removeValue(forKey: runId)
        completionGuards.removeValue(forKey: runId)
        storedAssistantMessages.removeValue(forKey: runId)
        storedToolResultMessages.removeValue(forKey: runId)
        storedToolArgumentMessages.removeValue(forKey: runId)
        accumulatedTexts.removeValue(forKey: runId)
        disconnectedRunIds.remove(runId)
        if streamingStates[runId] != nil { streamingStates.removeValue(forKey: runId) }
        runFinishedReceived.remove(runId)
    }

    /// Android's `clearQueueForRunId` — the same as ``cleanupRunId(_:)``.
    public func clearQueueForRunId(_ runId: Int) {
        cleanupRunId(runId)
    }

    // MARK: - Shared instance (Android's companion object)

    private static let tag = "CometChatAIStreamService"

    private static var sharedInstance: CometChatAIStreamService?

    /// The service of the agent chat on screen, or `nil` — Android's
    /// `getInstance()`. Set by the message list for an agent chat and cleared when
    /// it leaves.
    public static func getInstance() -> CometChatAIStreamService? { sharedInstance }

    /// Sets or clears the shared instance — Android's `internal setInstance`.
    static func setInstance(_ instance: CometChatAIStreamService?) {
        sharedInstance = instance
    }

    /// ``startStreamingForRunId(_:listener:)`` on the shared instance; nothing
    /// without one — Android's companion `startStreamingForRunId`.
    public static func startStreamingForRunId(_ runId: Int, listener: any AIStreamListener) {
        getInstance()?.startStreamingForRunId(runId, listener: listener)
    }

    /// ``stopStreamingForRunId(_:)`` on the shared instance; nothing without one —
    /// Android's companion `stopStreamingForRunId`.
    public static func stopStreamingForRunId(_ runId: Int) {
        getInstance()?.stopStreamingForRunId(runId)
    }

    /// ``accumulatedText(_:)`` of the shared instance; without one, an empty text
    /// that never changes — Android's companion `accumulatedText`.
    public static func accumulatedText(_ runId: Int) -> AccumulatedText {
        getInstance()?.accumulatedText(runId) ?? AccumulatedText()
    }

    // MARK: - Private

    private func accumulatedTextHolder(_ runId: Int) -> AccumulatedText {
        if let existing = accumulatedTexts[runId] { return existing }
        let created = AccumulatedText()
        accumulatedTexts[runId] = created
        return created
    }

    /// A `StateFlow` publishes only a changed value; so does this.
    private func setStreamingState(_ state: StreamingState, for runId: Int) {
        if streamingStates[runId] != state { streamingStates[runId] = state }
    }

    private func clearAllState() {
        eventQueues.removeAll()
        runIdListeners.removeAll()
        storedAssistantMessages.removeAll()
        storedToolResultMessages.removeAll()
        storedToolArgumentMessages.removeAll()
        queueCompletionCallbacks.removeAll()
        completionGuards.removeAll()
        disconnectedRunIds.removeAll()
        processingJobs.removeAll()
        accumulatedTexts.removeAll()
        runFinishedReceived.removeAll()
        if !streamingStates.isEmpty { streamingStates = [:] }
    }

    // MARK: - Test hooks

    /// Whether the run's drain is running — Android's `processingJobs[runId]?.isActive`.
    func isProcessing(_ runId: Int) -> Bool { processingJobs[runId]?.isActive == true }

    /// Waits for the run's current drain to end. For tests.
    func awaitProcessing(_ runId: Int) async {
        await processingJobs[runId]?.value()
    }

    /// The run's queued events, oldest first. For tests.
    func queuedEvents(_ runId: Int) -> [AIAssistantBaseEvent] { eventQueues[runId]?.items ?? [] }

    /// The number of listeners registered for the run. For tests.
    func listenerCount(_ runId: Int) -> Int { runIdListeners[runId]?.snapshot.count ?? 0 }

    /// The final messages held for the run, as completion would deliver them. For tests.
    func storedFinalMessages(_ runId: Int) -> QueueCompletionResult {
        QueueCompletionResult(aiAssistantMessage: storedAssistantMessages[runId],
                              aiToolResultMessage: storedToolResultMessages[runId],
                              aiToolArgumentMessage: storedToolArgumentMessages[runId])
    }

    /// The SDK proxy the service registered, for tests that drive it.
    var sdkProxyForTesting: AIStreamSDKProxy? { sdkProxy }
}

extension CometChatAIStreamService.AIStreamListener {
    /// Android's default `onError`: nothing.
    public func onError(_ error: CometChatError) {}
}

// MARK: - Storage

/// One run's queue, by reference — Android's `ArrayDeque`, which a drain captures
/// once and keeps reading even if the map entry is replaced.
@MainActor
private final class EventQueue {
    private(set) var items: [AIAssistantBaseEvent] = []
    var count: Int { items.count }
    var isEmpty: Bool { items.isEmpty }
    func append(_ event: AIAssistantBaseEvent) { items.append(event) }
    /// Android's `removeFirst()`: traps on an empty queue, as Android throws.
    func removeFirst() { items.removeFirst() }
    /// Android's `removeFirstOrNull()`.
    func popFirst() -> AIAssistantBaseEvent? { items.isEmpty ? nil : items.removeFirst() }
}

/// One run's listeners, by reference — Android's `CopyOnWriteArrayList`: iteration
/// works on a snapshot, and a dispatch keeps the list it started with.
@MainActor
private final class ListenerList {
    private var items: [any CometChatAIStreamService.AIStreamListener] = []
    var snapshot: [any CometChatAIStreamService.AIStreamListener] { items }
    var isEmpty: Bool { items.isEmpty }
    func append(_ listener: any CometChatAIStreamService.AIStreamListener) { items.append(listener) }
    /// The first registration of this listener, by identity.
    func remove(_ listener: any CometChatAIStreamService.AIStreamListener) {
        if let index = items.firstIndex(where: { $0 === listener }) { items.remove(at: index) }
    }
}

/// Android's `Job` for one drain: active until it finishes or is cancelled.
///
/// Thread-safe so a nonisolated `deinit` can cancel it.
final class ProcessingJob: @unchecked Sendable {
    private let lock = NSLock()
    private var task: Task<Void, Never>?
    private var finished = false
    private var cancelled = false

    func attach(_ task: Task<Void, Never>) {
        lock.withLock { self.task = task }
    }

    func finish() {
        lock.withLock { finished = true }
    }

    func cancel() {
        let task = lock.withLock { () -> Task<Void, Never>? in
            cancelled = true
            return self.task
        }
        task?.cancel()
    }

    /// Android's `Job.isActive`.
    var isActive: Bool { lock.withLock { !finished && !cancelled } }

    func value() async {
        let task = lock.withLock { self.task }
        await task?.value
    }
}
