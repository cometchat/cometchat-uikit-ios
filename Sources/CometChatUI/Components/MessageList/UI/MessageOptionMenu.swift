import SwiftUI
import CometChatCore

// The long-press menu (plan D11, states 41–42): the quick-reactions bar above the bubble, the
// bubble redrawn over a dimmed page, the option card below it.
//
// Liquid Glass (phase 1, approved): the card, the bar and the add-reaction button are Liquid
// Glass where Core's one rule says so — `GlassRendering.isMaterial`, carried on
// `ResolvedMessagePopupMenuStyle.isMaterial`. Below iOS 26, on the `.fallback` path and under
// Reduce Transparency every surface keeps v5's opaque fill.
//
// The page behind is a flat dim on every path — black at 40 % in light, 60 % in dark, no blur —
// and the menu moves on springs, as Apple Messages on iOS 26 does (ENG-57991, Ashfaq 2026-11-25).
// That reverses ENG-40950 (2026-10-29), which kept v5's `.systemUltraThinMaterial` blur behind the
// menu and v5's 0.15 s ease: the glass now floats over the dimmed page itself. The card is 26 pt
// continuous and the bar a capsule on both paths; the metrics are otherwise v5's.
//
// Behaviour is Compose's `CometChatMessagePopupMenu` (`CometChatMessagePopupMenu.kt:173-684`),
// but for "More": the options come split by Core's `MessageOptionsPaginator.split` — the first
// six, then a "More" row that expands the rest in place, inside the same card, and as that
// group's header collapses them again (ENG-57994, Ashfaq 2026-11-25; iOS's own submenus). "More"
// never closes the menu or reaches `onMessageOptionClick`, there is no "Back", and the card is as
// wide as its widest row in either state, so expanding never changes its width (`:540-581`). That
// reverses plan D11's first choice, Android's pages. The look and the placement are v5's
// `MessagePopupViewController` (`MessagePopupViewController.swift:147-215`, `:280-482`): the card
// anchored under the bubble and the bar above it, both on the bubble's side, pushed back inside
// 80 pt from the top and 40 pt from the bottom; 44 pt rows, title then glyph; a plain table's
// hairlines; v5's quick-reactions bar (`CometChatQuickReactions.swift:70-117`).

// MARK: - Look

/// v5's values (`MessagePopupViewController.swift`, `CometChatMessageOption.swift:16-21`,
/// `QuickReactionsStyle.swift`), resolved against the theme. Compose's list has no style parameter
/// for its popup (`CometChatMessageList.kt:2315-2323` passes none), so neither does this one.
struct ResolvedMessagePopupMenuStyle {
    // The card
    let cardBackground: Color
    let divider: Color
    let titleFont: Font
    let titleColor: Color
    let iconTint: Color
    /// The built-in Delete's title and glyph — v5's `getDeleteOption` (`MessagesDataSource.swift:26-29`),
    /// Compose `CometChatMessageList.kt:913-918`. Handed to Core's `resolve` as a value.
    let destructiveColor: CometChatPalette.RGBA
    // The quick-reactions bar
    let reactionsBackground: Color
    let reactionsBorder: Color
    let reactionFont: Font
    let addBackground: Color
    let addTint: Color
    let addCornerRadius: CGFloat
    /// Whether the menu's three surfaces — the option card, the quick-reactions bar and the
    /// add-reaction button — are Liquid Glass (Liquid Glass phase 1). The dim behind them does not
    /// follow it (ENG-57991). Core's one rule and nothing else decides it
    /// (`GlassRendering.isMaterial`): the `.glass` render path, iOS 26 or later, Reduce
    /// Transparency off. Everywhere else the colours above are drawn, which is v5's look.
    ///
    /// `renderPath` defaults to `.fallback` so the two call sites that build a style only to
    /// read `destructiveColor` (`CometChatMessageList+Menu.swift`, `MessageMenuStory.swift`)
    /// need not name a path they do not draw with; the menu itself always passes the
    /// environment's.
    let isMaterial: Bool

    /// The card: 250 wide (`:185`), 44-pt rows (`:376-378`), 16 in (`:449-451`), 8 between title
    /// and glyph (`:422`), a 20-pt glyph (`:411-412`).
    static let cardMinWidth: CGFloat = 250
    /// The card's corners: 26 pt continuous, as Messages' (ENG-57991) — not a theme shape, and not
    /// a style token (none exists for the popup; adding one is a permanent API).
    static let cardCornerRadius: CGFloat = 26
    static let cardShape = RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
    static let rowHeight: CGFloat = 44
    static let rowInset: CGFloat = 16           // p4
    static let rowSpacing: CGFloat = 8          // p2
    static let iconSize: CGFloat = 20
    /// The "More" row's chevron, after its glyph (ENG-57994): the symbol at 12 pt semibold in a
    /// 12-pt box — the UIKit toolkit's row draws the same.
    static let chevronSize: CGFloat = 12
    static let chevronFont = Font.system(size: chevronSize, weight: .semibold)
    /// The bar: 238 × 40 (`:178-181`), p3 across and p down (`CometChatQuickReactions.swift:77`),
    /// s1 between (`:75`), a capsule (ENG-57991; v5's r5 was the same curve at this height), a 1-pt
    /// border; the add button 24 square with its glyph at 70 % (`:139-148`).
    static let reactionsMinWidth: CGFloat = 238
    static let reactionsHeight: CGFloat = 40
    static let reactionsHorizontalInset: CGFloat = 12   // p3
    static let reactionsVerticalInset: CGFloat = 2      // p
    static let reactionsSpacing: CGFloat = 4            // s1
    /// Circular ends: at half the bar's height a continuous curve has no room to ease in, and its
    /// border drew a straight hairline at each end (the UIKit bar's ENG-58012).
    static let reactionsShape = Capsule(style: .circular)
    static let reactionsBorderWidth: CGFloat = 1
    static let addSize: CGFloat = 24
    static let addGlyphScale: CGFloat = 0.7
    /// The page behind the menu: black at 40 % in light, 60 % in dark (ENG-57991) — the same
    /// numbers in the UIKit toolkit, and no style token for it.
    static func dimOpacity(for colorScheme: ColorScheme) -> Double { colorScheme == .dark ? 0.6 : 0.4 }
    static func dim(for colorScheme: ColorScheme) -> Color { Color.black.opacity(dimOpacity(for: colorScheme)) }

