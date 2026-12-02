import Foundation

/// The default ``PollRepository``: delegates to a data source, unchanged —
/// Android's `PollRepositoryImpl` (`…/data/repository/PollRepositoryImpl.kt:13-36`).
public final class PollRepositoryImpl: PollRepository {

    private let dataSource: any PollDataSource

    /// Creates a repository that passes every call to `dataSource`.
    public init(dataSource: any PollDataSource) {
        self.dataSource = dataSource
    }

    /// Creates the poll through the data source; its error is rethrown unchanged.
    public func createPoll(question: String,
                           options: [String],
                           receiverId: String,
                           receiverType: String,
                           quotedMessageId: Int?) async throws {
        try await dataSource.createPoll(question: question,
                                        options: options,
                                        receiverId: receiverId,
                                        receiverType: receiverType,
                                        quotedMessageId: quotedMessageId)
    }
}
