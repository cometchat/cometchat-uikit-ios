import Foundation

// The store's clone-and-stamp. Android never stamps a held `BaseMessage` in place: it clones, sets
// the fields and swaps the clone in, because `BaseMessage.equals` compares content and a mutated
// list would compare equal to the old one (VM `:2742`, `:2766-2769`, `:2951-2956`, `:3216-3218`).
// `ChatMessage` is a value, so a copy is all a stamp can be; this spells the copy once.

extension ChatMessage {

    /// Every stored field, writable — a copy's working area.
    struct Fields {
        var id: MessageID
        var muid: String?
        var kind: MessageKind
        var conversationID: String
        var parentMessageID: MessageID?
        var sender: ChatUser
        var sentAt: Date
        var editedAt: Date?
        var deletedAt: Date?
        var receipt: ReceiptState?
        var sendFailure: CometChatError?
        var deliveredAt: Date?
        var readAt: Date?
        var text: String?
        var mentions: [CometChatMention]
        var attachments: [ChatAttachment]
        var custom: CustomPayload?
        var replyCount: Int
        var quoted: QuotedMessage?
        var threadSubscribed: Bool
        var pinnedAt: Date?
        var pinnedBy: String?
        var savedAt: Date?
        var reactions: [ChatReaction]
        var moderation: ModerationVerdict?
        var batch: BatchMembership?
        var strings: MessageText
        var call: ChatCall?
        var media: MessageMedia?
        var pollResults: PollResults?
        var collaborativeExtensions: CollaborativeExtensions?
        var isGroupMessage: Bool
        var assistant: AIAssistantReply?
        var translatedText: String?
        var linkPreview: LinkPreview?
    }

    var fields: Fields {
        Fields(id: id, muid: muid, kind: kind, conversationID: conversationID, parentMessageID: parentMessageID,
               sender: sender, sentAt: sentAt, editedAt: editedAt, deletedAt: deletedAt, receipt: receipt,
               sendFailure: sendFailure, deliveredAt: deliveredAt, readAt: readAt, text: text, mentions: mentions,
               attachments: attachments, custom: custom, replyCount: replyCount, quoted: quoted,
               threadSubscribed: threadSubscribed, pinnedAt: pinnedAt, pinnedBy: pinnedBy, savedAt: savedAt,
               reactions: reactions, moderation: moderation, batch: batch, strings: strings, call: call,
               media: media, pollResults: pollResults, collaborativeExtensions: collaborativeExtensions,
               isGroupMessage: isGroupMessage, assistant: assistant, translatedText: translatedText,
               linkPreview: linkPreview)
    }

    init(_ f: Fields) {
        self.init(id: f.id, muid: f.muid, kind: f.kind, conversationID: f.conversationID,
                  parentMessageID: f.parentMessageID, sender: f.sender, sentAt: f.sentAt, editedAt: f.editedAt,
                  deletedAt: f.deletedAt, receipt: f.receipt, sendFailure: f.sendFailure,
                  deliveredAt: f.deliveredAt, readAt: f.readAt, text: f.text, mentions: f.mentions,
                  attachments: f.attachments, custom: f.custom, replyCount: f.replyCount, quoted: f.quoted,
                  threadSubscribed: f.threadSubscribed, pinnedAt: f.pinnedAt, pinnedBy: f.pinnedBy,
                  savedAt: f.savedAt, reactions: f.reactions, moderation: f.moderation, batch: f.batch,
                  strings: f.strings, call: f.call, media: f.media, pollResults: f.pollResults,
                  collaborativeExtensions: f.collaborativeExtensions, isGroupMessage: f.isGroupMessage,
                  assistant: f.assistant, translatedText: f.translatedText, linkPreview: f.linkPreview)
    }

    /// A copy with `change` applied — Android's `clone().apply { … }`.
    func replacing(_ change: (inout Fields) -> Void) -> ChatMessage {
        var f = fields
        change(&f)
        return ChatMessage(f)
    }
}
