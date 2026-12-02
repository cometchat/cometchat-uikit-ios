import Foundation

// The AI assistant chat history's values (plans/ios-uikit-v6-aiassistantchathistory/plan.md §5).
// Android keeps `List<BaseMessage>` and groups at render (Kotlin `AIAssistantChatHistoryAdapter.kt`,
// "KA"; Compose `ChatHistoryListContent.kt`, "CL"); here the grouping is the store's, so both
// toolkits draw the same sections, and the rows are values the pure layer can render with no SDK.

/// Android's `ChatHistoryUIState` (`chatuikit-core/…/state/ChatHistoryUIState.kt`): the four
/// screen states. The rows are published beside it, as Saved Messages does.
///
/// **`empty` is the initial state, not `loading`** (VM `:48`, H6): before `setUser`, and for a
/// group that was never fetched (H1), the empty state shows.
public enum ChatHistoryUIState: Equatable, Sendable {
    /// The first page is in flight and nothing is listed (VM `:118-120`). A later page shows
    /// nothing (plan D6).
    case loading
    /// Rows on screen.
    case content
    /// No rows — initially, after an empty first page, and after the last row is deleted (H7).
    case empty
    /// A page failed — **any** page, rows loaded or not (VM `:145-148`, H4).
    case error(CometChatError)
}

/// One past conversation: the agent thread's root text message, as its row shows it.
public struct ChatHistoryEntry: Identifiable, Equatable, Sendable {
    /// `BaseMessage.id` — the row's identity, and what a delete removes by (VM `:186`).
    public let id: MessageID
    /// What the row says: v5's preview — mentions as `@Name`, markdown stripped (plan D3); a
    /// non-text message is `""` (H9). Decided by ``ChatHistoryMapper`` only.
    public let text: String
    /// `BaseMessage.sentAt`; `nil` when the SDK's is 0 or less, which groups under "Updating"
    /// (KA `:171-177`, H13).
    public let sentAt: Date?

    public init(id: MessageID, text: String, sentAt: Date?) {
        self.id = id
        self.text = text
        self.sentAt = sentAt
    }
}

/// A run of rows under one date header — Kotlin's sticky header, one per calendar day of
/// `sentAt` across adjacent rows (KA `:152-186`).
public struct ChatHistorySection: Identifiable, Equatable, Sendable {
    /// The first row's id: two runs of the same day (or of "Updating") stay two sections.
    public let id: MessageID
    /// The start of the rows' calendar day; `nil` for the "Updating" group (H13).
    public let day: Date?
    public let entries: [ChatHistoryEntry]

    public init(id: MessageID, day: Date?, entries: [ChatHistoryEntry]) {
        self.id = id
        self.day = day
        self.entries = entries
    }
}

/// A delete waiting for its confirmation (K `:639-656`) — a value, so the store can publish it and
/// either toolkit present it. The copy is the **View toolkit's** (H15, rule 0).
public struct ChatHistoryDeleteConfirmation: Equatable, Sendable, Identifiable {
    /// The row the option was chosen on.
    public let entry: ChatHistoryEntry
    public var id: MessageID { entry.id }

    public init(entry: ChatHistoryEntry) { self.entry = entry }

    /// "Delete this conversation?" (`cometchat_conversation_delete_message_title`).
    public var title: String { CometChatStrings.deleteConversationTitle }
    /// `cometchat_conversation_delete_message_subtitle`.
    public var body: String { CometChatStrings.deleteConversationMessage }
    /// `cometchat_delete`.
    public var confirmTitle: String { CometChatStrings.optionDelete }
    /// `cometchat_cancel`.
    public var cancelTitle: String { CometChatStrings.cancel }
}
