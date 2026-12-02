import Foundation

// The status line's rules (plan §4 states 11–14, 40; bubbles.md §3 "Status line", "Pinned /
// saved indicators", "Time", "Receipt"). Behaviour is Compose's `DefaultStatusInfoView`
// (`InternalContentRenderer.kt:1826-1953`) and `CometChatMessageBubble` (`:483-575`); what
// the line looks like is v5's `MessageUtils.buildStatusInfo` (`MessageUtils.swift:118-246`).
// Pure values, so both toolkits and the tests read the same decisions.

/// Where a bubble's time is drawn — Android's `UIKitConstants.TimeStampAlignment`, a parameter
/// of Compose's list (`CometChatMessageList.kt:504`). `.bottom`, the default, draws it on the
/// status line; `.top` moves it into the header and leaves the status line its indicators and
/// receipt (`CometChatMessageBubble.kt:486-487`).
public enum TimeStampAlignment: Hashable, Sendable {
    case top, bottom
}

/// A pinned / saved glyph before the time (plan D10).
public enum PinSaveIndicator: Hashable, Sendable {
    case pinned, saved
}

/// What one message's status line holds.
public struct MessageStatusLine: Equatable, Sendable {
    /// Pinned, then saved; empty on a deleted message.
    public let indicators: [PinSaveIndicator]
    /// The time, or `nil` when it is drawn in the header (`TimeStampAlignment.top`).
    public let time: String?
    /// The mapper's "edited" marker, drawn before the time as v5 does; `nil` when not edited.
    public let edited: String?
    /// The receipt, or `nil` when none is shown.
    public let receipt: ReceiptState?

    public init(indicators: [PinSaveIndicator], time: String?, edited: String?, receipt: ReceiptState?) {
        self.indicators = indicators; self.time = time; self.edited = edited; self.receipt = receipt
    }

    /// The time as drawn: v5's one label, "edited", two spaces, the time
    /// (`MessageUtils.swift:183-185`).
    public var timeLabel: String? {
        guard let time else { return nil }
        return Self.label(time: time, edited: edited)
    }

    static func label(time: String, edited: String?) -> String {
        edited.map { "\($0)  \(time)" } ?? time
    }

    /// The line for `message` in a row of `alignment`.
    ///
    /// `hideReceipts` is Compose's parameter and is **not** an input: Compose stops it at
    /// `MessageListItem` (`MessageListItem.kt:194`, never passed at `:338-432`), so the list's
    /// `hideReceipts` leaves every receipt in place (android-bugs.md L5).
    public static func resolve(_ message: ChatMessage, alignment: MessageAlignment,
                               timeStampAlignment: TimeStampAlignment, time: String) -> MessageStatusLine {
        let showsTime = timeStampAlignment == .bottom
        return MessageStatusLine(
            indicators: indicators(message),
            time: showsTime ? time : nil,
            // v5 prefixes the time with "edited" (`MessageUtils.swift:182-185`), so it goes where
            // the time goes.
            edited: showsTime && showsEdited(message) ? message.strings.edited : nil,
            receipt: showsReceipt(message, alignment: alignment) ? message.receipt : nil)
    }

    /// The header's time with `.top`, else `nil` — "edited" travels with it, as v5 keeps the
    /// two in one label. `time` is the **device's** 12 / 24-hour pattern, not the list's
    /// `timeFormat` / `dateTimeFormatter`: Compose's header drops both
    /// (`CometChatMessageBubble.kt:498` passes neither to `DefaultHeaderView`, which then falls
    /// back to `defaultTimePattern()`, `InternalContentRenderer.kt:1790-1796`; android-bugs.md L90).
    public static func headerTime(_ message: ChatMessage, timeStampAlignment: TimeStampAlignment,
                                  deviceTime: String) -> String? {
        guard timeStampAlignment == .top else { return nil }
        return label(time: deviceTime, edited: showsEdited(message) ? message.strings.edited : nil)
    }

    /// Edited, not deleted, and a kind whose content the sender can edit. Compose draws "Edited"
    /// inside the content bubbles that carry editable text — the text bubble
    /// (`CometChatTextBubble.kt:254-257`) and the media bubbles' caption (`CometChatImageBubble.kt:200`,
    /// `CometChatVideoBubble.kt:288`, `MultiAttachmentBubbleUtils.kt:755`; Kotlin
    /// `MultiAttachmentUtils.kt:255-271`) — and in no other bubble. A deleted message's content is
    /// the tombstone (`InternalContentRenderer.kt:360-363`), so an edited-then-deleted message shows
    /// none. v5 prefixes the time of any edited message, deleted or not, whatever its kind
    /// (`MessageUtils.swift:182-185`) — behaviour, so not carried.
    ///
    /// The server stamps `editedAt` on messages nobody edited: a media message it patches after
    /// upload or extension processing (VM `:2803-2816`), and a poll each time someone votes, since
    /// the polls extension records the vote by updating the message (QA ENG-40652). So a media
    /// message needs a caption — only its caption is editable — and any other kind must be text.
    public static func showsEdited(_ message: ChatMessage) -> Bool {
        guard message.editedAt != nil, !message.isDeleted else { return false }
        if message.media != nil { return !(message.text ?? "").isEmpty }
        return message.kind == .text
    }

    /// Compose's `shouldHideStatusInfo` (`InternalContentRenderer.kt:451-453`): the meeting
    /// bubble draws its own time and the AI assistant bubble has none, so neither gets the
    /// line — neither the default nor a factory's. An integrator's `statusInfoView` still wins
    /// (`CometChatMessageBubble.kt:559-562`). Action and call rows never reach it: they are
    /// centred and chrome-less (bubbles.md B2).
    ///
    /// The test is the kind, not the drawing: a **deleted** meeting or AI message shows the
    /// tombstone with no status line and so no time, as Compose's test ignores `deletedAt`
    /// (android-bugs.md L146). v5 keeps the line on a deleted meeting (`MessageUtils.swift:130`).
    public static func isHidden(for kind: MessageKind) -> Bool {
        kind == .meeting || kind == .aiAssistant
    }

    /// Pinned, then saved; none on a deleted message (`InternalContentRenderer.kt:1879-1899`;
    /// v5 `MessageUtils.swift:326-335`).
    public static func indicators(_ message: ChatMessage) -> [PinSaveIndicator] {
        guard !message.isDeleted else { return [] }
        var out: [PinSaveIndicator] = []
        if message.isPinned { out.append(.pinned) }
        if message.isSaved { out.append(.saved) }
        return out
    }

    /// Compose's `MessageReceiptUtils.shouldHideReceipt`, negated (`MessageReceiptUtils.kt:86-108`):
    /// the logged-in user's message, not deleted. `.outgoing` is that test here —
    /// `MessageAlignment.of` compares the sender with the logged-in user as Android's
    /// `shouldHideReceipt` does. The category rule (message / interactive, or
    /// `incrementUnreadCount` in the metadata) and the state itself (`getMessageReceipt`,
    /// `:27-72`) are the mapper's: it leaves `receipt` nil where Android shows none.
    ///
    /// Compose does not look at the list's `messageAlignment`: a `LEFT_ALIGNED` list still
    /// shows receipts on the user's own messages. v5 hid them there
    /// (`MessageUtils.swift:159`); that rule is not carried.
    public static func showsReceipt(_ message: ChatMessage, alignment: MessageAlignment) -> Bool {
        alignment == .outgoing && !message.isDeleted && message.receipt != nil
    }
}
