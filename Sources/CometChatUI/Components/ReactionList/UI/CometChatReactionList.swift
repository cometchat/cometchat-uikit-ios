import SwiftUI

// The pure reaction list: renders the store's values and reports taps. No SDK, no fetching — the
// connected `CometChatSwiftUI.CometChatReactionList` owns the store (reactionlist/CometChatUI.md).
//
// Behaviour is the Kotlin View toolkit's (`CometChatReactionList.kt`, `KRL`); appearance is v5's
// sheet (`CometChatReactionList.swift` @ 0ae93423b, `V5RL`) — a strip of tabs, a 1 pt line, the
// rows. One view tree: the strip is never inside a state branch, and loading / error / empty are
// drawn over the row area, so a tab tap or a removal never rebuilds the strip (traps.md).

/// The people who reacted to a message, under a strip of tabs — "All N" first, then one per emoji.
///
/// ```swift
/// CometChatReactionList(tabs: store.reactionHeaders,
///                       activeTabIndex: store.activeTabIndex,
///                       users: store.reactedUsers,
///                       uiState: store.uiState,
///                       onTabSelected: { store.setSelectedReaction(store.reactionHeaders[$0].id) },
///                       onItemClick: { user in … },
///                       onLoadMore: { store.fetchReactedUsers() })
/// ```
///
/// The view is sheet content: the host presents it (`.presentationDetents([.medium])`) and
/// dismisses it when the state becomes `.empty`.
public struct CometChatReactionList: View {

    // Data
    let tabs: [ReactionTab]
    let activeTabIndex: Int
    let users: [ReactedUser]
    let uiState: ReactionListUIState
    // Style and visibility
    let style: CometChatReactionListStyle
    let hideSeparator: Bool
    let hideLoadingState: Bool
    let hideErrorState: Bool
    let errorText: String?
    // Slots
    let loadingView: (() -> AnyView)?
    let errorView: (() -> AnyView)?
    let itemView: ((ReactedUser) -> AnyView)?
    let leadingView: ((ReactedUser) -> AnyView)?
    let titleView: ((ReactedUser) -> AnyView)?
    let subtitleView: ((ReactedUser) -> AnyView)?
    let trailingView: ((ReactedUser) -> AnyView)?
    // Callbacks
    let onTabSelected: ((Int) -> Void)?
    let onItemClick: ((ReactedUser) -> Void)?
    let onLoadMore: (() -> Void)?

    /// Creates a list that draws the given values and reports taps; it holds no data of its own.
    ///
    /// - Parameters:
    ///   - tabs: the strip — the store's `reactionHeaders`.
    ///   - activeTabIndex: the underlined tab; out of range (the store can publish `-1`) draws no bar.
    ///   - users: the rows — the store's `reactedUsers`, drawn in `.content`.
    ///   - uiState: what covers the row area.
    ///   - style: the list's appearance.
    ///   - hideSeparator: hides the separators **between rows** (default `true`, Compose's); the
    ///     line under the strip always draws.
    ///   - hideLoadingState: loading draws nothing under the strip.
    ///   - hideErrorState: error draws nothing under the strip.
    ///   - errorText: replaces Android's `cometchat_reaction_list_error`.
    ///   - loadingView: replaces the shimmer.
    ///   - errorView: replaces the error text.
    ///   - itemView: replaces a whole row; the row stays tappable.
    ///   - leadingView: replaces the avatar.
    ///   - titleView: replaces "You" or the name.
    ///   - subtitleView: replaces the line under the name — consulted for every row.
    ///   - trailingView: replaces the emoji.
    ///   - onTabSelected: a tab was tapped — its index. The rows do not change by themselves.
    ///   - onItemClick: a row was tapped.
    ///   - onLoadMore: the last row appeared — the Kotlin toolkit's "scrolled to the very end".
    public init(
        tabs: [ReactionTab],
        activeTabIndex: Int = 0,
        users: [ReactedUser],
        uiState: ReactionListUIState,
        style: CometChatReactionListStyle = .init(),
        hideSeparator: Bool = true,
        hideLoadingState: Bool = false,
        hideErrorState: Bool = false,
        errorText: String? = nil,
        loadingView: (() -> AnyView)? = nil,
        errorView: (() -> AnyView)? = nil,
        itemView: ((ReactedUser) -> AnyView)? = nil,
        leadingView: ((ReactedUser) -> AnyView)? = nil,
        titleView: ((ReactedUser) -> AnyView)? = nil,
        subtitleView: ((ReactedUser) -> AnyView)? = nil,
        trailingView: ((ReactedUser) -> AnyView)? = nil,
        onTabSelected: ((Int) -> Void)? = nil,
        onItemClick: ((ReactedUser) -> Void)? = nil,
        onLoadMore: (() -> Void)? = nil
    ) {
        self.tabs = tabs
        self.activeTabIndex = activeTabIndex
        self.users = users
        self.uiState = uiState
        self.style = style
        self.hideSeparator = hideSeparator
        self.hideLoadingState = hideLoadingState
        self.hideErrorState = hideErrorState
        self.errorText = errorText
        self.loadingView = loadingView
        self.errorView = errorView
        self.itemView = itemView
        self.leadingView = leadingView
        self.titleView = titleView
        self.subtitleView = subtitleView
        self.trailingView = trailingView
        self.onTabSelected = onTabSelected
        self.onItemClick = onItemClick
        self.onLoadMore = onLoadMore
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cometChatHiddenReactionListElements) private var hiddenElements

