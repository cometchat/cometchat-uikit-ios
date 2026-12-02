import Foundation
import CometChatSDK

/// The message list's data — Android's `MessageListRepository`
/// (`chatuikit-core/…/domain/repository/MessageListRepository.kt`) and its implementation over the
/// data source (`MessageListRepositoryImpl.kt`, `MessageListDataSourceImpl.kt`), at ff3d94b42.
///
/// Public so an integrator can inject their own (remote, local, mock) through
/// ``MessageListStore/init(repository:toolkit:events:)`` — Android's factory takes a custom
/// repository for the same purpose. The Kit's is ``MessageListRepositoryImpl``. A failure is thrown.
@MainActor
public protocol MessageListRepository: AnyObject {
    /// Configure for a one-to-one chat — `configureForUser`. `parentMessageID` > -1 scopes the
    /// fetch to that thread; `builder`, when given, replaces the default request.
    func configureForUser(_ user: User, types: [String], categories: [String], parentMessageID: Int,
                          builder: (() -> MessagesRequest.MessageRequestBuilder)?)
    /// Configure for a group chat — `configureForGroup`.
    func configureForGroup(_ group: Group, types: [String], categories: [String], parentMessageID: Int,
                           builder: (() -> MessagesRequest.MessageRequestBuilder)?)
    /// The types the configured request filters on, read back off it — `getEffectiveMessagesTypes`
    /// (ENG-38259). Empty for no restriction.
    var effectiveTypes: [String] { get }
    /// The categories the configured request filters on — `getEffectiveMessagesCategories`.
    var effectiveCategories: [String] { get }
    /// The next older page from the configured request, which advances its own cursor —
    /// `fetchPreviousMessages`.
    func fetchPreviousMessages() async throws -> [BaseMessage]
    /// Messages newer than `messageID`, from a fresh request — `fetchNextMessages`.
    func fetchNextMessages(from messageID: Int) async throws -> [BaseMessage]
    /// The conversation — `getConversation`.
    func getConversation(id: String, type: CometChat.ConversationType) async throws -> Conversation
    /// One message — `getMessage` (`CometChat.getMessageDetails`).
    func getMessage(_ id: Int) async throws -> BaseMessage
    /// The pages either side of a message — `fetchSurroundingMessages`.
    func fetchSurroundingMessages(_ id: Int) async throws -> SurroundingMessages
    /// Action messages newer than `messageID` — `fetchActionMessages`.
    func fetchActionMessages(from messageID: Int) async throws -> [BaseMessage]
    /// Rebuild the request from `messageID` for continued older paging — `rebuildRequestFromMessageId`.
    func rebuildRequest(fromMessageID messageID: Int)
    /// Rebuild the request from the latest message — `resetRequest`.
    func resetRequest()
    /// `deleteMessage`: the deleted message, or `message` itself when the SDK returns none.
    func deleteMessage(_ message: BaseMessage) async throws -> BaseMessage
    /// `flagMessage`.
    func flagMessage(_ id: Int, reason: String, remark: String) async throws
    /// `addReaction`: the updated message.
    func addReaction(_ id: Int, emoji: String) async throws -> BaseMessage
    /// `removeReaction`: the updated message.
    func removeReaction(_ id: Int, emoji: String) async throws -> BaseMessage
    /// `markAsDelivered` — fire and forget, as the SDK's.
    func markAsDelivered(_ message: BaseMessage)
    /// `markAsRead`.
    func markAsRead(_ message: BaseMessage) async throws
    /// `markAsUnread`: the conversation the SDK returns.
    func markAsUnread(_ message: BaseMessage) async throws -> Conversation
}

/// A jump's result — Android's `SurroundingMessagesResult`.
public struct SurroundingMessages {
    public let older: [BaseMessage]
    public let target: BaseMessage
    public let newer: [BaseMessage]
    /// `older` was not empty.
    public let hasMorePrevious: Bool
    /// `newer` was not empty.
    public let hasMoreNext: Bool

