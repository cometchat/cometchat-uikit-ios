import SwiftUI

// The conversations list's three non-list states, with iOS v5's look (WS-07 CNV-7), as UIKit's
// draws them: v5's `StateView` — shared with the groups list (`GroupsStateView`) — with v5's art,
// and v5's own conversations shimmer row. The scaffold's shared state views draw a different look
// (an SF Symbol, the warning glyph with a "Try again" link, the generic shimmer).

/// v5's conversations shimmer (`CometChatConversationSimmer.swift`:39-83): a 48-pt disc, a
/// 160 × 19 title and a 210 × 12 subtitle 8 apart, and a trailing 60 × 19 bar over a 20-pt dot.
struct ConversationsShimmer: View {
    let surface: Color
    static let rowCount = 30

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<Self.rowCount, id: \.self) { _ in
                HStack(spacing: 12) {
                    Circle().fill(surface).frame(width: 48, height: 48)
                    VStack(alignment: .leading, spacing: 8) {
                        RoundedRectangle(cornerRadius: 8).fill(surface).frame(width: 160, height: 19)
                        RoundedRectangle(cornerRadius: 6).fill(surface).frame(width: 210, height: 12)
                    }
                    Spacer(minLength: 0)
                    VStack(alignment: .trailing, spacing: 8) {
                        RoundedRectangle(cornerRadius: 8).fill(surface).frame(width: 60, height: 19)
                        Circle().fill(surface).frame(width: 20, height: 20)
                    }
                }
                .padding(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
            }
        }
        // As the groups shimmer: the zero minimum keeps the rows from being centred under the title.
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CometChatStrings.loadingConversations)
        .accessibilityIdentifier("cometchat.conversations.shimmer")
    }
}

extension CometChatConversations {
    /// The empty subtitle as v5's StateView wraps it: Android's copy forces a break after "join
    /// the", which at two-thirds of the width strands those words on a line of their own; v5's
    /// string has none (ruled 2026-11-03, conversations status.md).
    static var emptySubtitle: String {
        CometChatStrings.emptyConversationsSubtitle.replacingOccurrences(of: "\n", with: " ")
    }

    /// v5's empty state: `empty-icon` in its own colours, "No Conversations Yet", Android's subtitle.
    func defaultEmptyView(_ s: ResolvedConversationsStyle) -> AnyView {
        let state = s.emptyState
        return AnyView(GroupsStateView(
            title: CometChatStrings.emptyConversationsTitle, subtitle: Self.emptySubtitle,
            style: ResolvedGroupsStateStyle(titleColor: state.titleColor, titleFont: state.titleFont,
                                            subtitleColor: state.subtitleColor, subtitleFont: state.subtitleFont,
                                            icon: style.emptyStateIcon ?? Image(.emptyState), iconTint: nil)))
    }

    /// v5's error state: its art, "Oops!" and Android's copy, and the Retry button.
    func defaultErrorView(_ s: ResolvedConversationsStyle, retry: @escaping () -> Void) -> AnyView {
        let state = s.errorState
        let c = theme.colors(for: colorScheme)
        return AnyView(GroupsStateView(
            title: CometChatStrings.errorConversationsTitle,
            subtitle: CometChatStrings.somethingWentWrongPleaseTryAgain,
            style: ResolvedGroupsStateStyle(titleColor: state.titleColor, titleFont: state.titleFont,
                                            subtitleColor: state.subtitleColor, subtitleFont: state.subtitleFont,
                                            icon: style.errorStateIcon ?? Image(.errorState), iconTint: nil),
            retry: (ResolvedGroupsRetryStyle(textColor: c.primaryButtonText, textFont: theme.typography.buttonMedium,
                                             backgroundColor: c.primaryButtonBackground,
                                             strokeColor: .clear, strokeWidth: 0, cornerRadius: 8),
                    retry)))
    }
}
