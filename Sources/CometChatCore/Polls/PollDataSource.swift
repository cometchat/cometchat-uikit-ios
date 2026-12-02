import Foundation

/// Creates a poll — Android's `PollDataSource` (`…/data/datasource/PollDataSource.kt:10-29`).
///
/// Public so an integrator can inject their own (remote, local, mock) through
/// ``PollRepositoryImpl/init(dataSource:)``. The SDK implementation is internal,
/// as Android's `PollDataSourceImpl` is.
///
/// Android passes the options as a `JSONArray` and returns `Result<Unit>`; here
/// they are `[String]` and a failure is thrown. `quotedMessageId` is Android's
/// `Long?`, the SDK's message id type on iOS being `Int`.
public protocol PollDataSource: Sendable {
    /// Creates a poll through the polls extension; throws when the call fails.
    ///
    /// - Parameters:
    ///   - question: the poll question, as the caller passes it (not trimmed here).
    ///   - options: the answers, in order.
    ///   - receiverId: a user's uid or a group's guid.
    ///   - receiverType: `"user"` or `"group"`.
    ///   - quotedMessageId: the message being replied to; sent only when > -1.
    func createPoll(question: String,
                    options: [String],
                    receiverId: String,
                    receiverType: String,
                    quotedMessageId: Int?) async throws
}
