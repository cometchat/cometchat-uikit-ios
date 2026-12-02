import SwiftUI

// The groups list. A function of a `GroupsState` and nothing else — no SDK, no store, no
// network — so every state renders in the storybook. It composes `CometChatListScaffold` and
// maps its data state onto the scaffold's presentation state.
//
// The parameters are Compose's `CometChatGroups` (C:104–153); the look is iOS v5's; and where
// Android's two toolkits behave differently, the behaviour is the Kotlin View toolkit's
// (plans/ios-uikit-v6-groups/plan.md §2).

public struct CometChatGroups: View {

    // Data
    let state: GroupsState
    let selection: Set<String>
    // Style
    let style: CometChatGroupsStyle
    // Toolbar
    let title: String?
    let hideToolbar: Bool
    let hideBackIcon: Bool
    let hideTitle: Bool
    /// Compose's flag for the line under its own toolbar. The bar here is the system's, which
    /// draws its own edge, so this is carried and draws nothing.
    let hideToolbarSeparator: Bool
    let overflowMenu: (() -> AnyView)?
    // Search
    let hideSearchBox: Bool
    let searchText: String
    let searchPlaceholderText: String?
    // Selection
    let selectionMode: SelectionMode
    // Visibility
    let hideGroupType: Bool
    let hideSeparator: Bool
    let hideLoadingState: Bool
    let hideEmptyState: Bool
    let hideErrorState: Bool
    // Slots
    let loadingView: (() -> AnyView)?
    let emptyView: (() -> AnyView)?
    let errorView: ((@escaping () -> Void) -> AnyView)?
    let itemView: ((ChatGroup, Bool) -> AnyView)?
    let leadingView: ((ChatGroup) -> AnyView)?
    let titleView: ((ChatGroup) -> AnyView)?
    let subtitleView: ((ChatGroup) -> AnyView)?
    let trailingView: ((ChatGroup) -> AnyView)?
    /// Compose accepts these two and never draws them (C:139–140; ledger GR24), so they are
    /// carried the same way: accepted, and drawn nowhere. The badge's glyphs are set through
    /// `style.itemStyle.statusIndicatorStyle`.
    let passwordGroupIcon: (() -> AnyView)?
    let privateGroupIcon: (() -> AnyView)?
    // Menus
    let options: ((ChatGroup) -> [MenuOption])?
    let addOptions: ((ChatGroup) -> [MenuOption])?
    // Callbacks
    let onItemClick: ((ChatGroup) -> Void)?
    let onItemLongClick: ((ChatGroup) -> Void)?
    let onBack: (() -> Void)?
    /// Called with the whole set each time a row is selected or deselected (v5 `onSelection`).
    let onSelection: ((Set<String>) -> Void)?
    /// Called from the selection bar's tick with the whole set (v5 `onSelectedItemProceed`).
    /// The selection and the mode stay, as on Android.
    let onSelectedItemProceed: ((Set<String>) -> Void)?
    /// A public group the user has not joined was tapped (v5 joins it, then opens it).
    let onJoinGroup: ((ChatGroup) -> Void)?
    /// The "Joining Group" alert.
    let joinStatus: GroupsJoinStatus
    let onSearchTextChange: ((String) -> Void)?
    // iOS-only: a pure component has no view model to call.
    /// Increment to scroll the list back to the top — Android's `scrollToTopEvent`.
    let scrollToTopToken: Int
    /// How a toggle is reported to whoever owns the set.
    let onSelectionChange: ((Set<String>) -> Void)?
    let onLoadMore: (() -> Void)?
    let onRetry: (() -> Void)?
    let onRefresh: (@Sendable () async -> Void)?
    let onOptionSelected: ((ChatGroup, MenuOption) -> Void)?

