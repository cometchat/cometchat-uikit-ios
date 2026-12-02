import Foundation
import Observation
import CometChatSDK

// The list's AI (plan §2.3): smart replies, the conversation starter and summary (VM `:1614-1974`),
// and the agent chat's stream — the placeholder, its run's events and the final reply
// (VM `:1317-1436`, `:2645-2665`, `:4111-4161`, `:4804-4848`).

extension MessageListStore {

    // MARK: - Smart replies (VM `:1633-1750`)

    /// `fetchSmartReplies` (VM `:1633-1673`): loading, then the SDK's replies — its map's values,
    /// in the order a Java `HashMap` iterates them — or the error.
    public func fetchSmartReplies() {
        guard !isSeeded, enableSmartReplies, let receiver = receiver else { return }
        smartRepliesUIState = .loading
        launch {
            do {
                let map = try await self.sdk.smartReplies(receiver.id, receiver.type)
                let replies = Self.javaHashMapValues(map)
                self.smartReplies = replies
                self.smartRepliesUIState = .loaded(replies)
            } catch {
                self.smartRepliesUIState = .error(Self.error(error))
            }
        }
    }

    /// `clearSmartReplies` (VM `:1688-1693`): the pending fetch cancelled, the replies cleared.
    public func clearSmartReplies() {
        smartRepliesTimer?.cancel()
        smartRepliesTimer = nil
        smartReplies = []
        smartRepliesUIState = .idle
    }

    /// `scheduleSmartRepliesFetch` (VM `:1704-1713`): a later message restarts the delay.
    func scheduleSmartRepliesFetch() {
        smartRepliesTimer?.cancel()
        smartRepliesTimer = sdk.schedule(smartRepliesDelay) { [weak self] in self?.fetchSmartReplies() }
    }

    /// `shouldFetchSmartReplies` (VM `:1728-1750`): enabled; a text message from someone else; the
    /// main list; and, with keywords, one of them in the text, ignoring case.
    func shouldFetchSmartReplies(_ message: BaseMessage) -> Bool {
        guard enableSmartReplies, let text = message as? TextMessage, message.sender?.uid != loggedInUID,
              parentMessageID == -1 else { return false }
        guard !smartRepliesKeywords.isEmpty else { return true }
        let lowered = text.text.lowercased()
        return smartRepliesKeywords.contains { lowered.contains($0.lowercased()) }
    }

    /// A Java `HashMap`'s value order — what Android's `result.values.toList()` yields for the SDK's
    /// map (VM `:1665`): by bucket, `(h ^ h >>> 16) & (capacity - 1)` of the key's `String.hashCode`,
    /// at the default capacity of 16 (grown ×2 past a 0.75 load); keys sharing a bucket in key order.
    /// For the server's three replies that is negative, positive, neutral.
    static func javaHashMapValues(_ map: [String: String]) -> [String] {
        var capacity = 16
        while Double(map.count) > Double(capacity) * 0.75 { capacity *= 2 }
        func bucket(_ key: String) -> Int {
            var h: Int32 = 0
            for unit in key.utf16 { h = h &* 31 &+ Int32(unit) }
            let u = UInt32(bitPattern: h)
            return Int((u ^ (u >> 16)) & UInt32(capacity - 1))
        }
        return map.keys.sorted { (bucket($0), $0) < (bucket($1), $1) }.compactMap { map[$0] }
    }

    // MARK: - Conversation starter (VM `:1772-1850`)

    /// `fetchConversationStarter` (VM `:1772-1813`): main list only.
    public func fetchConversationStarter() {
        guard !isSeeded, enableConversationStarter, parentMessageID == -1, let receiver else { return }
        conversationStarterUIState = .loading
        launch {
            do {
                let starters = try await self.sdk.conversationStarter(receiver.id, receiver.type)
                self.conversationStarterReplies = starters
                self.conversationStarterUIState = .loaded(starters)
            } catch {
                self.conversationStarterUIState = .error(Self.error(error))
            }
        }
    }

    /// `clearConversationStarter` (VM `:1827-1834`), and `removeConversationStarter` on ``events``.
    public func clearConversationStarter() {
        conversationStarterReplies = []
        conversationStarterUIState = .idle
        emit(.removeConversationStarter)
    }

    /// `checkAndFetchConversationStarter` (VM `:1844-1850`): enabled, no messages, main list.
    func checkAndFetchConversationStarter() {
        guard enableConversationStarter, rows.isEmpty, parentMessageID == -1 else { return }
        fetchConversationStarter()
    }

    // MARK: - Conversation summary (VM `:1895-1974`)

