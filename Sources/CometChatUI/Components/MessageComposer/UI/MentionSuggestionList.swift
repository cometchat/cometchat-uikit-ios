import SwiftUI

/// A list of suggestions — mentions, or any formatter's — with a loading state, a height cap
/// and paging when scrolled to the end. Compose's public `CometChatSuggestionList`
/// (`shared/suggestionlist/CometChatSuggestionList.kt:134-247` at ff3d94b42); the composer
/// shows it above its box while a mention is being typed (state 20).
///
/// Behaviour is Compose's:
/// - loading with no rows shows three shimmer rows; loading with rows adds one at the end;
/// - rows are separated by a divider inset 16 at each side, none after the last — drawn only
///   with a `separatorHeight`, which v5's look leaves at 0;
/// - `onScrollToBottom` fires when the last row comes into view **and the list scrolls** —
///   a list short enough to show whole never pages on its own — and only when not loading
///   and not empty (`:148-167`);
/// - a row shows the avatar unless `showAvatar` is off or the item hides its leading icon,
///   the name on one line, and the item's `data["infoText"]` beneath it when present.
///
/// The look is v5's compact composer's suggestion view (`CometChatSuggestionView.swift`,
/// origin/master-v5; appearance spec 4.15): 8 pt above and below the rows, rows inset 8 pt
/// vertically and 16 pt at the sides, no separators, a 16-pt card and a soft shadow.
public struct CometChatSuggestionList: View {

    let suggestions: [SuggestionItem]
    let isLoading: Bool
    let style: CometChatSuggestionListStyle
    let showAvatar: Bool
    let itemView: ((SuggestionItem) -> AnyView)?
    let onItemClick: ((SuggestionItem) -> Void)?
    let onScrollToBottom: (() -> Void)?

    /// Creates a suggestion list.
    ///
    /// - Parameters:
    ///   - isLoading: Shows shimmer rows — three with no suggestions, else one after them.
    ///   - showAvatar: Shows each row's avatar, unless the item hides its leading icon.
    ///   - itemView: Replaces each row's content.
    ///   - onItemClick: A row was tapped.
    ///   - onScrollToBottom: The last row came into view on a scroll, while not loading —
    ///     fetch the next page.
    public init(suggestions: [SuggestionItem] = [], isLoading: Bool = false,
                style: CometChatSuggestionListStyle = .init(), showAvatar: Bool = true,
                itemView: ((SuggestionItem) -> AnyView)? = nil,
                onItemClick: ((SuggestionItem) -> Void)? = nil,
                onScrollToBottom: (() -> Void)? = nil) {
        self.suggestions = suggestions
        self.isLoading = isLoading
        self.style = style
        self.showAvatar = showAvatar
        self.itemView = itemView
        self.onItemClick = onItemClick
        self.onScrollToBottom = onScrollToBottom
    }

    /// Replaces the card's resolved fill, or `nil` to use it.
    ///
    /// Internal, and set only by the message composer (`ComposerMentions.swift`): on the glass
    /// path the composer clears the card so its own one material shows through, because the card
    /// is drawn *inside* the container (spec §4.25). It is a separate channel from
    /// `CometChatSuggestionListStyle.backgroundColor` on purpose — that property also feeds
    /// `statusIndicatorRingColor`, and clearing it would take the ring off every avatar dot.
    /// A list used anywhere else keeps its style's fill, untouched.
    var cardFillOverride: Color?

