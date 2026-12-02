import Foundation

// The pinned-messages screen's own value. Its screen state is the ``PinnedSavedListUIState`` Saved
// Messages ships for both lists (savedmessages/plan.md §7), with the rows published beside it.

/// A delete waiting for its confirmation (`CometChatPinnedMessages.kt:195-213`) — a value, so the
/// store can publish it and either toolkit present it. The copy is the message list's.
public struct PinnedMessageDeleteConfirmation: Equatable, Sendable, Identifiable {
    /// The row the option was chosen on.
    public let message: ChatMessage
    public var id: MessageID { message.id }

    public init(message: ChatMessage) { self.message = message }

    /// `cometchat_delete_message_title`.
    public var title: String { CometChatStrings.deleteMessageTitle }
    /// `cometchat_delete_message_subtitle`.
    public var body: String { CometChatStrings.deleteMessageSubtitle }
    /// `cometchat_delete`.
    public var confirmTitle: String { CometChatStrings.optionDelete }
    /// `cometchat_cancel`.
    public var cancelTitle: String { CometChatStrings.cancel }
}