    init(theme: CometChatTheme, colorScheme: ColorScheme,
         renderPath: RenderPath = .fallback, reduceTransparency: Bool = false) {
        let c = theme.colors(for: colorScheme), t = theme.typography
        // v5 fills each row with `backgroundColor01` at 80 % over the table's own system
        // background (`CometChatMessageOption.swift:18`) — `background1` to the eye.
        cardBackground = c.background1
        divider = CometChatColorScheme.color(
            CometChatPalette.color(.messageOptionDivider, colorScheme == .dark ? .dark : .light))
        titleFont = t.bodyRegular                                        // v5 Body.regular
        titleColor = c.textPrimary                                       // v5 textColorPrimary
        iconTint = c.iconTintPrimary                                     // v5 iconColorPrimary
        destructiveColor = CometChatColorScheme.rgba(c.error, isDark: colorScheme == .dark)   // v5 errorColor
        reactionsBackground = c.background1                              // v5 backgroundColor01
        reactionsBorder = c.strokeLight                                  // v5 borderColorLight
        reactionFont = t.heading2Regular                                 // v5 Heading2.regular
        addBackground = c.background3                                    // v5 backgroundColor03
        addTint = c.iconTintSecondary                                    // v5 iconColorSecondary
        addCornerRadius = theme.shapes.medium                            // v5 r3
        isMaterial = GlassRendering.isMaterial(renderPath: renderPath,
                                               reduceTransparency: reduceTransparency)
    }

    /// The option's own colour, else the menu's. The built-in Delete arrives already coloured
    /// (`MessageOptionsPolicy.resolve`'s `destructiveColor`).
    func titleColor(for option: MessageOption) -> Color {
        option.titleColor.map(CometChatColorScheme.color) ?? titleColor
    }

    func iconTint(for option: MessageOption) -> Color {
        option.iconTintColor.map(CometChatColorScheme.color) ?? iconTint
    }
}

// MARK: - The option card

/// One row: the title, then the glyph at the trailing edge (v5's `ContextMenuTextCell`,
/// `MessagePopupViewController.swift:399-482`).
struct MessageOptionRow: View {
    let option: MessageOption
    let style: ResolvedMessagePopupMenuStyle
    /// `false` measures the row's own width, for the card's width anchor.
    var fillsWidth = true
    /// The "More" row's chevron: pointing on, toward the reader's trailing edge, while the rest is
    /// folded away, and down once the row heads the expanded group. `nil` for every other row.
    var disclosure: Disclosure? = nil

    enum Disclosure: Equatable {
        case collapsed, expanded
    }

    /// The row's layout direction, which decides the chevron's turn (`chevronTurn`).
    @Environment(\.layoutDirection) private var layoutDirection

    /// How far the down-pointing chevron is turned: none expanded, a quarter turn toward the
    /// trailing edge collapsed — -90° in left-to-right, +90° in right-to-left, as the UIKit
    /// toolkit's `chevronTransform` turns it (`MessagePopupViewController.swift:619-622`, ENG-58531).
    /// The chevron is drawn pinned to left-to-right, so SwiftUI does not mirror the turn again.
    static func chevronTurn(_ disclosure: Disclosure, layoutDirection: LayoutDirection) -> Angle {
        switch disclosure {
        case .expanded: .zero
        case .collapsed: layoutDirection == .rightToLeft ? .degrees(90) : .degrees(-90)
        }
    }

    var body: some View {
        HStack(spacing: ResolvedMessagePopupMenuStyle.rowSpacing) {
            Text(option.title)
                .font(style.titleFont)
                .foregroundStyle(style.titleColor(for: option))
                .lineLimit(1)
            if fillsWidth { Spacer(minLength: 0) }
            if let icon = option.icon {
                glyph(icon)
                    .foregroundStyle(style.iconTint(for: option))
                    .frame(width: ResolvedMessagePopupMenuStyle.iconSize,
                           height: ResolvedMessagePopupMenuStyle.iconSize)
            }
            if let disclosure {
                Image(systemName: "chevron.down")
                    .font(ResolvedMessagePopupMenuStyle.chevronFont)
                    .foregroundStyle(style.iconTint(for: option))
                    .frame(width: ResolvedMessagePopupMenuStyle.chevronSize,
                           height: ResolvedMessagePopupMenuStyle.chevronSize)
                    .rotationEffect(Self.chevronTurn(disclosure, layoutDirection: layoutDirection))
                    // Pinned, so the turn above is the drawn one in both directions.
                    .environment(\.layoutDirection, .leftToRight)
            }
        }
        .padding(.horizontal, ResolvedMessagePopupMenuStyle.rowInset)
        .frame(minHeight: ResolvedMessagePopupMenuStyle.rowHeight)
        .contentShape(Rectangle())
    }

    @ViewBuilder private func glyph(_ icon: MessageOptionIcon) -> some View {
        switch icon {
        case .system(let name): Image(systemName: name).resizable().scaledToFit()
        case .asset(let asset): Image(asset).resizable().renderingMode(.template).scaledToFit()
        }
    }
}