    public init(older: [BaseMessage], target: BaseMessage, newer: [BaseMessage],
                hasMorePrevious: Bool, hasMoreNext: Bool) {
        self.older = older
        self.target = target
        self.newer = newer
        self.hasMorePrevious = hasMorePrevious
        self.hasMoreNext = hasMoreNext
    }
}

/// The Kit's ``MessageListRepository`` — Android's `MessageListRepositoryImpl` over
/// `MessageListDataSourceImpl`: the request and its cursors, and the SDK calls.
///
/// **A builder factory, not a stored builder.** Android keeps one `MessagesRequestBuilder` and
/// calls `setMessageId(…).build()` on it for every request; each call sets the id it needs, so a
/// fresh builder per request gives the same requests without carrying one call's id into the next
/// (the builder mutates on use — `ConversationsStore.swift:99-106`).
///
/// **No thread-subscription flag.** Android sets `withThreadSubscribed(true)` when the switch is on
/// (`MessageListRepositoryImpl.kt:62-69`); CometChatSDK 4.1.9 always sends
/// `withThreadSubscribed=1` on message fetches (`ApiConnection.swift:870-873`, plan D9), so there
/// is nothing to set.
public final class MessageListRepositoryImpl: MessageListRepository {

    private var makeBuilder: (() -> MessagesRequest.MessageRequestBuilder)?
    private var request: MessagesRequest?
    private var userID: String?
    private var groupID: String?

    public init() {}

    // MARK: - Configuration (`:47-100`)

    public func configureForUser(_ user: User, types: [String], categories: [String], parentMessageID: Int,
                                 builder: (() -> MessagesRequest.MessageRequestBuilder)?) {
        userID = user.uid
        groupID = nil
        makeBuilder = builder ?? Self.defaultBuilder(types: types, categories: categories, parentMessageID: parentMessageID)
        request = makeBuilder?().set(uid: user.uid ?? "").build()
    }

    public func configureForGroup(_ group: Group, types: [String], categories: [String], parentMessageID: Int,
                                  builder: (() -> MessagesRequest.MessageRequestBuilder)?) {
        groupID = group.guid
        userID = nil
        makeBuilder = builder ?? Self.defaultBuilder(types: types, categories: categories, parentMessageID: parentMessageID)
        request = makeBuilder?().set(guid: group.guid).build()
    }

    /// Android's default: the types and categories, 30 a page, replies hidden, the thread when
    /// `parentMessageID > -1` (`:52-59`).
    static func defaultBuilder(types: [String], categories: [String],
                               parentMessageID: Int) -> () -> MessagesRequest.MessageRequestBuilder {
        {
            let builder = MessagesRequest.MessageRequestBuilder()
                .set(types: types)
                .set(categories: categories)
                .set(limit: 30)
                .hideReplies(hide: true)
            if parentMessageID > -1 { _ = builder.setParentMessageId(parentMessageId: parentMessageID) }
            return builder
        }
    }

    public var effectiveTypes: [String] { request?.types ?? [] }
    public var effectiveCategories: [String] { request?.categories ?? [] }

    // MARK: - Fetching (`:109-138`, `:228-311`)

    public func fetchPreviousMessages() async throws -> [BaseMessage] {
        guard let request else { throw CometChatError(code: "ERROR", message: "MessagesRequest not configured") }
        return try await Self.fetchPrevious(SDKBox(request)).value
    }

    public func fetchNextMessages(from messageID: Int) async throws -> [BaseMessage] {
        guard let next = targetedRequest(messageID: messageID) else {
            throw CometChatError(code: "ERROR", message: "MessagesRequestBuilder not configured")
        }
        return try await Self.fetchNext(SDKBox(next)).value
    }

