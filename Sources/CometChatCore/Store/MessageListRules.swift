import Foundation

// The message list's merge and receipt rules, as pure functions over values (tests.md §2: P1, P2,
// P3, P7, P8, P12, P18). The store calls each on its held rows; the property suite calls the same
// functions, so what is proved is what runs. Behaviour is Android's view model's at ff3d94b42,
// cited per rule.

enum MessageListRules {

    // MARK: - Pages (P1, P2)

    /// An older page merged in — `fetchMessages` (VM `:2116-2120`): the page's messages whose id is
    /// not already held, **then** the held ones. Nothing is re-sorted: the page is the server's,
    /// oldest first, and every message in it is older than the held ones.
    static func prependOlder<Row>(_ page: [Row], to held: [Row], id: (Row) -> MessageID) -> [Row] {
        let ids = Set(held.map(id))
        return page.filter { !ids.contains(id($0)) } + held
    }

    /// A newer page merged in — `fetchNextMessages` / `fetchNextMessagesOnReconnect`
    /// (VM `:2211-2213`, `:3933-3937`): the held ones, then the page's messages whose id is not held.
    static func appendNewer<Row>(_ page: [Row], to held: [Row], id: (Row) -> MessageID) -> [Row] {
        let ids = Set(held.map(id))
        return held + page.filter { !ids.contains(id($0)) }
    }

    // MARK: - Live messages (P8)

    /// Android's `isAtLatestPosition` (VM `:4870-4871`): the list is empty, or its last message is
    /// the latest one the store knows of. A live message is added only then; otherwise
    /// `hasMoreNewMessages` becomes true and the user pulls it in.
    static func isAtLatestPosition(lastMessageID: MessageID?, latestMessageID: MessageID) -> Bool {
        guard let lastMessageID else { return true }
        return lastMessageID == latestMessageID
    }

    // MARK: - Receipts (P12)

    /// `setDeliveryReceipts` / `setReadReceipts` (VM `:4942-4989`): from the newest message back,
    /// stamp every message whose timestamp is unset or whose id is the receipt's, until a stamp
    /// has been made and the next message is already stamped. `nil` when nothing was stamped.
    ///
    /// Each stamp is a new value — Android clones for the same reason (VM `:4951-4956`).
    static func stamp(_ messages: [ChatMessage], receiptMessageID: MessageID, at timestamp: Date?,
                      read: Bool) -> [ChatMessage]? {
        var result = messages
        var stamping = false
        var changed = false
        for i in result.indices.reversed() {
            let message = result[i]
            let unset = read ? message.readAt == nil : message.deliveredAt == nil
            if unset || message.id == receiptMessageID {
                stamping = true
                result[i] = message.replacing {
                    if read { $0.readAt = timestamp } else { $0.deliveredAt = timestamp }
                    $0.receipt = MessageCarryForward.rederived($0)
                }
                changed = true
            } else if stamping {
                break
            }
        }
        return changed ? result : nil
    }

    // MARK: - Reply counts (P18)

    /// The reply ids already folded into a parent's count — Android's `countedReplyIds`
    /// (VM `:710`, `:2879-2898`). A reply the socket delivers again must not count again; the set is
    /// cleared on `setUser`, `setGroup` and `clear`.
    struct ReplyLedger: Equatable, Sendable {
        private(set) var counted: Set<MessageID> = []

        /// Whether a reply should raise its parent's count. A reply id of 0 is unknown and always
        /// counts; any other id counts once. The id is recorded **before** the parent is looked
        /// up, as Android's `countedReplyIds.add` runs first — so a reply whose parent is not
        /// loaded is spent all the same.
        mutating func shouldCount(replyID: MessageID) -> Bool {
            guard replyID > 0 else { return true }
            return counted.insert(replyID).inserted
        }

        mutating func reset() { counted.removeAll() }
    }
}
