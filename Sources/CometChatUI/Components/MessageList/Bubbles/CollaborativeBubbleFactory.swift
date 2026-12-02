import SwiftUI
import CometChatCore

// The collaborative document / whiteboard bubble (bubbles.md §4.12). Behaviour is Compose's
// `CometChatCollaborativeBubble` (`CometChatCollaborativeBubble.kt:76-281`) routed by
// `InternalContentRenderer.kt:1519-1533`: the type and link as Core's `CollaborativeMessage` reads them,
// the mapper's title, subtitle and button text (B9; L19, L171, L172), the subtitle dropped when empty
// (`:247`), and Open, which raises a callback with the link — opening it is the connected layer's
// (Compose's list passes no `onJoinClick`, so its default opens a non-empty link in the browser,
// `:157-166`). The look is v5's `CometChatCollaborativeBubble` (`CometChatCollaborativeBubble.swift:13-157`)
// at 228 wide (`CollaborativeDocumentViewModel.swift:124`, `CollaborativeWhiteboardViewModel.swift:132`):
//
//   stack          vertical; margins p1 top / sides, 0 bottom                            :140-146
//   ├─ banner      140 tall, the stack's width, scale-to-fill, corner r2; the type's art :15-16, DVM:127, WVM:124
//   │              (p2)
//   ├─ row         32 tall at rest; the glyph p1 in, the text p1 after it              :59-77
//   │  ├─ glyph    32 × 32 `collaborative-message-icon`, template, both types          :31-32, :83
//   │  └─ text     title, subtitle under it; the title's bottom p (2) below the glyph's centre, one line each
//   │              (p3)                                                                   :150
//   ├─ divider     0.3 pt, black 40 %                                                     :51-56
//   │              (p1)                                                                   :152
//   └─ Open        25 tall, the stack's width, the text centred                           :44-48
//
// v5 also pins the bubble 145 tall (DVM:125, WVM:133), which cannot hold the 140 pt banner and the
// rest — a v5 bug, not a measurement: the bubble sizes to its content. Not taken from Compose: its
// 240 dp width, 136 dp banner, the document banner on a whiteboard too (`:208`), the per-type glyph
// (`:224-230`), the two-line subtitle and the 1 dp divider (`:253`, `:262`). v5's document bubble
// takes the whiteboard's style (DVM:130) — here both take `collaborativeBubbleStyle`, as Compose's.

// MARK: - Environment

extension EnvironmentValues {
    /// Where Open goes when the bubble's factory has no `onJoinClick` — the connected list opens a
    /// non-empty link (Compose's default handler, `CometChatCollaborativeBubble.kt:157-166`).
    @Entry public var cometChatCollaborativeJoinClick: MessageCollaborativeJoinAction? = nil
}

/// Open was tapped on a collaborative bubble: the message, and the link the bubble read — `""` when
/// the message carries none, which Compose's own handler ignores (`CometChatCollaborativeBubble.kt:158`).
public struct MessageCollaborativeJoinAction: Sendable {
    let handler: @MainActor @Sendable (ChatMessage, String) -> Void

    public init(_ handler: @escaping @MainActor @Sendable (ChatMessage, String) -> Void) {
        self.handler = handler
    }

    @MainActor public func callAsFunction(_ message: ChatMessage, _ url: String) {
        handler(message, url)
    }
}

extension View {
    /// Handles Open on the collaborative document and whiteboard bubbles.
    public func cometChatCollaborativeJoinClick(_ action: MessageCollaborativeJoinAction?) -> some View {
        environment(\.cometChatCollaborativeJoinClick, action)
    }
}

// MARK: - Factory

/// Collaborative messages — `custom/extension_document` and `custom/extension_whiteboard`
/// (bubbles.md §4.12). One factory per kind, as the map keys by kind; both draw the same bubble, as
/// Compose's one branch does (`InternalContentRenderer.kt:1519`).
public struct CollaborativeBubbleFactory: BubbleFactory {
    public let kind: MessageKind
    /// Open, with the link — Compose's `onJoinClick: (String) -> Unit`. `nil` hands the tap to the
    /// environment's ``MessageCollaborativeJoinAction``.
    public let onJoinClick: (@MainActor @Sendable (String) -> Void)?

