import Foundation

/// The confirmation shown before an unpin or unsave (plan §4 state 43, D10) — Compose's
/// `pinSaveConfirmation` (`CometChatMessageList.kt:868`, `:2206-2248`), a value so the store can
/// publish it and either toolkit present it.
///
/// Only the removing half of each toggle asks: Pin and Save run at once (`:961-965`). Android's
/// dialog also carries copy for Pin and Save that no path reaches; it is not carried. The look is
/// v5's `PinSaveConfirmation` alert: title, body, Cancel and the non-destructive action as the
/// preferred button, no icon, not dismissed by a tap outside.
public struct PinSaveConfirmation: Equatable, Sendable, Identifiable {

    /// What confirming does.
    public enum Kind: Hashable, Sendable {
        case unpin, unsave

        /// The option that asked for it.
        public var optionID: MessageOptionID { self == .unpin ? .unpin : .unsave }
    }

    public let kind: Kind
    /// The message the option was chosen on — the list's copy when the menu opened.
    public let message: ChatMessage

    public var id: MessageID { message.id }

    public init(kind: Kind, message: ChatMessage) {
        self.kind = kind
        self.message = message
    }

    /// `cometchat_unpin_message_confirm_title` / `cometchat_unsave_message_confirm_title` (`:2215-2228`).
    public var title: String {
        kind == .unpin ? CometChatStrings.unpinMessageConfirmTitle : CometChatStrings.unsaveMessageConfirmTitle
    }

    /// `cometchat_unpin_message_confirm_body` / `cometchat_unsave_message_confirm_body`.
    public var body: String {
        kind == .unpin ? CometChatStrings.unpinMessageConfirmBody : CometChatStrings.unsaveMessageConfirmBody
    }

    /// The confirm button — `cometchat_unpin` / `cometchat_unsave`, the options' own titles.
    public var confirmTitle: String {
        kind == .unpin ? CometChatStrings.optionUnpin : CometChatStrings.optionUnsave
    }

    /// `cometchat_cancel` (`:2235`).
    public var cancelTitle: String { CometChatStrings.cancel }
}
