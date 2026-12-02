import Foundation

/// The poll operations contract — Android's `PollRepository`
/// (`…/domain/repository/PollRepository.kt:12-31`). Public so a custom
/// implementation can be injected through ``CreatePollUseCase``.
public protocol PollRepository: Sendable {
    /// Creates a poll. Parameters as ``PollDataSource/createPoll(question:options:receiverId:receiverType:quotedMessageId:)``.
    func createPoll(question: String,
                    options: [String],
                    receiverId: String,
                    receiverType: String,
                    quotedMessageId: Int?) async throws
}
