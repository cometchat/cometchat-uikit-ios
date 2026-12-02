import Foundation
import CometChatSDK

/// Sending through the Kit — Android's `CometChatUIKit.sendTextMessage`,
/// `sendMediaMessage` and `sendCustomMessage` (`CometChatUIKit.kt:564–723`).
///
/// Use these instead of the SDK's send calls whenever the Kit is on screen. The
/// SDK does not echo a user's own sends back, so these announce each one on
/// ``CometChatEvents`` — `.inProgress` before the call, then `.success` with the
/// server's message or `.error` with yours — and every Kit component showing that
/// chat updates: the message list adds the row, Conversations moves the chat up.
extension CometChatSession {

    /// Send a text message. Stamps the sender, the `muid` and `sentAt` when they
    /// are missing, then emits and sends as described on the extension.
    ///
    /// - Returns: the server's copy of the message.
    /// - Throws: ``CometChatError`` after emitting `.error`. The failed message's
    ///   metadata is replaced with the error, under `error`, `errorCode` and
    ///   `errorDetails`.
    @MainActor
    @discardableResult
    public static func sendTextMessage(_ message: TextMessage) async throws -> TextMessage {
        try await MessageSendEngine.shared.sendText(message)
    }

    /// Send a media message, as ``sendTextMessage(_:)`` does.
    @MainActor
    @discardableResult
    public static func sendMediaMessage(_ message: MediaMessage) async throws -> MediaMessage {
        try await MessageSendEngine.shared.sendMedia(message)
    }

    /// Send a custom message, as ``sendTextMessage(_:)`` does. Also turns on its
    /// push notification (`sendNotification`), as Android's does.
    @MainActor
    @discardableResult
    public static func sendCustomMessage(_ message: CustomMessage) async throws -> CustomMessage {
        try await MessageSendEngine.shared.sendCustom(message)
    }
}

/// An SDK send failure as the SDK reported it — possibly with no exception at all,
/// which Android's metadata treats differently from an empty one.
struct SDKSendFailure: Error, Sendable {
    let code: String?
    let message: String?

    init(code: String?, message: String?) {
        self.code = code
        self.message = message
    }

    init(_ exception: CometChatException?) {
        self.init(code: exception?.errorCode, message: exception?.errorDescription)
    }
}

/// The SDK's three send calls. Stubbed in tests.
struct MessageTransport: Sendable {
    var text: @Sendable (SDKBox<TextMessage>) async throws -> SDKBox<TextMessage>
    var media: @Sendable (SDKBox<MediaMessage>) async throws -> SDKBox<MediaMessage>
    var custom: @Sendable (SDKBox<CustomMessage>) async throws -> SDKBox<CustomMessage>

    static let live = MessageTransport(
        text: { boxed in
            try await bridge { success, failure in
                CometChat.sendTextMessage(message: boxed.value, onSuccess: success, onError: failure)
            }
        },
        media: { boxed in
            try await bridge { success, failure in
                CometChat.sendMediaMessage(message: boxed.value, onSuccess: success, onError: failure)
            }
        },
        custom: { boxed in
            try await bridge { success, failure in
                CometChat.sendCustomMessage(message: boxed.value, onSuccess: success, onError: failure)
            }
        })

    /// `nonisolated`, as every SDK bridge in this module is: the SDK calls back on
    /// a background queue, and a main-actor continuation there traps.
    nonisolated private static func bridge<M>(
        _ start: (_ success: @escaping (M) -> Void, _ failure: @escaping (CometChatException?) -> Void) -> Void
    ) async throws -> SDKBox<M> {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<SDKBox<M>, Error>) in
            let resumed = ResumeOnce()
            start({ message in resumed.once { continuation.resume(returning: SDKBox(message)) } },
                  { error in resumed.once { continuation.resume(throwing: SDKSendFailure(error)) } })
        }
    }
}

