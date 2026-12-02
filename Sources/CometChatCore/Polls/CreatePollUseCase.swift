import Foundation

/// Creates a poll through a ``PollRepository`` — Android's `open` `CreatePollUseCase`
/// (`…/domain/usecase/CreatePollUseCase.kt:15-37`), whose `open operator fun invoke`
/// is `callAsFunction` here.
///
/// `@unchecked Sendable` because an `open` class cannot be checked: the only
/// state is an immutable repository that is itself `Sendable`. A subclass that
/// adds mutable state takes on that promise.
open class CreatePollUseCase: @unchecked Sendable {

    private let repository: any PollRepository

    /// Creates a use case over `repository`.
    public init(repository: any PollRepository) {
        self.repository = repository
    }

    /// Passes the call straight to the repository.
    open func callAsFunction(question: String,
                             options: [String],
                             receiverId: String,
                             receiverType: String,
                             quotedMessageId: Int? = nil) async throws {
        try await repository.createPoll(question: question,
                                        options: options,
                                        receiverId: receiverId,
                                        receiverType: receiverType,
                                        quotedMessageId: quotedMessageId)
    }
}
