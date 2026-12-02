import SwiftUI
import CometChatCore

// The notification feed — a function of a `NotificationFeedUIState`, the chips and the paging
// flags. No SDK, no store, no network, so every state renders in the storybook
// (notificationfeed/plan.md §6). It composes `CometChatListScaffold` with v5's chrome: the system
// bar with its title hidden and a leading 24-bold "Notifications" (V5F `:67-94`), the chip rail
// pinned under it above every state (NF-D13), pull-to-refresh on the list.

extension EnvironmentValues {
    /// "Now" for the rows' time text — pinned by the storybook and tests so a fixture renders the
    /// same text every day. `nil` is the clock.
    @Entry public var cometChatNotificationFeedNow: Date? = nil
}

/// The pure notification feed. Behaviour is Android's (Kotlin wins); the look is iOS v5's.
///
/// ```swift
/// CometChatNotificationFeed(state: .sampleContent(), chips: NotificationFeedFilterChip.samples,
///                           onItemClick: { open($0) }, onChipClick: { select($0) })
/// ```
public struct CometChatNotificationFeed: View {

    // Data
    let state: NotificationFeedUIState
    let chips: [NotificationFeedFilterChip]
    let activeCategory: String?
    let isLoadingMore: Bool
    let isPaginationError: Bool
    // Chrome (CF `:62-66`)
    let title: String
    let showHeader: Bool
    let showBackButton: Bool
    let showFilterChips: Bool
    let style: CometChatNotificationFeedStyle
    // Slots (CF `:68-71`)
    let headerView: (() -> AnyView)?
    let emptyStateView: (() -> AnyView)?
    let errorStateView: ((CometChatError, @escaping () -> Void) -> AnyView)?
    let loadingStateView: (() -> AnyView)?
    // Callbacks
    let onItemClick: ((ChatNotificationFeedItem) -> Void)?
    let onActionClick: ((ChatNotificationFeedItem, [String: Any]) -> Void)?
    let onBackPress: (() -> Void)?
    let onChipClick: ((String?) -> Void)?
    let onRefresh: (@Sendable () async -> Void)?
    let onLoadMore: (() -> Void)?
    let onRetry: (() -> Void)?
    let onRetryPagination: (() -> Void)?
    let onItemVisible: ((ChatNotificationFeedItem) -> Void)?
    let onItemHidden: ((ChatNotificationFeedItem) -> Void)?

    /// - Parameters:
    ///   - state: the store's `uiState`.
    ///   - chips: the store's `filterChips`; the rail shows when `showFilterChips` and non-empty.
    ///   - activeCategory: the active chip's category — the rows drop their category under one.
    ///   - isLoadingMore / isPaginationError: the footer — a spinner, or "Couldn't load more".
    ///   - title: the header's text, default "Notifications".
    ///   - showHeader: the leading title (or `headerView`) and the back button.
    ///   - showBackButton: v5's chevron; Android's default is a tab root with none (NF-D7).
    ///   - headerView: replaces the leading title.
    ///   - errorStateView: the error and its retry.
    ///   - onItemClick: a row was tapped.
    ///   - onActionClick: a card button — `["type": <action type>, "action": <CometChatCardAction>,
    ///     "elementId": <id>]` (NF-D5, NF-A5).
    ///   - onBackPress: the chevron; `nil` dismisses (the Kit's list convention).
    ///   - onChipClick: a chip — its category, `nil` for "All".
    ///   - onRefresh: pull-to-refresh; returns when the refresh settles.
    ///   - onLoadMore: the list is within three rows of its end (KF `:330-341`).
    ///   - onRetry: the error state's Retry.
    ///   - onRetryPagination: the footer's "Tap to retry".
    ///   - onItemVisible / onItemHidden: a row came on / left the screen — the read dwell.
    public init(
        state: NotificationFeedUIState,
        chips: [NotificationFeedFilterChip] = [],
        activeCategory: String? = nil,
        isLoadingMore: Bool = false,
        isPaginationError: Bool = false,
        title: String = CometChatStrings.notifications,
        showHeader: Bool = true,
        showBackButton: Bool = false,
        showFilterChips: Bool = true,
        style: CometChatNotificationFeedStyle = .init(),
        headerView: (() -> AnyView)? = nil,
        emptyStateView: (() -> AnyView)? = nil,
        errorStateView: ((CometChatError, @escaping () -> Void) -> AnyView)? = nil,
        loadingStateView: (() -> AnyView)? = nil,
        onItemClick: ((ChatNotificationFeedItem) -> Void)? = nil,
        onActionClick: ((ChatNotificationFeedItem, [String: Any]) -> Void)? = nil,
        onBackPress: (() -> Void)? = nil,
        onChipClick: ((String?) -> Void)? = nil,
        onRefresh: (@Sendable () async -> Void)? = nil,
        onLoadMore: (() -> Void)? = nil,
        onRetry: (() -> Void)? = nil,
        onRetryPagination: (() -> Void)? = nil,
        onItemVisible: ((ChatNotificationFeedItem) -> Void)? = nil,
        onItemHidden: ((ChatNotificationFeedItem) -> Void)? = nil
    ) {
        self.state = state; self.chips = chips; self.activeCategory = activeCategory
        self.isLoadingMore = isLoadingMore; self.isPaginationError = isPaginationError
        self.title = title; self.showHeader = showHeader; self.showBackButton = showBackButton
        self.showFilterChips = showFilterChips; self.style = style
        self.headerView = headerView; self.emptyStateView = emptyStateView
        self.errorStateView = errorStateView; self.loadingStateView = loadingStateView
        self.onItemClick = onItemClick; self.onActionClick = onActionClick; self.onBackPress = onBackPress
        self.onChipClick = onChipClick; self.onRefresh = onRefresh; self.onLoadMore = onLoadMore
        self.onRetry = onRetry; self.onRetryPagination = onRetryPagination
        self.onItemVisible = onItemVisible; self.onItemHidden = onItemHidden
    }

