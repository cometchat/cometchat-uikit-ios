import Foundation
import CometChatSDK

// Android ships these four as the documented way to inject a custom data layer — its factory's
// own doc comment says "Enables dependency injection of custom repositories" — so they are
// surface, not implementation (surface.md §2.3).

/// The injectable data contract.
///
/// `@MainActor`, because the SDK's request objects are not `Sendable` and Swift 6's region
/// isolation will not let one cross an actor boundary. Confining the seam to the main actor keeps
/// the public signatures Android's shape — they still take a `ConversationRequest` — while the
/// only thing that actually crosses is an `SDKBox`, inside the data source's `nonisolated`
/// bridges. That is the Kit's existing answer to the same problem, not a new one.
@MainActor
public protocol SearchRepository: AnyObject, Sendable {
    /// One page of conversations.
    func conversations(_ request: ConversationRequest) async throws -> [CometChatSDK.Conversation]
    /// One page of messages.
    func messages(_ request: MessagesRequest) async throws -> [BaseMessage]
    /// Whether another conversations page may exist.
    ///
    /// **"More" is assumed until a page comes back empty** — Android's repository rule. So "See
    /// More" can show before anything is known and the last page costs one empty fetch, which is
    /// register S16 and is copied.
    var hasMoreConversations: Bool { get }
    /// The same for messages.
    var hasMoreMessages: Bool { get }
}

/// The SDK-call contract, under the repository.
@MainActor
public protocol SearchDataSource: AnyObject, Sendable {
    func fetchConversations(_ request: ConversationRequest) async throws -> [CometChatSDK.Conversation]
    func fetchMessages(_ request: MessagesRequest) async throws -> [BaseMessage]
}

/// The default repository. It is the line where "a page came back empty" becomes "there is no
/// more", exactly as Android's does.
@MainActor
public final class SearchRepositoryImpl: SearchRepository {
    private let dataSource: any SearchDataSource

    public init(dataSource: any SearchDataSource = SearchDataSourceImpl()) {
        self.dataSource = dataSource
    }

    public private(set) var hasMoreConversations = true
    public private(set) var hasMoreMessages = true

    public func conversations(_ request: ConversationRequest) async throws -> [CometChatSDK.Conversation] {
        let page = try await dataSource.fetchConversations(request)
        hasMoreConversations = !page.isEmpty
        return page
    }

    public func messages(_ request: MessagesRequest) async throws -> [BaseMessage] {
        let page = try await dataSource.fetchMessages(request)
        hasMoreMessages = !page.isEmpty
        return page
    }

    /// A new search starts optimistic again.
    public func reset() {
        hasMoreConversations = true
        hasMoreMessages = true
    }
}

/// The default data source: the two SDK calls, and nothing else.
@MainActor
public final class SearchDataSourceImpl: SearchDataSource {
    public init() {}

    public func fetchConversations(_ request: ConversationRequest) async throws -> [CometChatSDK.Conversation] {
        try await Self.fetchNext(SDKBox(request)).value
    }

    public func fetchMessages(_ request: MessagesRequest) async throws -> [BaseMessage] {
        try await Self.fetchPrevious(SDKBox(request)).value
    }

    // MARK: - The bridges
    //
    // `nonisolated` and returning a `Sendable` box, both deliberately. SDK callbacks arrive on an
    // unspecified queue, and a continuation inside a `@MainActor` type inherits main-actor
    // isolation and traps Swift 6 with `BUG IN CLIENT OF LIBDISPATCH`. `ResumeOnce` is the other
    // half: `withCheckedThrowingContinuation` traps on a double resume, and a callback API that
    // fires both paths would crash the app.

    nonisolated private static func fetchNext(
        _ boxed: SDKBox<ConversationRequest>
    ) async throws -> SDKBox<[CometChatSDK.Conversation]> {
        try await withCheckedThrowingContinuation { continuation in
            let resumed = ResumeOnce()
            boxed.value.fetchNext { list in
                resumed.once { continuation.resume(returning: SDKBox(list ?? [])) }
            } onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            }
        }
    }

    /// Messages page with `fetchPrevious`, not `fetchNext` — Android's choice, and the reason
    /// each page is reversed before it is appended (plan §7 D11).
    nonisolated private static func fetchPrevious(
        _ boxed: SDKBox<MessagesRequest>
    ) async throws -> SDKBox<[BaseMessage]> {
        try await withCheckedThrowingContinuation { continuation in
            let resumed = ResumeOnce()
            boxed.value.fetchPrevious { list in
                resumed.once { continuation.resume(returning: SDKBox(list ?? [])) }
            } onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            }
        }
    }
}

// MARK: - Android's pass-through use cases

/// Carried so a custom repository can be exercised the same way Android's is. Android's are
/// one-line pass-throughs and so are these.
@MainActor
public struct FetchConversationsUseCase: Sendable {
    private let repository: any SearchRepository
    public init(repository: any SearchRepository) { self.repository = repository }

    public func callAsFunction(_ request: ConversationRequest) async throws -> [CometChatSDK.Conversation] {
        try await repository.conversations(request)
    }

    public func hasMore() -> Bool { repository.hasMoreConversations }
}

@MainActor
public struct FetchMessagesUseCase: Sendable {
    private let repository: any SearchRepository
    public init(repository: any SearchRepository) { self.repository = repository }

    public func callAsFunction(_ request: MessagesRequest) async throws -> [BaseMessage] {
        try await repository.messages(request)
    }

    public func hasMore() -> Bool { repository.hasMoreMessages }
}
