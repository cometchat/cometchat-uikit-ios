import Foundation
import CometChatSDK

// An AI assistant message as its bubble draws it (bubbles.md §4.15; plan §4 states 35–37).
//
// Behaviour is Compose's `CometChatAIAssistantBubble` (`aiassistantbubble/CometChatAIAssistantBubble.kt`
// at ff3d94b42), whose two modes read an SDK object each: `StaticMode` walks an `AIAssistantMessage`'s
// `elements` (`:313-383`); `StreamingMode` keeps an ordered block list that the run's events grow
// (`:125-259`). Here both are values. The list store owns the subscription by `runId` (plan §2.3,
// CometChatCore.md §4) and folds each event into the placeholder with
// ``AIAssistantStream/apply(_:cardLoadingFallback:)``; the bubble renders what it is handed and never
// subscribes — Android's bubble subscribes itself (`:147-218`), which `CometChatUI` cannot, having no
// SDK. What the user sees, stage by stage, is Compose's.

/// What an `agentic` / `assistant` message carries for its bubble — Compose's `AIAssistantMessage`
/// (static) or `StreamMessage` (the streaming placeholder), as values.
public struct AIAssistantReply: Equatable, Sendable {

    /// One of the SDK's `AIAssistantElement`s, read as Compose reads it (`:330-378`).
    public enum Element: Equatable, Sendable {
        /// `"text"` — its data as text, drawn as markdown; nothing when empty (`:332-337`).
        case text(String)
        /// `"card"` — the data's `card` object as JSON, drawn by the cards renderer; nothing when
        /// empty (`:339-375`).
        case card(json: String)
        /// Any other type — Compose skips it silently (`:377`). Kept rather than dropped: a list of
        /// only unknown elements is still non-empty, so the bubble does **not** fall back to the
        /// message's text and draws an empty container, as Compose (android-bugs.md L122).
        case unknown(type: String)
    }

    /// The SDK's `elements`, in order. Empty: the bubble draws the message's text as markdown —
    /// Compose's `elements.isNullOrEmpty()` fallback (`:320-325`).
    public let elements: [Element]
    /// The streaming placeholder's state — Android's `StreamMessage`; `nil` on a final message.
    public let stream: AIAssistantStream?

    public init(elements: [Element] = [], stream: AIAssistantStream? = nil) {
        self.elements = elements
        self.stream = stream
    }

    /// Whether this is the in-progress placeholder rather than a final reply.
    public var isStreaming: Bool { stream != nil }

    /// Compose's reading of one SDK element (`:331-376`): `"text"` takes `data?.toString() ?: ""`;
    /// `"card"` takes the `card` object of a JSON object or a map, as JSON, else `""`; any other type
    /// is ``Element/unknown(type:)``.
    public static func element(type: String, data: Any?) -> Element {
        switch type {
        case "text":
            return .text(data.map(jsonText) ?? "")
        case "card":
            guard let object = data as? [String: Any], let card = object["card"] else { return .card(json: "") }
            return .card(json: jsonText(card))
        default:
            return .unknown(type: type)
        }
    }

    /// The SDK element, read (``element(type:data:)``).
    public static func element(_ sdk: AIAssistantElement) -> Element {
        element(type: sdk.getType(), data: sdk.getData())
    }

    /// A value as org.json's `toString()` writes it: a string as itself, an object or array as
    /// JSON (keys sorted, so a fixture compares), anything else as its description.
    static func jsonText(_ value: Any) -> String {
        if let string = value as? String { return string }
        if JSONSerialization.isValidJSONObject(value),
           let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys]),
           let json = String(data: data, encoding: .utf8) {
            return json
        }
        return "\(value)"
    }

    // MARK: - The row's rules

    /// Whether `message` draws its container clear: an `agentic` message that was not sent to a
    /// group — Compose's rule (`CometChatMessageBubble.kt:378-414`), decided by category and
    /// receiver after every style tier, so an integrator's factory's container colour is lost and a
    /// deleted reply keeps it (android-bugs.md L124). In a group the incoming fill stays. v5 clears
    /// it for any incoming row of an agent chat (`CometChatMessageList.swift:1799-1801`); behaviour
    /// is Compose's.
    public static func drawsClearContainer(_ message: ChatMessage) -> Bool {
        message.kind.category == MessageKind.aiAssistant.category && !message.isGroupMessage
    }

    /// What the copy button under a finished reply copies, or `nil` for no button: a final AI
    /// assistant message with non-empty text — Compose's `resolvedAiCopy` and `AiCopyButton`
    /// (`CometChatMessageBubble.kt:544-551`, `InternalContentRenderer.kt:2157-2160`). The test is the
    /// message's **text**, so a reply carried only in `elements` has no button (android-bugs.md L123);
    /// a streaming placeholder never has one.
    public static func copyText(_ message: ChatMessage) -> String? {
        guard message.kind == .aiAssistant, message.assistant?.isStreaming != true,
              let text = message.text, !text.isEmpty else { return nil }
        return text
    }
}

/// The streaming placeholder's state — Compose's `StreamingMode` block list and flags
/// (`CometChatAIAssistantBubble.kt:125-259`).
public struct AIAssistantStream: Equatable, Sendable {

    /// One block, in arrival order — Compose's `StreamedBlock` (`:125-132`).
    public enum Block: Equatable, Sendable {
        /// Markdown that grows as deltas arrive; `id` is Compose's `"text_<index>"`.
        case text(id: String, markdown: String)
        /// A card being built: its label while it builds.
        case cardLoading(cardID: String, label: String)
        /// A card that arrived, as JSON.
        case cardRendered(cardID: String, json: String)
    }

