import SwiftUI

// The users list. A function of a `UsersState` and nothing else — no SDK, no store, no network —
// so every state renders in the storybook. It composes `CometChatListScaffold` and maps its data
// state onto the scaffold's presentation state.
//
// The parameters are Compose's `CometChatUsers` (C:102–149); the look is iOS v5's; and where
// Android's two toolkits behave differently, the behaviour is the Kotlin View toolkit's
// (plans/ios-uikit-v6-users-parity/plan.md §2).

public struct CometChatUsers: View {

    // Data
    let state: UsersState
    /// The selected users' ids, in the order they were picked.
    let selection: [String]
    // Style
    let style: CometChatUsersStyle
    // Toolbar
    let title: String?
    let hideToolbar: Bool
    let hideBackIcon: Bool
    let hideTitle: Bool
    let overflowMenu: (() -> AnyView)?
    // Search
    let hideSearchBox: Bool
    let searchText: String
    let searchPlaceholderText: String?
    // Selection
    let selectionMode: SelectionMode
    // Visibility
    let hideStatusIndicator: Bool
    let hideStickyHeader: Bool
    let hideSeparator: Bool
    let hideLoadingState: Bool
    let hideEmptyState: Bool
    let hideErrorState: Bool
    // Slots
    let loadingView: (() -> AnyView)?
    let emptyView: (() -> AnyView)?
    let errorView: ((@escaping () -> Void) -> AnyView)?
    let itemView: ((ChatUser, Bool) -> AnyView)?
    let leadingView: ((ChatUser) -> AnyView)?
    let titleView: ((ChatUser) -> AnyView)?
    let subtitleView: ((ChatUser) -> AnyView)?
    let trailingView: ((ChatUser) -> AnyView)?
    // Menus
    let options: ((ChatUser) -> [MenuOption])?
    let addOptions: ((ChatUser) -> [MenuOption])?
    // Callbacks
    let onItemClick: ((ChatUser) -> Void)?
    let onItemLongClick: ((ChatUser) -> Void)?
    let onBack: (() -> Void)?
    /// The selection bar's tick, with the selection — Android's `onSelection` (K:398–400). The
    /// selection and the mode stay.
    let onSelection: (([String]) -> Void)?
    /// A tap in a selection mode, with the selection it leaves — `UsersSelectionRule`'s, the
    /// store's rule. The bar's cross reports `[]`.
    let onSelectionChange: (([String]) -> Void)?
    let onSearchTextChange: ((String) -> Void)?
    // iOS-only: a pure component has no view model to call.
    let onLoadMore: (() -> Void)?
    let onRetry: (() -> Void)?
    let onRefresh: (@Sendable () async -> Void)?
    let onOptionSelected: ((ChatUser, MenuOption) -> Void)?

