import SwiftUI
import UIKit
import CometChatCore
import CometChatCardsSwift

// The card bubble (bubbles.md §4.13). Behaviour is Compose's `CometChatCardBubble`
// (`CometChatCardBubble.kt:47-107`, drawn from `InternalContentRenderer.kt:1557-1571`): the card's
// schema handed untouched to the cards renderer — `CometChatCardComposable` on Android, its iOS
// twin `CometChatCardView` (cards-sdk-ios 1.2.0) here — in `AUTO` theme mode, at most 75 % wide;
// with no card, a text fallback. Core's `ChatCard` decides which and what the fallback says. The
// look is v5's (`Card Bubble/CometChatCardBubble.swift:32-59`):
//
//   content     inset p2 (8) on every side                                        CCB:36-39, :51-54
//   ├─ card     the renderer, 75 % of the list's width (v5 and Android: the screen's), filled —
//   │           Compose's `widthIn(max)` over the renderer's `fillMaxWidth`        CCB.kt:85-91
//   └─ fallback Body regular, textPrimary on both sides (L176), any number of lines CCB:44-47
//
// A card that is present but cannot be parsed is the renderer's to draw, not the fallback's: iOS's
// renderer shows the card's own `fallbackText`, else its hardcoded "Unable to display this message"
// (`CometChatCardView.swift:149-168`, `:288-294`; android-bugs.md L175).
//
// Card actions: the renderer's taps reach `onCardAction`. The list's factory passes none, as
// Compose's list passes none (ICR `:1566-1570`; android-bugs.md L9); Compose's other channel, the
// `CardActionClicked` UI event, needs the SDK message and is the connected layer's to raise.
// No style of its own — the renderer themes itself (bubbles.md §4.13). The long press is the row's
// (UIKit recognisers, `MessageRowGestures.swift`), so the renderer's buttons keep their taps, as
// Compose's child clickables win over its container's long press (`CometChatCardBubble.kt:59-66`).

// MARK: - The bus bridge

extension EnvironmentValues {
    /// Compose's other channel: every card action also goes out as the `CardActionClicked` UI event
    /// (`CometChatCardBubble.kt:95-103`; the AI bubble's cards, `CometChatAIAssistantBubble.kt:298`,
    /// `:366`). The event carries the SDK message, which only the connected list has — it sets this
    /// to its store's `cardActionClicked(_:actionEvent:)`. `nil`: no bus, as in a preview.
    @Entry package var cometChatCardActionClicked: (@MainActor (ChatMessage, CometChatCardActionEvent) -> Void)? = nil
}

extension View {
    /// Sends every card action — the card bubble's and the AI bubble's — to `handler`, the event
    /// typed `Any` as `CometChatUIEvent.cardActionClicked` carries it (the connected list's hook).
    package func cometChatCardActionClicked(_ handler: (@MainActor (ChatMessage, Any) -> Void)?) -> some View {
        environment(\.cometChatCardActionClicked, Self.bridge(handler))
    }

    private static func bridge(_ handler: (@MainActor (ChatMessage, Any) -> Void)?)
        -> (@MainActor (ChatMessage, CometChatCardActionEvent) -> Void)? {
        guard let handler else { return nil }
        return { message, event in handler(message, event) }
    }
}

/// The built-in card factory — `card/card`.
public struct CardBubbleFactory: BubbleFactory {
    public init() {}
    public var kind: MessageKind { .card }

    @MainActor public func content(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView {
        AnyView(CometChatCardBubble(message: message, alignment: alignment))
    }
}

/// v5's card measurements (v6 has no spacing tokens — bubbles.md §3).
enum CardBubbleMetrics {
    /// The card's and the fallback's inset on every side — p2 (`CometChatCardBubble.swift:36-39`, `:51-54`).
    /// Compose pads only the fallback, by 12 dp (`CometChatCardBubble.kt:80`).
    static let inset: CGFloat = 8
    /// The card's share of the width (`CometChatCardBubble.swift:40`; `CometChatCardBubble.kt:85`).
    static let widthFraction: CGFloat = 0.75