    /// What the bubble shows — Compose's `when` (`:228-257`).
    public enum Display: Equatable, Sendable {
        /// Nothing arrived and the run has not started: the thinking label (state 35).
        case thinking
        /// The blocks — or, when none arrived yet, the placeholder's text as markdown (a rebind) —
        /// either of which may be empty: once the run starts, the thinking label goes before any
        /// text comes, and the bubble is empty until it does (state 36; android-bugs.md L120).
        case streaming(blocks: [Block], fallbackText: String)
        /// What arrived, then the error box (state 37).
        case interrupted(blocks: [Block], fallbackText: String)
    }

    /// The run the placeholder belongs to — the SDK's `runId`.
    public let runID: Int
    /// The blocks, in arrival order.
    public private(set) var blocks: [Block]
    /// Whether the store stamped `RUN_STARTED` on the placeholder — Android's
    /// `metadata.ai_assistant_event_type == "run_started"` (`:221-223`), stamped when the service
    /// reports the run streaming (VM `activateStreamMessage`, `CometChatMessageListViewModel.kt:1398-1410`).
    public var hasRunStarted: Bool
    /// Android's `StreamMessage.isStreamingInterrupted`, set when the service reports the run
    /// interrupted (VM `:1344-1350`).
    public var isInterrupted: Bool

    public init(runID: Int, blocks: [Block] = [], hasRunStarted: Bool = false, isInterrupted: Bool = false) {
        self.runID = runID
        self.blocks = blocks
        self.hasRunStarted = hasRunStarted
        self.isInterrupted = isInterrupted
    }

    /// The SwiftUI toolkit's label for a card whose start event has no execution text — Compose's
    /// hardcoded English (`:175`), in every locale (android-bugs.md L121). The UIKit toolkit passes
    /// ``CometChatStrings/aiThinking``, as the Kotlin bubble does (`CometChatAIAssistantBubble.kt:569`).
    public static let composeCardLoadingFallback = "Building card…"

    /// One event folded in — Compose's listener (`:148-208`):
    /// - a non-empty delta extends the last block when it is text, else starts a text block
    ///   `"text_<count>"`;
    /// - a card start appends a loading block labelled with its execution text, else `cardLoadingFallback`;
    /// - a card with non-empty JSON replaces the first loading block of its id, else is appended;
    /// - everything else — a card end, run and tool events — changes nothing.
    public mutating func apply(_ event: AIAssistantStreamEvent, cardLoadingFallback: String) {
        switch event {
        case .contentReceived(let delta):
            guard !delta.isEmpty else { return }
            if case .text(let id, let markdown)? = blocks.last {
                blocks[blocks.count - 1] = .text(id: id, markdown: markdown + delta)
            } else {
                blocks.append(.text(id: "text_\(blocks.count)", markdown: delta))
            }
        case .cardStarted(let cardID, let executionText):
            blocks.append(.cardLoading(cardID: cardID, label: executionText ?? cardLoadingFallback))
        case .cardReceived(let cardID, let json):
            guard let json, !json.isEmpty else { return }
            let loading = blocks.firstIndex {
                if case .cardLoading(let id, _) = $0 { return id == cardID }
                return false
            }
            if let loading {
                blocks[loading] = .cardRendered(cardID: cardID, json: json)
            } else {
                blocks.append(.cardRendered(cardID: cardID, json: json))
            }
        case .other:
            return
        }
    }

    /// What to draw, given the placeholder's text (the SDK message's `text`) — Compose's order
    /// (`:224-257`): interrupted first; then thinking while the run has not started and nothing
    /// arrived; else the blocks, or the text when there are none.
    public func display(fallbackText text: String?) -> Display {
        let fallback = blocks.isEmpty ? (text ?? "") : ""
        if isInterrupted { return .interrupted(blocks: blocks, fallbackText: fallback) }
        if !hasRunStarted && blocks.isEmpty && fallback.isEmpty { return .thinking }
        return .streaming(blocks: blocks, fallbackText: fallback)
    }
}

/// One AI assistant event, as the stream placeholder reads it — the four cases Compose's bubble
/// listener handles (`CometChatAIAssistantBubble.kt:150-206`).
public enum AIAssistantStreamEvent: Equatable, Sendable {
    /// `AIAssistantContentReceivedEvent` — a text delta.
    case contentReceived(delta: String)
    /// `AIAssistantCardStartedEvent` — a card begins; `nil` execution text takes the fallback label.
    case cardStarted(cardID: String, executionText: String?)
    /// `AIAssistantCardReceivedEvent` — the card, as JSON (`card?.toString()`, `:180`).
    case cardReceived(cardID: String, json: String?)
    /// Anything else — `AIAssistantCardEndedEvent` included, a no-op there (`:201-203`).
    case other

    /// The SDK event, read. The iOS SDK types `executionText` as a non-optional string, `""` when
    /// the payload has none; Android's is nullable. An empty one is read as absent, so it takes the
    /// fallback label as Android's `null` does.
    public init(_ event: AIAssistantBaseEvent) {
        switch event {
        case let content as AIAssistantContentReceivedEvent:
            self = .contentReceived(delta: content.delta)
        case let started as AIAssistantCardStartedEvent:
            self = .cardStarted(cardID: started.cardId,
                                executionText: started.executionText.isEmpty ? nil : started.executionText)
        case let received as AIAssistantCardReceivedEvent:
            self = .cardReceived(cardID: received.cardId, json: received.card.map(AIAssistantReply.jsonText))
        default:
            self = .other
        }
    }
}