    /// - Parameter kind: `.document` or `.whiteboard`.
    public init(kind: MessageKind, onJoinClick: (@MainActor @Sendable (String) -> Void)? = nil) {
        self.kind = kind
        self.onJoinClick = onJoinClick
    }

    @MainActor public func content(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView {
        AnyView(CometChatCollaborativeBubble(message: message, alignment: alignment, onJoinClick: onJoinClick))
    }
}

// MARK: - Public view

/// A collaborative message's content — Compose's `CometChatCollaborativeBubble(message:alignment:…)`.
///
/// Style: `style` over the row's `collaborativeBubbleStyle`, over v5's defaults.
public struct CometChatCollaborativeBubble: View {
    let message: ChatMessage
    let alignment: MessageAlignment
    let style: CollaborativeBubbleStyle?
    let onJoinClick: (@MainActor @Sendable (String) -> Void)?

    public init(message: ChatMessage, alignment: MessageAlignment, style: CollaborativeBubbleStyle? = nil,
                onJoinClick: (@MainActor @Sendable (String) -> Void)? = nil) {
        self.message = message; self.alignment = alignment; self.style = style; self.onJoinClick = onJoinClick
    }

    @Environment(\.cometChatMessageBubbleStyle) private var bubbleStyle
    @Environment(\.cometChatCollaborativeJoinClick) private var joinAction
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    /// The type as both toolkits read it — the banner's (v5 draws one per template) and the spoken
    /// description's. A message of another kind reads as a document, Compose's starting value.
    var type: CollaborativeType { message.collaborative?.type ?? .document }
    private var title: String { message.strings.collaborativeTitle ?? "" }
    private var subtitle: String { message.strings.collaborativeSubtitle ?? "" }
    private var buttonText: String { message.strings.collaborativeButton ?? "" }

    public var body: some View {
        let s = ResolvedCollaborativeBubbleStyle((style ?? CollaborativeBubbleStyle()).merged(over: bubbleStyle?.collaborativeBubbleStyle),
                                                 alignment: alignment, theme: theme, colorScheme: colorScheme)
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: CollaborativeBubbleMetrics.bannerSpacing) {
                banner(s)
                infoRow(s)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(CollaborativeMessage.composeAccessibilityLabel(type: type, title: title))
            .accessibilityValue(subtitle)
            Spacer().frame(height: CollaborativeBubbleMetrics.rowSpacing)
            Rectangle()
                .fill(s.separatorColor)
                .frame(height: CollaborativeBubbleMetrics.dividerHeight)
                .accessibilityHidden(true)
            Spacer().frame(height: CollaborativeBubbleMetrics.dividerSpacing)
            openButton(s)
        }
        .padding(CollaborativeBubbleMetrics.margins)
        .frame(width: CollaborativeBubbleMetrics.width)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cometchat.message.collaborative")
    }

    private func banner(_ s: ResolvedCollaborativeBubbleStyle) -> some View {
        let shape = RoundedRectangle(cornerRadius: s.imageCornerRadius, style: .continuous)
        return Image(type == .whiteboard ? CometChatAsset.collaborativeWhiteboardBanner : CometChatAsset.collaborativeDocumentBanner)
            .resizable()
            .frame(maxWidth: .infinity)
            .frame(height: CollaborativeBubbleMetrics.bannerHeight)
            .clipShape(shape)
            .overlay {
                // Compose strokes the banner only for a width above zero (`CometChatCollaborativeBubble.kt:196-204`).
                if s.imageStrokeWidth > 0 {
                    shape.strokeBorder(s.imageStrokeColor, lineWidth: s.imageStrokeWidth)
                }
            }
    }