    /// The card's width: 75 % of the list's width (the media bubbles' convention, bubbles.md §4.2), no
    /// wider than the row offers.
    static func cardWidth(listWidth: CGFloat?, proposed: CGFloat?) -> CGFloat {
        let cap = (listWidth ?? 375) * widthFraction
        guard let proposed, proposed.isFinite, proposed > 0 else { return cap }
        return min(cap, proposed)
    }
}

/// A card message's content — Compose's `CometChatCardBubble`.
public struct CometChatCardBubble: View {
    let message: ChatMessage
    let alignment: MessageAlignment
    let onCardAction: (@MainActor (ChatMessage, Any) -> Void)?

    /// - Parameter onCardAction: a tap on one of the card's buttons or links, with the renderer's
    ///   `CometChatCardActionEvent` — Compose's `onCardAction` (`CometChatCardBubble.kt:53`). The list
    ///   never passes one (L9).
    public init(message: ChatMessage, alignment: MessageAlignment,
                onCardAction: (@MainActor (ChatMessage, Any) -> Void)? = nil) {
        self.message = message
        self.alignment = alignment
        self.onCardAction = onCardAction
    }

    @Environment(\.cometChatMessageListWidth) private var listWidth
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cometChatCardActionClicked) private var busAction

    public var body: some View {
        let schema = ChatCard.schemaJSON(message.custom)
        if schema.isEmpty {
            // `alignment` is not read: the fallback is textPrimary on both sides (L176).
            Text(ChatCard.fallbackText(message))
                .font(theme.typography.bodyRegular)
                .foregroundStyle(theme.colors(for: colorScheme).textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(CardBubbleMetrics.inset)
                .accessibilityIdentifier("cometchat.message.card.fallback")
        } else {
            CardSchemaView(schema: schema, listWidth: listWidth, onAction: action)
                .padding(CardBubbleMetrics.inset)
                .accessibilityIdentifier("cometchat.message.card")
        }
    }

    /// The renderer's taps: `onCardAction`, then the bus — both, as Compose fires both channels
    /// (`CometChatCardBubble.kt:95-103`). `nil` with neither.
    private var action: (@MainActor (CometChatCardActionEvent) -> Void)? {
        Self.action(for: message, onCardAction: onCardAction, bus: busAction)
    }

    static func action(for message: ChatMessage, onCardAction: (@MainActor (ChatMessage, Any) -> Void)?,
                       bus: (@MainActor (ChatMessage, CometChatCardActionEvent) -> Void)?)
        -> (@MainActor (CometChatCardActionEvent) -> Void)? {
        guard onCardAction != nil || bus != nil else { return nil }
        return { event in
            onCardAction?(message, event)
            bus?(message, event)
        }
    }
}

// MARK: - The renderer

/// `CometChatCardView` in SwiftUI: set up as Compose sets up `CometChatCardComposable` — `AUTO`
/// theme, the action callback before the schema, since assigning the schema renders
/// (`cardbubble/CometChatCardBubble.kt:96-106`; v5 `CometChatCardBubble.swift:79-86`).
struct CardSchemaView: UIViewRepresentable {
    let schema: String
    let listWidth: CGFloat?
    let onAction: (@MainActor (CometChatCardActionEvent) -> Void)?
    /// The notification feed's card fills the row (CI `:107-130`); the bubble's is 75 % of the list.
    var fillsWidth = false
    /// The renderer's colour and font override — the notification feed's style (V5C `:189-205`).
    var theme: CardTheme?
    /// Bumped when the renderer's content changes size (an accordion opening), so SwiftUI asks again.
    @State private var revision = 0