    // Modifier-supplied slots. An explicit initialiser argument wins.
    @Environment(\.cometChatReactionListLoadingView) private var envLoadingView
    @Environment(\.cometChatReactionListErrorView) private var envErrorView
    @Environment(\.cometChatReactionListItemView) private var envItemView
    @Environment(\.cometChatReactionListLeadingView) private var envLeadingView
    @Environment(\.cometChatReactionListTitleView) private var envTitleView
    @Environment(\.cometChatReactionListSubtitleView) private var envSubtitleView
    @Environment(\.cometChatReactionListTrailingView) private var envTrailingView

    var resolvedLoadingView: (() -> AnyView)? { loadingView ?? envLoadingView }
    var resolvedErrorView: (() -> AnyView)? { errorView ?? envErrorView }
    var resolvedItemView: ((ReactedUser) -> AnyView)? { itemView ?? envItemView }

    var separatorsHidden: Bool { hideSeparator || hiddenElements.contains(.itemSeparator) }
    var loadingHidden: Bool { hideLoadingState || hiddenElements.contains(.loadingState) }
    var errorHidden: Bool { hideErrorState || hiddenElements.contains(.errorState) }

    /// What covers the row area — a value, so tests can read it.
    enum Region: Equatable {
        case rows, shimmer, customLoading, error, customError, nothing
    }

    /// The Kotlin toolkit's `handleStateChange` (`KRL:345-427`), with Compose's two hide flags.
    var region: Region {
        switch uiState {
        case .loading:
            if loadingHidden { .nothing } else if resolvedLoadingView != nil { .customLoading } else { .shimmer }
        case .error:
            if errorHidden { .nothing } else if resolvedErrorView != nil { .customError } else { .error }
        case .content:
            .rows
        case .empty:
            // The headers ran out: Kotlin empties the rows and shows nothing (`KRL:309-316`).
            .nothing
        }
    }

    public var body: some View {
        let s = ResolvedReactionListStyle(style, theme: theme, colorScheme: colorScheme)
        let region = self.region
        VStack(spacing: 0) {
            ReactionTabStrip(tabs: tabs, activeTabIndex: activeTabIndex, resolved: s,
                             onTap: { onTabSelected?($0) })
            Rectangle()
                .fill(s.separatorColor)
                .frame(height: s.separatorHeight)
                .accessibilityHidden(true)
            ZStack {
                rows(s)
                    .opacity(region == .rows ? 1 : 0)
                    .allowsHitTesting(region == .rows)
                    .accessibilityHidden(region != .rows)
                switch region {
                case .shimmer:
                    ReactionListShimmer(resolved: s.shimmer)
                case .customLoading:
                    resolvedLoadingView?()
                case .error:
                    ReactionListErrorState(text: ReactionListText.errorText(errorText), style: s)
                case .customError:
                    resolvedErrorView?()
                case .rows, .nothing:
                    EmptyView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.top, ReactionListMetrics.stripTopInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(s.backgroundColor)
    }

    private func rows(_ s: ResolvedReactionListStyle) -> some View {
        let item = resolvedItemView
        let leading = leadingView ?? envLeadingView
        let title = titleView ?? envTitleView
        let subtitle = subtitleView ?? envSubtitleView
        let trailing = trailingView ?? envTrailingView
        let lastIndex = users.count - 1
        return ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(Array(users.enumerated()), id: \.element.id) { index, user in
                    Button {
                        onItemClick?(user)
                    } label: {
                        if let item {
                            item(user).contentShape(.rect)
                        } else {
                            ReactedUserRow(user: user, resolved: s.item,
                                           showsSeparator: !separatorsHidden && index < lastIndex,
                                           leadingView: leading, titleView: title,
                                           subtitleView: subtitle, trailingView: trailing)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("cometchat.reactionList.row.\(user.id)")
                    .onAppear {
                        if index == lastIndex { onLoadMore?() }
                    }
                }
            }
            .padding(.horizontal, ReactionListMetrics.tableInset)
        }
    }
}

// MARK: - Previews

#Preview("Reaction list — states") {
    VStack(spacing: 0) {
        CometChatReactionList(tabs: ReactionTab.samplesWithMine, users: ReactedUser.samplesWithMine,
                              uiState: .content)
        CometChatReactionList(tabs: ReactionTab.samples, users: [], uiState: .loading)
    }
}
