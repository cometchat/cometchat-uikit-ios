import Foundation
import CometChatSDK

// MARK: - SDK bridges

/// `nonisolated` **deliberately**, as `ConversationsStore`'s bridges are: the SDK calls back
/// on a background queue, and a continuation closure written inside this `@MainActor`
/// class would inherit main-actor isolation and trap when the callback lands off-main.
/// Each bridge returns a `Sendable` box and the caller hops back. `ResumeOnce` guards the
/// continuation against a callback API that fires twice.
extension CometChatMentionsFormatter {

    nonisolated static func fetchNextUsers(
        _ request: SDKBox<UsersRequest>
    ) async -> SDKBox<Result<[User], CometChatError>> {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            request.value.fetchNext { users in
                resumed.once { continuation.resume(returning: SDKBox(.success(users))) }
            } onError: { error in
                resumed.once { continuation.resume(returning: SDKBox(.failure(CometChatError(error)))) }
            }
        }
    }

    nonisolated static func fetchNextGroupMembers(
        _ request: SDKBox<GroupMembersRequest>
    ) async -> SDKBox<Result<[GroupMember], CometChatError>> {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            request.value.fetchNext { members in
                resumed.once { continuation.resume(returning: SDKBox(.success(members))) }
            } onError: { error in
                resumed.once { continuation.resume(returning: SDKBox(.failure(CometChatError(error)))) }
            }
        }
    }
}
