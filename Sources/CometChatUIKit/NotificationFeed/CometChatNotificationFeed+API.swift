import UIKit
import CometChatSDK
import CometChatCore
import CometChatCardsSwift

// v5's fluent surface (`CometChatNotificationFeed + Properties.swift`, "V5P"), name for name.

extension CometChatNotificationFeed {

    /// A row was tapped, with the SDK item (V5P `:7-11`).
    @discardableResult
    public func set(onItemClick: @escaping (_ feedItem: NotificationFeedItem) -> Void) -> Self {
        self.onItemClick = onItemClick
        return self
    }

    /// A card button, with the SDK item and the renderer's event (V5P `:13-17`; NF-D5).
    @discardableResult
    public func set(onActionClick: @escaping (_ feedItem: NotificationFeedItem,
                                              _ actionEvent: CometChatCardActionEvent) -> Void) -> Self {
        self.onActionClick = onActionClick
        return self
    }

    /// The full-screen error, once each time it shows (V5P `:19-23`; NF-B8).
    @discardableResult
    public func set(onError: @escaping (_ error: CometChatException) -> Void) -> Self {
        self.onError = onError
        return self
    }

    /// The feed's request for "All" (V5P `:26-30`). Replaces the store; on a loaded screen the new
    /// one starts at once.
    @discardableResult
    public func set(notificationFeedRequestBuilder: NotificationFeedRequest.NotificationFeedRequestBuilder) -> Self {
        feedRequestBuilder = notificationFeedRequestBuilder
        rebuildStore()
        return self
    }

    /// The categories' request (V5P `:32-36`). As above.
    @discardableResult
    public func set(notificationCategoriesRequestBuilder: NotificationCategoriesRequest.NotificationCategoriesRequestBuilder) -> Self {
        categoriesRequestBuilder = notificationCategoriesRequestBuilder
        rebuildStore()
        return self
    }

    @discardableResult
    @objc public func set(showFilterChips: Bool) -> Self {
        self.showFilterChips = showFilterChips
        return self
    }

    @discardableResult
    @objc public func set(showBackButton: Bool) -> Self {
        self.showBackButton = showBackButton
        self.hideBackButton = !showBackButton
        return self
    }

    /// `"auto"`, `"light"` or `"dark"` (V5P `:51-55`).
    @discardableResult
    @objc public func set(cardThemeMode: String) -> Self {
        self.cardThemeMode = cardThemeMode
        return self
    }

    @discardableResult
    @objc public func set(title: String) -> Self {
        self.feedTitle = title
        return self
    }

    @discardableResult
    @objc public func set(style: NotificationFeedStyle) -> Self {
        self.style = style
        if isViewLoaded { setupStyle() }
        return self
    }

    // MARK: List operations (V5P `:65-107`)

    @discardableResult
    public func insert(feedItem: NotificationFeedItem, at index: Int = 0) -> Self {
        viewModel.insert(feedItem, at: index)
        return self
    }

    @discardableResult
    @objc public func remove(feedItemId: String) -> Self {
        viewModel.remove(id: feedItemId)
        return self
    }

    @discardableResult
    @objc public func clearList() -> Self {
        viewModel.clearList()
        return self
    }

    @objc public func size() -> Int {
        viewModel.feedItems.count
    }

    public func getFeedItems() -> [NotificationFeedItem] {
        viewModel.sdkFeedItems
    }

    /// The polled total.
    @objc public func getUnreadCount() -> Int {
        viewModel.totalUnreadCount
    }

    /// The first page again.
    @objc public func refresh() {
        Task { await viewModel.refresh() }
    }

    /// Registers the listener and starts the feed (v5 `connect()`).
    @objc public func connect() {
        viewModel.start()
    }

    /// Removes the listener and stops polling (v5 `disconnect()`).
    @objc public func disconnect() {
        viewModel.stop()
    }

    private func rebuildStore() {
        let wasStarted = isViewLoaded
        viewModel.stop()
        viewModel = NotificationFeedStore(feedRequestBuilder: feedRequestBuilder,
                                          categoriesRequestBuilder: categoriesRequestBuilder)
        guard wasStarted else { return }
        setupViewModel()
        viewModel.start()
    }
}