    public init(
        state: UsersState,
        selection: [String] = [],
        style: CometChatUsersStyle = .init(),
        title: String? = nil,
        hideToolbar: Bool = false,
        hideBackIcon: Bool = true,
        hideTitle: Bool = false,
        overflowMenu: (() -> AnyView)? = nil,
        hideSearchBox: Bool = false,
        searchText: String = "",
        searchPlaceholderText: String? = nil,
        selectionMode: SelectionMode = .disabled,
        hideStatusIndicator: Bool = false,
        hideStickyHeader: Bool = false,
        // Hidden by default — the Kotlin View toolkit's (K:158), which is also v5's look.
        // Compose shows one; the View toolkit wins on both iOS toolkits.
        hideSeparator: Bool = true,
        hideLoadingState: Bool = false,
        hideEmptyState: Bool = false,
        hideErrorState: Bool = false,
        loadingView: (() -> AnyView)? = nil,
        emptyView: (() -> AnyView)? = nil,
        errorView: ((@escaping () -> Void) -> AnyView)? = nil,
        itemView: ((ChatUser, _ isSelected: Bool) -> AnyView)? = nil,
        leadingView: ((ChatUser) -> AnyView)? = nil,
        titleView: ((ChatUser) -> AnyView)? = nil,
        subtitleView: ((ChatUser) -> AnyView)? = nil,
        trailingView: ((ChatUser) -> AnyView)? = nil,
        options: ((ChatUser) -> [MenuOption])? = nil,
        addOptions: ((ChatUser) -> [MenuOption])? = nil,
        onItemClick: ((ChatUser) -> Void)? = nil,
        onItemLongClick: ((ChatUser) -> Void)? = nil,
        onBack: (() -> Void)? = nil,
        onSelection: (([String]) -> Void)? = nil,
        onSelectionChange: (([String]) -> Void)? = nil,
        onSearchTextChange: ((String) -> Void)? = nil,
        onLoadMore: (() -> Void)? = nil,
        onRetry: (() -> Void)? = nil,
        onRefresh: (@Sendable () async -> Void)? = nil,
        onOptionSelected: ((ChatUser, MenuOption) -> Void)? = nil
    ) {
        self.state = state; self.selection = selection; self.style = style
        self.title = title; self.hideToolbar = hideToolbar; self.hideBackIcon = hideBackIcon
        self.hideTitle = hideTitle; self.overflowMenu = overflowMenu
        self.hideSearchBox = hideSearchBox; self.searchText = searchText
        self.searchPlaceholderText = searchPlaceholderText
        self.selectionMode = selectionMode
        self.hideStatusIndicator = hideStatusIndicator; self.hideStickyHeader = hideStickyHeader
        self.hideSeparator = hideSeparator
        self.hideLoadingState = hideLoadingState; self.hideEmptyState = hideEmptyState
        self.hideErrorState = hideErrorState
        self.loadingView = loadingView; self.emptyView = emptyView; self.errorView = errorView
        self.itemView = itemView; self.leadingView = leadingView; self.titleView = titleView
        self.subtitleView = subtitleView; self.trailingView = trailingView
        self.options = options; self.addOptions = addOptions
        self.onItemClick = onItemClick; self.onItemLongClick = onItemLongClick
        self.onBack = onBack; self.onSelection = onSelection
        self.onSelectionChange = onSelectionChange
        self.onSearchTextChange = onSearchTextChange
        self.onLoadMore = onLoadMore; self.onRetry = onRetry; self.onRefresh = onRefresh
        self.onOptionSelected = onOptionSelected
    }

