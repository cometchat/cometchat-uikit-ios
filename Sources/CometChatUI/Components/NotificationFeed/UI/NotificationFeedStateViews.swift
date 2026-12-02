import SwiftUI
import CometChatCore

// The feed's loading, empty, error and pagination looks. The states are Android's; the looks v5's
// (NF-D8, NF-D9), except the pagination error, which v5 does not have (NF-D10).

/// v5's `StateView` with the `nothingHere` art (V5F `:117-127`): 120 × 120, the title, the subtitle,
/// centred at two-thirds of the width — and, for the error, Android's Retry (CS `:98-118`) in v5's
/// retry-button look (V5S `:28-33`).
public struct NotificationFeedStateView: View {
    private let title: String
    private let subtitle: String
    private let style: ResolvedNotificationFeedStyle
    private let retry: (() -> Void)?

    public init(title: String, subtitle: String, style: ResolvedNotificationFeedStyle,
                retry: (() -> Void)? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.style = style
        self.retry = retry
    }

    public var body: some View {
        VStack(spacing: 20) {
            Image(.nothingHere)
                .resizable()
                .scaledToFit()
                .frame(width: 120, height: 120)
                .accessibilityHidden(true)
            VStack(spacing: 4) {
                Text(title).font(style.stateTitleFont).foregroundStyle(style.stateTitleColor)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text(subtitle).font(style.stateSubtitleFont).foregroundStyle(style.stateSubtitleColor)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let retry {
                Button(action: retry) {
                    Text(CometChatStrings.retry)
                        .font(style.retryFont)
                        .foregroundStyle(style.retryTextColor)
                        .padding(.horizontal, 32)
                        .frame(minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 8).fill(style.retryBackgroundColor))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("cometchat.notificationFeed.retry")
            }
        }
        .containerRelativeFrame(.horizontal) { width, _ in width / 1.5 }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(style.backgroundColor)
    }
}

/// v5's `NotificationFeedShimmerView` (V5SH): **four** 158-pt cards (174 with their insets), each a
/// rounded card with a title, a subtitle and a description bar and two button bars.
public struct NotificationFeedShimmer: View {
    private let style: ResolvedNotificationFeedStyle
    static let cardCount = 4

    public init(style: ResolvedNotificationFeedStyle) { self.style = style }

    public var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<Self.cardCount, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 8) {
                    bar(width: 160, height: 16, radius: 4)
                    bar(width: 100, height: 14, radius: 4)
                    RoundedRectangle(cornerRadius: 4).fill(style.shimmerBarColor)
                        .frame(height: 12).padding(.trailing, 24)
                    Spacer(minLength: 0)
                    HStack(spacing: 8) {
                        bar(width: 100, height: 32, radius: 6)
                        bar(width: 80, height: 32, radius: 6)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, minHeight: 158, maxHeight: 158, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: 12).fill(style.shimmerCardColor))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(style.shimmerBorderColor, lineWidth: 1))
                .padding(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            }
        }
        // The zero minimum is load-bearing (traps.md): the scaffold must not centre the overflow.
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
        .clipped()
        .background(style.backgroundColor)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CometChatStrings.a11yLoadingNotifications)
        .accessibilityIdentifier("cometchat.notificationFeed.shimmer")
    }

    private func bar(width: CGFloat, height: CGFloat, radius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: radius).fill(style.shimmerBarColor).frame(width: width, height: height)
    }
}

/// The list's footer (CL `:84-156`): v5's footer spinner while a page loads; Android's "Couldn't
/// load more · Tap to retry" when one failed.
struct NotificationFeedFooter: View {
    let isLoadingMore: Bool
    let isPaginationError: Bool
    let style: ResolvedNotificationFeedStyle
    let onRetry: () -> Void
    /// The retry glyph — 24 pt at the default size, scaled with Dynamic Type.
    @ScaledMetric(relativeTo: .body) var glyphSize: CGFloat = 24

    var body: some View {
        if isLoadingMore {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(24)
                .accessibilityIdentifier("cometchat.notificationFeed.loadingMore")
        } else if isPaginationError {
            Button(action: onRetry) {
                VStack(spacing: 4) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: glyphSize))
                        .foregroundStyle(style.footerIconColor)
                        .padding(.bottom, 8)
                        .accessibilityHidden(true)
                    Text(CometChatStrings.notificationFeedLoadMoreFailed)
                        .font(style.footerFont).foregroundStyle(style.footerTextColor)
                    Text(CometChatStrings.notificationFeedTapToRetry)
                        .font(style.footerFont).foregroundStyle(style.footerRetryColor)
                }
                .frame(maxWidth: .infinity)
                .padding(24)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("cometchat.notificationFeed.paginationRetry")
        }
    }
}