    init(schema: String, listWidth: CGFloat?, onAction: (@MainActor (CometChatCardActionEvent) -> Void)?,
         fillsWidth: Bool = false, theme: CardTheme? = nil) {
        self.schema = schema
        self.listWidth = listWidth
        self.onAction = onAction
        self.fillsWidth = fillsWidth
        self.theme = theme
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> CometChatCardView {
        let view = Self.makeCardView()
        let revision = $revision
        context.coordinator.observe(view) { revision.wrappedValue &+= 1 }
        applyTheme(view, context.coordinator)
        Self.configure(view, schema: schema, onAction: onAction)
        return view
    }

    func updateUIView(_ view: CometChatCardView, context: Context) {
        _ = revision
        applyTheme(view, context.coordinator)
        Self.configure(view, schema: schema, onAction: onAction)
    }

    /// The override, set only when it changed — assigning it re-renders the card.
    private func applyTheme(_ view: CometChatCardView, _ coordinator: Coordinator) {
        guard coordinator.theme != theme else { return }
        coordinator.theme = theme
        view.themeOverride = theme?.override
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: CometChatCardView, context: Context) -> CGSize? {
        let width = fillsWidth
            ? (proposal.width.flatMap { $0.isFinite && $0 > 0 ? $0 : nil } ?? listWidth ?? 375)
            : CardBubbleMetrics.cardWidth(listWidth: listWidth, proposed: proposal.width)
        return CGSize(width: width, height: Self.fittedHeight(of: uiView, width: width))
    }

    /// The renderer's view, sized by its content. The renderer's `intrinsicContentSize` fits its stack at
    /// the view's current width — before the first layout that is 0, and the answer differs from one card
    /// to the next (cards-sdk-ios 1.2.0; ENG-58014: 143 or 160 pt for a card whose content needs 124). Its
    /// vertical compression resistance therefore sits below `fittingSizeLevel`, so `fittedHeight` is the
    /// height the card's own constraints need at the width it is given, never that guess.
    @MainActor static func makeCardView() -> CometChatCardView {
        let view = CometChatCardView()
        view.setContentCompressionResistancePriority(
            UILayoutPriority(UILayoutPriority.fittingSizeLevel.rawValue - 1), for: .vertical)
        return view
    }

    /// The card's height at `width`: what its content needs, the same for every card with the same schema.
    @MainActor static func fittedHeight(of view: CometChatCardView, width: CGFloat) -> CGFloat {
        let fitted = view.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel)
        return ceil(fitted.height)
    }

    /// Theme mode, then the callback, then the schema — re-rendering only when the schema changed.
    @MainActor static func configure(_ view: CometChatCardView, schema: String,
                                     onAction: (@MainActor (CometChatCardActionEvent) -> Void)?) {
        if view.themeMode != .auto { view.themeMode = .auto }
        view.actionCallback = onAction.map { handler in { event in MainActor.assumeIsolated { handler(event) } } }
        if view.cardJson != schema { view.cardJson = schema }
    }

    @MainActor final class Coordinator {
        /// The theme last handed to the renderer.
        var theme: CardTheme?
        // Read only in `deinit`, after the last main-actor write.
        nonisolated(unsafe) private var token: NSObjectProtocol?

        func observe(_ view: CometChatCardView, _ changed: @escaping @MainActor () -> Void) {
            token = NotificationCenter.default.addObserver(
                forName: CometChatCardView.contentSizeDidChangeNotification, object: view, queue: .main) { _ in
                MainActor.assumeIsolated { changed() }
            }
        }

        deinit {
            if let token { NotificationCenter.default.removeObserver(token) }
        }
    }
}

/// The renderer's theme override as a comparable value — `CometChatCardThemeOverride` is not
/// `Equatable`. v5's four colours and font family (V5C `:189-205`), each light and dark.
struct CardTheme: Equatable {
    var textColor: CometChatCardColorValue?
    var secondaryTextColor: CometChatCardColorValue?
    var buttonFilledBg: CometChatCardColorValue?
    var buttonFilledText: CometChatCardColorValue?
    var fontFamily: String?

    var isEmpty: Bool { self == CardTheme() }

    var override: CometChatCardThemeOverride? {
        guard !isEmpty else { return nil }
        var o = CometChatCardThemeOverride()
        o.textColor = textColor
        o.secondaryTextColor = secondaryTextColor
        o.buttonFilledBg = buttonFilledBg
        o.buttonFilledText = buttonFilledText
        o.fontFamily = fontFamily
        return o
    }

    /// A colour as the renderer takes it: `#RRGGBB` in light and in dark.
    static func value(_ color: UIColor) -> CometChatCardColorValue {
        CometChatCardColorValue(light: hex(color, .light), dark: hex(color, .dark))
    }

    static func hex(_ color: UIColor, _ style: UIUserInterfaceStyle) -> String {
        let resolved = color.resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        resolved.getRed(&r, green: &g, blue: &b, alpha: &a)
        func byte(_ v: CGFloat) -> Int { Int((min(max(v, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", byte(r), byte(g), byte(b))
    }
}

// MARK: - Previews

#Preview("Card — renderable, fallback") {
    VStack(spacing: 12) {
        CometChatCardBubble(message: ChatMessage.sampleCardBubbles["renderable"]![0], alignment: .incoming)
        CometChatCardBubble(message: ChatMessage.sampleCardBubbles["fallbackMessageText"]![0], alignment: .incoming)
    }
    .padding()
}