    @Environment(\.cometChatTheme) var theme
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.cometChatRenderPath) var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.cometChatNotificationFeedNow) private var now
    /// Read here, inside the pushed screen — environment flows down (traps.md).
    @Environment(\.dismiss) private var dismiss

    var resolved: ResolvedNotificationFeedStyle {
        .init(style, theme: theme, colorScheme: colorScheme, renderPath: renderPath,
              reduceTransparency: reduceTransparency)
    }

    public var body: some View {
        let s = resolved
        CometChatListScaffold(
            title: title,
            state: scaffoldState,
            style: s.scaffold,
            hideBackIcon: !showHeader || !showBackButton,
            onBack: { if let onBackPress { onBackPress() } else { dismiss() } },
            backIconTint: s.backIconTint,
            onRefresh: onRefresh,
            hideSearchBox: true,
            selectionMode: .disabled,
            chrome: .navigationBar,
            titleDisplayMode: .inline,
            loadingView: loadingStateView ?? { AnyView(NotificationFeedShimmer(style: s)) },
            emptyView: emptyStateView ?? {
                AnyView(NotificationFeedStateView(title: CometChatStrings.notificationFeedEmptyTitle,
                                                  subtitle: CometChatStrings.notificationFeedEmptySubtitle,
                                                  style: s)
                    .accessibilityIdentifier("cometchat.notificationFeed.empty"))
            },
            errorView: { retry in
                if let errorStateView, case .error(let error) = state {
                    return errorStateView(error, retry)
                }
                return AnyView(NotificationFeedStateView(
                    title: CometChatStrings.errorConversationsTitle,
                    subtitle: CometChatStrings.looksLikeSomethingWentWrongPleaseTryAgain,
                    style: s, retry: retry)
                    .accessibilityIdentifier("cometchat.notificationFeed.error"))
            }
        ) { _ in
            // ONE branch for the rows (traps.md — a branch per state destroys the subtree).
            if case .content = state {
                list(s)
            } else {
                EmptyView()
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) { topInset(s) }
        .toolbar(removing: .title)
        .toolbar { titleItem(s) }
        .modifier(NotificationFeedBarBackground(color: s.headerBackgroundColor,
                                                isMaterial: s.chromeBackgroundIsMaterial))
    }

    /// v5's leading title (V5F `:84-93`) — or the host's `headerView`; nothing when the header is
    /// off. Text, not a control, so on iOS 26 it has no glass capsule (v5's `hidesSharedBackground`).
    @ToolbarContentBuilder
    private func titleItem(_ s: ResolvedNotificationFeedStyle) -> some ToolbarContent {
        if showHeader {
            if #available(iOS 26.0, *) {
                ToolbarItem(placement: .topBarLeading) { leadingTitle(s) }
                    .sharedBackgroundVisibility(.hidden)
            } else {
                ToolbarItem(placement: .topBarLeading) { leadingTitle(s) }
            }
        }
    }

    @ViewBuilder
    private func leadingTitle(_ s: ResolvedNotificationFeedStyle) -> some View {
        if let headerView {
            headerView()
        } else {
            Text(title)
                .font(s.headerTitleFont)
                .foregroundStyle(s.headerTitleColor)
                .lineLimit(1)
                // Its own width: an iOS 26 bar sizes a leading item down to what is left of it, and
                // the title rendered "N…" (NotificationFeedTitleTests).
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("cometchat.notificationFeed.title")
        }
    }

    /// The chip rail, pinned under the bar above every state (CF `:153-167`).
    @ViewBuilder
    private func topInset(_ s: ResolvedNotificationFeedStyle) -> some View {
        if showFilterChips && !chips.isEmpty {
            NotificationFeedFilterChips(chips: chips, style: s) { onChipClick?($0) }
        }
    }

    private func list(_ s: ResolvedNotificationFeedStyle) -> some View {
        let items = state.items
        return ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    NotificationFeedItemRow(
                        item: item, activeCategory: activeCategory, style: s,
                        timeText: item.sentAt.map { ConversationDateText.string(for: $0, now: now ?? Date()) },
                        onTap: { onItemClick?(item) }, onAction: onActionClick)
                        .onAppear {
                            onItemVisible?(item)
                            if index >= items.count - 3 { onLoadMore?() }
                        }
                        .onDisappear { onItemHidden?(item) }
                }
                NotificationFeedFooter(isLoadingMore: isLoadingMore, isPaginationError: isPaginationError,
                                       style: s) { onRetryPagination?() }
            }
            .padding(.top, 4)
        }
        .background(s.backgroundColor)
        .accessibilityIdentifier("cometchat.notificationFeed.list")
    }

    /// `NotificationFeedUIState` onto the scaffold's, in one place.
    var scaffoldState: ListScaffoldState {
        switch state {
        case .loading: .loading
        case .content: .content
        case .empty:
            .empty(EmptyContent(icon: "tray", title: CometChatStrings.notificationFeedEmptyTitle,
                                subtitle: CometChatStrings.notificationFeedEmptySubtitle))
        case .error: .error(message: CometChatStrings.looksLikeSomethingWentWrongPleaseTryAgain,
                            retry: { onRetry?() })
        }
    }

    // Test seams — the scaffold's parameters cannot be read back off a built view.
    var scaffoldChromeForTesting: ListScaffoldChrome { .navigationBar }
    var hidesSearchForTesting: Bool { true }
    var showsChipRailForTesting: Bool { showFilterChips && !chips.isEmpty }
    var showsBackForTesting: Bool { showHeader && showBackButton }
}

