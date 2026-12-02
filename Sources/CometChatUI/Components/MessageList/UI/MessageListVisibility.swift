import SwiftUI

/// Which parts of the message list are hidden — the SwiftUI-native form of the `hide*`
/// initialiser parameters, cascading like `.buttonStyle` (CometChatUI.md §4):
///
/// ```swift
/// RootView().cometChatMessageListHidden([.stickyDate, .avatar])
/// ```
///
/// Unions with the `hide*` flags: a subtree may hide more, never reveal less.
public struct MessageListElement: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let avatar              = MessageListElement(rawValue: 1 << 0)
    /// Accepted and does nothing on the SwiftUI side: Compose's `hideReceipts` never reaches
    /// the bubble (android-bugs.md L5).
    public static let receipts            = MessageListElement(rawValue: 1 << 1)
    public static let dateSeparator       = MessageListElement(rawValue: 1 << 2)
    public static let stickyDate          = MessageListElement(rawValue: 1 << 3)
    public static let unreadSeparator     = MessageListElement(rawValue: 1 << 4)
    public static let newMessageIndicator = MessageListElement(rawValue: 1 << 5)
    // 1 << 6 was `typingIndicator`, removed with state 22: Android's list draws no typing
    // indicator (verified ff3d94b42). The bit stays unused so the others keep their values.
    public static let groupActionMessages = MessageListElement(rawValue: 1 << 7)
    public static let loadingState        = MessageListElement(rawValue: 1 << 8)
    public static let emptyState          = MessageListElement(rawValue: 1 << 9)
    public static let errorState          = MessageListElement(rawValue: 1 << 10)
    /// Android's `hideReactions`.
    public static let reactions           = MessageListElement(rawValue: 1 << 11)
    // The option menu's thirteen `hide…Option` flags (Compose `CometChatMessageList.kt:482-494`),
    // from bit 20 so the aspect branches' elements keep the bits before it.
    /// Android's `hideReplyInThreadOption`.
    public static let replyInThreadOption      = MessageListElement(rawValue: 1 << 20)
    /// Android's `hideThreadSubscriptionOption`.
    public static let threadSubscriptionOption = MessageListElement(rawValue: 1 << 21)
    /// Android's `hideReplyOption` — hides `reply` and `reply_to_message` (android-bugs.md L27).
    public static let replyOption              = MessageListElement(rawValue: 1 << 22)
    /// Android's `hideCopyMessageOption`.
    public static let copyMessageOption        = MessageListElement(rawValue: 1 << 23)
    /// Android's `hideEditMessageOption`.
    public static let editMessageOption        = MessageListElement(rawValue: 1 << 24)
    /// Android's `hideDeleteMessageOption`.
    public static let deleteMessageOption      = MessageListElement(rawValue: 1 << 25)
    /// Android's `hideShareMessageOption`.
    public static let shareMessageOption       = MessageListElement(rawValue: 1 << 26)
    /// Android's `hideMessagePrivatelyOption`.
    public static let messagePrivatelyOption   = MessageListElement(rawValue: 1 << 27)
    /// Android's `hideMessageInfoOption`.
    public static let messageInfoOption        = MessageListElement(rawValue: 1 << 28)
    /// Android's `hideMarkAsUnreadOption`.
    public static let markAsUnreadOption       = MessageListElement(rawValue: 1 << 29)
    /// Android's `hideTranslateMessageOption`.
    public static let translateMessageOption   = MessageListElement(rawValue: 1 << 30)
    /// Android's `hideMessageReactionOption` — the `react` id and the menu's quick reactions.
    public static let messageReactionOption    = MessageListElement(rawValue: 1 << 31)
    /// Android's `hideFlagOption` — Report.
    public static let flagOption               = MessageListElement(rawValue: 1 << 32)
    /// Android's `hideAiAssistantSuggestedMessages` (surface.md §5) — accepted and does nothing, as
    /// Compose's flag: the agent greeting's suggested messages always show (android-bugs.md L115).
    public static let aiSuggestedMessages      = MessageListElement(rawValue: 1 << 12)
}

extension EnvironmentValues {
    @Entry public var cometChatHiddenMessageListElements: MessageListElement = []
}

extension View {
    /// Hides parts of every message list in this subtree. Combines with the initialiser's
    /// `hide*` flags: an element is hidden if either says so.
    public func cometChatMessageListHidden(_ elements: MessageListElement) -> some View {
        environment(\.cometChatHiddenMessageListElements, elements)
    }
}