/// What the card draws (ENG-57994): one stack — the first options, "More", the rest — and never
/// pages. Core's `MessageOptionsPaginator.split` decides the two groups, as it does for the UIKit
/// toolkit's popup.
struct MessageOptionCardRows: Equatable {
    /// Shown until "More" is tapped: the first six options, or all of them when there are no more.
    let first: [MessageOption]
    /// What "More" expands, under itself. Empty: the card has no "More" row.
    let overflow: [MessageOption]

    init(_ options: [MessageOption]) {
        (first, overflow) = MessageOptionsPaginator.split(options)
    }

    var hasMore: Bool { !overflow.isEmpty }

    /// The rows a reader sees, top to bottom: the first options and "More" — or, expanded, "More"
    /// as the header and the rest under it.
    func visibleIDs(expanded: Bool) -> [MessageOptionID] {
        guard hasMore else { return first.map(\.id) }
        return expanded ? [.more] + overflow.map(\.id) : first.map(\.id) + [.more]
    }

    /// Whether the first options' rows are in the view tree: while they show, and while a fold is
    /// under way. Folded and at rest they are not built at all — a folded row that is only
    /// invisible stays in the accessibility tree, under the card (measured, ENG-57994).
    func mountsFirst(expanded: Bool, transitioning: Bool) -> Bool {
        !hasMore || !expanded || transitioning
    }

    /// The same for the rows "More" holds.
    func mountsOverflow(expanded: Bool, transitioning: Bool) -> Bool {
        hasMore && (expanded || transitioning)
    }
}

/// Whether the card's "More" group is open. The card owns one; "More" toggles it on the card's
/// spring and never reaches `onSelect`.
@MainActor @Observable final class MessageOptionExpansion {
    var isExpanded: Bool
    /// A fold is under way: both groups' rows are in the tree until the spring has settled.
    private(set) var isTransitioning = false
    /// Counts the folds, so only the latest one's end puts the card at rest.
    @ObservationIgnored private var turn = 0

    init(isExpanded: Bool = false) { self.isExpanded = isExpanded }

    /// "More" was tapped — as a row it expands the rest, as the header it folds them away again.
    ///
    /// The fold ends when SwiftUI says its spring is over (`.removed`: the animation has run to
    /// rest, not only come close), and then the group that left is unmounted, so its rows leave
    /// the accessibility tree. SwiftUI calls that completion exactly once, also when nothing is
    /// animated — animations disabled, or no view drawing the card. A second tap before the first
    /// has ended keeps both groups until the second's own end.
    func toggle() {
        turn += 1
        let started = turn
        isTransitioning = true
        withAnimation(MessagePopupMotion.expansion, completionCriteria: .removed) {
            isExpanded.toggle()
        } completion: { [weak self] in
            guard let self, started == turn else { return }
            isTransitioning = false
        }
    }

    /// A new set of options starts folded, at rest; a fold still under way ends nothing.
    func reset() {
        turn += 1
        isExpanded = false
        isTransitioning = false
    }
}

/// The option card (`CometChatMessagePopupMenu.kt:512-640` for the look; Core's
/// `MessageOptionsPaginator.split` for what "More" holds). One surface in both states: expanding
/// folds the first rows away above "More" and unfolds the rest under it, inside the same card.
struct MessageOptionCard: View {
    let options: [MessageOption]
    let style: ResolvedMessagePopupMenuStyle
    /// Taller than this, the rows scroll — v5 caps the table to the visible band (`:157-163`).
    var maxHeight: CGFloat = .infinity
    /// The "More" row drawn in place of the Kit's own — a story in another language hands its
    /// translated one, as it hands its options; `nil` everywhere else.
    var moreOption: MessageOption? = nil
    let onSelect: (MessageOption) -> Void

    @State private var expansion: MessageOptionExpansion
    @State private var anchorWidth: CGFloat = 0
    /// The rows' own height in the current state, to decide whether they must scroll.
    @State private var rowsHeight: CGFloat = 0
    @Environment(\.displayScale) private var displayScale

    init(options: [MessageOption], style: ResolvedMessagePopupMenuStyle,
         expansion: MessageOptionExpansion = MessageOptionExpansion(),
         maxHeight: CGFloat = .infinity, moreOption: MessageOption? = nil,
         onSelect: @escaping (MessageOption) -> Void) {
        self.options = options; self.style = style; self.maxHeight = maxHeight; self.onSelect = onSelect
        self.moreOption = moreOption
        _expansion = State(initialValue: expansion)
    }

    var rows: MessageOptionCardRows { MessageOptionCardRows(options) }

    var more: MessageOption { moreOption ?? MessageOptionsPolicy.builtIn(.more)! }

    /// An option row's element. UI tests key on these (ENG-57989 R9).
    static func identifier(for id: MessageOptionID) -> String { "cometchat.messageList.option.\(id.rawValue)" }
    /// The "More" row's element, in both states — the UIKit popup's row has the same one.
    static let moreIdentifier = "cometchat.messageList.option.more"

    var body: some View {
        let rows = rows
        stack(rows)
            .frame(width: width)
            .background(alignment: .topLeading) { widthAnchor(rows) }
            .background { surface }
            .clipShape(ResolvedMessagePopupMenuStyle.cardShape)
            .onChange(of: options) { expansion.reset() }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("cometchat.messageList.optionMenu")
    }

