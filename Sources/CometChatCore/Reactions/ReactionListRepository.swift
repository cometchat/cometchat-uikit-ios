import Foundation
import CometChatSDK

// Android's six core types for the reaction list (reactionlist/CometChatCore.md §2) — the
// documented way to inject a custom data layer, so they are surface.
//
// `@MainActor`, as Search's seam is (`SearchRepository.swift`): the SDK's request objects are not
// `Sendable`, and Swift 6 will not let one cross an actor boundary. Confining the seam to the main
// actor keeps Android's signatures — they take a `ReactionsRequest` — while the only thing that
// actually crosses is an `SDKBox`, inside the data source's `nonisolated` bridges.

/// The SDK-call contract — Android's `ReactionListDataSource` (`ReactionListDataSource.kt:13`).
@MainActor
public protocol ReactionListDataSource: AnyObject, Sendable {
    /// One page of reactions — `request.fetchNext` (RL-Q07).
    func fetchReactions(_ request: ReactionsRequest) async throws -> [Reaction]
    /// Removes my `emoji` from the message; the updated message.
    func removeReaction(messageID: Int, emoji: String) async throws -> BaseMessage
}

/// The default data source: the two SDK calls and nothing else — Android's
/// `ReactionListDataSourceImpl` (`ReactionListDataSourceImpl.kt:23-53`).
@MainActor
public final class ReactionListDataSourceImpl: ReactionListDataSource {
    public init() {}

    public func fetchReactions(_ request: ReactionsRequest) async throws -> [Reaction] {
        try await Self.fetchNext(SDKBox(request)).get().value
    }

    public func removeReaction(messageID: Int, emoji: String) async throws -> BaseMessage {
        try await Self.removeReaction(messageID: messageID, emoji: emoji).get().value
    }
}

// MARK: - The bridges
//
// `nonisolated` and returning a `Sendable` box, both deliberately: SDK callbacks arrive on an
// unspecified queue, and a continuation inside a `@MainActor` type traps Swift 6 in libdispatch
// (traps.md). `ResumeOnce` guards a callback API that fires both paths.

extension ReactionListDataSourceImpl {

    nonisolated static func fetchNext(
        _ boxed: SDKBox<ReactionsRequest>
    ) async -> Result<SDKBox<[Reaction]>, CometChatError> {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            boxed.value.fetchNext { reactions in
                let box = SDKBox(reactions)
                resumed.once { continuation.resume(returning: .success(box)) }
            } onError: { error in
                let mapped = CometChatError(error)
                resumed.once { continuation.resume(returning: .failure(mapped)) }
            }
        }
    }

    nonisolated static func removeReaction(
        messageID: Int, emoji: String
    ) async -> Result<SDKBox<BaseMessage>, CometChatError> {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.removeReaction(messageId: messageID, reaction: emoji) { message in
                let box = SDKBox(message)
                resumed.once { continuation.resume(returning: .success(box)) }
            } onError: { error in
                let mapped = CometChatError(error)
                resumed.once { continuation.resume(returning: .failure(mapped)) }
            }
        }
    }
}

/// The injectable contract — Android's `ReactionListRepository` (`ReactionListRepository.kt:15`).
@MainActor
public protocol ReactionListRepository: AnyObject, Sendable {
    /// One page of reactions for `request`.
    func fetchReactions(_ request: ReactionsRequest) async throws -> [Reaction]
    /// Removes my `emoji` from the message; the updated message.
    func removeReaction(messageID: Int, emoji: String) async throws -> BaseMessage
}

/// The default repository — Android's `ReactionListRepositoryImpl`, a pass-through to its data
/// source.
@MainActor
public final class ReactionListRepositoryImpl: ReactionListRepository {
    private let dataSource: any ReactionListDataSource

    public init(dataSource: any ReactionListDataSource = ReactionListDataSourceImpl()) {
        self.dataSource = dataSource
    }

    public func fetchReactions(_ request: ReactionsRequest) async throws -> [Reaction] {
        try await dataSource.fetchReactions(request)
    }

    public func removeReaction(messageID: Int, emoji: String) async throws -> BaseMessage {
        try await dataSource.removeReaction(messageID: messageID, emoji: emoji)
    }
}

/// Fetches one page — Android's `FetchReactionsUseCase` (`FetchReactionsUseCase.kt:33`), a
/// pass-through kept so a custom repository is exercised the same way.
@MainActor
public struct FetchReactionsUseCase: Sendable {
    private let repository: any ReactionListRepository
    public init(repository: any ReactionListRepository) { self.repository = repository }

    public func callAsFunction(_ request: ReactionsRequest) async throws -> [Reaction] {
        try await repository.fetchReactions(request)
    }
}

/// Removes my reaction — Android's `RemoveReactionUseCase` (`RemoveReactionUseCase.kt:31`).
@MainActor
public struct RemoveReactionUseCase: Sendable {
    private let repository: any ReactionListRepository
    public init(repository: any ReactionListRepository) { self.repository = repository }

    public func callAsFunction(messageID: Int, emoji: String) async throws -> BaseMessage {
        try await repository.removeReaction(messageID: messageID, emoji: emoji)
    }
}
