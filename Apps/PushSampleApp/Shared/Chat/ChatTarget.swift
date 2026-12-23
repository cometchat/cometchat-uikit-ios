import Foundation
import AppSupport
import CometChatSDK
import CometChatCore

/// Who a chat is with. `Conversation.conversationWith` is an SDK `User` or `Group`, and
/// both toolkits' header and composer take those SDK types as they are.
struct ChatTarget: Hashable, Identifiable {
    let user: CometChatSDK.User?
    let group: CometChatSDK.Group?
    /// A message to open the chat at — a search hit. The list jumps to it and highlights it.
    var messageID: Int? = nil
    /// The thread a search hit lives in: a reply opens its thread, at the reply, rather than the
    /// chat — the Kotlin master app's `fetchParentAndNavigate` (`SearchActivity.kt:193-208`).
    var threadParent: CometChatSDK.BaseMessage? = nil

    init?(_ conversation: CometChatSDK.Conversation) {
        user = conversation.conversationWith as? CometChatSDK.User
        group = conversation.conversationWith as? CometChatSDK.Group
        guard user != nil || group != nil else { return nil }
    }

    init(user: CometChatSDK.User?, group: CometChatSDK.Group?, messageID: Int?) {
        self.user = user; self.group = group; self.messageID = messageID
    }

    /// The chat a message belongs to, with the message to land on: the group it was sent to, or
    /// the other party of a one-to-one — the receiver when I sent it, the sender otherwise. A
    /// search hit carries ids, not the SDK objects the screen takes, so they are fetched; this
    /// is what Android's master app does on `onMessageClick` before it opens `MessagesActivity`.
    static func resolve(message: CometChatSDK.BaseMessage) async -> ChatTarget? {
        await resolve(hit: MessageHit(message))
    }

    /// The four values a hit needs, lifted off the SDK message synchronously so the fetch can
    /// hop actors without carrying a non-`Sendable` object across.
    struct MessageHit: Sendable {
        let id: Int
        let isGroup: Bool
        let receiverUID: String
        let senderUID: String?
        /// The thread's root when the hit is a thread reply.
        let parentID: Int?
        init(_ message: CometChatSDK.BaseMessage) {
            id = message.id
            isGroup = message.receiverType == .group
            receiverUID = message.receiverUid
            senderUID = message.sender?.uid
            parentID = message.parentMessageId > 0 ? message.parentMessageId : nil
        }
    }

    /// The chat, and for a thread reply its root: the Kotlin master app fetches the parent and
    /// opens the thread at the reply, and falls back to the chat when the fetch fails
    /// (`SearchActivity.kt:193-208`).
    static func resolve(hit: MessageHit) async -> ChatTarget? {
        var target: ChatTarget
        if hit.isGroup {
            guard let group = await fetchGroup(hit.receiverUID) else { return nil }
            target = ChatTarget(user: nil, group: group, messageID: hit.id)
        } else {
            let me = CometChat.getLoggedInUser()?.uid
            let otherUID = hit.senderUID == me ? hit.receiverUID : (hit.senderUID ?? "")
            guard let user = await fetchUser(otherUID) else { return nil }
            target = ChatTarget(user: user, group: nil, messageID: hit.id)
        }
        if let parentID = hit.parentID { target.threadParent = await fetchMessage(parentID) }
        return target
    }

    /// A thread's root, for a reply hit. `nil` on failure, which opens the chat instead.
    static func fetchMessage(_ id: Int) async -> CometChatSDK.BaseMessage? {
        await withCheckedContinuation { (continuation: CheckedContinuation<Boxed<CometChatSDK.BaseMessage?>, Never>) in
            CometChat.getMessageDetails(id, onSuccess: { continuation.resume(returning: Boxed(value: $0)) },
                                        onError: { _ in continuation.resume(returning: Boxed(value: nil)) })
        }.value
    }

    /// SDK objects are not `Sendable`; the SDK answers on its own queue and the value is handed
    /// straight back to the caller, so the hop is boxed rather than checked.
    private struct Boxed<T>: @unchecked Sendable { let value: T }

    private static func fetchUser(_ uid: String) async -> CometChatSDK.User? {
        await withCheckedContinuation { (continuation: CheckedContinuation<Boxed<CometChatSDK.User?>, Never>) in
            CometChat.getUser(UID: uid, onSuccess: { continuation.resume(returning: Boxed(value: $0)) },
                              onError: { _ in continuation.resume(returning: Boxed(value: nil)) })
        }.value
    }

    private static func fetchGroup(_ guid: String) async -> CometChatSDK.Group? {
        await withCheckedContinuation { (continuation: CheckedContinuation<Boxed<CometChatSDK.Group?>, Never>) in
            CometChat.getGroup(GUID: guid, onSuccess: { continuation.resume(returning: Boxed(value: $0)) },
                               onError: { _ in continuation.resume(returning: Boxed(value: nil)) })
        }.value
    }

    /// A chat opened from the users list or the groups list, which have no conversation.
    init(user: CometChatSDK.User) { self.user = user; group = nil; messageID = nil }
    init(group: CometChatSDK.Group) { user = nil; self.group = group; messageID = nil }

    var id: String {
        let chat = user.map { "user_\($0.uid ?? "")" } ?? "group_\(group?.guid ?? "")"
        let thread = threadParent.map { "\(chat)/thread_\($0.id)" } ?? chat
        return messageID.map { "\(thread)#\($0)" } ?? thread
    }

    static func == (lhs: ChatTarget, rhs: ChatTarget) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

extension ChatTarget {
    /// The chat a thread's parent belongs to — the group it was sent to, or the other party of a
    /// one-to-one: the receiver when I sent it, the sender otherwise (TVC `:70-77`; MAK `:205-213`).
    /// `fallback` is the chat the list showed, which already holds the other party.
    static func thread(_ parent: BaseMessage, in fallback: ChatTarget) -> ChatTarget {
        if fallback.group != nil { return ChatTarget(user: nil, group: fallback.group, messageID: nil) }
        let me = CometChat.getLoggedInUser()?.uid
        let other = (parent.sender?.uid == me ? parent.receiver as? CometChatSDK.User : parent.sender) ?? fallback.user
        return ChatTarget(user: other ?? fallback.user, group: nil, messageID: nil)
    }
}

extension ChatTarget.MessageHit {
    /// A hit from the ids a notification carries, with no SDK message to lift them from.
    init(id: Int, isGroup: Bool, receiverUID: String, senderUID: String?, parentID: Int?) {
        self.id = id
        self.isGroup = isGroup
        self.receiverUID = receiverUID
        self.senderUID = senderUID
        self.parentID = parentID
    }
}

/// What the Sample's chat screens turn on beyond the Kit's defaults — both toolkits.
enum ChatScreenConfig {
    /// Search first, as the Kotlin master app orders them (`MessagesActivity.kt:352-389`).
    static let headerOptions = [
        MenuOption(id: "search", title: AppStrings.search, systemImage: "magnifyingglass"),
        MenuOption(id: "details", title: AppStrings.viewDetails, systemImage: "info.circle"),
    ]
}
