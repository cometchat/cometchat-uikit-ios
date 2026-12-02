import Foundation

// The message-information sheet's value types — Android's `MessageReceipt` reduced to what a row
// draws, `MessageInformationUIState` (`chatuikit-core/…/state/MessageInformationUIState.kt:9-30`)
// and the conversation kind (`CometChatMessageInformationViewModel.kt:121-125`), all at
// `fd4ae7b16`. No SDK types: the pure layer renders them with no session.

/// One member's delivery / read stamps for one message — Android's `MessageReceipt`
/// (`chat-sdk-android/…/models/MessageReceipt.java:38-48`), reduced to what a row draws.
///
/// A row draws a "Read" line **iff** ``readAt`` exists and a "Delivered" line **iff**
/// ``deliveredAt`` exists (`MessageInformationAdapter.kt:154-196`) — so the value carries the two
/// stamps, not a receipt type.
public struct ChatReceipt: Identifiable, Equatable, Sendable {
    /// One row per sender uid — the store's identity (`CometChatMessageInformationViewModel.kt:255-259`).
    /// Empty when the SDK sent no sender: a blank row (android-bugs.md MI15), and two sender-less
    /// receipts merge, as Android's `null == null` does.
    public var id: String { senderUID }
    /// The SDK's `messageId` (a string there) as an id — the realtime filter.
    public let messageID: MessageID
    /// `sender?.uid ?? ""`; matched ignoring case (MI22).
    public let senderUID: String
    /// The group row's name and avatar; `nil` draws a blank row (MI15).
    public let sender: ChatUser?
    /// When the message reached this member. The SDK's `0` is `nil`.
    public var deliveredAt: Date?
    /// When this member read it. The SDK's `0` is `nil`.
    public var readAt: Date?

    public init(messageID: MessageID, senderUID: String, sender: ChatUser?,
                deliveredAt: Date?, readAt: Date?) {
        self.messageID = messageID
        self.senderUID = senderUID
        self.sender = sender
        self.deliveredAt = deliveredAt
        self.readAt = readAt
    }
}

/// What the sheet shows below the bubble — Android's `MessageInformationUIState`
/// (`MessageInformationUIState.kt:9-30`), plus the flow's starting `null`
/// (`CometChatMessageInformationViewModel.kt:44-45`) as a case of its own.
///
/// ```
/// initial → loaded / empty                      a one-to-one message (synthesised, no SDK call)
/// initial → loading → loaded / empty / error    a group message (`getMessageReceipts`)
/// initial                                       a receiver type neither user nor group — forever (MI1)
/// ```
public enum MessageInformationUIState: Equatable, Sendable {
    /// Nothing decided yet — both toolkits draw the shimmer (MI1, MI17).
    case initial
    /// A group's receipts are being fetched — the shimmer.
    case loading
    /// Receipts to draw.
    case loaded
    /// None: a group draws nothing below the bubble; a one-to-one message still draws its
    /// Read / Delivered block, with no dates (MI9).
    case empty
    /// The fetch failed — drawn as ``empty``, and the error is reported.
    case error(CometChatError)
}

/// The conversation a message belongs to — Android's `receiverType.lowercase()`
/// (`CometChatMessageInformationViewModel.kt:121-125`). Any other receiver type has no kind
/// (`nil`), and the sheet stays ``MessageInformationUIState/initial`` (MI1).
public enum MessageInformationConversationKind: String, Sendable {
    case user, group
}
