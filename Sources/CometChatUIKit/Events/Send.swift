import CometChatCore
import CometChatSDK

// v5's `CometChatUIKit.sendTextMessage(message:)` and its two siblings.
//
// `CometChatUIKit` is this module's name, so these are module-level functions: a
// v5 call site, `CometChatUIKit.sendTextMessage(message: m)`, resolves to them
// unchanged. They run Android's send sequence (``CometChatSession/sendTextMessage(_:)``):
// the message is announced on the event bus as it is sent, as it succeeds and if
// it fails, so every Kit component showing that chat updates.
//
// v5's had no callback. These take an optional `completion`, defaulted, so v5 call
// sites compile and the result is still reachable.

/// Sends a text message through the Kit. See ``CometChatSession/sendTextMessage(_:)``.
@MainActor
public func sendTextMessage(message: TextMessage,
                            completion: (@MainActor (Result<TextMessage, CometChatError>) -> Void)? = nil) {
    send(completion) { try await CometChatSession.sendTextMessage(message) }
}

/// Sends a media message through the Kit. See ``CometChatSession/sendMediaMessage(_:)``.
@MainActor
public func sendMediaMessage(message: MediaMessage,
                             completion: (@MainActor (Result<MediaMessage, CometChatError>) -> Void)? = nil) {
    send(completion) { try await CometChatSession.sendMediaMessage(message) }
}

/// Sends a custom message through the Kit. See ``CometChatSession/sendCustomMessage(_:)``.
@MainActor
public func sendCustomMessage(message: CustomMessage,
                              completion: (@MainActor (Result<CustomMessage, CometChatError>) -> Void)? = nil) {
    send(completion) { try await CometChatSession.sendCustomMessage(message) }
}

@MainActor
private func send<M>(_ completion: (@MainActor (Result<M, CometChatError>) -> Void)?,
                     _ operation: @escaping @MainActor () async throws -> M) {
    Task { @MainActor in
        do {
            let sent = try await operation()
            completion?(.success(sent))
        } catch {
            completion?(.failure(error as? CometChatError ?? .unknown))
        }
    }
}
