import Foundation
import CometChatSDK

/// Everything one send is made from — the input to send composition
/// (`composeMessages(from:context:)`, plan D3), which turns it into the messages the store
/// sends.
///
/// Its ``Content`` is one of the four things the view model sends (VM:944-1540); the
/// ``replyTo`` message rides along, as the view model's `replyMessage` does. An edit is not
/// a draft — the view model's `editMessage` is its own path (VM:1606) — so a draft cannot
/// be both an edit and a reply.
///
/// Holds the SDK's `BaseMessage` for the reply, as Android does, so it is not `Sendable`.
public struct ComposerDraft: Equatable {

    /// What is being sent.
    public enum Content: Equatable {
        /// The input's text: the segments' markdown (``SegmentComposerController/toMarkdown()``)
        /// with mentions already written as `<@uid:X>` by the toolkit. Blank after trimming
        /// sends nothing (VM:944-951).
        case text(String)
        /// The staged tiles, sent one media message per kind, with `caption` — the input's
        /// text — on the last (VM:1286-1410).
        case attachments([AttachmentUploadTile], caption: String?)
        /// A recorded voice note at `file`, sent as audio with `audioType = "voice_note"`
        /// (VM:1103-1131).
        case voiceNote(file: URL, contentType: String)
        /// A sticker from the sticker keyboard (VM:1497-1540).
        case sticker(url: String, name: String, pushNotificationMessage: String)
    }

    /// What is being sent.
    public var content: Content
    /// The message being replied to, quoted on what is sent.
    public var replyTo: BaseMessage?

    /// A draft of `content`, replying to `replyTo` when given.
    public init(content: Content, replyTo: BaseMessage? = nil) {
        self.content = content
        self.replyTo = replyTo
    }

    /// The reply by identity, as Android compares SDK messages.
    public static func == (lhs: ComposerDraft, rhs: ComposerDraft) -> Bool {
        lhs.content == rhs.content && lhs.replyTo === rhs.replyTo
    }
}
