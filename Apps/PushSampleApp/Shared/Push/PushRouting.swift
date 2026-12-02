import Foundation
import AppSupportPush

extension ChatTarget {
    /// The chat a tapped notification is about, and for a reply in a thread its root: the same
    /// resolution a search hit gets (`resolve(hit:)`) — the ids are fetched into the SDK objects
    /// the screens take, and a thread whose root cannot be fetched opens as the chat. The message
    /// the notification is about is what the chat opens at; a notification names none for some
    /// senders, and then it opens at the latest.
    static func resolve(push chat: PushChat) async -> ChatTarget? {
        let hit = MessageHit(id: chat.messageID ?? 0, isGroup: chat.isGroup, receiverUID: chat.receiverUID,
                             senderUID: chat.senderUID, parentID: chat.parentID)
        guard var target = await resolve(hit: hit) else { return nil }
        target.messageID = chat.messageID
        return target
    }
}