    private func infoRow(_ s: ResolvedCollaborativeBubbleStyle) -> some View {
        HStack(alignment: .collaborativeTitleBottom, spacing: CollaborativeBubbleMetrics.textLeading) {
            Image(CometChatAsset.collaborativeMessageIcon)
                .resizable()
                .scaledToFit()
                .frame(width: CollaborativeBubbleMetrics.icon, height: CollaborativeBubbleMetrics.icon)
                .foregroundStyle(s.iconTint)
                .alignmentGuide(.collaborativeTitleBottom) { $0[VerticalAlignment.center] + CollaborativeBubbleMetrics.titleDrop }
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(s.titleTextFont)
                    .foregroundStyle(s.titleTextColor)
                    .lineLimit(1)
                    .alignmentGuide(.collaborativeTitleBottom) { $0[.bottom] }
                // Compose drops an empty subtitle (`CometChatCollaborativeBubble.kt:247`).
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(s.subtitleTextFont)
                        .foregroundStyle(s.subtitleTextColor)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, CollaborativeBubbleMetrics.iconLeading)
    }

    private func openButton(_ s: ResolvedCollaborativeBubbleStyle) -> some View {
        Button {
            Self.join(message, onJoinClick: onJoinClick, action: joinAction)
        } label: {
            Text(buttonText)
                .font(s.buttonTextFont)
                .foregroundStyle(s.buttonTextColor)
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: CollaborativeBubbleMetrics.buttonHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("cometchat.message.collaborative.open")
    }
}

extension CometChatCollaborativeBubble {
    /// Open: the link as Core reads it — `""` when the message carries none (Compose's `url`) — to
    /// `onJoinClick`, else to the environment's action with the message (`CometChatCollaborativeBubble.kt:270`).
    @MainActor static func join(_ message: ChatMessage, onJoinClick: (@MainActor @Sendable (String) -> Void)?,
                                action: MessageCollaborativeJoinAction?) {
        let url = message.collaborative?.url ?? ""
        if let onJoinClick { onJoinClick(url) } else { action?(message, url) }
    }
}

extension VerticalAlignment {
    /// v5 hangs the title's bottom `p` (2) below the glyph's centre (`CometChatCollaborativeBubble.swift:71`).
    private enum CollaborativeTitleBottom: AlignmentID {
        static func defaultValue(in d: ViewDimensions) -> CGFloat { d[VerticalAlignment.center] }
    }
    static let collaborativeTitleBottom = VerticalAlignment(CollaborativeTitleBottom.self)
}

/// v5's measurements (`CometChatSpacing` — v6 has no spacing tokens).
enum CollaborativeBubbleMetrics {
    static let width: CGFloat = 228                // CollaborativeDocumentViewModel.swift:124
    /// The stack's margins: p1 top, leading and trailing, 0 bottom (`CometChatCollaborativeBubble.swift:141-146`).
    static let margins = EdgeInsets(top: 4, leading: 4, bottom: 0, trailing: 4)
    static let bannerHeight: CGFloat = 140         // :15
    static let bannerSpacing: CGFloat = 8          // p2, the stack's spacing (:139)
    static let rowSpacing: CGFloat = 12            // p3, after the row (:150)
    static let dividerHeight: CGFloat = 0.3        // :54
    static let dividerSpacing: CGFloat = 4         // p1, after the divider (:152)
    static let buttonHeight: CGFloat = 25          // :46
    static let icon: CGFloat = 32                  // :32
    static let iconLeading: CGFloat = 4            // p1 (:69)
    static let textLeading: CGFloat = 4            // p1 (:70)
    static let titleDrop: CGFloat = 2              // p (:71)
}

// MARK: - Previews

#Preview("Collaborative — document and whiteboard") {
    VStack {
        ForEach(ChatMessage.sampleCollaborativeBubbles["document"] ?? []) { m in
            CometChatCollaborativeBubble(message: m, alignment: m.sender == ChatMessage.sampleMe ? .outgoing : .incoming)
        }
    }
    .padding()
}
