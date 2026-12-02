import Foundation
import CometChatSDK

/// The feed's SDK calls, as a value of closures — the live ones by default, a test's stand-ins
/// otherwise, so `NotificationFeedStore` is tested with no session (notificationfeed/tests.md).
///
/// Every live bridge is `nonisolated`, resumes once and hands `SDKBox`es out: SDK callbacks
/// arrive on an unspecified queue, and a continuation written inside the `@MainActor` store would
/// trap (traps.md).
struct NotificationFeedSDK: Sendable {
    /// One page of a feed cursor. The store builds a fresh cursor per first load.
    typealias FeedPage = @Sendable () async throws -> [SDKBox<NotificationFeedItem>]

    /// A cursor over the feed for `category` (`nil` = "All") — VM `createFeedRequest` (`:582-596`).
    var makeFeedPager: @MainActor @Sendable (_ category: String?) -> FeedPage
    /// The categories, once — VM `fetchCategories` (`:150-177`).
    var fetchCategories: @Sendable () async throws -> [SDKBox<NotificationCategory>]
    /// `CometChat.markFeedItemAsDelivered` — fire-and-forget (VM `:313-322`).
    var markDelivered: @Sendable (SDKBox<NotificationFeedItem>) async -> Void
    /// `CometChat.markFeedItemAsRead` — whether it succeeded (VM `:328-342`).
    var markRead: @Sendable (SDKBox<NotificationFeedItem>) async -> Bool
    /// `CometChat.getNotificationFeedUnreadCount` with no category (NF-B6) — `nil` on failure.
    var unreadCount: @Sendable () async -> Int?
    /// The listener registry.
    var addListener: @Sendable (String, NotificationFeedEventProxy) -> Void
    var removeListener: @Sendable (String) -> Void
    /// The read dwell's and the polling's clock.
    var sleep: @Sendable (Duration) async throws -> Void

    /// The SDK, given the host's builders: `feedRequestBuilder` (default limit 20) is used as-is
    /// for "All"; a category builds Android's request with `set(category:)`. The iOS builder has
    /// no getters, so a host builder's other settings cannot be carried into a category request
    /// — the category request keeps Android's default limit (SDK-forced; v5 does the same,
    /// V5VM `:111-119`).
    static func live(feedRequestBuilder: NotificationFeedRequest.NotificationFeedRequestBuilder?,
                     categoriesRequestBuilder: NotificationCategoriesRequest.NotificationCategoriesRequestBuilder?)
        -> NotificationFeedSDK {
        let host = feedRequestBuilder.map { SDKBox($0) }
        let categories = SDKBox(categoriesRequestBuilder
            ?? NotificationCategoriesRequest.NotificationCategoriesRequestBuilder()
                .set(limit: NotificationFeedStore.defaultCategoriesLimit))
        return NotificationFeedSDK(
            makeFeedPager: { category in
                let request: NotificationFeedRequest
                if let category {
                    request = NotificationFeedRequest.NotificationFeedRequestBuilder()
                        .set(limit: NotificationFeedStore.defaultLimit)
                        .set(category: category)
                        .build()
                } else if let host {
                    request = host.value.build()
                } else {
                    request = NotificationFeedRequest.NotificationFeedRequestBuilder()
                        .set(limit: NotificationFeedStore.defaultLimit).build()
                }
                let boxed = SDKBox(request)
                return { try await fetchFeedPage(boxed) }
            },
            fetchCategories: { try await fetchCategoryPage(SDKBox(categories.value.build())) },
            markDelivered: { await markDelivered($0) },
            markRead: { await markRead($0) },
            unreadCount: { await unreadCount() },
            addListener: { CometChat.addNotificationFeedListener($0, $1) },
            removeListener: { CometChat.removeNotificationFeedListener($0) },
            sleep: { try await Task.sleep(for: $0) })
    }

    // MARK: - Bridges

    /// The request is held by the callbacks until they answer (traps.md: a request released early
    /// never answers).
    nonisolated static func fetchFeedPage(_ request: SDKBox<NotificationFeedRequest>) async throws
        -> [SDKBox<NotificationFeedItem>] {
        try await withCheckedThrowingContinuation { continuation in
            let resumed = ResumeOnce()
            request.value.fetchNext { items in
                _ = request
                resumed.once { continuation.resume(returning: items.map { SDKBox($0) }) }
            } onError: { error in
                _ = request
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            }
        }
    }

    nonisolated static func fetchCategoryPage(_ request: SDKBox<NotificationCategoriesRequest>) async throws
        -> [SDKBox<NotificationCategory>] {
        try await withCheckedThrowingContinuation { continuation in
            let resumed = ResumeOnce()
            request.value.fetchNext { categories in
                _ = request
                resumed.once { continuation.resume(returning: categories.map { SDKBox($0) }) }
            } onError: { error in
                _ = request
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            }
        }
    }

    nonisolated static func markDelivered(_ item: SDKBox<NotificationFeedItem>) async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let resumed = ResumeOnce()
            CometChat.markFeedItemAsDelivered(item.value) {
                resumed.once { continuation.resume() }
            } onError: { _ in
                resumed.once { continuation.resume() }
            }
        }
    }

    nonisolated static func markRead(_ item: SDKBox<NotificationFeedItem>) async -> Bool {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.markFeedItemAsRead(item.value) {
                resumed.once { continuation.resume(returning: true) }
            } onError: { _ in
                resumed.once { continuation.resume(returning: false) }
            }
        }
    }

    nonisolated static func unreadCount() async -> Int? {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.getNotificationFeedUnreadCount(category: nil) { count in
                resumed.once { continuation.resume(returning: count) }
            } onError: { _ in
                resumed.once { continuation.resume(returning: nil) }
            }
        }
    }
}

/// The SDK's `CometChatNotificationFeedDelegate` as a `Sendable` callback.
///
/// Its own adapter rather than a case on `SDKEventProxy`'s event: every store switches over that
/// enum exhaustively, and none of them hears the feed. One delegate type, one listener id
/// (traps.md).
///
/// `@unchecked Sendable` for the reason `SDKEventProxy` is: `onItem` is set once, before the proxy
/// is registered, and only read afterwards from the SDK's queue.
final class NotificationFeedEventProxy: NSObject, CometChatNotificationFeedDelegate, @unchecked Sendable {
    var onItem: (@Sendable (SDKBox<NotificationFeedItem>) -> Void)?

    @objc func onFeedItemReceived(feedItem: NotificationFeedItem) {
        onItem?(SDKBox(feedItem))
    }
}
