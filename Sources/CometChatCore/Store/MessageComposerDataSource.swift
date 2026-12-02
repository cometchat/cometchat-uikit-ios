import Foundation
import CometChatSDK

/// The composer's four message calls — Android's `MessageComposerDataSource`
/// (`chatuikit-core/…/data/datasource/MessageComposerDataSource.kt`): send a text, media or
/// custom message, and edit a message.
///
/// Public so an integrator can inject their own (remote, local, mock) through
/// ``MessageComposerStore/init(dataSource:policy:events:)`` — Android's factory takes a
/// custom repository for the same purpose (plan D4). The Kit's implementation is
/// ``MessageComposerDataSourceImpl``.
///
/// A failure is thrown. The store reads a ``CometChatError``'s code; anything else it
/// wraps as Android's view model does (`SEND_ERROR`, `EDIT_ERROR`).
@MainActor
public protocol MessageComposerDataSource: AnyObject {
    /// Send a text message; returns the server's copy.
    func sendTextMessage(_ message: TextMessage) async throws -> TextMessage
    /// Send a media message; returns the server's copy.
    func sendMediaMessage(_ message: MediaMessage) async throws -> MediaMessage
    /// Send a custom message; returns the server's copy.
    func sendCustomMessage(_ message: CustomMessage) async throws -> CustomMessage
    /// Edit a message — `message` carries the original id and the new content; returns the
    /// server's copy.
    func editMessage(_ message: BaseMessage) async throws -> BaseMessage
    /// The part of a send that runs on the caller's turn, before anything is awaited.
    ///
    /// Android's view model launches each send on `Dispatchers.Main.immediate`, so its data
    /// source runs synchronously up to its first suspension: `CometChatUIKit.send…` has
    /// announced `MessageSent(IN_PROGRESS)` before the caller continues. A Swift task cannot
    /// start inline before iOS 26, so the store calls this synchronously with the message it
    /// is about to send, then the matching send function from a task. Default: nothing.
    func beginSend(_ message: BaseMessage)
}

public extension MessageComposerDataSource {
    /// Nothing: a data source without a synchronous half does all its work in the send
    /// functions.
    func beginSend(_ message: BaseMessage) {}
}

/// The Kit's ``MessageComposerDataSource`` — Android's `MessageComposerDataSourceImpl`:
/// no business logic, just the calls.
///
/// Sends go through **the event system's send sequence** — the one behind
/// ``CometChatSession/sendTextMessage(_:)``, ``CometChatSession/sendMediaMessage(_:)`` and
/// ``CometChatSession/sendCustomMessage(_:)``, which stamps the sender, `muid` and `sentAt`,
/// announces `MessageSent` and applies thread subscription — as Android's go through
/// `CometChatUIKit.send…`. ``beginSend(_:)`` runs its synchronous half: the stamps and
/// `MessageSent(IN_PROGRESS)`. The edit goes to the SDK's `editMessage` **directly**, as
/// Android's does (`MessageComposerDataSourceImpl.kt:129`), so an edit announces nothing
/// here: the store emits `MessageEdited`.
public final class MessageComposerDataSourceImpl: MessageComposerDataSource {

    /// The send sequence, when a test gives it an isolated bus; `nil` is the shared one
    /// behind `CometChatSession`.
    private let engine: MessageSendEngine?
    private let edit: @Sendable (SDKBox<BaseMessage>) async throws -> SDKBox<BaseMessage>

    /// The Kit's data source, on the shared event bus.
    public init() {
        self.engine = nil
        self.edit = MessageComposerDataSourceImpl.liveEdit
    }

    /// For tests: a send engine on an isolated bus, and a stubbed edit call.
    init(engine: MessageSendEngine?,
         edit: @escaping @Sendable (SDKBox<BaseMessage>) async throws -> SDKBox<BaseMessage> = liveEdit) {
        self.engine = engine
        self.edit = edit
    }

    /// Messages ``beginSend(_:)`` has stamped and announced, until their send function runs.
    private var begun: [ObjectIdentifier: BaseMessage] = [:]
    private var sendEngine: MessageSendEngine { engine ?? .shared }

    /// Stamps the message and announces `MessageSent(IN_PROGRESS)` — the send sequence's
    /// synchronous half — so the matching send function only makes the call.
    public func beginSend(_ message: BaseMessage) {
        sendEngine.announce(message)
        begun[ObjectIdentifier(message)] = message
    }

    /// Whether ``beginSend(_:)`` announced `message`; forgets it.
    private func takeBegun(_ message: BaseMessage) -> Bool {
        begun.removeValue(forKey: ObjectIdentifier(message)) != nil
    }

    /// Sends through the sequence behind `CometChatSession.sendTextMessage` — after
    /// ``beginSend(_:)``, only its SDK call and result.
    public func sendTextMessage(_ message: TextMessage) async throws -> TextMessage {
        if takeBegun(message) { return try await sendEngine.deliverText(message) }
        return try await sendEngine.sendText(message)
    }

    /// Sends through the sequence behind `CometChatSession.sendMediaMessage` — after
    /// ``beginSend(_:)``, only its SDK call and result.
    public func sendMediaMessage(_ message: MediaMessage) async throws -> MediaMessage {
        if takeBegun(message) { return try await sendEngine.deliverMedia(message) }
        return try await sendEngine.sendMedia(message)
    }

    /// Sends through the sequence behind `CometChatSession.sendCustomMessage` — after
    /// ``beginSend(_:)``, only its SDK call and result.
    public func sendCustomMessage(_ message: CustomMessage) async throws -> CustomMessage {
        if takeBegun(message) { return try await sendEngine.deliverCustom(message) }
        return try await sendEngine.sendCustom(message)
    }

    /// Edits through the SDK's `CometChat.editMessage`; announces nothing.
    public func editMessage(_ message: BaseMessage) async throws -> BaseMessage {
        try await edit(SDKBox(message)).value
    }

    /// `CometChat.editMessage`, bridged. `nonisolated`: the SDK calls back on its own
    /// queue, and a main-actor continuation there traps (traps.md).
    nonisolated static let liveEdit: @Sendable (SDKBox<BaseMessage>) async throws -> SDKBox<BaseMessage> = { boxed in
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<SDKBox<BaseMessage>, Error>) in
            let resumed = ResumeOnce()
            CometChat.editMessage(boxed.value, onSuccess: { edited in
                resumed.once { continuation.resume(returning: SDKBox(edited)) }
            }, onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            })
        }
    }
}
