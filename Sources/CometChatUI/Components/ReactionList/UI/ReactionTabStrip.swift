import SwiftUI

/// The reaction list's strip of tabs — "All N" first, then one per emoji with its count.
///
/// v5's look (`CometChatReactionList.swift:212-216`, `ReactionListCollectionCell.swift`): 48 pt
/// tall, each tab a sixth of the strip's width so the seventh scrolls in, the label centred with
/// 8 pt insets and scaled down rather than truncated, a 3 pt bar under the active tab. **No
/// auto-scroll** to the active tab (the Kotlin toolkit). A tap reports the index; whether it
/// fetches is the store's business — under RL1 it does not.
public struct ReactionTabStrip: View {
    let tabs: [ReactionTab]
    let activeTabIndex: Int
    let providedStyle: ResolvedReactionListStyle?
    let sparseStyle: CometChatReactionListStyle
    let onTap: ((Int) -> Void)?

    /// - Parameters:
    ///   - tabs: the store's `reactionHeaders`.
    ///   - activeTabIndex: the underlined tab; an index out of range draws no bar.
    ///   - style: the tab properties of the list's style.
    ///   - onTap: a tab was tapped — its index.
    public init(tabs: [ReactionTab], activeTabIndex: Int, style: CometChatReactionListStyle = .init(),
                onTap: ((Int) -> Void)? = nil) {
        self.tabs = tabs
        self.activeTabIndex = activeTabIndex
        self.providedStyle = nil
        self.sparseStyle = style
        self.onTap = onTap
    }

    init(tabs: [ReactionTab], activeTabIndex: Int, resolved: ResolvedReactionListStyle,
         onTap: ((Int) -> Void)?) {
        self.tabs = tabs
        self.activeTabIndex = activeTabIndex
        self.providedStyle = resolved
        self.sparseStyle = .init()
        self.onTap = onTap
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    public var body: some View {
        let s = providedStyle ?? ResolvedReactionListStyle(sparseStyle, theme: theme, colorScheme: colorScheme)
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                ForEach(Array(tabs.enumerated()), id: \.element.id) { index, tab in
                    ReactionTabView(tab: tab, isActive: index == activeTabIndex, style: s) {
                        onTap?(index)
                    }
                    .containerRelativeFrame(.horizontal, count: Int(ReactionListMetrics.tabsPerWidth),
                                            span: 1, spacing: 0)
                }
            }
        }
        .scrollIndicators(.hidden)
        .frame(height: ReactionListMetrics.stripHeight)
    }
}

/// One tab: the label and, when active, the bar.
struct ReactionTabView: View {
    let tab: ReactionTab
    let isActive: Bool
    let style: ResolvedReactionListStyle
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(verbatim: ReactionListText.tabLabel(tab))
                .font(style.tabTextStyle)
                .foregroundStyle(isActive ? style.tabTextActiveColor : style.tabTextColor)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.horizontal, ReactionListMetrics.tabLabelInset)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(style.tabBackgroundColor)
                .overlay(alignment: .bottom) {
                    if isActive {
                        Rectangle()
                            .fill(style.tabActiveIndicatorColor)
                            .frame(height: ReactionListMetrics.indicatorHeight)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(ReactionListText.tabAccessibilityLabel(tab))
        .accessibilityAddTraits(isActive ? [.isSelected] : [])
        .accessibilityIdentifier("cometchat.reactionList.tab.\(tab.id)")
    }
}
