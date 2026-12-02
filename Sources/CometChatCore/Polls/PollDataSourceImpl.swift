import Foundation
import CometChatSDK

/// The SDK ``PollDataSource`` — Android's internal `PollDataSourceImpl`
/// (`…/data/datasource/PollDataSourceImpl.kt:15-78`): the raw extension call,
/// no business logic.
///
/// `callExtension("polls", POST, "v2/create")` with `question`, `options`,
/// `receiver`, `receiverType`, and `quotedMessageId` only when it is > -1
/// (`PollDataSourceImpl.kt:41-49`). The iOS SDK prefixes the endpoint's `/`
/// itself (`ExtensionAPI.swift:63`), so the path is `v2/create`, where Android
/// passes `/v2/create`. The response is ignored, as on Android.
///
/// **Errors.** An SDK exception is passed on with its own code. Android turns
/// anything that *throws* while building or making the call into
/// `ERR_POLL_CREATION` (`PollDataSourceImpl.kt:66-76`); nothing on that path can
/// throw in Swift, but the iOS SDK can call `onError` with a `nil` exception
/// (`ExtensionAPI.swift:67-78`), which Android's callback never does — that is
/// mapped to the same `ERR_POLL_CREATION` with Android's fallback message.
///
/// `nonisolated` by construction (a `Sendable` struct, no actor): the SDK calls
/// back on its own queue, and a continuation inside a main-actor type would trap
/// in libdispatch (traps.md).
struct PollDataSourceImpl: PollDataSource {

    static let extensionPolls = "polls"
    static let extensionCreatePath = "v2/create"
    static let errorCode = "ERR_POLL_CREATION"
    static let fallbackMessage = "Failed to create poll"

    /// `CometChat.callExtension`'s shape. Stubbed in tests, so no test reaches
    /// the network.
    typealias CallExtension = @Sendable (
        _ slug: String,
        _ type: HTTPMethod,
        _ endPoint: String,
        _ body: [String: Any],
        _ onSuccess: @escaping ([String: Any]?) -> Void,
        _ onError: @escaping (CometChatException?) -> Void
    ) -> Void

    private let callExtension: CallExtension

    init(callExtension: @escaping CallExtension = { slug, type, endPoint, body, onSuccess, onError in
        CometChat.callExtension(slug: slug, type: type, endPoint: endPoint, body: body,
                                onSuccess: onSuccess, onError: onError)
    }) {
        self.callExtension = callExtension
    }

    /// The request body — `PollDataSourceImpl.kt:41-49`.
    static func body(question: String,
                     options: [String],
                     receiverId: String,
                     receiverType: String,
                     quotedMessageId: Int?) -> [String: Any] {
        var body: [String: Any] = [
            "question": question,
            "options": options,
            "receiver": receiverId,
            "receiverType": receiverType,
        ]
        if let quotedMessageId, quotedMessageId > -1 {
            body["quotedMessageId"] = quotedMessageId
        }
        return body
    }

    func createPoll(question: String,
                    options: [String],
                    receiverId: String,
                    receiverType: String,
                    quotedMessageId: Int?) async throws {
        let body = Self.body(question: question, options: options, receiverId: receiverId,
                             receiverType: receiverType, quotedMessageId: quotedMessageId)
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            let resumed = ResumeOnce()
            callExtension(Self.extensionPolls, .post, Self.extensionCreatePath, body, { _ in
                resumed.once { continuation.resume() }
            }, { exception in
                let error = exception.map { CometChatError($0) }
                    ?? CometChatError(code: Self.errorCode, message: Self.fallbackMessage)
                resumed.once { continuation.resume(throwing: error) }
            })
        }
    }
}
