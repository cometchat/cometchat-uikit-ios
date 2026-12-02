import Foundation

/// One saved message as the Saved Messages row shows it (savedmessages/CometChatCore.md §1.1).
///
/// The **source conversation's** identity is baked in by the mapper (Kotlin
/// `SavedMessagesAdapter.kt:139-161`; Compose `CometChatSavedMessages.kt:243-254`), because a
/// ``ChatMessage`` carries the sender but not the receiver entity, and the pure layer never sees
/// the SDK. Identity is the message id: the optimistic removal and its rollback are a delete and
/// an insert by id, which `ForEach` and `UITableView` animate only when the id survives.
public struct SavedMessageItem: Identifiable, Equatable, Sendable {
    /// `BaseMessage.id` — the row's identity and the pages' de-duplication key.
    public let id: MessageID
    /// The full value, for slots. `savedAt` is on it for a host that wants v5's ordering.
    public let message: ChatMessage
    /// Group: `group.name ?? receiverUid`. 1-1: the peer's `name ?? uid ?? receiverUid` — the
    /// raw-id fallback, with no fetch (SM-SV11).
    public let sourceTitle: String
    /// The group's icon or the peer's avatar; `nil` when unresolved, which draws initials.
    public let sourceAvatarURL: URL?
    /// `receiverType == .group` — which rule produced the title.
    public let isGroupSource: Bool
    /// `[prefix][glyph][text]`: the conversations pipeline plus the saved-only "You" rule on my
    /// own 1-1 messages. The prefix is the **name**, never "You: " — the separator is the row's.
    public let preview: LastMessagePreview
    /// `BaseMessage.sentAt` (Android's stamp, not v5's `savedAt` — SM-D3); `nil` when the SDK's is
    /// 0, which the row hides (Kotlin `SavedMessagesAdapter.kt:103-108`).
    public let sentAt: Date?

    public init(id: MessageID, message: ChatMessage, sourceTitle: String, sourceAvatarURL: URL? = nil,
                isGroupSource: Bool, preview: LastMessagePreview, sentAt: Date?) {
        self.id = id
        self.message = message
        self.sourceTitle = sourceTitle
        self.sourceAvatarURL = sourceAvatarURL
        self.isGroupSource = isGroupSource
        self.preview = preview
        self.sentAt = sentAt
    }
}
