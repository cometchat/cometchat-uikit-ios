import SwiftUI
import CometChatCore

// The bubble registry (plan D4) — Android's `BubbleFactory`, self-describing and passed as a
// list, keyed by `MessageKind` instead of a `"category_type"` string. It lives here, in the
// pure layer, so every bubble renders from fixtures with no SDK. The UIKit toolkit cannot see
// it and keeps v5's `CometChatMessageTemplate` instead (plan D4).

/// Draws one kind of message. Only `content` is required; every other slot returns `nil` by
/// default, which means "the list's default" (plan §5 rule 1).
///
/// Every slot receives the message and its alignment (rule 2). A factory that returns a
/// `bubbleView` replaces the whole row, and no slot is consulted (rule 3).
public protocol BubbleFactory: Sendable {
    var kind: MessageKind { get }

    /// The payload — the one required slot.
    @MainActor func content(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView

    @MainActor func leadingView(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView?
    @MainActor func headerView(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView?
    @MainActor func replyView(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView?
    @MainActor func statusInfoView(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView?
    @MainActor func bottomView(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView?
    @MainActor func footerView(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView?
    @MainActor func threadView(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView?
    /// The whole row — Android's `getBubbleView`, v5's `bubbleView`.
    @MainActor func bubbleView(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView?
    /// The factory's own container style — the chain's first tier (plan §5 rule 5).
    func style(for alignment: MessageAlignment) -> MessageBubbleStyle?
    /// The bottom slot, told the list's `hideModerationView` — Android's
    /// `getBottomView(message, alignment, style, hideModerationView)` (`BubbleFactory.kt:244-249`).
    /// The row asks this one; by default it is ``bottomView(_:_:)``, which ignores the flag.
    @MainActor func bottomView(_ message: ChatMessage, _ alignment: MessageAlignment,
                               hideModerationView: Bool) -> AnyView?
}

extension BubbleFactory {
    public func leadingView(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView? { nil }
    public func headerView(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView? { nil }
    public func replyView(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView? { nil }
    public func statusInfoView(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView? { nil }
    public func bottomView(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView? { nil }
    public func footerView(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView? { nil }
    public func threadView(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView? { nil }
    public func bubbleView(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView? { nil }
    public func style(for alignment: MessageAlignment) -> MessageBubbleStyle? { nil }
    @MainActor public func bottomView(_ message: ChatMessage, _ alignment: MessageAlignment,
                                      hideModerationView: Bool) -> AnyView? {
        bottomView(message, alignment)
    }
}

/// `MessageKind` → factory. Built-ins first, then the integrator's list, **last wins** —
/// Android's `toFactoryMap`. Lookup is total: an unknown kind gets the unsupported fallback,
/// never `nil` (P11).
public struct BubbleFactoryMap: Sendable {
    private let factories: [MessageKind: any BubbleFactory]
    private let fallback: any BubbleFactory
    /// The kinds an integrator's factory answers — Compose's `factory != null`, which turns off
    /// a centred row's minimal chrome (`CometChatMessageBubble.kt:463`; android-bugs.md L15).
    private let customKinds: Set<MessageKind>

    public init(builtIns: [any BubbleFactory] = BubbleFactoryMap.builtIns,
                custom: [any BubbleFactory] = []) {
        var map: [MessageKind: any BubbleFactory] = [:]
        for factory in builtIns + custom { map[factory.kind] = factory }
        factories = map
        fallback = UnsupportedBubbleFactory()
        customKinds = Set(custom.map(\.kind))
    }

    /// Whether `kind` is drawn by an integrator's factory rather than a built-in.
    func isCustom(_ kind: MessageKind) -> Bool { customKinds.contains(kind) }

    /// Whether `message` is drawn by an integrator's factory: never a deleted one, whose key no
    /// factory can register (B1, L14) — so a deleted action row stays minimal, as on Compose.
    func isCustom(_ message: ChatMessage) -> Bool { !message.isDeleted && isCustom(message.kind) }

    public func factory(for kind: MessageKind) -> any BubbleFactory {
        factories[kind] ?? fallback
    }

    /// The factory that draws `message`: the tombstone for a deleted message, whatever its kind
    /// and whatever is registered for it — Compose's `buildFactoryKey` (`CometChatMessageBubble.kt:75-81`;
    /// bubbles.md B1, android-bugs.md L14) — else ``factory(for:)-(MessageKind)``.
    func factory(for message: ChatMessage) -> any BubbleFactory {
        message.isDeleted ? DeletedMessageFactory(deletedKind: message.kind) : factory(for: message.kind)
    }

    /// The built-in factories. Each bubble branch adds its own.
    public static let builtIns: [any BubbleFactory] = [TextBubbleFactory(), GroupActionBubbleFactory(), CallActionBubbleFactory(kind: .audioCall), CallActionBubbleFactory(kind: .videoCall),
                                                       ImageBubbleFactory(), VideoBubbleFactory(), FileBubbleFactory(),
                                                       AudioBubbleFactory(), VoiceNoteBubbleFactory(), StickerBubbleFactory(),
                                                       MeetingBubbleFactory(),
                                                       PollBubbleFactory(),
                                                       CollaborativeBubbleFactory(kind: .document), CollaborativeBubbleFactory(kind: .whiteboard),
                                                       AIAssistantBubbleFactory(),
                                                       CardBubbleFactory()]
}

// MARK: - The row's bubble style, for content

extension EnvironmentValues {
    /// The resolved container style of the bubble being drawn — how a factory's content reads
    /// its text colour without being handed a style (the row sets it).
    @Entry public var cometChatMessageBubbleStyle: ResolvedMessageBubbleStyle? = nil
}

// MARK: - Built-ins of the skeleton

// `TextBubbleFactory` — markdown, mentions, code and quotes — is in `Bubbles/TextBubbleFactory.swift`.

// `GroupActionBubbleFactory` and `CallActionBubbleFactory` are in `Bubbles/ActionBubbleFactory.swift`.

// `FileBubbleFactory` — the file stack and Android's legacy file bubble — is in `Bubbles/FileBubbleFactory.swift`.

// `AudioBubbleFactory` and `VoiceNoteBubbleFactory` — the audio cards, the voice note and Android's
// legacy single audio — are in `Bubbles/AudioBubbleFactory.swift`.

// `StickerBubbleFactory` — the sticker, its chrome decided by the row — is in `Bubbles/StickerBubbleFactory.swift`.

// `MeetingBubbleFactory` is in `Bubbles/MeetingBubbleFactory.swift`.
// `PollBubbleFactory` — the poll and its vote, the network call the connected layer's — is in
// `Bubbles/PollBubbleFactory.swift`.
// `CollaborativeBubbleFactory` — documents and whiteboards, Open raised to the connected layer — is in
// `Bubbles/CollaborativeBubbleFactory.swift`.

// `AIAssistantBubbleFactory` — final AI replies and the streaming placeholder — is in
// `Bubbles/AIAssistantBubbleFactory.swift`.

// `CardBubbleFactory` — the card renderer, or its text fallback — is in `Bubbles/CardBubbleFactory.swift`.

/// State 25 — never a blank row. Behaviour is Compose's `FallbackBubble`
/// (`CometChatMessageBubble.kt:751-753`, `:803-810`): "Unsupported: category_type" in hardcoded
/// English (android-bugs.md L76), no style of its own, the kind's usual chrome around it. The look
/// is v5's, which draws an unsupported message with its delete bubble and other copy
/// (`CometChatMessageList.swift:2116-2118`; for `interactive`, `MessagesDataSource.swift:1221-1253`,
/// bubbles.md B8) — so not Compose's Caption1 `textTertiary` text on 12 pt padding.
public struct UnsupportedBubbleFactory: BubbleFactory {
    public init() {}
    /// Never registered; the map returns it for any kind it does not hold.
    public var kind: MessageKind { MessageKind(category: "", type: "") }

    @MainActor public func content(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView {
        AnyView(UnsupportedContent(kind: message.kind, alignment: alignment))
    }
}

/// The unsupported fallback: v5's delete-bubble anatomy with Compose's text. The list's
/// `deleteBubbleStyle` does not reach it, as no style reaches Compose's `FallbackBubble`.
struct UnsupportedContent: View {
    let kind: MessageKind
    let alignment: MessageAlignment
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        DeleteBubbleLayout(text: CometChatStrings.unsupportedMessage(kind),
                           style: ResolvedDeleteBubbleStyle(nil, alignment: alignment, theme: theme,
                                                            colorScheme: colorScheme),
                           glyphLabel: nil, closesBubble: DeleteBubbleMetrics.closesBubble(kind, alignment))
            .accessibilityIdentifier("cometchat.message.unsupported")
    }
}