    /// The card's own surface: Liquid Glass where Core's one rule says so (`style.isMaterial`),
    /// else v5's opaque `background1` (`MessagePopupViewController.swift:133-134`;
    /// `CometChatMessageOption.swift:18`). The 26-pt continuous shape is the same on both paths —
    /// the plan allows glass to be tinted, never restyled (master plan §4), so nothing else moves.
    @ViewBuilder private var surface: some View {
        let shape = ResolvedMessagePopupMenuStyle.cardShape
        if style.isMaterial, #available(iOS 26.0, *) {
            shape.fill(.clear).glassEffect(.regular, in: shape)
        } else {
            shape.fill(style.cardBackground)
        }
    }

    /// As wide as the widest row in either state, "More" and its chevron included, and never
    /// narrower than v5's 250 (`CometChatMessagePopupMenu.kt:540-581`; `:185`).
    private var width: CGFloat { max(ResolvedMessagePopupMenuStyle.cardMinWidth, anchorWidth) }

    /// Zero-height rows measuring the card's width (Compose's invisible anchor, `:561-575`).
    private func widthAnchor(_ rows: MessageOptionCardRows) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                MessageOptionRow(option: option, style: style, fillsWidth: false)
            }
            if rows.hasMore {
                MessageOptionRow(option: more, style: style, fillsWidth: false, disclosure: .collapsed)
            }
        }
        .fixedSize()
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { anchorWidth = $0 }
        .frame(height: 0, alignment: .top)
        .clipped()
        .hidden()
        .accessibilityHidden(true)
    }

    /// The rows at their own height — the card follows them, on the spring that folds them — or,
    /// taller than `maxHeight`, scrolling inside it.
    @ViewBuilder private func stack(_ rows: MessageOptionCardRows) -> some View {
        let expanded = rows.hasMore && expansion.isExpanded
        let content = VStack(spacing: 0) {
            // Folding away, the first rows leave under the card's top edge as "More" rises to it.
            group(rows.first, shown: !expanded,
                  mounted: rows.mountsFirst(expanded: expanded, transitioning: expansion.isTransitioning),
                  edge: .bottom, hairlineAfterLast: rows.hasMore)
            if rows.hasMore {
                // Navigation only: never `onSelect`, never closes the menu (`:606-623`). The same
                // row in both states — the last row, then the expanded group's header.
                Button { expansion.toggle() } label: {
                    MessageOptionRow(option: more, style: style, disclosure: expanded ? .expanded : .collapsed)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(Self.moreIdentifier)
                group(rows.overflow, shown: expanded,
                      mounted: rows.mountsOverflow(expanded: expanded, transitioning: expansion.isTransitioning),
                      edge: .top, hairlineBeforeFirst: true)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { rowsHeight = $0 }
        if rowsHeight > maxHeight {
            ScrollView { content }.frame(height: maxHeight)
        } else {
            content
        }
    }

    /// One of the two groups either side of "More". Folded, it is no height and clear, and once
    /// the fold has settled its rows are not in the tree (`mounted`): the group is an empty
    /// stack. `edge` is the one its rows keep to as it folds — the one "More" is on.
    private func group(_ options: [MessageOption], shown: Bool, mounted: Bool, edge: Alignment,
                       hairlineBeforeFirst: Bool = false, hairlineAfterLast: Bool = false) -> some View {
        VStack(spacing: 0) {
            if mounted {
                Group {
                    ForEach(Array(options.enumerated()), id: \.offset) { i, option in
                        if i > 0 || hairlineBeforeFirst { hairline }
                        Button { onSelect(option) } label: { MessageOptionRow(option: option, style: style) }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier(Self.identifier(for: option.id))
                    }
                    if hairlineAfterLast { hairline }
                }
                // The rows come and go with the group's own fold, not with a transition of their own.
                .transition(.identity)
            }
        }
        .frame(height: shown ? nil : 0, alignment: edge)
        .clipped()
        .opacity(shown ? 1 : 0)
        .allowsHitTesting(shown)
        .accessibilityHidden(!shown)
    }

    /// A plain table's hairline: one device pixel.
    private var hairline: some View {
        Rectangle().fill(style.divider).frame(height: 1 / max(displayScale, 1))
    }
}

// MARK: - Quick reactions

/// The bar above the bubble: the list's quick reactions, then the add-reaction button (v5's
/// `CometChatQuickReactions`; Compose's `QuickReactionsCard`, `CometChatMessagePopupMenu.kt:374-501`).
struct MessageQuickReactionsBar: View {
    let reactions: [String]
    let style: ResolvedMessagePopupMenuStyle
    let onReaction: (String) -> Void
    /// The add-reaction button's handler. The button is always drawn — both Android toolkits draw
    /// it whenever the bar is shown (`CometChatMessagePopupMenu.kt:460-474` Compose,
    /// `:609-626` View) and so does v5 (`CometChatQuickReactions.swift:139-148`) — and `nil` only
    /// means nothing is wired to it, as the View toolkit's null `EmojiPickerClickListener` does.
    let onAdd: (() -> Void)?
    /// The menu is up: `false` draws every item shrunk and clear, where it starts and ends.
    /// Defaults to the final state, so a story or a snapshot never sees a frame in between.
    var presented = true
    /// The items pop in from the bar's trailing end — an outgoing bubble's corner — else from its
    /// leading end.
    var staggersFromTrailing = false

    private static let barShape = ResolvedMessagePopupMenuStyle.reactionsShape

    var body: some View {
        ViewThatFits(in: .horizontal) {
            bar
            ScrollView(.horizontal, showsIndicators: false) { bar }
                .frame(height: ResolvedMessagePopupMenuStyle.reactionsHeight)
        }
        .background { surface }
        .clipShape(Self.barShape)
        .overlay {
            // v5's 1-pt hairline belongs to the opaque look; the material carries its own edge,
            // as the date pill's glass branch drops the style's border (`MessageListSeparators`).
            if !style.isMaterial {
                Self.barShape
                    .strokeBorder(style.reactionsBorder, lineWidth: ResolvedMessagePopupMenuStyle.reactionsBorderWidth)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cometchat.messageList.quickReactions")
    }

    /// The bar's surface: Liquid Glass where Core's one rule says so, else v5's opaque
    /// `background1` (`CometChatQuickReactions.swift:70-117`). 238 × 40 and a capsule on both paths.
    @ViewBuilder private var surface: some View {
        if style.isMaterial, #available(iOS 26.0, *) {
            Self.barShape.fill(.clear).glassEffect(.regular, in: Self.barShape)
        } else {
            Self.barShape.fill(style.reactionsBackground)
        }
    }

    /// The add-reaction button's 24-pt r12 box: Liquid Glass where Core's one rule says so, else
    /// v5's opaque `background3` (`CometChatQuickReactions.swift:139-148`).
    @ViewBuilder private var addSurface: some View {
        let shape = RoundedRectangle(cornerRadius: style.addCornerRadius)
        if style.isMaterial, #available(iOS 26.0, *) {
            shape.fill(.clear).glassEffect(.regular, in: shape)
        } else {
            shape.fill(style.addBackground)
        }
    }

    /// v5 spreads the items evenly across its 238 pt (`distribution = .equalSpacing`).
    private var bar: some View {
        EqualSpacingRow(minWidth: ResolvedMessagePopupMenuStyle.reactionsMinWidth
                            - 2 * ResolvedMessagePopupMenuStyle.reactionsHorizontalInset,
                        minSpacing: ResolvedMessagePopupMenuStyle.reactionsSpacing) {
            ForEach(Array(reactions.enumerated()), id: \.offset) { index, emoji in
                Button { onReaction(emoji) } label: { Text(emoji).font(style.reactionFont) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(emoji)
                    .accessibilityIdentifier("cometchat.messageList.quickReaction.\(emoji)")
                    .modifier(pop(index))
            }
            Button { onAdd?() } label: {
                Image(systemName: "plus")
                    .resizable().scaledToFit()
                    .foregroundStyle(style.addTint)
                    .frame(width: ResolvedMessagePopupMenuStyle.addSize * ResolvedMessagePopupMenuStyle.addGlyphScale,
                           height: ResolvedMessagePopupMenuStyle.addSize * ResolvedMessagePopupMenuStyle.addGlyphScale)
                    .frame(width: ResolvedMessagePopupMenuStyle.addSize, height: ResolvedMessagePopupMenuStyle.addSize)
                    .background { addSurface }
                    // The whole 24-pt box is the target and the element, not the 17-pt glyph —
                    // the UIKit button is 24 square (`MessagePopupViewController.buildReactions`)
                    // and so is v5's (`CometChatQuickReactions.swift:139-148`).
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(CometChatStrings.addReaction)
            .accessibilityIdentifier("cometchat.messageList.addReaction")
            .modifier(pop(reactions.count))
        }
        .padding(.horizontal, ResolvedMessagePopupMenuStyle.reactionsHorizontalInset)
        .padding(.vertical, ResolvedMessagePopupMenuStyle.reactionsVerticalInset)
        .frame(minHeight: ResolvedMessagePopupMenuStyle.reactionsHeight)
    }

    /// One item's own pop: the emojis and the add button arrive one after another from the
    /// bubble's corner outward, and leave in the reverse order (`MessagePopupMotion`).
    private func pop(_ index: Int) -> MessageReactionPop {
        MessageReactionPop(presented: presented,
                           delay: MessagePopupMotion.itemDelay(index: index, count: reactions.count + 1,
                                                               fromTrailing: staggersFromTrailing,
                                                               presenting: presented))
    }
}

/// The lifted bubble's swell: `MessagePopupMotion.liftScale(at:)` along the spring that carries it.
struct MessageLiftEffect: GeometryEffect {
    var progress: CGFloat
    let anchor: UnitPoint

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    /// The scale about `anchor`, a point of the view's own size.
    func effectValue(size: CGSize) -> ProjectionTransform {
        let scale = MessagePopupMotion.liftScale(at: progress)
        let x = size.width * anchor.x, y = size.height * anchor.y
        return ProjectionTransform(CGAffineTransform(translationX: x, y: y)
            .scaledBy(x: scale, y: scale)
            .translatedBy(x: -x, y: -y))
    }
}

/// A quick-reactions item's entrance and exit: its own scale and opacity on the menu's spring.
struct MessageReactionPop: ViewModifier {
    let presented: Bool
    let delay: Double

    func body(content: Content) -> some View {
        content
            .scaleEffect(presented ? 1 : MessagePopupMotion.collapsedScale)
            .opacity(presented ? 1 : 0)
            .animation(MessagePopupMotion.spring.delay(delay), value: presented)
    }
}

/// A row that spreads its items evenly across at least `minWidth` — `UIStackView`'s
/// `.equalSpacing` — and packs them `minSpacing` apart when they need more.
struct EqualSpacingRow: Layout {
    let minWidth: CGFloat
    let minSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let packed = sizes.reduce(0) { $0 + $1.width } + minSpacing * CGFloat(max(sizes.count - 1, 0))
        return CGSize(width: max(packed, minWidth), height: sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let total = sizes.reduce(0) { $0 + $1.width }
        let gap = sizes.count > 1 ? max(minSpacing, (bounds.width - total) / CGFloat(sizes.count - 1)) : 0
        var x = sizes.count > 1 ? bounds.minX : bounds.midX - (sizes.first?.width ?? 0) / 2
        for (subview, size) in zip(subviews, sizes) {
            subview.place(at: CGPoint(x: x, y: bounds.midY), anchor: .leading, proposal: ProposedViewSize(size))
            x += size.width + gap
        }
    }
}

// MARK: - Placement

/// Where the menu's three parts go — v5's `layoutOptionMenu` (`MessagePopupViewController.swift:169-215`),
/// as a pure function of the bubble's frame and the container, so it is testable without a screen.
enum MessagePopupLayout {
    /// Nothing above this (`:57`).
    static let minY: CGFloat = 80
    /// Nothing below the container's height less this (`:58`).
    static let bottomInset: CGFloat = 40
    /// Between the bar, the bubble and the card (`:60`).
    static let spacing: CGFloat = 10

    struct Frames: Equatable {
        /// `nil` when the menu shows no quick reactions.
        var reactions: CGRect?
        /// The row, redrawn where the bubble goes.
        var row: CGRect
        var card: CGRect
    }

    /// - Parameters:
    ///   - anchor: The long-pressed bubble's column and row, in the container's coordinates
    ///     (left to right, as the screen's).
    ///   - trailing: Align the bar and the card to the bubble's right edge, else its left edge —
    ///     v5's `.right` bubble alignment. The menu passes the outgoing side, mirrored in RTL.
    ///   - reactions: The bar's size; `nil` for no bar.
    ///   - card: The card's size before the height cap.
    static func frames(anchor: MessagePressAnchor, container: CGSize, trailing: Bool,
                       reactions: CGSize?, card: CGSize) -> Frames {
        let bubble = anchor.column
        let maxY = container.height - bottomInset
        func x(_ width: CGFloat) -> CGFloat {
            let raw = trailing ? bubble.maxX - width : bubble.minX
            return min(max(raw, 0), max(container.width - width, 0))
        }
        var bar = reactions.map { CGRect(x: x($0.width), y: bubble.minY - $0.height - spacing,
                                         width: $0.width, height: $0.height) }
        let cardHeight = min(card.height, max(maxY - minY, 0))
        var menu = CGRect(x: x(card.width), y: bubble.maxY + spacing, width: card.width, height: cardHeight)
        var row = anchor.row

        // Not enough room below: everything moves up (`:196-202`).
        var dy: CGFloat = 0
        if menu.maxY > maxY { dy -= menu.maxY - maxY }
        // Then not enough above: everything moves down (`:204-209`).
        let top = (bar?.minY ?? bubble.minY) + dy
        if top < minY { dy += minY - top }
        bar = bar?.offsetBy(dx: 0, dy: dy)
        menu = menu.offsetBy(dx: 0, dy: dy)
        row = row.offsetBy(dx: 0, dy: dy)
        // A bubble too tall for all three: the card sits at the bottom, over it (`:211-214`).
        if bubble.height + (reactions?.height ?? 0) + minY + cardHeight > container.height {
            menu.origin.y = maxY - cardHeight
        }
        return Frames(reactions: bar, row: row, card: menu)
    }
}

// MARK: - Motion

/// How the menu moves (ENG-57991): Messages' springs, one per part, in place of v5's single 0.15 s
/// ease. Presenting, the bubble lifts, the bar grows out of the bubble's corner 40 ms later with
/// its items popping in 25 ms apart, and the card rises 80 ms after the bubble. Dismissing runs the
/// same springs the other way round: the card first, the bar collapsing into its corner with the
/// items leaving in reverse, the bubble settling last. The UIKit toolkit uses the same numbers.
///
/// Internal values, not style tokens: the popup has no style parameter (see the look above).
enum MessagePopupMotion {
    static let duration: Double = 0.35
    static let bounce: Double = 0.25
    /// The one spring every part moves on.
    static let spring = Animation.spring(duration: duration, bounce: bounce)
    /// The dim: the same spring without the bounce — an opacity has nowhere to overshoot to.
    static let dim = Animation.spring(duration: duration, bounce: 0)
    /// The bar's and the card's turn after the bubble (and the bar's and the bubble's after the
    /// card, dismissing).
    static let barDelay: Double = 0.04
    static let cardDelay: Double = 0.08
    /// Between one quick-reactions item and the next.
    static let itemStagger: Double = 0.025
    /// Where the bar and each of its items start from, and collapse to.
    static let collapsedScale: CGFloat = 0.2
    /// The bubble's lift, at its highest.
    static let liftScale: CGFloat = 1.03

    /// The bubble's size along its way: its own at either end, `liftScale` half-way. `progress` is the
    /// bubble's spring, 0 in the list and 1 in its place; a spring's overshoot past either end is the end.
    static func liftScale(at progress: CGFloat) -> CGFloat {
        1 + (liftScale - 1) * sin(.pi * min(max(progress, 0), 1))
    }
    /// How far below its place the card starts.
    static let cardRise: CGFloat = 30
    /// "More" expanding the rest in place, and folding it away again (ENG-57994): the card's rows
    /// and its height, and the parts the taller card moves.
    static let expansion = Animation.spring(duration: 0.35, bounce: 0.2)
    /// The lifted copy fades over the end of the exit, so it is gone before the list's own row is
    /// drawn again — never two bubbles.
    static let copyFade: Double = 0.08

    static func bubbleStart(presenting: Bool) -> Double { presenting ? 0 : cardDelay }
    static func barStart(presenting: Bool) -> Double { barDelay }
    static func cardStart(presenting: Bool) -> Double { presenting ? cardDelay : 0 }

    /// One quick-reactions item's turn. Presenting, the item nearest the bubble's corner goes
    /// first, after the bar itself has started; dismissing, the farthest one does.
    static func itemDelay(index: Int, count: Int, fromTrailing: Bool, presenting: Bool) -> Double {
        let last = max(count - 1, 0)
        let rank = min(max(fromTrailing ? last - index : index, 0), last)
        return presenting ? barDelay + Double(rank) * itemStagger : Double(last - rank) * itemStagger
    }

    /// When the exit is over: the longest of its springs — the bubble's, which starts last, or
    /// the last quick-reactions item's. What the cover waits for before it goes.
    static func exitDuration(itemCount: Int) -> Double {
        duration + max(cardDelay, barDelay, Double(max(itemCount - 1, 0)) * itemStagger)
    }

    /// The transaction the exit runs in: the dim's spring, starting late enough to end with the
    /// longest part. Each part overrides the animation with its own; the completion waits for all.
    static func exit(itemCount: Int) -> Animation {
        dim.delay(exitDuration(itemCount: itemCount) - duration)
    }

    /// The lifted copy's fade: the last `copyFade` of the exit. Presenting, it is simply there.
    static func copyFadeAnimation(itemCount: Int, presenting: Bool) -> Animation? {
        presenting ? nil : .linear(duration: copyFade).delay(exitDuration(itemCount: itemCount) - copyFade)
    }
}

// MARK: - The menu

/// The whole overlay: dim, bar, bubble, card. Values in, events out; `presented` drives the
/// entrance and the exit (`MessagePopupMotion`): the bubble travels to its place and lifts, the bar
/// grows out of the bubble's corner and the card rises 30 pt, fading in.
struct MessagePopupMenu: View {
    let options: [MessageOption]
    /// `nil`: no quick-reactions bar.
    let quickReactions: [String]?
    /// The bubble's frames in this view's coordinates.
    let anchor: MessagePressAnchor
    /// The bubble sits on the reader's trailing side — an outgoing message.
    let trailing: Bool
    let preview: AnyView
    /// The card opens with "More" already expanded — a story's and a snapshot's way to that state.
    var initiallyExpanded = false
    /// The card's "More" row in place of the Kit's own (`MessageOptionCard.moreOption`).
    var moreOption: MessageOption? = nil
    /// Every part's state hangs on this one value, and it defaults to the final one: a story or a
    /// snapshot draws the menu as it rests, never a frame of the way there.
    var presented = true
    /// What the bar's add-reaction button does. The button is always drawn (see
    /// `MessageQuickReactionsBar.onAdd`); `nil` leaves it wired to nothing.
    var onAddReaction: (() -> Void)? = nil
    let onOption: (MessageOption) -> Void
    let onReaction: (String) -> Void
    let onDismiss: () -> Void

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var cardSize = CGSize(width: ResolvedMessagePopupMenuStyle.cardMinWidth, height: 0)
    @State private var barSize = CGSize(width: ResolvedMessagePopupMenuStyle.reactionsMinWidth,
                                        height: ResolvedMessagePopupMenuStyle.reactionsHeight)

    /// The quick-reactions bar's items: the reactions and the add button.
    private var itemCount: Int { quickReactions.map { $0.count + 1 } ?? 0 }

    var body: some View {
        let style = ResolvedMessagePopupMenuStyle(theme: theme, colorScheme: colorScheme,
                                                  renderPath: renderPath,
                                                  reduceTransparency: reduceTransparency)
        // The bubble's side of the screen: its trailing edge is its left one in right-to-left.
        let onRight = trailing != (layoutDirection == .rightToLeft)
        GeometryReader { proxy in
            let estimatedCard = cardSize.height > 0 ? cardSize
                : CGSize(width: cardSize.width,
                         height: CGFloat(min(options.count, MessageOptionsPaginator.maxVisibleOptions + 1))
                            * ResolvedMessagePopupMenuStyle.rowHeight)
            // The frames are the screen's (global, left to right): the menu places its parts in a
            // left-to-right space and gives each part back the reader's direction.
            let f = MessagePopupLayout.frames(anchor: anchor, container: proxy.size, trailing: onRight,
                                              reactions: quickReactions == nil ? nil : barSize, card: estimatedCard)
            ZStack(alignment: .topLeading) {
                // A tap outside closes (v5 `:42-46`, `:81`). The dim takes the transaction's own
                // animation — the cover's — so it is what the exit's completion waits on.
                backdrop
                    .opacity(presented ? 1 : 0)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onDismiss)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel(CometChatStrings.composerClose)
                    .accessibilityIdentifier("cometchat.messageList.menuBackground")

                preview
                    .frame(width: f.row.width, alignment: .topLeading)
                    .environment(\.layoutDirection, layoutDirection)
                    // Gone before the cover is: the list's own row comes back only once the cover
                    // has, so the two are never both drawn.
                    .opacity(presented ? 1 : 0)
                    .animation(MessagePopupMotion.copyFadeAnimation(itemCount: itemCount, presenting: presented),
                               value: presented)
                    // The lift rides the bubble's own spring: up and back as it leaves the list, and played
                    // back as it settles into it. At rest either way — a story too — the bubble is its own size.
                    // It also keeps the fade above apart from the offset below: with nothing between them
                    // SwiftUI moves the offset on the fade's animation, not the spring (measured, ENG-57991).
                    .modifier(MessageLiftEffect(progress: presented ? 1 : 0, anchor: Self.liftAnchor(anchor)))
                    .offset(x: f.row.minX, y: presented ? f.row.minY : anchor.row.minY) // RTL-pinned: screen frames, placed left to right
                    .animation(MessagePopupMotion.spring.delay(MessagePopupMotion.bubbleStart(presenting: presented)),
                               value: presented)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)

                if let reactions = quickReactions, let bar = f.reactions {
                    MessageQuickReactionsBar(reactions: reactions, style: style, onReaction: onReaction,
                                             onAdd: onAddReaction, presented: presented,
                                             staggersFromTrailing: trailing)
                        .environment(\.layoutDirection, layoutDirection)
                        .fixedSize()
                        .onGeometryChange(for: CGSize.self, of: { $0.size }) { barSize = $0 }
                        // Out of the bubble's corner, and back into it.
                        .scaleEffect(presented ? 1 : MessagePopupMotion.collapsedScale,
                                     anchor: onRight ? .bottomTrailing : .bottomLeading)
                        .opacity(presented ? 1 : 0)
                        .animation(MessagePopupMotion.spring.delay(MessagePopupMotion.barStart(presenting: presented)),
                                   value: presented)
                        .offset(x: bar.minX, y: bar.minY) // RTL-pinned: screen frames, placed left to right
                }

                MessageOptionCard(options: options, style: style,
                                  expansion: MessageOptionExpansion(isExpanded: initiallyExpanded),
                                  maxHeight: max(proxy.size.height - MessagePopupLayout.bottomInset - MessagePopupLayout.minY,
                                                 ResolvedMessagePopupMenuStyle.rowHeight),
                                  moreOption: moreOption, onSelect: onOption)
                    .environment(\.layoutDirection, layoutDirection)
                    .fixedSize()
                    .onGeometryChange(for: CGSize.self, of: { $0.size }) { size in
                        // "More" changes the card's height alone, and with it where a menu near an
                        // edge places its parts: they move on the card's own spring. Any other
                        // change — the first measurement, a new width — only places them.
                        let expanding = cardSize.height > 0 && size.width == cardSize.width
                        withAnimation(expanding ? MessagePopupMotion.expansion : nil) { cardSize = size }
                    }
                    .opacity(presented ? 1 : 0)
                    .offset(x: f.card.minX, y: f.card.minY + (presented ? 0 : MessagePopupMotion.cardRise)) // RTL-pinned: screen frames, placed left to right
                    .animation(MessagePopupMotion.spring.delay(MessagePopupMotion.cardStart(presenting: presented)),
                               value: presented)
            }
            .environment(\.layoutDirection, .leftToRight)
        }
        .ignoresSafeArea()
    }

    /// The point the bubble lifts about: its own middle, not the full-width row's — a bubble on one
    /// side would otherwise slide sideways as it grew.
    static func liftAnchor(_ anchor: MessagePressAnchor) -> UnitPoint {
        guard anchor.row.width > 0, anchor.row.height > 0 else { return .center }
        return UnitPoint(x: (anchor.column.midX - anchor.row.minX) / anchor.row.width,
                         y: (anchor.column.midY - anchor.row.minY) / anchor.row.height)
    }

    /// The layer behind the menu: a flat dim over the page — black at 40 % in light, 60 % in dark,
    /// no blur — on **every** path, as Messages dims its page (ENG-57991, Ashfaq 2026-11-25). On
    /// the glass path the card and the bar are Liquid Glass over the dimmed page itself. This
    /// reverses ENG-40950 (Ashfaq 2026-10-29), which had restored v5's `.systemUltraThinMaterial`
    /// here after e3d781d10 retired it on 26. The lifted bubble's neighbours now show through the
    /// dim; its own row does not — the list hides it while the menu is up (`MenuSourceHidden`).
    ///
    /// This is the tap target that closes the menu (v5 `:42-46`, `:81`); the caller's
    /// `.contentShape(Rectangle())` keeps the whole area hittable. It fades on `presented`.
    private var backdrop: some View {
        Rectangle().fill(ResolvedMessagePopupMenuStyle.dim(for: colorScheme))
    }
}

/// Presents ``MessagePopupMenu`` over everything — the header and the composer included, as
/// Compose's `Dialog` and v5's modal do — without the cover's own slide: the cover arrives and
/// leaves in one frame, and what moves is the menu inside it (`MessagePopupMotion`).
struct MessagePopupPresenter<Menu: View>: ViewModifier {
    @Binding var isPresented: Bool
    /// The quick-reactions bar's items — the exit lasts as long as the last of them.
    var itemCount = 0
    let menu: (_ presented: Bool, _ dismiss: @escaping () -> Void) -> Menu
    /// Runs once the cover has gone — where a sheet the menu asked for can be presented.
    var onDismiss: (() -> Void)? = nil
    /// Runs when the cover's content first appears: the preview is on screen, so what it redraws can go.
    var onPresented: (() -> Void)? = nil
    @State private var cover = false

    func body(content: Content) -> some View {
        content
            .onAppear { sync(isPresented) }
            .onChange(of: isPresented) { _, new in sync(new) }
            .fullScreenCover(isPresented: $cover, onDismiss: { onDismiss?() }) {
                MessagePopupCoverContent(itemCount: itemCount, menu: menu,
                                         onPresented: { onPresented?() }) { isPresented = false }
                    .presentationBackground(.clear)
            }
    }

    /// The cover itself never animates — its transition is a slide from the bottom edge. The
    /// keyboard is not left to this: the list resigns the input before it asks for the menu, so
    /// the keyboard leaves on the system's own curve (`MessageMenuKeyboard`).
    private func sync(_ new: Bool) {
        guard cover != new else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { cover = new }
    }
}

/// The cover's content: animates in on appear, animates out before asking to close.
private struct MessagePopupCoverContent<Menu: View>: View {
    let itemCount: Int
    let menu: (_ presented: Bool, _ dismiss: @escaping () -> Void) -> Menu
    let onPresented: () -> Void
    let onClosed: () -> Void
    @State private var presented = false

    var body: some View {
        menu(presented, close)
            .onAppear {
                onPresented()
                withAnimation(MessagePopupMotion.dim) { presented = true }
            }
    }

    /// The exit, then the close — once the longest of the exit's springs has run.
    private func close() {
        withAnimation(MessagePopupMotion.exit(itemCount: itemCount)) { presented = false } completion: { onClosed() }
    }
}