    public init(
        state: GroupsState,
        selection: Set<String> = [],
        style: CometChatGroupsStyle = .init(),
        title: String? = nil,
        hideToolbar: Bool = false,
        hideBackIcon: Bool = true,
        hideTitle: Bool = false,
        hideToolbarSeparator: Bool = false,
        overflowMenu: (() -> AnyView)? = nil,
        hideSearchBox: Bool = false,
        searchText: String = "",
        searchPlaceholderText: String? = nil,
        selectionMode: SelectionMode = .disabled,
        hideGroupType: Bool = false,
        // Hidden by default — the Kotlin View toolkit's behaviour (K:188), which is also v5's
        // look. Compose shows one; the View toolkit wins on both iOS toolkits (ledger GR16).
        hideSeparator: Bool = true,
        hideLoadingState: Bool = false,
        hideEmptyState: Bool = false,
        hideErrorState: Bool = false,
        loadingView: (() -> AnyView)? = nil,
        emptyView: (() -> AnyView)? = nil,
        errorView: ((@escaping () -> Void) -> AnyView)? = nil,
        itemView: ((ChatGroup, _ isSelected: Bool) -> AnyView)? = nil,
        leadingView: ((ChatGroup) -> AnyView)? = nil,
        titleView: ((ChatGroup) -> AnyView)? = nil,
        subtitleView: ((ChatGroup) -> AnyView)? = nil,
        trailingView: ((ChatGroup) -> AnyView)? = nil,
        passwordGroupIcon: (() -> AnyView)? = nil,
        privateGroupIcon: (() -> AnyView)? = nil,
        options: ((ChatGroup) -> [MenuOption])? = nil,
        addOptions: ((ChatGroup) -> [MenuOption])? = nil,
        onItemClick: ((ChatGroup) -> Void)? = nil,
        onItemLongClick: ((ChatGroup) -> Void)? = nil,
        onBack: (() -> Void)? = nil,
        onSelection: ((Set<String>) -> Void)? = nil,
        onSelectedItemProceed: ((Set<String>) -> Void)? = nil,
        onJoinGroup: ((ChatGroup) -> Void)? = nil,
        joinStatus: GroupsJoinStatus = .idle,
        onSearchTextChange: ((String) -> Void)? = nil,
        scrollToTopToken: Int = 0,
        onSelectionChange: ((Set<String>) -> Void)? = nil,
        onLoadMore: (() -> Void)? = nil,
        onRetry: (() -> Void)? = nil,
        onRefresh: (@Sendable () async -> Void)? = nil,
        onOptionSelected: ((ChatGroup, MenuOption) -> Void)? = nil
    ) {
        self.state = state; self.selection = selection; self.style = style
        self.title = title; self.hideToolbar = hideToolbar; self.hideBackIcon = hideBackIcon
        self.hideTitle = hideTitle; self.hideToolbarSeparator = hideToolbarSeparator
        self.overflowMenu = overflowMenu
        self.hideSearchBox = hideSearchBox; self.searchText = searchText
        self.searchPlaceholderText = searchPlaceholderText
        self.selectionMode = selectionMode
        self.hideGroupType = hideGroupType; self.hideSeparator = hideSeparator
        self.hideLoadingState = hideLoadingState; self.hideEmptyState = hideEmptyState
        self.hideErrorState = hideErrorState
        self.loadingView = loadingView; self.emptyView = emptyView; self.errorView = errorView
        self.itemView = itemView; self.leadingView = leadingView; self.titleView = titleView
        self.subtitleView = subtitleView; self.trailingView = trailingView
        self.passwordGroupIcon = passwordGroupIcon; self.privateGroupIcon = privateGroupIcon
        self.options = options; self.addOptions = addOptions
        self.onItemClick = onItemClick; self.onItemLongClick = onItemLongClick
        self.onBack = onBack; self.onSelection = onSelection
        self.onSelectedItemProceed = onSelectedItemProceed
        self.onJoinGroup = onJoinGroup
        self.joinStatus = joinStatus
        self.onSearchTextChange = onSearchTextChange
        self.scrollToTopToken = scrollToTopToken; self.onSelectionChange = onSelectionChange
        self.onLoadMore = onLoadMore; self.onRetry = onRetry; self.onRefresh = onRefresh
        self.onOptionSelected = onOptionSelected
    }