/// v5's opaque header colour on the bar — off Liquid Glass only; on glass the bar is the system's.
private struct NotificationFeedBarBackground: ViewModifier {
    let color: Color
    let isMaterial: Bool

    func body(content: Content) -> some View {
        if isMaterial {
            content
        } else {
            content
                .toolbarBackground(color, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
        }
    }
}

// MARK: - Previews

#Preview("Notification feed — content") {
    NavigationStack {
        CometChatNotificationFeed(state: .sampleContent(), chips: NotificationFeedFilterChip.sampleBadges)
    }
    .environment(\.cometChatNotificationFeedNow, ChatNotificationFeedItem.sampleNow)
}

#Preview("Notification feed — loading, empty, error") {
    TabView {
        NavigationStack { CometChatNotificationFeed(state: .loading, chips: NotificationFeedFilterChip.sampleAllOnly) }
            .tabItem { Text(verbatim: "Loading") }
        NavigationStack { CometChatNotificationFeed(state: .empty, chips: NotificationFeedFilterChip.samples) }
            .tabItem { Text(verbatim: "Empty") }
        NavigationStack { CometChatNotificationFeed(state: .error(.unknown), chips: NotificationFeedFilterChip.samples) }
            .tabItem { Text(verbatim: "Error") }
    }
}
