import Foundation
import CometChatSDK

/// The message-information sheet's **own** SDK message delegate — Android's
/// `MessageReceiptEventListener` (`chatuikit-core/…/data/datasource/MessageReceiptEventListener.kt:24-40`
/// at fd4ae7b16), restated. v5 did the same (`"message-inforamtion-messages-listener"`,
/// `MessageInformationViewModel.swift:93-99`); both read the sender off the SDK's receipt, so the
/// shared `SDKEventProxy` is not involved (batch plan §6.1 C4).
///
/// It implements `onMessagesDelivered` and `onMessagesRead` **only** — `…ToAll` never reach the
/// store, as Android's listener does not override them (CEL `:27-35`).
///
/// No actor isolation: the SDK calls it on a queue of its own with a non-`Sendable`
/// `MessageReceipt`, so it maps the receipt **there**, sender included, and hands only the
/// `Sendable` value on (traps.md: an SDK callback into a `@MainActor` type traps in libdispatch).
final class MessageReceiptEventListener: NSObject, CometChatMessageDelegate, @unchecked Sendable {

    /// Written once, in `init`, before the listener is registered; read on SDK queues.
    private let onReceipt: @Sendable (ChatReceipt) -> Void

    init(onReceipt: @escaping @Sendable (ChatReceipt) -> Void) {
        self.onReceipt = onReceipt
    }

    @objc func onMessagesDelivered(receipt: MessageReceipt) {
        onReceipt(MessageReceiptMapper.map(receipt))
    }

    @objc func onMessagesRead(receipt: MessageReceipt) {
        onReceipt(MessageReceiptMapper.map(receipt))
    }
}

/// The SDK registration, injectable so no unit test registers with the real SDK — the shape of
/// `AIStreamSDK`. `@Sendable`, not `@MainActor`, because the store's `nonisolated deinit` calls
/// ``remove``.
struct MessageReceiptListenerRegistry: Sendable {
    /// `CometChat.addMessageListener(_:_:)`.
    var add: @Sendable (String, MessageReceiptEventListener) -> Void
    /// `CometChat.removeMessageListener(_:)`.
    var remove: @Sendable (String) -> Void

    static var live: Self {
        Self(add: { id, listener in CometChat.addMessageListener(id, listener) },
             remove: { id in CometChat.removeMessageListener(id) })
    }

    /// Registers nothing — the seeded store's.
    static var inert: Self { Self(add: { _, _ in }, remove: { _ in }) }
}

/// The store's registrations, in order — a `let` the `nonisolated deinit` can read, as
/// `MessageHeaderStore` keeps `isSeeded` a `let`.
final class MessageReceiptListenerLedger: @unchecked Sendable {
    private let lock = NSLock()
    private var entries: [(id: String, listener: MessageReceiptEventListener)] = []
    /// How many registrations this store has ever made — the next id's number.
    private var made = 0

    /// Appends a registration and returns its ordinal (0 for the first).
    func append(_ listener: MessageReceiptEventListener, id: (Int) -> String) -> String {
        lock.lock(); defer { lock.unlock() }
        let ordinal = made
        made += 1
        let key = id(ordinal)
        entries.append((key, listener))
        return key
    }

    /// Removes and returns the last registration's id.
    func popLast() -> String? {
        lock.lock(); defer { lock.unlock() }
        return entries.popLast()?.id
    }

    /// Removes and returns every id.
    func removeAll() -> [String] {
        lock.lock(); defer { lock.unlock() }
        let ids = entries.map(\.id)
        entries.removeAll()
        return ids
    }

    /// The ids still registered, oldest first.
    var ids: [String] {
        lock.lock(); defer { lock.unlock() }
        return entries.map(\.id)
    }
}