    @Environment(\.cometChatTheme) var theme
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.cometChatRenderPath) var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.cometChatHiddenGroupsElements) private var hiddenElements

    // Hidden if the initialiser says so OR the environment does. Union, not override.
    var isToolbarHidden: Bool      { hideToolbar      || hiddenElements.contains(.toolbar) }
    var isTitleHidden: Bool        { hideTitle        || hiddenElements.contains(.title) }
    var isBackIconHidden: Bool     { hideBackIcon     || hiddenElements.contains(.backIcon) }
    var isSearchBoxHidden: Bool    { hideSearchBox    || hiddenElements.contains(.searchBox) }
    var isGroupTypeHidden: Bool    { hideGroupType    || hiddenElements.contains(.groupType) }
    var isSeparatorHidden: Bool    { hideSeparator    || hiddenElements.contains(.separator) }
    var isLoadingStateHidden: Bool { hideLoadingState || hiddenElements.contains(.loadingState) }
    var isEmptyStateHidden: Bool   { hideEmptyState   || hiddenElements.contains(.emptyState) }
    var isErrorStateHidden: Bool   { hideErrorState   || hiddenElements.contains(.errorState) }

    @Environment(\.cometChatGroupItemView) private var envItemView
    @Environment(\.cometChatGroupLeadingView) private var envLeadingView
    @Environment(\.cometChatGroupTitleView) private var envTitleView
    @Environment(\.cometChatGroupSubtitleView) private var envSubtitleView
    @Environment(\.cometChatGroupTrailingView) private var envTrailingView
    @Environment(\.cometChatGroupsLoadingView) private var envLoadingView
    @Environment(\.cometChatGroupsEmptyView) private var envEmptyView
    @Environment(\.cometChatGroupsErrorView) private var envErrorView
    @Environment(\.cometChatGroupsOverflowMenu) private var envOverflowMenu

    // An explicit initialiser argument wins over a modifier.
    var resolvedItemView:     ((ChatGroup, Bool) -> AnyView)? { itemView ?? envItemView }
    var resolvedLeadingView:  ((ChatGroup) -> AnyView)? { leadingView ?? envLeadingView }
    var resolvedTitleView:    ((ChatGroup) -> AnyView)? { titleView ?? envTitleView }
    var resolvedSubtitleView: ((ChatGroup) -> AnyView)? { subtitleView ?? envSubtitleView }
    var resolvedTrailingView: ((ChatGroup) -> AnyView)? { trailingView ?? envTrailingView }
    var resolvedLoadingView:  (() -> AnyView)? { loadingView ?? envLoadingView }
    var resolvedEmptyView:    (() -> AnyView)? { emptyView ?? envEmptyView }
    var resolvedErrorView:    ((@escaping () -> Void) -> AnyView)? { errorView ?? envErrorView }
    var resolvedOverflowMenu: (() -> AnyView)? { overflowMenu ?? envOverflowMenu }

    var resolved: ResolvedGroupsStyle {
        .init(style, theme: theme, colorScheme: colorScheme, renderPath: renderPath,
              reduceTransparency: reduceTransparency)
    }

    /// The bar's title: Compose passes an empty one when the title is hidden (C:436).
    var barTitle: String { isTitleHidden ? "" : (title ?? CometChatStrings.groups) }

    public var body: some View {
        let s = resolved
        CometChatListScaffold(
            title: barTitle,
            state: scaffoldState,
            style: s.scaffold,
            hideToolbar: isToolbarHidden,
            hideBackIcon: isBackIconHidden,
            onBack: onBack,
            overflowMenu: resolvedOverflowMenu,
            onRefresh: onRefresh,
            hideSearchBox: isSearchBoxHidden,
            searchText: searchText,
            searchPlaceholderText: searchPlaceholderText,
            onSearchTextChange: onSearchTextChange,
            selectionMode: selectionMode,
            selectionCount: selection.count,
            // v5's chrome: a system large-title bar with the search field in it (plan D1).
            chrome: .navigationBar,
            // The field filters this list as it is typed in, on Android and on v5.
            searchIsTapThrough: false,
            // The tick hands the selection over and keeps it; the cross clears it. Neither
            // leaves selection mode (Android's rule).
            onSelectionSubmit: { onSelectedItemProceed?(selection) },
            onSelectionDiscard: { onSelectionChange?([]) },
            selectionDiscardLabel: CometChatStrings.discardSelection,
            selectionSubmitLabel: { CometChatStrings.submitSelectionDescription($0) },
            hideLoadingState: isLoadingStateHidden,
            hideEmptyState: isEmptyStateHidden,
            hideErrorState: isErrorStateHidden,
            // The three states are always passed as slots: v5's look for them is not the
            // shared state views' (GroupsStateViews.swift).
            loadingView: resolvedLoadingView ?? { AnyView(GroupsShimmer(surface: s.shimmerSurface)) },
            emptyView: resolvedEmptyView ?? {
                AnyView(GroupsStateView(title: CometChatStrings.emptyGroupsTitle,
                                        subtitle: CometChatStrings.emptyGroupsSubtitle,
                                        style: s.emptyState, symbolSize: Self.emptySymbolSize))
            },
            errorView: resolvedErrorView ?? { retry in
                AnyView(GroupsStateView(title: CometChatStrings.errorGroupsTitle,
                                        subtitle: CometChatStrings.errorGroupsSubtitle,
                                        style: s.errorState, retry: (s.retry, retry)))
            }
        ) { header in
            // ONE branch for populated + paginating: a branch per state would destroy the
            // subtree between them, and the search field's focus with it.
            if let render = listRenderState {
                list(header, render.groups, showLoadMore: render.showLoadMore,
                     paginating: render.paginating, s)
            } else {
                EmptyView()
            }
        }
        .tint(s.navigationBarItemsTintColor)
        .toolbar(isToolbarHidden ? .hidden : .automatic, for: .navigationBar)
        .modifier(GroupsBarBackground(color: s.navigationBarBackgroundColor))
        .modifier(GroupsContainerBorder(color: s.strokeColor, width: s.strokeWidth, radius: s.cornerRadius))
        .modifier(GroupsJoiningAlert(status: joinStatus))
    }

    /// Non-nil whenever the list is showing.
    var listRenderState: (groups: [ChatGroup], showLoadMore: Bool, paginating: Bool)? {
        switch state {
        case .populated(let groups, let hasMore): (groups, hasMore, false)
        case .paginating(let groups):             (groups, true, true)
        case .loading, .empty, .error:            nil
        }
    }

    /// Maps the data state onto the scaffold's. The copy the scaffold is handed is never
    /// drawn — the slots above draw each state — but it is Android's all the same.
    var scaffoldState: ListScaffoldState {
        switch state {
        case .loading: .loading
        case .empty:   .empty(.init(icon: "person.2.fill", title: CometChatStrings.emptyGroupsTitle,
                                    subtitle: CometChatStrings.emptyGroupsSubtitle))
        // The error state shows fixed copy, not the exception's text (KL:103–111).
        case .error:   .error(message: CometChatStrings.errorGroupsSubtitle, retry: onRetry)
        case .populated, .paginating: .content
        }
    }

    /// What this component asks the scaffold for — test seams, because the scaffold's
    /// parameters cannot be read back off a built view.
    var scaffoldChromeForTesting: ListScaffoldChrome { .navigationBar }
    var searchIsTapThroughForTesting: Bool { false }

    /// `person.2.fill` at the size v5's 120-pt aspect-fit image view draws it — measured against
    /// the UIKit state view (GroupsParityTests). A font size cannot match both sides of that view's
    /// fit, because the symbol image's margins are not the glyph's: 78 drew it 2.3 pt too wide, 76.3
    /// 1.5 pt too short, and 77 is inside a point on both.
    static let emptySymbolSize: CGFloat = 77
}