    public func fetchSurroundingMessages(_ id: Int) async throws -> SurroundingMessages {
        guard targetedRequest(messageID: id) != nil else {
            throw CometChatError(code: "ERROR", message: "MessagesRequestBuilder not configured")
        }
        // The target, the page before it and the page after it are three independent requests: asked
        // together, the loading state waits for the slowest, not their sum (ENG-41365).
        let previousRequest = SDKBox(targetedRequest(messageID: id)!)
        let nextRequest = SDKBox(targetedRequest(messageID: id)!)
        return try await SurroundingFetch.combine(
            target: { try await Self.getMessageDetails(id) },
            older: { try await Self.fetchPrevious(previousRequest) },
            newer: { try await Self.fetchNext(nextRequest) })
    }

    public func fetchActionMessages(from messageID: Int) async throws -> [BaseMessage] {
        let builder = MessagesRequest.MessageRequestBuilder()
            .set(categories: ["action"])
            .set(messageID: messageID)
            .set(limit: 30)
        let request: MessagesRequest
        if let userID {
            request = builder.set(uid: userID).build()
        } else if let groupID {
            request = builder.set(guid: groupID).build()
        } else {
            throw CometChatError(code: "ERROR", message: "Repository not configured for user or group")
        }
        return try await Self.fetchNext(SDKBox(request)).value
    }

    public func rebuildRequest(fromMessageID messageID: Int) {
        request = targetedRequest(messageID: messageID)
    }

    public func resetRequest() {
        request = targetedRequest(messageID: -1)
    }

    /// The builder's request for `messageID`, on the configured user or group.
    private func targetedRequest(messageID: Int) -> MessagesRequest? {
        guard let builder = makeBuilder?() else { return nil }
        _ = builder.set(messageID: messageID)
        if let userID { return builder.set(uid: userID).build() }
        if let groupID { return builder.set(guid: groupID).build() }
        return nil
    }

    // MARK: - Calls (`MessageListDataSourceImpl.kt`)

    public func getConversation(id: String, type: CometChat.ConversationType) async throws -> Conversation {
        try await Self.getConversation(id, SDKBox(type)).value
    }

    public func getMessage(_ id: Int) async throws -> BaseMessage {
        try await Self.getMessageDetails(id).value
    }

    public func deleteMessage(_ message: BaseMessage) async throws -> BaseMessage {
        try await Self.delete(message.id).value ?? message
    }

    public func flagMessage(_ id: Int, reason: String, remark: String) async throws {
        try await Self.flag(id, reason: reason, remark: remark)
    }

    public func addReaction(_ id: Int, emoji: String) async throws -> BaseMessage {
        try await Self.react(id, emoji: emoji, add: true).value
    }

    public func removeReaction(_ id: Int, emoji: String) async throws -> BaseMessage {
        try await Self.react(id, emoji: emoji, add: false).value
    }

    public func markAsDelivered(_ message: BaseMessage) {
        CometChat.markAsDelivered(baseMessage: message)
    }

    public func markAsRead(_ message: BaseMessage) async throws {
        try await Self.markRead(SDKBox(message))
    }

    public func markAsUnread(_ message: BaseMessage) async throws -> Conversation {
        try await Self.markUnread(SDKBox(message)).value
    }
}

// MARK: - SDK bridges

/// `nonisolated` for the reason `ConversationsStore`'s bridges are: the SDK calls back on its own
/// queue, and a main-actor continuation there traps (traps.md).
extension MessageListRepositoryImpl {

