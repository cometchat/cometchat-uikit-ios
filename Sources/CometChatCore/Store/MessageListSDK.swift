import Foundation
import CometChatSDK
import UIKit

// The SDK calls Android's list view model makes directly — not through its repository — behind
// one seam, so a store test runs with no session and no network: the AI calls (VM `:1633-1673`,
// `:1772-1813`, `:1895-1935`), the translation extension (`:1067-1122`), the sender fetch
// (`:3357-3385`), the last agent conversation (`:2014-2086`), the logged-in user, the sound, the
// clipboard (`:1013-1035`), the smart-replies delay and the listener registrations. The shipping
// values are `MessageListSDK.live`.

/// A scheduled action that can be called off.
@MainActor
final class MessageListTimerToken {
    private var onCancel: (() -> Void)?
    init(onCancel: @escaping () -> Void) { self.onCancel = onCancel }
    func cancel() {
        onCancel?()
        onCancel = nil
    }
}

struct MessageListSDK {
    /// `CometChat.getSmartReplies` — the map the SDK returns (VM `:1647-1662`).
    var smartReplies: @MainActor (_ receiverID: String, _ receiverType: CometChat.ReceiverType) async throws -> [String: String]
    /// `CometChat.getConversationStarter` (VM `:1789-1804`).
    var conversationStarter: @MainActor (_ receiverID: String, _ receiverType: CometChat.ReceiverType) async throws -> [String]
    /// `CometChat.getConversationSummary` (VM `:1912-1926`).
    var conversationSummary: @MainActor (_ receiverID: String, _ receiverType: CometChat.ReceiverType) async throws -> String
    /// `CometChat.callExtension("message-translation", POST, "/v2/translate", body)` — the response's
    /// `data` (VM `:1072-1093`).
    var translate: @MainActor (_ body: [String: Any]) async throws -> [String: Any]?
    /// `CometChat.getUser` (VM `:3363-3376`).
    var getUser: @MainActor (_ uid: String) async throws -> User
    /// The last agent conversation's candidates: a request on the agent's uid with replies and
    /// deleted messages hidden, the list's types and categories, 30 a page, `fetchPrevious`
    /// (VM `:2024-2042`).
    var fetchAgentConversations: @MainActor (_ uid: String, _ types: [String], _ categories: [String]) async throws -> [BaseMessage]
    /// `CometChat.getLoggedInUser()`.
    var loggedInUser: @MainActor () -> User?
    /// The incoming sound — Android's `soundManager.play(INCOMING_MESSAGE_FROM_OTHER, custom)`.
    var playSound: @MainActor (_ custom: URL?) -> Void
    /// The clipboard — Android's `ClipboardManager.setPrimaryClip`.
    var copyToClipboard: @MainActor (_ text: String) -> Void
    /// Runs `action` after `milliseconds` unless the token is cancelled — the smart-replies delay.
    var schedule: @MainActor (_ milliseconds: Int, _ action: @escaping @MainActor () -> Void) -> MessageListTimerToken
    /// The clock, seconds since 1970 — `System.currentTimeMillis() / 1000`.
    var now: @MainActor () -> Date
    /// Registers the proxy under one id per listener type (`ConversationsStore.start()` — a shared
    /// id silently replaces). `nil` removes them.
    var registerListeners: @MainActor (_ tag: String, _ proxy: SDKEventProxy?) -> Void

