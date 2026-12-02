import SwiftUI
import CometChatCore

// The filter chip rail — CometChatUI.md §1.1 and §2.1, glass.md SG2–SG4.
//
// PURE VALUES. It renders `chips.visible`, marks `chips.selected`, and raises `onFilterTap`.
// The family, combination and collapse rules are the store's (CometChatCore.md §2): a rail that
// decided them would let the two toolkits collapse differently, which is the one thing the shared
// store exists to prevent.
//
// THE RAIL IS NOT A SCROLL VIEW. v5 disables scrolling and lets the strip grow vertically, which
// is what makes its 142 pt wrapped / ~60 pt collapsed heights reachable — and what made
// `search/spike-chiprail` necessary, because the results travel beneath it under glass and the
// list's content inset has to track a height that changes at runtime. The spike's answer: it
// works, in both toolkits, with the inset tracking the rail exactly (spike-report.md §2).

/// The wrapping, non-scrolling rail of filter chips.
public struct SearchChipRail: View {

    private let chips: [SearchFilter]
    private let selected: Set<SearchFilter>
    private let style: CometChatSearchStyle
    private let onFilterTap: ((SearchFilter) -> Void)?

    public init(chips: [SearchFilter],
                selected: Set<SearchFilter> = [],
                style: CometChatSearchStyle = .init(),
                onFilterTap: ((SearchFilter) -> Void)? = nil) {
        self.chips = chips
        self.selected = selected
        self.style = style
        self.onFilterTap = onFilterTap
    }

    /// From a chip state, which is the shape the store publishes.
    public init(state: SearchChipState,
                style: CometChatSearchStyle = .init(),
                onFilterTap: ((SearchFilter) -> Void)? = nil) {
        self.init(chips: state.visible, selected: state.selected, style: style,
                  onFilterTap: onFilterTap)
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public var body: some View {
        let resolved = ResolvedSearchChipStyle(style: style, theme: theme, colorScheme: colorScheme,
                                               renderPath: renderPath,
                                               reduceTransparency: reduceTransparency)
        VStack(spacing: 0) {
            chipRow(resolved)
                .padding(.horizontal, SearchMetrics.railHorizontalInset)
            // v5's unexplained 27 pt (plan §7a D18, register S30), carried because it is baked
            // into the 142 pt and 60 pt heights the appearance baselines pin. It sits INSIDE the
            // rail's material rather than below it — CometChatUI.md §7.2, settled from the spike's
            // screenshot sheet.
            Color.clear.frame(height: SearchMetrics.railPad)
        }
        .frame(maxWidth: .infinity)
        .modifier(SearchChipRailBackground(isMaterial: resolved.isMaterial,
                                           opaque: resolved.railBackgroundColor))
        .accessibilityElement(children: .contain)
        // NO identifier on the container. `.accessibilityIdentifier` on a SwiftUI parent
        // propagates to the accessibility elements beneath it, so one here would rename all seven
        // chips and every query for a chip would find nothing (spike-report.md §5.1).
    }

    @ViewBuilder
    private func chipRow(_ resolved: ResolvedSearchChipStyle) -> some View {
        let layout = SearchChipFlowLayout()
        if resolved.isMaterial, #available(iOS 26.0, *) {
            // Glass elements 8 pt apart each sample their neighbour's edge instead of the content
            // unless they share a container, and the row reads as a smear. The chips are exactly
            // that case (spike-report.md §2 Q2).
            GlassEffectContainer(spacing: SearchMetrics.chipGap) { layout { chipViews(resolved) } }
        } else {
            layout { chipViews(resolved) }
        }
    }

    @ViewBuilder
    private func chipViews(_ resolved: ResolvedSearchChipStyle) -> some View {
        ForEach(chips, id: \.self) { chip in
            Button { onFilterTap?(chip) } label: {
                SearchChip(filter: chip, isSelected: selected.contains(chip), style: resolved)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("cometchat.search.chip.\(chip.rawValue)")
            .accessibilityLabel(CometChatStrings.searchFilterTitle(chip))
            // The selected trait, not just the fill: a screen reader must hear the collapse
            // rather than silently lose five chips (CometChatUI.md §6).
            .accessibilityAddTraits(selected.contains(chip) ? .isSelected : [])
        }
    }
}

// MARK: - Background

/// The rail's own surface. Off the glass path it is v5's opaque fill, byte for byte.
///
/// **On the glass path the rail draws nothing of its own.** It is chrome (glass.md SG2), and on
/// iOS 26 chrome at the top of a list is the system's *scroll edge effect* — the same material the
/// navigation bar and its search field already wear. `SearchRailInset` attaches the rail to that
/// effect, so the field region and the rail read as one continuous surface with the results
/// travelling beneath both. The first version gave the rail a `glassEffect` rectangle of its own,
/// which stacked a second material under the bar's: two islands with a hard edge, and the rows
/// visible between them — the "two separate containers" Ashfaq reported (2026-10-08).
struct SearchChipRailBackground: ViewModifier {
    let isMaterial: Bool
    let opaque: Color

    func body(content: Content) -> some View {
        if isMaterial {
            content
        } else {
            content.background(opaque)
        }
    }
}

/// The rail as chrome over a screen: the underlap contract and the material, in one place.
///
/// Either way the rail's height reaches the list as **content inset, never a layout gap**
/// (glass.md §2). On the glass path it is a `safeAreaBar`, which extends the top scroll edge
/// effect to cover it; on the fallback path it is a plain `safeAreaInset` over the rail's opaque
/// fill, which is v5's strip exactly.
struct SearchRailInset<Rail: View>: ViewModifier {
    let isMaterial: Bool
    @ViewBuilder let rail: () -> Rail