    @Environment(\.cometChatTheme) var theme
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.cometChatRenderPath) var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    // Hidden if the initialiser says so OR the environment does. Union, not
    // override: a subtree may hide more, never silently reveal less.
    @Environment(\.cometChatHiddenUsersElements) private var hiddenElements

    var isToolbarHidden: Bool         { hideToolbar         || hiddenElements.contains(.toolbar) }
    var isTitleHidden: Bool           { hideTitle           || hiddenElements.contains(.title) }
    var isBackIconHidden: Bool        { hideBackIcon        || hiddenElements.contains(.backIcon) }
    var isSearchBoxHidden: Bool       { hideSearchBox       || hiddenElements.contains(.searchBox) }
    var isStatusIndicatorHidden: Bool { hideStatusIndicator || hiddenElements.contains(.statusIndicator) }
    var isStickyHeaderHidden: Bool    { hideStickyHeader    || hiddenElements.contains(.stickyHeader) }
    var isSeparatorHidden: Bool       { hideSeparator       || hiddenElements.contains(.separator) }
    var isLoadingStateHidden: Bool    { hideLoadingState    || hiddenElements.contains(.loadingState) }
    var isEmptyStateHidden: Bool      { hideEmptyState      || hiddenElements.contains(.emptyState) }
    var isErrorStateHidden: Bool      { hideErrorState      || hiddenElements.contains(.errorState) }

    // Modifier-supplied slots (§15.3). An explicit initialiser argument wins.
    @Environment(\.cometChatUserItemView) private var envItemView
    @Environment(\.cometChatUserLeadingView) private var envLeadingView
    @Environment(\.cometChatUserTitleView) private var envTitleView
    @Environment(\.cometChatUserSubtitleView) private var envSubtitleView
    @Environment(\.cometChatUserTrailingView) private var envTrailingView
    @Environment(\.cometChatUserLoadingView) private var envLoadingView
    @Environment(\.cometChatUserEmptyView) private var envEmptyView
    @Environment(\.cometChatUserErrorView) private var envErrorView

    var resolvedItemView:     ((ChatUser, Bool) -> AnyView)? { itemView ?? envItemView }
    var resolvedLeadingView:  ((ChatUser) -> AnyView)? { leadingView ?? envLeadingView }
    var resolvedTitleView:    ((ChatUser) -> AnyView)? { titleView ?? envTitleView }
    var resolvedSubtitleView: ((ChatUser) -> AnyView)? { subtitleView ?? envSubtitleView }
    var resolvedTrailingView: ((ChatUser) -> AnyView)? { trailingView ?? envTrailingView }
    var resolvedLoadingView:  (() -> AnyView)? { loadingView ?? envLoadingView }
    var resolvedEmptyView:    (() -> AnyView)? { emptyView ?? envEmptyView }
    var resolvedErrorView:    ((@escaping () -> Void) -> AnyView)? { errorView ?? envErrorView }

    var resolved: ResolvedUsersStyle {
        .init(style, theme: theme, colorScheme: colorScheme, renderPath: renderPath,
              reduceTransparency: reduceTransparency)
    }

    /// The bar's title: Compose passes an empty one when the title is hidden.
    var barTitle: String { isTitleHidden ? "" : (title ?? CometChatStrings.users) }

    public var body: some View {
        let s = resolved
        CometChatListScaffold(
            title: barTitle,
            state: scaffoldState,
            style: s.scaffold,
            hideToolbar: isToolbarHidden,
            hideBackIcon: isBackIconHidden,
            onBack: onBack,
            backIcon: style.backIcon,
            backIconTint: s.backIconTint,
            overflowMenu: overflowMenu,
            onRefresh: onRefresh,
            hideSearchBox: isSearchBoxHidden,
            searchText: searchText,
            searchPlaceholderText: searchPlaceholderText,
            onSearchTextChange: onSearchTextChange,
            selectionMode: selectionMode,
            selectionCount: selection.count,
            // v5's chrome: a system large-title bar with the search field in it (plan D1).
            chrome: .navigationBar,
            // The field searches as it is typed in — Android's, shown by default (plan D2).
            searchIsTapThrough: false,
            // The tick hands the selection over and keeps it; the cross clears it. Neither
            // leaves selection mode (K:393–400).
            onSelectionSubmit: { onSelection?(selection) },
            onSelectionDiscard: { onSelectionChange?([]) },
            selectionDiscardLabel: CometChatStrings.discardSelection,
            selectionSubmitLabel: { _ in CometChatStrings.submitSelection },
            hideLoadingState: isLoadingStateHidden,
            hideEmptyState: isEmptyStateHidden,
            hideErrorState: isErrorStateHidden,
            // The three states are always passed as slots: v5's look for them is not the shared
            // state views'. The groups list's v5 views, with this screen's words and art.
            loadingView: resolvedLoadingView ?? {
                AnyView(GroupsShimmer(surface: s.shimmerSurface, showsSubtitle: false,
                                      spokenLabel: CometChatStrings.loadingUsers,
                                      identifier: "cometchat.users.shimmer"))
            },
            emptyView: resolvedEmptyView ?? {
                AnyView(GroupsStateView(title: CometChatStrings.emptyUsersTitle,
                                        subtitle: CometChatStrings.emptyUsersSubtitle,
                                        style: s.emptyState, symbolSize: Self.emptySymbolSize))
            },
            errorView: resolvedErrorView ?? { retry in
                AnyView(GroupsStateView(title: CometChatStrings.errorUsersTitle,
                                        subtitle: CometChatStrings.errorUsersSubtitle,
                                        style: s.errorState, retry: (s.retry, retry)))
            }
        ) { _ in
            // ONE branch for populated + paginating: a branch per state would destroy the
            // subtree between them, and the search field's focus with it.
            if let render = listRenderState {
                list(render.sections, showLoadMore: render.showLoadMore,
                     paginating: render.paginating, s)
            } else {
                EmptyView()
            }
        }
        .tint(s.navigationBarItemsTintColor)
        .toolbar(isToolbarHidden ? .hidden : .automatic, for: .navigationBar)
        .modifier(UsersBarBackground(color: s.navigationBarBackgroundColor))
        .modifier(UsersContainerBorder(color: s.strokeColor, width: s.strokeWidth, radius: s.cornerRadius))
    }

    /// `person.fill`'s point size in v5's 120-pt image view — measured against the UIKit state
    /// view, which draws v5's (UsersParityTests). Not the groups list's: a symbol's size in a fixed
    /// box depends on the symbol (traps.md). The members list draws the same icon at the same size.
    static let emptySymbolSize: CGFloat = 113.5

    /// Non-nil whenever the list is showing — including a list with no rows (ledger US13).
    var listRenderState: (sections: [UserListSection], showLoadMore: Bool, paginating: Bool)? {
        switch state {
        case .populated(let sections, let hasMore): (sections, hasMore, false)
        case .paginating(let sections):             (sections, true, true)
        case .loading, .empty, .error:              nil
        }
    }

    /// Maps the data state onto the scaffold's. The copy the scaffold is handed is never
    /// drawn — the slots above draw each state — but it is Android's all the same.
    var scaffoldState: ListScaffoldState {
        switch state {
        case .loading: .loading
        case .empty:   .empty(.init(icon: "person.fill", title: CometChatStrings.emptyUsersTitle,
                                    subtitle: CometChatStrings.emptyUsersSubtitle))
        // The error state shows fixed copy, not the exception's text (KL:90–98).
        case .error:   .error(message: CometChatStrings.errorUsersSubtitle, retry: onRetry)
        case .populated, .paginating: .content
        }
    }

    /// What this component asks the scaffold for — test seams, because the scaffold's
    /// parameters cannot be read back off a built view.
    var scaffoldChromeForTesting: ListScaffoldChrome { .navigationBar }
    var searchIsTapThroughForTesting: Bool { false }
}

