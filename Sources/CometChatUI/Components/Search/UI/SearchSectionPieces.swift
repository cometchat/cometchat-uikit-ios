import SwiftUI
import CometChatCore

/// A section header — "Chats" or "Messages", localised (plan §7 D3).
///
/// **30 pt tall at any count.** v5's Messages header collapsed to zero height with three or fewer
/// hits while the Chats header did not, which is the most visible of D9's five corrections and is
/// register row S25. The height is fixed here, so no count can change it.
public struct SearchSectionHeader: View {
    private let scope: SearchScope
    private let style: CometChatSearchStyle

    public init(scope: SearchScope, style: CometChatSearchStyle = .init()) {
        self.scope = scope
        self.style = style
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    private var title: String {
        // "Chats", not Compose's hardcoded "Conversations" — the Kotlin View toolkit and v5 both
        // say Chats, and the View toolkit is the authority (plan §7 D3).
        scope == .conversations ? CometChatStrings.chats : CometChatStrings.searchMessages
    }

    public var body: some View {
        let colors = theme.colors(for: colorScheme)
        Text(title)
            .font(theme.typography.caption1Medium)
            .foregroundStyle(colors.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 16)
            .frame(height: SearchMetrics.sectionHeaderHeight)
            .accessibilityAddTraits(.isHeader)
            // Labelled for VoiceOver, which is NOT the glyph on screen — XCUI matches identifier
            // or label and never the text you can see, and three matrix tests on another
            // component were written against the wrong one.
            .accessibilityIdentifier("cometchat.search.header.\(scope.rawValue)")
    }
}

/// The "Show More" footer under a capped section.
///
/// Shown only while that section has more to fetch **and** no chip is selected — any active
/// filter lifts the caps and suppresses the footer (plan §4 rule 5).
public struct SearchSeeMoreFooter: View {
    private let scope: SearchScope
    private let style: CometChatSearchStyle
    private let action: () -> Void

    public init(scope: SearchScope, style: CometChatSearchStyle = .init(),
                action: @escaping () -> Void) {
        self.scope = scope
        self.style = style
        self.action = action
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    public var body: some View {
        let colors = theme.colors(for: colorScheme)
        Button(action: action) {
            Text(CometChatStrings.searchShowMore)
                .font(theme.typography.caption1Medium)
                .foregroundStyle(colors.textHighlight)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 16)
                .frame(height: SearchMetrics.seeMoreHeight)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("cometchat.search.seeMore.\(scope.rawValue)")
    }
}

/// v5's loading chrome — **20 rows**, not the scaffold's own `ShimmerList` count of 8.
///
/// Loading is appearance, and appearance is v5's: the Kotlin View toolkit hardcodes 10 and that
/// is the one place its number loses.
public struct SearchShimmer: View {
    private let rowCount: Int

    /// `rowCount` defaults to v5's 20 (a default argument of a public init cannot name an internal constant).
    public init(rowCount: Int = 20) {
        self.rowCount = rowCount
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    public var body: some View {
        let colors = theme.colors(for: colorScheme)
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(0..<rowCount, id: \.self) { _ in
                    row(colors)
                }
            }
        }
        .scrollDisabled(true)
        .accessibilityHidden(true)
    }

    /// v5's shimmer geometry: avatar 48, a 160 × 19 title bar, a 210 × 12 subtitle, a 60 × 19
    /// tail over a 20 × 20 dot.
    private func row(_ colors: CometChatColorScheme) -> some View {
        HStack(spacing: 12) {
            Circle().fill(colors.background3)
                .frame(width: SearchMetrics.conversationAvatar,
                       height: SearchMetrics.conversationAvatar)
            VStack(alignment: .leading, spacing: 6) {
                bar(colors, 160, 19)
                bar(colors, 210, 12)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 8) {
                bar(colors, 60, 19)
                Circle().fill(colors.background3).frame(width: 20, height: 20)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func bar(_ colors: CometChatColorScheme, _ width: CGFloat,
                     _ height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 4).fill(colors.background3)
            .frame(width: width, height: height)
    }
}