/// v5's "Joining Group" alert, with a spinner, while a tapped public group is being joined.
private struct GroupsJoiningAlert: ViewModifier {
    let status: GroupsJoinStatus

    func body(content: Content) -> some View {
        content.overlay {
            if status == .joining {
                ZStack {
                    Color.black.opacity(0.2).ignoresSafeArea()
                    HStack(spacing: 16) {
                        ProgressView()
                        Text(CometChatStrings.v5JoiningGroup).font(.body)
                    }
                    .padding(.horizontal, 28).padding(.vertical, 22)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("cometchat.groups.joining")
                }
                .transition(.opacity)
            }
        }
    }
}

/// v5 paints this screen's navigation bar; the resolver decides whether v6 does (plan D2).
private struct GroupsBarBackground: ViewModifier {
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

/// Compose's container stroke and corner radius. Nothing by default, as on v5.
private struct GroupsContainerBorder: ViewModifier {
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

#Preview("Groups — populated") {
    NavigationStack {
        CometChatGroups(state: .populated(ChatGroup.samples, hasMore: false))
    }
}

#Preview("Groups — selection") {
    NavigationStack {
        CometChatGroups(state: .populated(ChatGroup.samples, hasMore: false),
                        selection: ["design", "eng"], selectionMode: .multiple)
    }
}

#Preview("Groups — loading, empty, error") {
    TabView {
        NavigationStack { CometChatGroups(state: .loading) }.tabItem { Text(verbatim: "Loading") }
        NavigationStack { CometChatGroups(state: .empty) }.tabItem { Text(verbatim: "Empty") }
        NavigationStack { CometChatGroups(state: .error(.init("x")), onRetry: {}) }
            .tabItem { Text(verbatim: "Error") }
    }
}

#Preview("Groups — extremes, dark") {
    NavigationStack {
        CometChatGroups(state: .populated(ChatGroup.sampleExtremes, hasMore: false))
    }
    .environment(\.colorScheme, .dark)
}