    /// `fetchConversationSummary` (VM `:1895-1935`): main list only.
    public func fetchConversationSummary() {
        guard !isSeeded, enableConversationSummary, parentMessageID == -1, let receiver else { return }
        conversationSummaryUIState = .loading
        launch {
            do {
                let summary = try await self.sdk.conversationSummary(receiver.id, receiver.type)
                self.conversationSummary = summary
                self.conversationSummaryUIState = .loaded(summary)
            } catch {
                self.conversationSummaryUIState = .error(Self.error(error))
            }
        }
    }

    /// `dismissConversationSummary` (VM `:1949-1956`), and `removeConversationSummary` on ``events``.
    public func dismissConversationSummary() {
        conversationSummary = nil
        conversationSummaryUIState = .idle
        emit(.removeConversationSummary)
    }

    /// `checkAndFetchConversationSummary` (VM `:1968-1974`): enabled, **more** unread than
    /// ``unreadThreshold``, main list.
    func checkAndFetchConversationSummary(_ unreadCount: Int) {
        guard enableConversationSummary, unreadCount > unreadThreshold, parentMessageID == -1 else { return }
        fetchConversationSummary()
    }

    /// The chat's id and receiver type.
    var receiver: (id: String, type: CometChat.ReceiverType)? {
        if let user { return (user.uid ?? "", .user) }
        if let group { return (group.guid, .group) }
        return nil
    }

    // MARK: - The stream (VM `:1317-1436`)

    /// `setupAIStreamListener` (VM `:1317-1362`): observe the service's streaming states — the
    /// placeholder of a streaming run is activated, an interrupted run's placeholder marked, a
    /// completed run cleaned up.
    func setupAIStreamListener() {
        guard aiStreamService != nil, user != nil else { return }
        // A new observation replaces the last — `streamListenerJob?.cancel()` (VM `:1322`).
        streamObservation += 1
        observingStreams = true
        observeStreamingStates(streamObservation)
    }

    /// Stops the observation — the `streamListenerJob?.cancel()` of `setGroup` and `onCleared`.
    func stopStreamObservation() {
        observingStreams = false
        streamObservation += 1
        for (runID, listener) in streamListeners { aiStreamService?.stopStreamingForRunId(runID, listener: listener) }
        streamListeners.removeAll()
        streamBlocks.removeAll()
    }

