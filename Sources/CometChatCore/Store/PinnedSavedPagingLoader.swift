import Foundation
import CometChatSDK

/// Android's `loadAll` + `fetchNext` (`CometChatSavedMessagesViewModel.kt:130-167`; the Pinned
/// view model runs the same loop): pages of `fetchNext` until an empty page or ``maxLimit``
/// accumulated, de-duplicated by id.
///
/// **Shipped by Saved Messages, reused by Pinned Messages** (savedmessages/plan.md §7). Pure over
/// an injected page function, so a store test runs with no session and Pinned's store tests the
/// same loop.
public struct PinnedSavedPagingLoader: Sendable {
    /// `DEFAULT_LIMIT` (VM `:42`) — the page size.
    public static let defaultLimit = 30
    /// `MAX_LIMIT` (VM `:43`) — the fetch-all cap.
    public static let maxLimit = 100

    /// The cap, tested **before** each fetch (VM `:139`), so with 30-row pages the result holds
    /// up to 120 (SM-SV4, copied).
    public var maxLimit: Int = PinnedSavedPagingLoader.maxLimit
    /// One page, Android's name. The live one wraps `MessagesRequest.fetchPrevious` — the SDK
    /// returns no saved rows to `fetchNext` (``live(_:)``); a test hands in an array.
    public var fetchNext: @Sendable () async throws -> [SDKBox<BaseMessage>]

    public init(maxLimit: Int = PinnedSavedPagingLoader.maxLimit,
                fetchNext: @escaping @Sendable () async throws -> [SDKBox<BaseMessage>]) {
        self.maxLimit = maxLimit
        self.fetchNext = fetchNext
    }

    /// The whole list, once: pages until one comes back empty or the cap is reached, each id
    /// kept once in first-seen order (VM `:139-147`). A page error ends the loop with the error —
    /// ``CometChatError`` from the live page — and nothing is returned. Cancellation is checked
    /// between pages, so a superseded run stops (VM `:136-137`).
    public func loadAll() async throws -> [SDKBox<BaseMessage>] {
        var accumulated: [SDKBox<BaseMessage>] = []
        var seen = Set<Int>()
        while accumulated.count < maxLimit {
            try Task.checkCancellation()
            let page = try await fetchNext()
            if page.isEmpty { break }
            for message in page where seen.insert(message.value.id).inserted {
                accumulated.append(message)
            }
        }
        try Task.checkCancellation()
        return accumulated
    }

    /// The live page function over one `MessagesRequest` — a cursor, so the caller builds a
    /// fresh request per load (a reused one would resume mid-list).
    ///
    /// **SDK-forced difference (device check, savedmessages tests.md #34, 2026-10-15):** on
    /// CometChatSDK 4.1.9 a `set(saved: true)` request answers `fetchNext` with **no rows**, with
    /// or without the types and categories, while `fetchPrevious` returns them — newest page
    /// first, each page oldest-save-first. So the live page walks `fetchPrevious` (v5's call,
    /// V5B `:26-32`) and reverses each page, which yields Android's newest-save-first order
    /// without a client sort (SM-D1, SM-D2).
    public static func live(_ request: MessagesRequest) -> @Sendable () async throws -> [SDKBox<BaseMessage>] {
        let boxed = SDKBox(request)
        return { try await fetchPage(boxed) }
    }

    /// `nonisolated`, resumed once, `SDKBox`es out — the only shape that survives Swift 6 with an
    /// SDK callback on an unspecified queue (traps.md). `onError` throws the classified
    /// ``CometChatError``.
    nonisolated static func fetchPage(_ request: SDKBox<MessagesRequest>) async throws -> [SDKBox<BaseMessage>] {
        try await withCheckedThrowingContinuation { continuation in
            let resumed = ResumeOnce()
            request.value.fetchPrevious { messages in
                let boxes = (messages ?? []).reversed().map { SDKBox($0) }
                resumed.once { continuation.resume(returning: boxes) }
            } onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            }
        }
    }
}
