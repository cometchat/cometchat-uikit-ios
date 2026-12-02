import SwiftUI
import CometChatCore

// The scrim and the card (report/CometChatUI.md §1, §2.2). v5 presents the dialog
// `.overFullScreen` over a 40 % black scrim with a centred card, radius 18, 20 pt from the
// sides and at most 90 % of the screen tall (`CometChatFlagMessage.swift:86`, `:118-133` on
// master-v5). On iOS 26 the card is Liquid Glass (batch §6.1 C1) — the composer's link dialog
// is the precedent — decided by Core's one rule, `GlassRendering.isMaterial`; everywhere else
// it is v5's opaque `background1` card.

/// The flag-message dialog's chrome: a full-screen scrim and, centred over it, the card that
/// holds `content`. ``CometChatFlagMessage`` draws its content in one; use it on its own to
/// stage a custom dialog in the same chrome.
///
/// The card is Liquid Glass on iOS 26 when the environment's `cometChatRenderPath` is `.glass`
/// and Reduce Transparency is off; otherwise it is v5's opaque card, filled with
/// `style.backgroundColor` at `style.borderRadius`. On the glass path neither is read — glass is
/// tintable, not restylable.
public struct FlagMessageCard<Content: View>: View {

    let style: CometChatFlagMessageStyle
    let dismissOnClickOutside: Bool
    let onDismiss: (() -> Void)?
    let content: Content

    /// Creates the chrome.
    ///
    /// - Parameters:
    ///   - style: the card's and the scrim's appearance (`backgroundColor`, `borderRadius`,
    ///     `strokeColor`, `strokeWidth`, `scrimColor`).
    ///   - dismissOnClickOutside: a tap on the scrim calls `onDismiss`. Off by default, as
    ///     Compose's dialog (CD `:114`).
    ///   - onDismiss: the scrim was tapped and `dismissOnClickOutside` allows it. The card
    ///     never dismisses itself; the host does.
    ///   - content: the card's content, inset by nothing — the dialog adds v5's insets.
    public init(style: CometChatFlagMessageStyle = .init(),
                dismissOnClickOutside: Bool = false,
                onDismiss: (() -> Void)? = nil,
                @ViewBuilder content: () -> Content) {
        self.style = style
        self.dismissOnClickOutside = dismissOnClickOutside
        self.onDismiss = onDismiss
        self.content = content()
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var resolved: ResolvedFlagMessageStyle {
        ResolvedFlagMessageStyle(style, theme: theme, colorScheme: colorScheme,
                                 renderPath: renderPath, reduceTransparency: reduceTransparency)
    }

    /// A tap on the scrim: `onDismiss`, when `dismissOnClickOutside` allows it.
    func tapOutside() {
        if dismissOnClickOutside { onDismiss?() }
    }

    /// The scrim behind, its own view with its own tap — a parent tap gesture would swallow the
    /// card's buttons (traps.md) — and the card centred over it.
    public var body: some View {
        let s = resolved
        ZStack {
            s.scrimColor
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { tapOutside() }
                .accessibilityHidden(true)
            FlagMessageCardLayout {
                FlagMessageCardSurface(style: s) { content }
            }
        }
    }
}

/// The card itself: the content in a scroll view (the last resort when the card reaches its
/// 90 % cap — v5 clips), over the glass or opaque surface.
struct FlagMessageCardSurface<Content: View>: View {
    let style: ResolvedFlagMessageStyle
    @ViewBuilder let content: Content

    /// The card's corner radius on the path it is drawn on: v5's 18 on glass, the style's on
    /// the opaque card.
    var cornerRadius: CGFloat {
        style.cardIsMaterial ? FlagMessageMetrics.cardCornerRadius : style.borderRadius
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        ScrollView {
            content
        }
        .scrollBounceBehavior(.basedOnSize)
        .background { surface }
        .clipShape(shape)
        .overlay {
            if style.strokeWidth > 0 {
                shape.strokeBorder(style.strokeColor, lineWidth: style.strokeWidth)
            }
        }
        // The glass is `.clear` underneath: without this a tap between two controls would
        // fall through to the scrim and dismiss.
        .contentShape(shape)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(CometChatStrings.a11yFlagMessageDialog)
        .accessibilityIdentifier("cometchat.flagMessage.dialog")
        .accessibilityAddTraits(.isModal)
    }

    /// The card's surface: Liquid Glass where Core's one rule says so, else v5's opaque card —
    /// the option menu's pattern (`MessageOptionMenu.swift`).
    @ViewBuilder var surface: some View {
        if style.cardIsMaterial, #available(iOS 26.0, *) {
            let shape = RoundedRectangle(cornerRadius: FlagMessageMetrics.cardCornerRadius)
            shape.fill(.clear).glassEffect(.regular, in: shape)
        } else {
            RoundedRectangle(cornerRadius: style.borderRadius).fill(style.backgroundColor)
        }
    }
}

/// Fills its container and centres its one subview: as wide as the container less 20 pt each
/// side, as tall as its content up to 90 % of the container (V5 `:118-133`). Measured in one
/// pass, so the first frame is already the right size.
struct FlagMessageCardLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let card = subviews.first else { return }
        let size = Self.cardSize(in: bounds.size, ideal: { card.sizeThatFits($0) })
        card.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center,
                   proposal: ProposedViewSize(size))
    }

    /// The card's size in a container of `container`, given its ideal size for a proposal.
    static func cardSize(in container: CGSize, ideal: (ProposedViewSize) -> CGSize) -> CGSize {
        let width = max(0, container.width - 2 * FlagMessageMetrics.cardSideInset)
        let height = ideal(ProposedViewSize(width: width, height: nil)).height
        return CGSize(width: width,
                      height: min(height, container.height * FlagMessageMetrics.cardMaxHeightFraction))
    }
}
