import SwiftUI

/// The shimmer — Compose's `StickerKeyboardLoadingState` (SKC:239-294): 4 × 4
/// cells and 5 tab placeholders under a separator, announced as
/// `cometchat_a11y_loading_stickers_please_wait`. Laid out in v5's keyboard
/// geometry, so the placeholders sit where the stickers and tabs will; rows that do
/// not fit the grid's height are clipped.
///
/// Each placeholder is v5's shimmer (`CometChatShimmer.swift`, `UIView+Extensions.swift`
/// `addGradientLayer`): `background4`, with a `background3` band sweeping left to right
/// every 0.9 s (spec 18.5). Still, in the base colour, under Reduce Motion (as the
/// composer's suggestion shimmer, android-bugs D-80).
struct StickerKeyboardLoadingState: View {
    let style: ResolvedStickerKeyboardStyle
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.stickerKeyboardShimmerDate) private var pinnedDate

    var body: some View {
        if reduceMotion {
            StickerKeyboardLoadingShapes(style: style, fill: Self.fill(style, progress: nil))
        } else if let pinnedDate {
            StickerKeyboardLoadingShapes(style: style, fill: Self.fill(style, progress: Self.progress(at: pinnedDate)))
        } else {
            TimelineView(.animation) { context in
                StickerKeyboardLoadingShapes(style: style,
                                             fill: Self.fill(style, progress: Self.progress(at: context.date)))
            }
        }
    }

    /// Where the sweep is at `date`: linear, restarting every
    /// ``StickerKeyboardMetrics/shimmerDuration`` — one clock, so every placeholder is in step.
    static func progress(at date: Date) -> Double {
        let d = StickerKeyboardMetrics.shimmerDuration
        return date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: d) / d
    }

    /// v5's gradient at `progress`: base, highlight, base, horizontal, its stops moving from
    /// `[-1, -0.5, 0]` to `[1, 1.5, 2]` of each shape's width. `nil`: the base alone.
    static func fill(_ style: ResolvedStickerKeyboardStyle, progress: Double?) -> AnyShapeStyle {
        guard let progress else { return AnyShapeStyle(style.shimmerColor) }
        // Stops outside 0…1 by shifting the gradient's two points: the band is one
        // width wide and its centre travels from −0.5 to 1.5.
        let centre = -0.5 + 2 * progress
        return AnyShapeStyle(LinearGradient(
            stops: [
                .init(color: style.shimmerColor, location: 0),
                .init(color: style.shimmerHighlightColor, location: 0.5),
                .init(color: style.shimmerColor, location: 1),
            ],
            startPoint: UnitPoint(x: centre - 0.5, y: 0.5),
            endPoint: UnitPoint(x: centre + 0.5, y: 0.5)))
    }
}

extension EnvironmentValues {
    /// Pins the loading shimmer to one instant instead of the clock, so a snapshot of it is
    /// the same on every run. `nil` — the default, and always in production — animates.
    @Entry package var stickerKeyboardShimmerDate: Date?
}

/// The loading state's placeholders, filled with `fill`.
struct StickerKeyboardLoadingShapes: View {
    let style: ResolvedStickerKeyboardStyle
    let fill: AnyShapeStyle

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: StickerKeyboardMetrics.cellSpacing),
              count: StickerKeyboardMetrics.columns)
    }

    var body: some View {
        VStack(spacing: 0) {
            // The grid hangs from the top of the space left above the tab bar and
            // is clipped to it — it never pushes the tab bar down.
            Color.clear
                .overlay(alignment: .top) {
                    LazyVGrid(columns: columns, spacing: StickerKeyboardMetrics.rowSpacing) {
                        ForEach(0..<16, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: StickerKeyboardMetrics.cornerRadius)
                                .fill(fill)
                                .aspectRatio(1, contentMode: .fit)
                        }
                    }
                    .padding(.horizontal, StickerKeyboardMetrics.gridSideInset)
                    .padding(.top, StickerKeyboardMetrics.gridTopInset)
                }
                .clipped()

            StickerKeyboardSeparator(style: style)

            HStack(spacing: StickerKeyboardMetrics.tabSpacing) {
                ForEach(0..<5, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: StickerKeyboardMetrics.cornerRadius)
                        .fill(fill)
                        .frame(width: style.tabIconSize, height: style.tabIconSize)
                }
                Spacer(minLength: 0)
            }
            .padding(.leading, StickerKeyboardMetrics.tabBarLeadingInset)
            .frame(height: StickerKeyboardMetrics.tabBarHeight)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CometChatStrings.a11yLoadingStickersPleaseWait)
        .accessibilityIdentifier(StickerKeyboardAccessibilityID.loading)
    }
}

