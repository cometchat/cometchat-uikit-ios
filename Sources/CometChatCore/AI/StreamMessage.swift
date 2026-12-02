import Foundation
import CometChatSDK

/// The placeholder an agent chat shows while a run streams — Android's
/// `StreamMessage` (`core/domain/model/StreamMessage.kt`).
///
/// An `AIAssistantMessage` the Kit builds locally, keyed by its `runId`, that the
/// list replaces with the final assistant message when the run completes.
///
/// **Type and category.** Android sets its own strings, `ai_assistant_stream` and
/// `stream_message`. The iOS SDK's `messageType` and `messageCategory` are closed
/// enums with no stream case, so this placeholder carries `.assistant` / `.agentic`,
/// as v5's `StreamMessage` does, and is told apart from a final message by its
/// class (`is StreamMessage`) — which is also how every Android consumer tests it.
public final class StreamMessage: AIAssistantMessage {

    /// Whether the stream broke before the run finished — Android's
    /// `isStreamingInterrupted`. `false` on construction.
    public var isStreamingInterrupted: Bool = false

    /// Android's `StreamMessage(receiverUid, receiverType, text)`. The run id and
    /// thread id start empty (`0`, `""`), as Android's `AIAssistantMessage` does.
    public init(receiverUid: String, receiverType: CometChat.ReceiverType, text: String) {
        super.init(receiverUid: receiverUid, text: text, runId: 0, threadId: "",
                   receiverType: receiverType)
        messageType = .assistant
        messageCategory = .agentic
    }

    /// A shallow copy — Android's `clone()`, which copies every inherited field and
    /// then `isStreamingInterrupted`. The iOS SDK has no `clone`, so every public
    /// field of `BaseMessage` and `AIAssistantMessage` is copied by hand; referenced
    /// objects (sender, receiver, metadata values) are shared, not copied.
    public func clone() -> StreamMessage {
        let copy = StreamMessage(receiverUid: receiverUid, receiverType: receiverType, text: text)
        // BaseMessage
        copy.quotedMessageId = quotedMessageId
        copy.quotedMessage = quotedMessage
        copy.rawMessage = rawMessage
        copy.id = id
        copy.muid = muid
        copy.senderUid = senderUid
        copy.messageType = messageType
        copy.receipts = receipts
        copy.deliveredToMeAt = deliveredToMeAt
        copy.readByMeAt = readByMeAt
        copy.deliveredAt = deliveredAt
        copy.readAt = readAt
        copy.sentAt = sentAt
        copy.updatedAt = updatedAt
        copy.status = status
        copy.messageCategory = messageCategory
        copy.sender = sender
        copy.receiver = receiver
        copy.metaData = metaData
        copy.editedAt = editedAt
        copy.editedBy = editedBy
        copy.deletedAt = deletedAt
        copy.deletedBy = deletedBy
        copy.pinnedAt = pinnedAt
        copy.pinnedBy = pinnedBy
        copy.savedAt = savedAt
        copy.conversationId = conversationId
        copy.parentMessageId = parentMessageId
        copy.threadSubscribed = threadSubscribed
        copy.replyCount = replyCount
        copy.mentionedMe = mentionedMe
        copy.mentionedUsers = mentionedUsers
        copy.unreadRepliesCount = unreadRepliesCount
        copy.reactions = reactions
        // AIAssistantMessage
        copy.runId = runId
        copy.threadId = threadId
        copy.tags = tags
        copy.setElements(getElements())
        // StreamMessage
        copy.isStreamingInterrupted = isStreamingInterrupted
        return copy
    }

    /// **Always `false`, even against itself** — copied from Android, whose
    /// `equals` returns `false` unconditionally (`StreamMessage.kt:38-40`). So `==`
    /// between two stream messages, or a message and itself, is `false`; use `===`
    /// for identity. Kept for parity; logged as an Android defect.
    public override func isEqual(_ object: Any?) -> Bool {
        false
    }
}
