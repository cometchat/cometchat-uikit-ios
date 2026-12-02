import SwiftUI
import CometChatCore

// The deleted-message tombstone (plan §4 state 15; bubbles.md B1, §4.6). Behaviour is
// Compose's (`CometChatMessageBubble.kt:65-81`, `:463-617`; `InternalContentRenderer.kt:360-363`,
// `:1313-1327`; `ui/CometChatDeleteBubble.kt` at ff3d94b42); the look is v5's
// (`Delete Bubble/CometChatDeleteBubble.swift:22-30`, `:72-97`; `DeleteBubbleStyle.swift` at
// origin/master-v5).
//
//   content     insets p2 top / leading / trailing, 0 bottom — the status line supplies the
//   │           bottom (v5 `:73-81`)
//   └─ row      centred, s1 apart (v5 `:23-29`)
//      ├─ glyph     16 × 16 `cc-message-deleted`, template-tinted (v5 `:40-44`, `:86`)
//      └─ copy      the mapper's tombstone, Body regular (v5 `DeleteBubbleStyle.swift:65`)
//
// **Not a factory key** (B1, android-bugs.md L14). Compose looks a deleted message up under
// `"deleted"`, a key no `"category_type"` factory can ever have, so no factory draws one — not
// its content, style, whole-row view or any other slot. `BubbleFactoryMap.factory(for:)`
// returns `DeletedMessageFactory` for every deleted message, whatever is registered for its
// kind, and every slot but `content` falls to the list's defaults — which is where Compose's
// rules for a deleted message live: the header and avatar as usual; no quote and no thread
// (`MessageSocial.showsQuote`, `showsThreadIndicator`); the reactions footer kept (L16); the
// status line with its time, no receipt, no pinned / saved glyphs and no "edited"
// (`MessageStatusLine`). Only an integrator's `contentView` slot outranks the tombstone, as
// Compose's list `contentView` does (`CometChatMessageBubble.kt:717`).

/// Every deleted message's factory — never registered, never keyed (B1, L14).
struct DeletedMessageFactory: BubbleFactory {
    /// The kind the message had before it was deleted.
    let deletedKind: MessageKind

    /// Compose's `DELETED_KEY` (`CometChatMessageBubble.kt:65`). The map never looks a factory
    /// up by it, so a factory registered under it draws nothing (L14).
    static let key = MessageKind(category: "deleted", type: "")
    var kind: MessageKind { Self.key }

    @MainActor func content(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView {
        AnyView(CometChatDeleteBubble(message: message, alignment: alignment))
    }

    /// The container keeps what the list's rules give the kind, deletion or not. Compose makes a
    /// sticker's wrapper transparent by category and type, not by what it draws
    /// (`CometChatMessageBubble.kt:381-382`, `:420-456`), so a deleted sticker's tombstone has
    /// no bubble behind it (android-bugs.md L145) — on the outgoing side, white copy on the
    /// list's background.
    func style(for alignment: MessageAlignment) -> MessageBubbleStyle? {
        deletedKind == .sticker ? MessageBubbleStyle(backgroundColor: .clear) : nil
    }
}

/// A deleted message's content — Compose's `CometChatDeleteBubble`, public as Compose's is.
///
/// Style: `style` over the row's `deleteBubbleStyle` (the list's incoming / outgoing
/// `MessageBubbleStyle`), over v5's defaults for the side.
public struct CometChatDeleteBubble: View {
    let message: ChatMessage
    let alignment: MessageAlignment
    let style: DeleteBubbleStyle?

    public init(message: ChatMessage, alignment: MessageAlignment, style: DeleteBubbleStyle? = nil) {
        self.message = message
        self.alignment = alignment
        self.style = style
    }

    @Environment(\.cometChatMessageBubbleStyle) private var bubbleStyle
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    var resolved: ResolvedDeleteBubbleStyle {
        ResolvedDeleteBubbleStyle((style ?? DeleteBubbleStyle()).merged(over: bubbleStyle?.deleteBubbleStyle),
                                  alignment: alignment, theme: theme, colorScheme: colorScheme)
    }

    /// The mapper's tombstone, else Compose's default copy (`CometChatDeleteBubble.kt:60`).
    var text: String { message.strings.tombstone ?? CometChatStrings.tombstone }

    public var body: some View {
        DeleteBubbleLayout(text: text, style: resolved, glyphLabel: CometChatStrings.deleteIcon,
                           closesBubble: DeleteBubbleMetrics.closesBubble(message.kind, alignment))
            // Compose describes the row and labels its icon (`CometChatDeleteBubble.kt:96-107`).
            .accessibilityElement(children: .combine)
            .accessibilityLabel { label in
                Text(CometChatStrings.deletedMessage)
                label
            }
            .accessibilityIdentifier("cometchat.message.deleted")
    }
}

/// v5's delete-bubble anatomy — the tombstone's, and the unsupported fallback's, which v5 draws
/// with the same view and only other copy (`CometChatMessageList.swift:2116-2118`,
/// `MessagesDataSource.swift:1221-1253`).
struct DeleteBubbleLayout: View {
    let text: String
    let style: ResolvedDeleteBubbleStyle
    /// The glyph's accessibility label; `nil` hides it as decoration.
    let glyphLabel: String?
    /// No status line follows, so the content closes the bubble itself.
    var closesBubble = false

    var body: some View {
        HStack(alignment: .center, spacing: DeleteBubbleMetrics.spacing) {
            Image(CometChatAsset.messageDeleted)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: DeleteBubbleMetrics.glyph, height: DeleteBubbleMetrics.glyph)
                .foregroundStyle(style.iconTint)
                .accessibilityLabel(glyphLabel ?? "")
                .accessibilityHidden(glyphLabel == nil)
            Text(text)
                .font(style.textFont)
                .foregroundStyle(style.textColor)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(closesBubble ? DeleteBubbleMetrics.closedInsets : DeleteBubbleMetrics.insets)
    }
}

/// v5's measurements (`CometChatDeleteBubble.swift`); padding tokens named as v5 names them.
enum DeleteBubbleMetrics {
    /// `p2` top / leading / trailing, 0 bottom (`:73-81`).
    static let insets = EdgeInsets(top: 8, leading: 8, bottom: 0, trailing: 8)
    /// `p2` on every side where no status line supplies the bottom — a centred row, and a meeting
    /// or AI message, whose line Compose hides even when deleted (L146). v5 never draws the
    /// view without a line under it; the top inset is repeated so the copy does not sit on the
    /// bubble's edge.
    static let closedInsets = EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)
    /// Whether a row of `kind` on `alignment` draws no default status line under the content.
    static func closesBubble(_ kind: MessageKind, _ alignment: MessageAlignment) -> Bool {
        alignment == .centred || MessageStatusLine.isHidden(for: kind)
    }
    /// `s1` (`:28`).
    static let spacing: CGFloat = 4
    /// The glyph's side (`:86`).
    static let glyph: CGFloat = 16
}