/// The 1 pt line and the 8 pt gap above the tab bar (V5K:226-228).
struct StickerKeyboardSeparator: View {
    let style: ResolvedStickerKeyboardStyle
    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(style.separatorColor).frame(height: StickerKeyboardMetrics.separatorHeight)
            Color.clear.frame(height: StickerKeyboardMetrics.separatorToTabBar)
        }
        .accessibilityHidden(true)
    }
}

/// No stickers — Compose's `StickerKeyboardEmptyState` (SKC:299-328) in v5's look:
/// v5's `sticker-image-filled` 60 × 60 in `iconTintTertiary` over the title and the
/// subtitle (V5K:88-94; spec 18.8 — Compose draws no icon, v5 and the View toolkit
/// do). v5's spacing and insets (V5K:73-79, 249-258).
struct StickerKeyboardEmptyState: View {
    let style: ResolvedStickerKeyboardStyle
    let titleText: String?
    let subtitleText: String?

    var body: some View {
        VStack(spacing: 4) {
            style.emptyStateIcon
                .resizable()
                .renderingMode(.template)
                .scaledToFit()
                .foregroundStyle(style.emptyStateIconTint)
                .frame(width: StickerKeyboardMetrics.emptyIconSize, height: StickerKeyboardMetrics.emptyIconSize)
                .accessibilityHidden(true)
            Text(titleText ?? CometChatStrings.noStickersAvailable)
                .font(style.emptyStateTitleTextStyle)
                .foregroundStyle(style.emptyStateTitleTextColor)
            Text(subtitleText ?? CometChatStrings.youDontHaveAnyStickersYet)
                .font(style.emptyStateSubtitleTextStyle)
                .foregroundStyle(style.emptyStateSubtitleTextColor)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // v5's state-view insets, 12 above and 8 below (V5K:244-253), which centre the group
        // 2 pt low — as the UIKit toolkit draws it (P3 render test).
        .padding(.top, 12)
        .padding(.bottom, 8)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(StickerKeyboardAccessibilityID.empty)
    }
}

/// The fetch failed — Compose's `StickerKeyboardErrorState` (SKC:333-368): the
/// message and a **Retry** button that calls `onRetry`. Android's labelled button,
/// drawn as a text button in v5's error styling (stickerkeyboard.md §5).
struct StickerKeyboardErrorState: View {
    let style: ResolvedStickerKeyboardStyle
    let messageText: String?
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 4) {
            Text(messageText ?? CometChatStrings.looksLikeSomethingWentWrongPleaseTryAgain)
                .font(style.errorStateTextStyle)
                .foregroundStyle(style.errorStateTextColor)
                .multilineTextAlignment(.center)
            Button(action: onRetry) {
                Text(CometChatStrings.retry)
                    .font(style.errorStateTextStyle)
                    .foregroundStyle(style.retryColor)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(StickerKeyboardAccessibilityID.retry)
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.top, 12)                            // v5's state-view insets (V5K:244-253)
        .padding(.bottom, 8)
        .accessibilityIdentifier(StickerKeyboardAccessibilityID.error)
    }
}