    /// One pass over the states, then re-armed for the next change — a `StateFlow.collect`. A pass
    /// from a replaced observation does nothing.
    func observeStreamingStates(_ generation: Int) {
        guard observingStreams, generation == streamObservation, let service = aiStreamService else { return }
        let states = withObservationTracking {
            service.streamingStates
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in self?.observeStreamingStates(generation) }
        }
        handleStreamingStates(states, service: service)
    }

    /// The collector's body (VM `:1330-1360`).
    func handleStreamingStates(_ states: [Int: StreamingState], service: CometChatAIStreamService) {
        for (runID, state) in states.sorted(by: { $0.key < $1.key }) {
            switch state {
            case .streaming:
                guard !processedStreamingRunIDs.contains(runID) else { continue }
                if let stream = findOrCacheStreamMessage(runID) { activateStreamMessage(stream, runID: runID, service: service) }
            case .interrupted:
                guard let stream = activeStreamMessages[runID], !stream.isStreamingInterrupted else { continue }
                stream.isStreamingInterrupted = true
                remapStream(stream)
            case .completed:
                activeStreamMessages[runID] = nil
                processedStreamingRunIDs.remove(runID)
                streamBlocks[runID] = nil
                if let listener = streamListeners.removeValue(forKey: runID) {
                    service.stopStreamingForRunId(runID, listener: listener)
                }
                service.cleanupRunId(runID)
            default:
                break
            }
        }
    }

    /// `findOrCacheStreamMessage` (VM `:1371-1380`): the run's placeholder, else the row whose `muid` is
    /// `stream_<runId>`, cached.
    func findOrCacheStreamMessage(_ runID: Int) -> StreamMessage? {
        if let stream = activeStreamMessages[runID] { return stream }
        let found = rows.lazy.compactMap { $0.raw as? StreamMessage }.first { $0.muid == "stream_\(runID)" }
        if let found { activeStreamMessages[runID] = found }
        return found
    }

    /// `activateStreamMessage` (VM `:1398-1436`): `RUN_STARTED` stamped on the placeholder, the
    /// completion callback registered — the final reply replaces the placeholder — and the row
    /// redrawn. Android's bubble then subscribes to the run (`CometChatAIAssistantBubble.kt:147-218`);
    /// here the store subscribes and folds the run's events into the row (plan §2.3), so the pure
    /// bubble never subscribes.
    func activateStreamMessage(_ stream: StreamMessage, runID: Int, service: CometChatAIStreamService) {
        processedStreamingRunIDs.insert(runID)
        stream.metaData = [MessageMapper.aiAssistantEventTypeKey: MessageMapper.runStarted]
        let muid = stream.muid
        service.setQueueCompletionCallback(runID) { [weak self] result in
            guard let self, let final = result.aiAssistantMessage,
                  let placeholder = self.activeStreamMessages.removeValue(forKey: runID) else { return }
            let replaced = self.replaceFirst(self.row(final)) {
                $0.raw === placeholder || (($0.raw as? StreamMessage)?.muid == muid)
            }
            if replaced { self.latestMessageID = final.id }
        }
        if streamListeners[runID] == nil {
            let listener = StreamRunListener { [weak self] event in self?.apply(streamEvent: event, runID: runID) }
            streamListeners[runID] = listener
            var blocks = streamBlocks[runID] ?? AIAssistantStream(runID: runID)
            blocks.hasRunStarted = true
            streamBlocks[runID] = blocks
            service.startStreamingForRunId(runID, listener: listener)
        }
        remapStream(stream)
    }

    /// One of the run's events, folded into its placeholder's blocks
    /// (``AIAssistantStream/apply(_:cardLoadingFallback:)``). A card's label with no execution text
    /// is Compose's English for the SwiftUI toolkit and the localised "Thinking" for the UIKit one
    /// (android-bugs.md L121).
    func apply(streamEvent event: AIAssistantBaseEvent, runID: Int) {
        var blocks = streamBlocks[runID] ?? AIAssistantStream(runID: runID, hasRunStarted: true)
        blocks.apply(AIAssistantStreamEvent(event),
                     cardLoadingFallback: toolkit == .swiftUI ? AIAssistantStream.composeCardLoadingFallback
                                                              : CometChatStrings.aiThinking)
        streamBlocks[runID] = blocks
        if let stream = activeStreamMessages[runID] ?? findOrCacheStreamMessage(runID) { remapStream(stream) }
    }

    /// The placeholder's row, mapped again from its object and its run's blocks.
    func remapStream(_ stream: StreamMessage) {
        replaceFirst(row(stream)) { $0.raw === stream || (($0.raw as? StreamMessage)?.muid == stream.muid) }
    }

    /// `addStreamMessage` (VM `:4123-4161`): the placeholder for the reply to `textMessage`, added;
    /// activated at once when its run is already streaming.
    func addStreamMessage(_ textMessage: TextMessage) {
        guard let agent = user, let me = sdk.loggedInUser() else { return }
        let stream = StreamMessage(receiverUid: me.uid ?? "", receiverType: .user, text: "")
        stream.runId = textMessage.id
        stream.sender = agent
        stream.sentAt = Int(sdk.now().timeIntervalSince1970)
        stream.receiver = me
        stream.muid = "stream_\(textMessage.id)"
        stream.parentMessageId = parentMessageID
        activeStreamMessages[textMessage.id] = stream
        addMessage(stream)
        let runID = textMessage.id
        if let service = aiStreamService, service.streamingStates[runID] == .streaming,
           !processedStreamingRunIDs.contains(runID) {
            activateStreamMessage(stream, runID: runID, service: service)
        }
    }

    /// The agent's final reply over the placeholder of its run — or the only placeholder when the
    /// reply names no known run (VM `:4818-4845`). `false` when nothing was replaced.
    func replaceStream(with reply: AIAssistantMessage) -> Bool {
        let runID = reply.runId
        var target: StreamMessage?
        if runID > 0 {
            target = activeStreamMessages[runID]
                ?? rows.lazy.compactMap { $0.raw as? StreamMessage }.first { $0.runId == runID }
        }
        if target == nil {
            let all = rows.compactMap { $0.raw as? StreamMessage }
            if all.count == 1 { target = all[0] }
        }
        guard let target else { return false }
        activeStreamMessages = activeStreamMessages.filter { $0.value !== target }
        let muid = target.muid
        return replaceFirst(row(reply)) {
            $0.raw === target || (!muid.isEmpty && ($0.raw as? StreamMessage)?.muid == muid)
        }
    }

    /// `removeInterruptedStreamMessage` (VM `:2654-2665`): an interrupted placeholder at the end goes
    /// before a new message is added.
    func removeInterruptedStreamMessage() {
        guard let last = rows.last?.raw as? StreamMessage, last.isStreamingInterrupted else { return }
        removeItem(last)
        activeStreamMessages = activeStreamMessages.filter { $0.value !== last }
    }
}

/// The listener the store registers on an activated run — Android's bubble listener
/// (`CometChatAIAssistantBubble.kt:147-218`), moved to the store.
@MainActor
final class StreamRunListener: CometChatAIStreamService.AIStreamListener {
    private let onEvent: @MainActor (AIAssistantBaseEvent) -> Void
    init(_ onEvent: @escaping @MainActor (AIAssistantBaseEvent) -> Void) { self.onEvent = onEvent }
    func onAIAssistantEventReceived(_ event: AIAssistantBaseEvent) { onEvent(event) }
}
