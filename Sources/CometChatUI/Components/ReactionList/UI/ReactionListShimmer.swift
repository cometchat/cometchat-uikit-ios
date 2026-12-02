import SwiftUI

/// The reaction list's loading shimmer — v5's `CometChatReactionListShimmer`
/// (`ReactionListShimmer.swift:11-66`): ten rows of a 40 pt disc, a 20 pt name bar and a 24 pt
/// trailing disc, `background4` with a `background3` band sweeping every 0.9 s. Still, in the
/// base colour, under Reduce Motion. Announced as Android's "please wait" label.
public struct ReactionListShimmer: View {
    let providedStyle: ResolvedReactionListShimmerStyle?
    let sparseStyle: CometChatReactionListShimmerStyle

    /// - Parameter style: the shimmer's appearance.
    public init(style: CometChatReactionListShimmerStyle = .init()) {
        self.providedStyle = nil
        self.sparseStyle = style
    }

    init(resolved: ResolvedReactionListShimmerStyle) {
        self.providedStyle = resolved
        self.sparseStyle = .init()
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.reactionListShimmerDate) private var pinnedDate

    public var body: some View {
        let s = providedStyle ?? ResolvedReactionListShimmerStyle(sparseStyle, theme: theme, colorScheme: colorScheme)
        Group {
            if reduceMotion {
                ReactionListShimmerRows(style: s, fill: Self.fill(s, progress: nil))
            } else if let pinnedDate {
                ReactionListShimmerRows(style: s, fill: Self.fill(s, progress: Self.progress(at: pinnedDate)))
            } else {
                TimelineView(.animation) { context in
                    ReactionListShimmerRows(style: s, fill: Self.fill(s, progress: Self.progress(at: context.date)))
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ReactionListText.shimmerLabel)
        .accessibilityIdentifier("cometchat.reactionList.shimmer")
    }

    /// Where the sweep is at `date`: linear, restarting every 0.9 s.
    static func progress(at date: Date) -> Double {
        let d = ReactionListMetrics.shimmerDuration
        return date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: d) / d
    }

    /// v5's gradient at `progress`: base, highlight, base; `nil` is the base alone.
    static func fill(_ s: ResolvedReactionListShimmerStyle, progress: Double?) -> AnyShapeStyle {
        guard let progress else { return AnyShapeStyle(s.shimmerColor1) }
        let centre = -0.5 + 2 * progress
        return AnyShapeStyle(LinearGradient(
            stops: [.init(color: s.shimmerColor1, location: 0),
                    .init(color: s.shimmerColor2, location: 0.5),
                    .init(color: s.shimmerColor1, location: 1)],
            startPoint: UnitPoint(x: centre - 0.5, y: 0.5),
            endPoint: UnitPoint(x: centre + 0.5, y: 0.5)))
    }
}

extension EnvironmentValues {
    /// Pins the shimmer to one instant, so a snapshot of it is the same on every run. `nil` — the
    /// default, and always in production — animates.
    @Entry package var reactionListShimmerDate: Date?
}

/// The ten rows, laid out as the list's rows are; rows that do not fit are clipped.
struct ReactionListShimmerRows: View {
    let style: ResolvedReactionListShimmerStyle
    let fill: AnyShapeStyle

    var body: some View {
        Color.clear
            .overlay(alignment: .top) {
                VStack(spacing: 0) {
                    ForEach(0..<ReactionListMetrics.shimmerRows, id: \.self) { _ in
                        HStack(spacing: ReactionListMetrics.rowSpacing) {
                            Circle().fill(fill).frame(width: style.avatarSize, height: style.avatarSize)
                            RoundedRectangle(cornerRadius: style.cornerRadius)
                                .fill(fill)
                                .frame(height: style.nameHeight)
                                .frame(maxWidth: .infinity)
                            Circle().fill(fill).frame(width: style.actionIconSize, height: style.actionIconSize)
                        }
                        .padding(.vertical, ReactionListMetrics.rowVerticalMargin)
                        .padding(.horizontal, ReactionListMetrics.rowHorizontalMargin)
                        .accessibilityLabel(ReactionListText.shimmerRowLabel)
                    }
                }
                .padding(.horizontal, ReactionListMetrics.tableInset)
            }
            .clipped()
    }
}