    /// Draws the card in `fill` instead of its style's colour; `nil` restores the style's.
    func cardFill(_ fill: Color?) -> Self {
        var copy = self
        copy.cardFillOverride = fill
        return copy
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    /// Rows of the scrolling list currently in view, by key — Compose's
    /// `layoutInfo.visibleItemsInfo`.
    @State private var visibleKeys: Set<String> = []

    /// The rows in a rounded, height-capped card.
    public var body: some View {
        let s = ResolvedSuggestionListStyle(style, theme: theme, colorScheme: colorScheme)
        let shape = RoundedRectangle(cornerRadius: s.cornerRadius)
        HeightCap(maxHeight: s.maxHeight) { content(s) }
            .frame(maxWidth: .infinity)
            .background(shape.fill(cardFillOverride ?? s.backgroundColor))
            .clipShape(shape)
            .overlay {
                if s.strokeWidth > 0 { shape.strokeBorder(s.strokeColor, lineWidth: s.strokeWidth) }
            }
            // v5's `applyCornerRadiusAndShadow`: black at 10%, radius 10, offset 1,1.
            .shadow(color: s.shadowColor, radius: s.shadowRadius, x: s.shadowOffset.width, y: s.shadowOffset.height)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(CometChatStrings.a11ySuggestionList)
            .accessibilityIdentifier("cometchat.suggestionList")
            .onChange(of: isAtBottom) { _, atBottom in
                if atBottom && !isLoading && !suggestions.isEmpty { onScrollToBottom?() }
            }
    }

    /// Compose's `isAtBottom`: the last item is in view and not every item is — the list
    /// overflows. The shimmer row, when present, is the last item.
    var isAtBottom: Bool {
        Self.isAtBottom(itemKeys: itemKeys, visibleKeys: visibleKeys)
    }

    /// Rows that left the list may still be recorded as visible, so only current keys count.
    static func isAtBottom(itemKeys keys: [String], visibleKeys: Set<String>) -> Bool {
        guard let last = keys.last else { return false }
        let visible = visibleKeys.intersection(keys)
        return visible.contains(last) && visible.count < keys.count
    }

    var itemKeys: [String] {
        var keys = suggestions.enumerated().map { Self.key($0.element, $0.offset) }
        if isLoading && !suggestions.isEmpty { keys.append(Self.shimmerKey) }
        return keys
    }

    static func key(_ item: SuggestionItem, _ index: Int) -> String { "\(item.id)_\(index)" }
    static let shimmerKey = "__shimmer"

    @ViewBuilder
    private func content(_ s: ResolvedSuggestionListStyle) -> some View {
        if isLoading && suggestions.isEmpty {
            VStack(spacing: 0) {
                ForEach(0..<3, id: \.self) { index in
                    SuggestionShimmerRow(style: s)
                    if index < 2 { separator(s) }
                }
            }
            .padding(.vertical, 8)
            .accessibilityHidden(true)
        } else if !suggestions.isEmpty {
            // Sized to its rows up to the cap (`HeightCap`), scrolling past it.
            ScrollView(.vertical) {
                VStack(spacing: 0) { rowContent(s) }
                    .padding(.vertical, 8)
            }
        }
    }

    @ViewBuilder
    private func rowContent(_ s: ResolvedSuggestionListStyle) -> some View {
        ForEach(Array(suggestions.enumerated()), id: \.offset) { index, suggestion in
            VStack(spacing: 0) {
                row(suggestion, s)
                if index < suggestions.count - 1 { separator(s) }
            }
            .modifier(VisibilityTracker(key: Self.key(suggestion, index), visibleKeys: $visibleKeys))
        }
        if isLoading {
            SuggestionShimmerRow(style: s)
                .accessibilityHidden(true)
                .modifier(VisibilityTracker(key: Self.shimmerKey, visibleKeys: $visibleKeys))
        }
    }

    @ViewBuilder
    private func row(_ suggestion: SuggestionItem, _ s: ResolvedSuggestionListStyle) -> some View {
        Button {
            onItemClick?(suggestion)
        } label: {
            if let itemView {
                itemView(suggestion)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            } else {
                SuggestionListItemRow(suggestion: suggestion, showAvatar: showAvatar, style: s)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(CometChatStrings.a11ySuggestion(suggestion.name))
        .accessibilityIdentifier("cometchat.suggestion.\(suggestion.id)")
    }

    @ViewBuilder
    private func separator(_ s: ResolvedSuggestionListStyle) -> some View {
        if s.separatorHeight > 0 {
            Rectangle()
                .fill(s.separatorColor)
                .frame(height: s.separatorHeight)
                .padding(.horizontal, 16)
                .accessibilityHidden(true)
        }
    }
}

/// Records whether a row of the list is in view.
private struct VisibilityTracker: ViewModifier {
    let key: String
    @Binding var visibleKeys: Set<String>

    func body(content: Content) -> some View {
        content.onScrollVisibilityChange(threshold: 0.01) { visible in
            if visible { visibleKeys.insert(key) } else { visibleKeys.remove(key) }
        }
    }
}

/// Compose's `heightIn(max = maxHeight)`: as tall as the content wants, up to the cap. A
/// `frame(maxHeight:)` would instead grow to the cap whatever the content.
struct HeightCap: Layout {
    let maxHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let ideal = child.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        let height = min(ideal.height, maxHeight, proposal.height ?? .infinity)
        return CGSize(width: proposal.width ?? ideal.width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

/// v5's suggestion status dot (`StatusIndicatorStyle`, SUG:24-30; `CometChatListItem.swift:190-192`).
enum SuggestionStatusDot {
    static let size: CGFloat = 14
    static let ringWidth: CGFloat = 3
    static let trailingInset: CGFloat = 1
}

/// Compose's `CometChatSuggestionListItem` (`:253-313`) with v5's insets.
struct SuggestionListItemRow: View {
    let suggestion: SuggestionItem
    let showAvatar: Bool
    let style: ResolvedSuggestionListStyle

    var body: some View {
        HStack(spacing: 12) {
            if showAvatar && !suggestion.hideLeadingIcon {
                CometChatAvatar(title: suggestion.name,
                                url: suggestion.leadingIconUrl.flatMap(URL.init(string:)),
                                size: style.avatarSize,
                                backgroundColor: style.avatarBackgroundColor,
                                textColor: style.avatarTextColor, font: style.avatarFont)
                    .overlay(alignment: .bottomTrailing) {
                        if Self.isOnline(suggestion) { statusDot }
                    }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: suggestion.name)
                    .font(style.itemTextStyle)
                    .foregroundStyle(style.itemTextColor)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if let info = Self.infoText(suggestion), !info.isEmpty {
                    Text(verbatim: info)
                        .font(style.itemInfoTextStyle)
                        .foregroundStyle(style.itemInfoTextColor)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(style.itemBackgroundColor)
        .contentShape(Rectangle())
    }

    /// v5's status indicator on an online user's avatar (SUG:24-30, 209-212;
    /// `CometChatListItem.swift:189-192`): 14 across, `success` inside a 3-pt ring of the card's
    /// background, 1 in from the avatar's trailing edge and flush with its bottom.
    private var statusDot: some View {
        Circle().fill(style.statusIndicatorRingColor)
            .overlay(Circle().fill(style.statusIndicatorColor).padding(SuggestionStatusDot.ringWidth))
            .frame(width: SuggestionStatusDot.size, height: SuggestionStatusDot.size)
            .padding(.trailing, SuggestionStatusDot.trailingInset)
            .accessibilityHidden(true)
    }

    /// v5 shows the dot for `.online` and `.available` (`CometChatStatusIndicator.swift:53-58`),
    /// the strings the mentions formatter stores.
    static func isOnline(_ item: SuggestionItem) -> Bool {
        guard let status = item.status?.lowercased() else { return false }
        return status == "online" || status == "available"
    }

    /// `data?.optString("infoText")`: a string as is, another scalar as its text, and `""` for
    /// a missing or null value.
    static func infoText(_ item: SuggestionItem) -> String? {
        switch item.data?["infoText"] {
        case .string(let s)?: s
        case .int(let i)?: String(i)
        case .double(let d)?: String(d)
        case .bool(let b)?: String(b)
        default: nil
        }
    }
}

/// One loading row — Compose's `SuggestionItemShimmer` (`:353-401`): the shapes filled with
/// its shimmer brush, a band of `shimmerHighlightColor` sweeping left to right over
/// `shimmerBaseColor` every 1,000 ms (`CometChatShimmerConfig.default`, `ShimmerBrush.kt`),
/// all rows in step as under Compose's `ProvideShimmerAnimation`. Still, in the base colour,
/// under Reduce Motion (android-bugs D-80).
struct SuggestionShimmerRow: View {
    let style: ResolvedSuggestionListStyle
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `DEFAULT_ANIMATION_DURATION`, in seconds.
    static let duration: TimeInterval = 1

    var body: some View {
        if reduceMotion {
            SuggestionShimmerShapes(fill: Self.fill(style, progress: nil))
        } else {
            TimelineView(.animation) { context in
                SuggestionShimmerShapes(fill: Self.fill(style, progress: Self.progress(at: context.date)))
            }
        }
    }

    /// Where the sweep is at `date`: linear, restarting — a shared clock keeps rows in step.
    static func progress(at date: Date) -> Double {
        date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: duration) / duration
    }

    /// The brush at `progress` — `createLinearShimmerBrush` with the default config (intensity
    /// 0, drop-off 0.5, tilt 20°, left to right), each shape's own box standing for Compose's
    /// 1,000 px reference. `nil`: the base colour alone.
    static func fill(_ style: ResolvedSuggestionListStyle, progress: Double?) -> AnyShapeStyle {
        guard let progress else { return AnyShapeStyle(style.shimmerBaseColor) }
        let travel = 1 + tan(20 * Double.pi / 180)
        let dx = -travel + 2 * travel * progress
        return AnyShapeStyle(LinearGradient(
            stops: [
                .init(color: style.shimmerBaseColor, location: 0.25),
                .init(color: style.shimmerHighlightColor, location: 0.4995),
                .init(color: style.shimmerHighlightColor, location: 0.5005),
                .init(color: style.shimmerBaseColor, location: 0.75),
            ],
            startPoint: UnitPoint(x: dx, y: 0),
            endPoint: UnitPoint(x: dx + 1, y: 1)))
    }
}

/// The loading row's shapes — an avatar circle and two bars (`:353-401`).
struct SuggestionShimmerShapes: View {
    let fill: AnyShapeStyle

    var body: some View {
        HStack(spacing: 12) {
            Circle().fill(fill).frame(width: 40, height: 40)
            GeometryReader { geo in
                VStack(alignment: .leading, spacing: 6) {
                    RoundedRectangle(cornerRadius: 4).fill(fill)
                        .frame(width: geo.size.width * 0.6, height: 16)
                    RoundedRectangle(cornerRadius: 4).fill(fill)
                        .frame(width: geo.size.width * 0.4, height: 12)
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 40)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}
