import Foundation
import CometChatSDK

// The message-information sheet's data seam — Android's four public core types
// (`MessageInformationDataSource` / `…Impl`, `MessageInformationRepository` / `…Impl`, chatuikit-core
// at fd4ae7b16), in the shape `StickerRepository` / `StickerDataSource` already have here.
// `CometChatMessageInformationViewModelFactory` is not carried: its one job, defaulting the
// repository, is the store initialiser's default argument.

/// Where a group message's receipts come from — Android's `MessageInformationDataSource`
/// (`data/datasource/MessageInformationDataSource.kt:17`). Supply another (a cache, a test double)
/// through ``MessageInformationRepositoryImpl/init(dataSource:)``.
public protocol MessageInformationDataSource: AnyObject, Sendable {
    /// Every receipt for the message, in the server's order.
    func getMessageReceipts(messageID: MessageID) async -> Result<[ChatReceipt], CometChatError>
}

/// The sheet's data contract — Android's `MessageInformationRepository`
/// (`domain/repository/MessageInformationRepository.kt:15-29`).
public protocol MessageInformationRepository: AnyObject, Sendable {
    /// A group message's receipts (`:20`).
    func fetchReceipts(messageID: MessageID) async -> Result<[ChatReceipt], CometChatError>
    /// A one-to-one message's one receipt, synthesised from the message — no SDK call (`:29`).
    func createReceiptFromMessage(_ message: BaseMessage) -> ChatReceipt
}

/// The SDK's receipts — Android's `MessageInformationDataSourceImpl`
/// (`MessageInformationDataSourceImpl.kt:20-35`): `CometChat.getMessageReceipts`, no request
/// builder, no paging, no limit.
public final class MessageInformationDataSourceImpl: MessageInformationDataSource {

    public init() {}

    public func getMessageReceipts(messageID: MessageID) async -> Result<[ChatReceipt], CometChatError> {
        await Self.fetchReceipts(messageID: messageID)
    }

    /// `nonisolated` deliberately: the SDK resumes on a queue of its own, and a continuation inside
    /// a `@MainActor` type traps in libdispatch (traps.md). The receipts are mapped **here**, on
    /// the callback queue, so only `Sendable` values cross — no `SDKBox` needed. A `nil` exception
    /// is Android's non-`CometChatException` failure, `UNKNOWN_ERROR` (`CometChatMessageInformationViewModel.kt:171-175`).
    nonisolated static func fetchReceipts(messageID: MessageID) async -> Result<[ChatReceipt], CometChatError> {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.getMessageReceipts(messageID, onSuccess: { receipts in
                let mapped = receipts.map(MessageReceiptMapper.map)
                resumed.once { continuation.resume(returning: .success(mapped)) }
            }, onError: { exception in
                let error = exception.map { CometChatError($0) } ?? CometChatMessageInformationStore.unknownError(nil)
                resumed.once { continuation.resume(returning: .failure(error)) }
            })
        }
    }
}

/// The repository over a ``MessageInformationDataSource`` — Android's
/// `MessageInformationRepositoryImpl` (`data/repository/MessageInformationRepositoryImpl.kt:15-47`).
public final class MessageInformationRepositoryImpl: MessageInformationRepository {

    private let dataSource: any MessageInformationDataSource

    public init(dataSource: any MessageInformationDataSource = MessageInformationDataSourceImpl()) {
        self.dataSource = dataSource
    }

    /// The data source's receipts, unchanged (`:25-27`).
    public func fetchReceipts(messageID: MessageID) async -> Result<[ChatReceipt], CometChatError> {
        await dataSource.getMessageReceipts(messageID: messageID)
    }

    /// ``MessageReceiptMapper/receipt(from:)`` (`:36-47`).
    public func createReceiptFromMessage(_ message: BaseMessage) -> ChatReceipt {
        MessageReceiptMapper.receipt(from: message)
    }
}
