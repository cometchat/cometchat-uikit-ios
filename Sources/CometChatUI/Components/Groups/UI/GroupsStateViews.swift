import SwiftUI

// The groups list's three non-list states, with iOS v5's metrics.
//
// They are the component's own because the shared `StateView` and `ShimmerList` draw a
// different look — a 40-pt symbol, eight rows — which the conversations and users lists
// ship. The scaffold takes each state as a slot, so the groups list passes these and the
// shared views do not change.

/// v5's `StateView`: a 120-pt image, the title, the subtitle on up to two lines, and — for the
/// error state — a 120 × 40 Retry; 20 between the blocks, two-thirds of the width
/// (v5 `StateView.swift`:16–45, 109–112).
struct GroupsStateView: View {
    let title: String
    let subtitle: String
    let style: ResolvedGroupsStateStyle
    var retry: (style: ResolvedGroupsRetryStyle, action: () -> Void)?
    /// The point size a tinted SF Symbol is drawn at. A symbol's own proportions decide how
    /// large v5's aspect-fit image view makes it, so each screen's symbol has its own size.
    var symbolSize: CGFloat = GroupsStateView.symbolSize

    var body: some View {
        VStack(spacing: 20) {
            image
                .frame(width: 120, height: 120)
                .accessibilityHidden(true)
            VStack(spacing: 4) {
                // Two lines: the members list's error title is a sentence
                // ("Unable to load members. Please try again."), and one line truncated it.
                Text(title).font(style.titleFont).foregroundStyle(style.titleColor)
                    .lineLimit(2).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                // Its two lines whatever the height on offer: squeezed, SwiftUI would rather
                // truncate to one line than let the block overflow.
                if subtitle.isEmpty {
                    // No subtitle takes no height, as an empty label takes none in UIKit's
                    // stack — the block then centres where the UIKit one does.
                    Color.clear.frame(height: 0)
                } else {
                    Text(subtitle).font(style.subtitleFont).foregroundStyle(style.subtitleColor)
                        .lineLimit(2).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if let retry {
                Button(action: retry.action) {
                    Text(CometChatStrings.retry)
                        .font(retry.style.textFont).foregroundStyle(retry.style.textColor)
                        .frame(width: 120, height: 40)
                        .background(RoundedRectangle(cornerRadius: retry.style.cornerRadius)
                            .fill(retry.style.backgroundColor))
                        .overlay(RoundedRectangle(cornerRadius: retry.style.cornerRadius)
                            .strokeBorder(retry.style.strokeColor, lineWidth: retry.style.strokeWidth))
                        // 40 pt tall is v5's; the target reaches 44 without moving anything.
                        .contentShape([.interaction, .accessibility], MinimumHeightShape(minHeight: 44))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("cometchat.state.retry")
            }
        }
        .containerRelativeFrame(.horizontal) { width, _ in width / 1.5 }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// A tinted image is an SF Symbol, which v5's image view fits **with the symbol's own
    /// margins** — so it is drawn at a size, not stretched to the box. Art in its own colours
    /// fills the box.
    @ViewBuilder private var image: some View {
        if let tint = style.iconTint {
            style.icon.font(.system(size: symbolSize)).foregroundStyle(tint)
        } else {
            style.icon.resizable().scaledToFit()
        }
    }

    /// Measured against the UIKit state view, which draws v5's.
    static let symbolSize: CGFloat = 78
}

/// v5's `GroupsShimmerView`: twenty rows, each a 40-pt disc, a 160 × 22 bar and an 80 × 12
/// bar (`GroupsShimmerView.swift`:32–59). The XML toolkit shows thirty; the look and the
/// count are v5's (ledger GR19).
struct GroupsShimmer: View {
    let surface: Color
    /// The 80 × 12 second bar. The users list's rows have one line, and its shimmer none.
    var showsSubtitle = true
    var spokenLabel = CometChatStrings.loadingGroups
    var identifier = "cometchat.groups.shimmer"
    static let rowCount = 30

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<Self.rowCount, id: \.self) { _ in
                HStack(spacing: 12) {
                    Circle().fill(surface).frame(width: 40, height: 40)
                    VStack(alignment: .leading, spacing: 5) {
                        RoundedRectangle(cornerRadius: 11).fill(surface).frame(width: 160, height: 22)
                        if showsSubtitle {
                            RoundedRectangle(cornerRadius: 6).fill(surface).frame(width: 80, height: 12)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
            }
        }
        // Twenty rows are taller than any phone; the screen shows as many as fit. The zero
        // minimum is load-bearing: without it the frame is as tall as the rows, and the
        // scaffold centres the overflow — half of it up under the title and the search field.
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenLabel)
        .accessibilityIdentifier(identifier)
    }
}
