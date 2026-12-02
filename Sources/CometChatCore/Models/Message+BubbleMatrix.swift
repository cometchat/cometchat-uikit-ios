import Foundation

// The bubble matrix's rows (message-list tests.md §0 "One gate is specific to this component", §1
// "Bubble matrix"), beside the fixtures they are stamped from: the Storybook's `bubbleMatrix` story
// (CometChatUIPreview) and the Sample's seeded matrices (`--messagelist-bubble`,
// `--messagelist-uikit-bubble`) draw the same rows from here.

/// Every built-in kind × incoming / outgoing × sending · sent · delivered · read · failed. A
/// centred kind — an action or a call — is one row; an AI reply only ever comes from the agent, so
/// it is one incoming row.
///
/// Row ids: 5000 for the incoming row and 5001–5005 for the outgoing ones, in
/// `ReceiptState.allCases` order.
public enum MessageListBubbleMatrix {

    public enum Kind: String, CaseIterable, Sendable {
        case text, image, video, audio, voiceNote, file, sticker, poll, meeting, document, whiteboard, card
        case aiAssistant, deleted, unsupported, groupAction, call

        public var isCentred: Bool { self == .groupAction || self == .call }
        public var hasOutgoing: Bool { !isCentred && self != .aiAssistant }

        /// The fixture this kind's rows are stamped from: the first plain one of its kind.
        public var base: ChatMessage? {
            let plain = MessageListBubbleMatrix.pool.filter { $0.quoted == nil && $0.reactions.isEmpty && $0.moderation == nil }
            switch self {
            case .deleted: return plain.first { $0.isDeleted }
            case .unsupported: return plain.first { $0.kind.category == "interactive" }
            case .call: return plain.first { $0.kind == .audioCall || $0.kind == .videoCall }
            default: break
            }
            let kind: MessageKind = switch self {
            case .text: .text
            case .image: .image
            case .video: .video
            case .audio: .audio
            case .voiceNote: .voiceNote
            case .file: .file
            case .sticker: .sticker
            case .poll: .poll
            case .meeting: .meeting
            case .document: .document
            case .whiteboard: .whiteboard
            case .card: .card
            case .aiAssistant: .aiAssistant
            case .groupAction: .groupAction
            case .deleted, .unsupported, .call: .text
            }
            return plain.first { $0.kind == kind && !$0.isDeleted && $0.replyCount == 0 }
        }

        /// The incoming row, then one outgoing row per receipt state.
        public var rows: [ChatMessage] {
            guard let base else { return [] }
            let me = ChatMessage.sampleMe, alice = ChatMessage.sampleAlice
            var rows = [MessageListBubbleMatrix.restamp(base, id: 5000, sender: isCentred ? base.sender : alice,
                                                        receipt: nil, minutesAgo: 60)]
            if hasOutgoing {
                for (i, receipt) in ReceiptState.allCases.enumerated() {
                    rows.append(MessageListBubbleMatrix.restamp(base, id: 5001 + i, sender: me, receipt: receipt,
                                                                minutesAgo: Double(50 - 10 * i)))
                }
            }
            return rows
        }

        /// The story variant's id, `bubbleMatrix<Kind>`.
        public var storyID: String { "bubbleMatrix" + rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
    }

    /// Every fixture message, dictionaries in key order so the pick is the same on every launch.
    static var pool: [ChatMessage] {
        let dictionaries = [ChatMessage.sampleTextBubbles, ChatMessage.sampleMediaBubbles,
                            ChatMessage.sampleFileBubbles, ChatMessage.sampleAudioBubbles,
                            ChatMessage.sampleStickerBubbles, ChatMessage.sampleMeetingBubbles,
                            ChatMessage.sampleBubblePolls, ChatMessage.sampleCollaborativeBubbles,
                            ChatMessage.sampleAIBubbles, ChatMessage.sampleCardBubbles]
        let flattened = dictionaries.flatMap { d in d.keys.sorted().flatMap { d[$0]! } }
        return ChatMessage.samples + flattened + ChatMessage.sampleDeleted + ChatMessage.sampleUnsupported
            + ChatMessage.sampleGroupActions + ChatMessage.sampleCallActions
    }

    /// `message` again, with a new id, sender, receipt and time — `ChatMessage` is all `let`s.
    public static func restamp(_ m: ChatMessage, id: MessageID, sender: ChatUser, receipt: ReceiptState?,
                               minutesAgo: Double) -> ChatMessage {
        ChatMessage(id: id, muid: nil, kind: m.kind, conversationID: m.conversationID,
                    parentMessageID: m.parentMessageID, sender: sender,
                    sentAt: ChatMessage.sampleNow.addingTimeInterval(-minutesAgo * 60),
                    editedAt: m.editedAt, deletedAt: m.deletedAt, receipt: receipt,
                    sendFailure: receipt == .failed ? CometChatError(code: "ERR_NETWORK", message: "No connection.") : nil,
                    deliveredAt: nil, readAt: nil, text: m.text, mentions: m.mentions,
                    attachments: m.attachments, custom: m.custom, replyCount: 0, quoted: nil,
                    threadSubscribed: false, pinnedAt: nil, pinnedBy: nil, savedAt: nil, reactions: [],
                    moderation: nil, batch: nil, strings: m.strings, call: m.call, media: m.media,
                    pollResults: m.pollResults, collaborativeExtensions: m.collaborativeExtensions,
                    isGroupMessage: false, assistant: m.assistant, translatedText: m.translatedText,
                    linkPreview: m.linkPreview)
    }
}
