import Foundation

// Batch grouping (plan state 27; bubbles.md §5). A multi-attachment send is split into one
// message per kind sharing a `batchId`; the list draws the run as one group — the avatar and
// the sender's name above the first, the status line under the last. Compose decides it from
// list adjacency (`CometChatMessageList.kt:1915-1925`) and applies it in `MessageListItem`
// (`:309-316`, `:379-401`); a pure function here, so both toolkits agree.

/// Where a message sits in its batch run.
public enum MessageBatchPosition: Hashable, Sendable {
    /// Not grouped: no batch, a batch of one in the list, or `enableMultipleAttachments` off.
    case none
    case first
    case middle
    case last

    /// Android's `isFirstInBatch`: the avatar paints and the default header shows.
    public var isFirst: Bool { self == .none || self == .first }
    /// Android's `isLastInBatch`: the default status line shows.
    public var isLast: Bool { self == .none || self == .last }
}

extension MessageListEntries {

    /// Each grouped message's position, by entry id; a message missing from the result is
    /// ``MessageBatchPosition/none``.
    ///
    /// Compose compares a message's `batchId` with its neighbours in the **message** list — a
    /// date or unread separator between two batch messages does not split them — and groups only
    /// with `enableMultipleAttachments` on (`isBatched`, `CometChatMessageList.kt:1921`).
    public static func batchPositions(_ entries: [MessageListEntry],
                                      enableMultipleAttachments: Bool) -> [String: MessageBatchPosition] {
        guard enableMultipleAttachments else { return [:] }
        let messages = entries.compactMap(\.message)
        var positions: [String: MessageBatchPosition] = [:]
        for index in messages.indices {
            let position = batchPosition(at: index, in: messages)
            if position != .none { positions[MessageListEntry.message(messages[index]).id] = position }
        }
        return positions
    }

    /// The position of `messages[index]` among its neighbours (chronological, oldest first):
    /// first when the message above has another `batchId`, last when the one below has
    /// (`CometChatMessageList.kt:1922-1925`).
    public static func batchPosition(at index: Int, in messages: [ChatMessage]) -> MessageBatchPosition {
        guard let id = messages[index].batch?.id else { return .none }
        let first = index == 0 || messages[index - 1].batch?.id != id
        let last = index == messages.count - 1 || messages[index + 1].batch?.id != id
        switch (first, last) {
        case (true, true): return .none
        case (true, false): return .first
        case (false, true): return .last
        case (false, false): return .middle
        }
    }
}