    nonisolated static func fetchPrevious(_ request: SDKBox<MessagesRequest>) async throws -> SDKBox<[BaseMessage]> {
        try await withCheckedThrowingContinuation { continuation in
            let resumed = ResumeOnce()
            request.value.fetchPrevious(onSuccess: { messages in
                resumed.once { continuation.resume(returning: SDKBox(messages ?? [])) }
            }, onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            })
        }
    }

    nonisolated static func fetchNext(_ request: SDKBox<MessagesRequest>) async throws -> SDKBox<[BaseMessage]> {
        try await withCheckedThrowingContinuation { continuation in
            let resumed = ResumeOnce()
            request.value.fetchNext(onSuccess: { messages in
                resumed.once { continuation.resume(returning: SDKBox(messages ?? [])) }
            }, onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            })
        }
    }

    nonisolated static func getConversation(_ id: String, _ type: SDKBox<CometChat.ConversationType>)
        async throws -> SDKBox<Conversation> {
        try await withCheckedThrowingContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.getConversation(conversationWith: id, conversationType: type.value, onSuccess: { conversation in
                resumed.once {
                    if let conversation {
                        continuation.resume(returning: SDKBox(conversation))
                    } else {
                        continuation.resume(throwing: CometChatError.unknown)
                    }
                }
            }, onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            })
        }
    }

    nonisolated static func getMessageDetails(_ id: Int) async throws -> SDKBox<BaseMessage> {
        try await withCheckedThrowingContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.getMessageDetails(id, onSuccess: { message in
                resumed.once { continuation.resume(returning: SDKBox(message)) }
            }, onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            })
        }
    }

    nonisolated static func delete(_ id: Int) async throws -> SDKBox<BaseMessage?> {
        try await withCheckedThrowingContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.deleteMessage(id, onSuccess: { message in
                resumed.once { continuation.resume(returning: SDKBox(message)) }
            }, onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            })
        }
    }

    nonisolated static func flag(_ id: Int, reason: String, remark: String) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let resumed = ResumeOnce()
            CometChat.flagMessage(messageId: id, detail: FlagDetail(messageId: id, reasonId: reason, remark: remark), onSuccess: { _ in
                resumed.once { continuation.resume() }
            }, onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            })
        }
    }

    nonisolated static func react(_ id: Int, emoji: String, add: Bool) async throws -> SDKBox<BaseMessage> {
        try await withCheckedThrowingContinuation { continuation in
            let resumed = ResumeOnce()
            let success: (BaseMessage) -> Void = { message in
                resumed.once { continuation.resume(returning: SDKBox(message)) }
            }
            let failure: (CometChatException?) -> Void = { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            }
            if add {
                CometChat.addReaction(messageId: id, reaction: emoji, onSuccess: success, onError: failure)
            } else {
                CometChat.removeReaction(messageId: id, reaction: emoji, onSuccess: success, onError: failure)
            }
        }
    }

    nonisolated static func markRead(_ message: SDKBox<BaseMessage>) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let resumed = ResumeOnce()
            CometChat.markAsRead(baseMessage: message.value, onSuccess: {
                resumed.once { continuation.resume() }
            }, onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            })
        }
    }

    nonisolated static func markUnread(_ message: SDKBox<BaseMessage>) async throws -> SDKBox<Conversation> {
        try await withCheckedThrowingContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.markMessageAsUnread(baseMessage: message.value, onSuccess: { conversation in
                resumed.once { continuation.resume(returning: SDKBox(conversation)) }
            }, onError: { error in
                resumed.once { continuation.resume(throwing: CometChatError(error)) }
            })
        }
    }
}

/// The jump's three requests, asked together and joined (ENG-41365). Its own function so the order of
/// results and of errors can be tested without the SDK.
///
/// Structured: the requests are child tasks, so a caller that goes away cancels them. The results are awaited
/// in the order the sequential path asked for them — target, older page, newer page — so which fetch
/// returns first changes nothing, and when more than one fails the error is the one the sequential path
/// would have thrown: the target's, else the older page's, else the newer's.
enum SurroundingFetch {
    @MainActor
    static func combine(target: @escaping @Sendable () async throws -> SDKBox<BaseMessage>,
                        older: @escaping @Sendable () async throws -> SDKBox<[BaseMessage]>,
                        newer: @escaping @Sendable () async throws -> SDKBox<[BaseMessage]>)
        async throws -> SurroundingMessages {
        async let targetFetch = target()
        async let olderFetch = older()
        async let newerFetch = newer()
        let targetMessage = try await targetFetch.value
        let olderPage = try await olderFetch.value
        let newerPage = try await newerFetch.value
        return SurroundingMessages(older: olderPage, target: targetMessage, newer: newerPage,
                                   hasMorePrevious: !olderPage.isEmpty, hasMoreNext: !newerPage.isEmpty)
    }
}