/// The send sequence, as an instance so a test can give it an isolated bus, a
/// stubbed transport, a clock and a user.
@MainActor
final class MessageSendEngine {

    static let shared = MessageSendEngine()

    let transport: MessageTransport
    private let events: CometChatEvents
    private let threadSubscription: ThreadSubscriptionEngine
    private let now: () -> Int64
    private let loggedInUser: () -> User?

    init(events: CometChatEvents = .shared,
         transport: MessageTransport = .live,
         threadSubscription: ThreadSubscriptionEngine = CometChatThreadSubscription.engine,
         now: @escaping () -> Int64 = { Int64(Date().timeIntervalSince1970 * 1000) },
         loggedInUser: @escaping () -> User? = { CometChat.getLoggedInUser() }) {
        self.events = events
        self.transport = transport
        self.threadSubscription = threadSubscription
        self.now = now
        self.loggedInUser = loggedInUser
    }

    func sendText(_ message: TextMessage) async throws -> TextMessage {
        try await send(message, via: transport.text)
    }

    func sendMedia(_ message: MediaMessage) async throws -> MediaMessage {
        try await send(message, via: transport.media)
    }

    /// Android's custom send also turns on the push notification.
    func sendCustom(_ message: CustomMessage) async throws -> CustomMessage {
        try await send(message, via: transport.custom)
    }

    /// The synchronous half of the sequence: stamp the message and announce
    /// `MessageSent(IN_PROGRESS)`. Android's `CometChatUIKit.send…` does this before it
    /// reaches the SDK, on the caller's turn (`CometChatUIKit.kt:564–723`).
    func announce(_ message: BaseMessage) {
        // Android's custom send also turns on the push notification.
        if let custom = message as? CustomMessage { custom.sendNotification = true }
        if message.sender == nil { message.sender = loggedInUser() }
        let time = now()
        if message.muid.isEmpty { message.muid = String(time) }
        if message.sentAt == 0 { message.sentAt = Int(time / 1000) }

        events.emitMessageEvent(.messageSent(message: message, status: .inProgress))
    }

    /// The asynchronous half, for a message ``announce(_:)`` has already announced.
    func deliverText(_ message: TextMessage) async throws -> TextMessage {
        try await deliver(message, via: transport.text)
    }

    func deliverMedia(_ message: MediaMessage) async throws -> MediaMessage {
        try await deliver(message, via: transport.media)
    }

    func deliverCustom(_ message: CustomMessage) async throws -> CustomMessage {
        try await deliver(message, via: transport.custom)
    }

    /// Android's sequence, for any message type.
    private func send<M: BaseMessage>(_ message: M,
                              via call: @Sendable (SDKBox<M>) async throws -> SDKBox<M>) async throws -> M {
        announce(message)
        return try await deliver(message, via: call)
    }

    private func deliver<M: BaseMessage>(_ message: M,
                                 via call: @Sendable (SDKBox<M>) async throws -> SDKBox<M>) async throws -> M {
        do {
            let sent = try await call(SDKBox(message)).value
            // The server subscribes the sender on every send but flags only fetched
            // copies, so the result arrives without the flag. Stamp it: a reply
            // also publishes its thread (case 4), a root is stamped for its own
            // future thread (case 2).
            threadSubscription.applyOwnMessageSent(sent)
            events.emitMessageEvent(.messageSent(message: sent, status: .success))
            return sent
        } catch {
            let failure = error as? SDKSendFailure ?? SDKSendFailure(code: nil, message: nil)
            message.metaData = [
                "error": failure.message ?? "Unknown error",
                "errorCode": failure.code ?? "UNKNOWN",
                "errorDetails": "",
            ]
            events.emitMessageEvent(.messageSent(message: message, status: .error))
            throw CometChatError(code: failure.code ?? CometChatError.unknown.code,
                                 message: failure.message ?? CometChatError.unknown.message)
        }
    }
}