    static var live: MessageListSDK { MessageListSDK(
        smartReplies: { id, type in try await liveSmartReplies(id, SDKBox(type)).value },
        conversationStarter: { id, type in try await liveConversationStarter(id, SDKBox(type)).value },
        conversationSummary: { id, type in try await liveConversationSummary(id, SDKBox(type)).value },
        translate: { body in try await liveTranslate(SDKBox(body)).value },
        getUser: { uid in try await liveGetUser(uid).value },
        fetchAgentConversations: { uid, types, categories in
            let request = MessagesRequest.MessageRequestBuilder()
                .set(uid: uid)
                .hideReplies(hide: true)
                .hideDeletedMessages(hide: true)
                .set(types: types)
                .set(categories: categories)
                .set(limit: 30)
                .build()
            return try await MessageListRepositoryImpl.fetchPrevious(SDKBox(request)).value
        },
        loggedInUser: { CometChat.getLoggedInUser() },
        playSound: { CometChatSoundManager.shared.playIncomingMessage(custom: $0) },
        copyToClipboard: { UIPasteboard.general.string = $0 },
        schedule: { milliseconds, action in
            let task = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(milliseconds))
                guard !Task.isCancelled else { return }
                action()
            }
            return MessageListTimerToken { task.cancel() }
        },
        now: { Date() },
        registerListeners: { tag, proxy in
            if let proxy {
                // ONE ID PER LISTENER TYPE (see ConversationsStore.start).
                CometChat.addMessageListener("\(tag).message", proxy)
                CometChat.addGroupListener("\(tag).group", proxy)
                CometChat.addCallListener("\(tag).call", proxy)
                CometChat.addConnectionListener("\(tag).connection", proxy)
                CometChatLog.emit(.info, .listeners, "registered 4 SDK listeners", [.listenerID(tag), .count(4)])
            } else {
                CometChat.removeMessageListener("\(tag).message")
                CometChat.removeGroupListener("\(tag).group")
                CometChat.removeCallListener("\(tag).call")
                CometChat.removeConnectionListener("\(tag).connection")
                CometChatLog.emit(.debug, .listeners, "removed 4 SDK listeners", [.listenerID(tag)])
            }
        }) }

    /// A seeded store's seams: no SDK call, ever.
    static var inert: MessageListSDK { MessageListSDK(
        smartReplies: { _, _ in [:] }, conversationStarter: { _, _ in [] }, conversationSummary: { _, _ in "" },
        translate: { _ in nil }, getUser: { _ in throw CometChatError.unknown },
        fetchAgentConversations: { _, _, _ in [] }, loggedInUser: { nil }, playSound: { _ in },
        copyToClipboard: { _ in }, schedule: { _, _ in MessageListTimerToken {} }, now: { Date() },
        registerListeners: { _, _ in }) }
}

// MARK: - Bridges

/// `nonisolated`: the SDK calls back on its own queue, and a main-actor continuation there traps
/// (traps.md).
extension MessageListSDK {

    nonisolated static func liveSmartReplies(_ id: String, _ type: SDKBox<CometChat.ReceiverType>)
        async throws -> SDKBox<[String: String]> {
        try await withCheckedThrowingContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.getSmartReplies(receiverId: id, receiverType: type.value, configuration: nil, onSuccess: { map in
                resumed.once { continuation.resume(returning: SDKBox(map)) }
            }, onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            })
        }
    }

    nonisolated static func liveConversationStarter(_ id: String, _ type: SDKBox<CometChat.ReceiverType>)
        async throws -> SDKBox<[String]> {
        try await withCheckedThrowingContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.getConversationStarter(receiverId: id, receiverType: type.value, configuration: nil, onSuccess: { list in
                resumed.once { continuation.resume(returning: SDKBox(list)) }
            }, onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            })
        }
    }

    nonisolated static func liveConversationSummary(_ id: String, _ type: SDKBox<CometChat.ReceiverType>)
        async throws -> SDKBox<String> {
        try await withCheckedThrowingContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.getConversationSummary(receiverId: id, receiverType: type.value, configuration: nil, onSuccess: { summary in
                resumed.once { continuation.resume(returning: SDKBox(summary)) }
            }, onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            })
        }
    }

    nonisolated static func liveTranslate(_ body: SDKBox<[String: Any]>) async throws -> SDKBox<[String: Any]?> {
        try await withCheckedThrowingContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.callExtension(slug: "message-translation", type: .post, endPoint: "v2/translate",
                                    body: body.value, onSuccess: { data in
                resumed.once { continuation.resume(returning: SDKBox(data)) }
            }, onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            })
        }
    }

    nonisolated static func liveGetUser(_ uid: String) async throws -> SDKBox<User> {
        try await withCheckedThrowingContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.getUser(UID: uid, onSuccess: { user in
                resumed.once {
                    if let user { continuation.resume(returning: SDKBox(user)) }
                    else { continuation.resume(throwing: CometChatError.unknown) }
                }
            }, onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            })
        }
    }
}