/// v5 paints this screen's navigation bar; the resolver decides whether v6 does (plan D1, the
/// groups list's D2).
private struct UsersBarBackground: ViewModifier {
    let color: Color?

    func body(content: Content) -> some View {
        if let color {
            content
                .toolbarBackground(color, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
        } else {
            content
        }
    }
}

/// v5's container border and rounding (`borderColor` / `borderWidth` / `cornerRadius`, V5S:58–64),
/// none by default — so the default draws nothing extra.
private struct UsersContainerBorder: ViewModifier {
    let color: Color
    let width: CGFloat
    let radius: CGFloat

    func body(content: Content) -> some View {
        if width > 0 || radius > 0 {
            content
                .clipShape(RoundedRectangle(cornerRadius: radius))
                .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(color, lineWidth: width))
        } else {
            content
        }
    }
}

// MARK: - Previews

#Preview("Users — populated") {
    NavigationStack {
        CometChatUsers(state: .populated(UserListSection.samples, hasMore: false))
    }
}

#Preview("Users — selection") {
    NavigationStack {
        CometChatUsers(state: .populated(UserListSection.samples, hasMore: false),
                       selection: ["alice", "bob"], selectionMode: .multiple)
    }
}

#Preview("Users — loading, empty, error") {
    TabView {
        NavigationStack { CometChatUsers(state: .loading) }.tabItem { Text(verbatim: "Loading") }
        NavigationStack { CometChatUsers(state: .empty) }.tabItem { Text(verbatim: "Empty") }
        NavigationStack { CometChatUsers(state: .error(.init("x")), onRetry: {}) }
            .tabItem { Text(verbatim: "Error") }
    }
}

#Preview("Users — extremes, dark") {
    NavigationStack {
        CometChatUsers(state: .populated(UserSectioner.sections(ChatUser.sampleExtremes), hasMore: false))
    }
    .environment(\.colorScheme, .dark)
}