    func body(content: Content) -> some View {
        if isMaterial, #available(iOS 26.0, *) {
            content
                .safeAreaBar(edge: .top, spacing: 0) { rail() }
                // SOFT, named rather than left to the system: under a bar with a stacked field
                // the default is the hard style — a flat band behind the field and chips with a
                // hard bottom edge across the rows. Seen on an iPhone on iOS 27; the UIKit
                // toolkit sets `topEdgeEffect.style = .soft` for the same reason.
                .scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            content.safeAreaInset(edge: .top, spacing: 0) { rail() }
        }
    }
}

// MARK: - Layout

/// v5's left-aligned, wrapping flow. A `LazyVGrid` would column-align the chips; these are
/// intrinsically sized and packed from the leading edge, which is `UICollectionViewFlowLayout`'s
/// behaviour once it is taught not to justify.
struct SearchChipFlowLayout: Layout {
    var spacing: CGFloat = SearchMetrics.chipGap
    var rowSpacing: CGFloat = SearchMetrics.chipGap

    struct Cache {
        var rows: [[Int]] = []
        var sizes: [CGSize] = []
        var size: CGSize = .zero
        /// `-1` is "never measured", so the first pass always computes.
        var width: CGFloat = -1
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    /// The chip set changes identity when the rail collapses, and a stale `sizes` array would
    /// place two chips at seven chips' widths. The width guard alone is not enough: a collapse
    /// does not change the width.
    func updateCache(_ cache: inout Cache, subviews: Subviews) { cache.width = -1 }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        // An UNSPECIFIED width is "how wide would you like to be", and the answer is "one row" —
        // never zero. `proposal.width ?? 0` put every chip on its own row, so seven chips measured
        // six rows and 265 pt where v5 measures three rows and 142. The layout pass below always
        // has a concrete `bounds.width`, so only this query was ever wrong, and it is the one
        // `UIHostingController.sizeThatFits(in:)` asks first.
        measure(width: proposal.width ?? .infinity, subviews: subviews, cache: &cache)
        return cache.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize,
                       subviews: Subviews, cache: inout Cache) {
        measure(width: bounds.width, subviews: subviews, cache: &cache)
        var y = bounds.minY
        for row in cache.rows {
            var x = bounds.minX
            let height = row.map { cache.sizes[$0].height }.max() ?? 0
            for index in row {
                subviews[index].place(at: CGPoint(x: x, y: y),
                                      proposal: ProposedViewSize(cache.sizes[index]))
                x += cache.sizes[index].width + spacing
            }
            y += height + rowSpacing
        }
    }

    /// Measured once per width per subview set and cached. A custom `Layout` that re-measures on
    /// every pass loops in `sizeThatFits` on a fast gesture — found on the bubble layout.
    private func measure(width: CGFloat, subviews: Subviews, cache: inout Cache) {
        let width = width > 0 ? width : .infinity
        guard cache.width != width || cache.sizes.count != subviews.count else { return }
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        var rows: [[Int]] = []
        var row: [Int] = []
        var x: CGFloat = 0
        for (index, size) in sizes.enumerated() {
            if !row.isEmpty, x + size.width > width {
                rows.append(row)
                row = []
                x = 0
            }
            row.append(index)
            x += size.width + spacing
        }
        if !row.isEmpty { rows.append(row) }
        let height = rows.reduce(CGFloat(0)) { total, row in
            total + (row.map { sizes[$0].height }.max() ?? 0) + rowSpacing
        } - (rows.isEmpty ? 0 : rowSpacing)
        // The reported width is the content's, not the proposal's: an infinite proposal must not
        // come back as an infinite size.
        let contentWidth: CGFloat = rows.map { (row: [Int]) -> CGFloat in
            row.reduce(CGFloat(0)) { $0 + sizes[$1].width } + CGFloat(max(0, row.count - 1)) * spacing
        }.max() ?? 0
        cache = Cache(rows: rows, sizes: sizes,
                      size: CGSize(width: width.isFinite ? width : contentWidth,
                                   height: max(0, height)),
                      width: width)
    }
}

// MARK: - Metrics

/// v5's numbers, read off the component rather than designed here.
enum SearchMetrics {
    /// `FilterCell`'s fixed height constraint.
    public static let chipHeight: CGFloat = 33
    /// `contentView.layer.cornerRadius` — a pill at that height.
    public static let chipRadius: CGFloat = 16.5
    /// The icon/label stack's leading and trailing insets.
    public static let chipHorizontalInset: CGFloat = 12
    /// The stack's own spacing.
    public static let chipStackSpacing: CGFloat = 4
    /// A raw 14 pt system font, not a typography token — v5 ships it that way.
    public static let chipFontSize: CGFloat = 14
    /// `minimumInteritemSpacing` and `minimumLineSpacing`.
    public static let chipGap: CGFloat = 8
    /// The rail is inset 20 pt each side, unlike the results surface, which is full bleed.
    public static let railHorizontalInset: CGFloat = 20
    /// Plan §7a D18. Unexplained in v5 and carried anyway.
    public static let railPad: CGFloat = 27
    /// A section header's height, at **any** count — v5's Messages header collapsed to zero with
    /// three or fewer hits, which is the most visible of D9's five corrections (register S25).
    public static let sectionHeaderHeight: CGFloat = 30
    /// The "Show More" footer's height.
    public static let seeMoreHeight: CGFloat = 30
    /// A conversation row's avatar — 48, not the list item's 40.
    public static let conversationAvatar: CGFloat = 48
}
