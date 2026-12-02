import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif

/// **The connected notification feed** — the component an integrator uses.
///
/// Owns a `NotificationFeedStore` and renders the pure `CometChatUI.CometChatNotificationFeed` with
/// it (notificationfeed/plan.md §7). All appearance lives in the pure layer.
///
/// ```swift
/// NavigationStack {
///     CometChatNotificationFeed(onItemClick: { item in open(item) })   // an SDK NotificationFeedItem
/// }
/// ```
///
/// ## Names are Android's
///
/// Compose's `CometChatNotificationFeed` parameters (`CometChatNotificationFeed.kt:56-74`):
/// `feedRequestBuilder`, `categoriesRequestBuilder`, `title`, `showHeader`, `showBackButton`,
/// `showFilterChips`, `style`, `headerView`, `emptyStateView`, `errorStateView`,
/// `loadingStateView`, `onItemClick`, `onActionClick`, `onError`, `onBackPress`; Compose's
/// `viewModel` is `store`. v5's vocabulary belongs to the UIKit toolkit.
///
/// ## The surface rule
///
/// The pure screen's 24 parameters: 13 carried here; the other 11 — `state`, `chips`,
/// `activeCategory`, `isLoadingMore`, `isPaginationError`, `onChipClick`, `onRefresh`,
/// `onLoadMore`, `onRetry`, `onRetryPagination`, `onItemVisible` / `onItemHidden` — are the
/// store's.
public struct CometChatNotificationFeed: View {

    @State private var store: NotificationFeedStore

    private let title: String
    private let showHeader: Bool
    private let showBackButton: Bool
    private let showFilterChips: Bool
    private let style: CometChatNotificationFeedStyle
    private let headerView: (() -> AnyView)?
    private let emptyStateView: (() -> AnyView)?
    private let errorStateView: ((CometChatException, @escaping () -> Void) -> AnyView)?
    private let loadingStateView: (() -> AnyView)?
    private let onItemClick: ((NotificationFeedItem) -> Void)?
    private let onActionClick: ((NotificationFeedItem, [String: Any]) -> Void)?
    private let onError: ((CometChatException) -> Void)?
    private let onBackPress: (() -> Void)?

    /// - Parameters:
    ///   - feedRequestBuilder: the feed's request for "All"; `nil` is a limit of 20. Ignored when
    ///     `store` is given.
    ///   - categoriesRequestBuilder: the categories' request; `nil` is a limit of 50. Ignored when
    ///     `store` is given.
    ///   - store: Compose's `viewModel`; `nil` creates one. A seeded store renders its fixture and
    ///     never fetches.
    ///   - title: the header's text, default "Notifications".
    ///   - showHeader / showBackButton / showFilterChips: Compose's flags (defaults `true` / `false`
    ///     / `true`).
    ///   - headerView: replaces the leading title.
    ///   - errorStateView: the error, as the SDK's exception, and its retry.
    ///   - onItemClick: a row was tapped, with the SDK item.
    ///   - onActionClick: a card button — the SDK item and `["type": …, "action": …, "elementId": …]`;
    ///     `"action"` is the `CometChatCardAction`, an `openUrl`'s URL included.
    ///   - onError: the full-screen error, once each time it shows (NF-B8).
    ///   - onBackPress: the chevron; `nil` dismisses.
    public init(feedRequestBuilder: NotificationFeedRequest.NotificationFeedRequestBuilder? = nil,
                categoriesRequestBuilder: NotificationCategoriesRequest.NotificationCategoriesRequestBuilder? = nil,
                store: NotificationFeedStore? = nil,
                title: String = CometChatStrings.notifications,
                showHeader: Bool = true,
                showBackButton: Bool = false,
                showFilterChips: Bool = true,
                style: CometChatNotificationFeedStyle = .init(),
                headerView: (() -> AnyView)? = nil,
                emptyStateView: (() -> AnyView)? = nil,
                errorStateView: ((CometChatException, @escaping () -> Void) -> AnyView)? = nil,
                loadingStateView: (() -> AnyView)? = nil,
                onItemClick: ((NotificationFeedItem) -> Void)? = nil,
                onActionClick: ((NotificationFeedItem, [String: Any]) -> Void)? = nil,
                onError: ((CometChatException) -> Void)? = nil,
                onBackPress: (() -> Void)? = nil) {
        _store = State(wrappedValue: store ?? NotificationFeedStore(feedRequestBuilder: feedRequestBuilder,
                                                                    categoriesRequestBuilder: categoriesRequestBuilder))
        self.title = title
        self.showHeader = showHeader
        self.showBackButton = showBackButton
        self.showFilterChips = showFilterChips
        self.style = style
        self.headerView = headerView
        self.emptyStateView = emptyStateView
        self.errorStateView = errorStateView
        self.loadingStateView = loadingStateView
        self.onItemClick = onItemClick
        self.onActionClick = onActionClick
        self.onError = onError
        self.onBackPress = onBackPress
    }

    public var body: some View {
        pure
            // VM `init`: listener, categories, first page, polling — once per store.
            .task { store.start() }
            // CF `:84-88`: every entry into the error state reports it.
            .onChange(of: errorEntry, initial: true) { _, error in
                if let error { onError?(Self.exception(error)) }
            }
    }

    /// The pure screen over the store — every carried parameter forwarded, the store-owned ones
    /// bound to it.
    var pure: CometChatUI.CometChatNotificationFeed {
        let store = self.store
        return CometChatUI.CometChatNotificationFeed(
            state: store.uiState,
            chips: store.filterChips,
            activeCategory: store.activeCategory,
            isLoadingMore: store.isLoadingMore,
            isPaginationError: store.isPaginationError,
            title: title,
            showHeader: showHeader,
            showBackButton: showBackButton,
            showFilterChips: showFilterChips,
            style: style,
            headerView: headerView,
            emptyStateView: emptyStateView,
            errorStateView: errorStateView.map { slot in
                { error, retry in slot(Self.exception(error), retry) }
            },
            loadingStateView: loadingStateView,
            onItemClick: { forward($0) },
            onActionClick: { item, action in
                guard let onActionClick, let raw = store.sdkItem(for: item.id) else { return }
                onActionClick(raw, action)
            },
            onBackPress: onBackPress,
            onChipClick: { store.switchCategory($0) },
            onRefresh: { await store.refresh() },
            onLoadMore: { store.fetchNextPage() },
            onRetry: { store.fetchInitialItems() },
            onRetryPagination: { store.fetchNextPage() },
            onItemVisible: { store.onItemBecameVisible($0) },
            onItemHidden: { store.onItemBecameHidden($0) })
    }

    /// The error on screen, if any — what `onError` keys on.
    private var errorEntry: CometChatError? {
        if case .error(let error) = store.uiState { return error }
        return nil
    }

    /// Rows are values; callbacks are SDK objects. A miss — the row left between render and tap —
    /// does nothing.
    func forward(_ item: ChatNotificationFeedItem) {
        guard let onItemClick, let raw = store.sdkItem(for: item.id) else { return }
        onItemClick(raw)
    }

    static func exception(_ error: CometChatError) -> CometChatException {
        CometChatException(errorCode: error.code, errorDescription: error.message)
    }

    // Test seams.
    var storeForTesting: NotificationFeedStore { store }
}
