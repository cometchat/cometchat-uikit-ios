import Foundation
import CometChatSDK

/// One message send composition produced — the SDK message, by kind, ready for the event
/// system's send function of the same kind (plan D3).
///
/// Holds the SDK's message, as Android does, so it is not `Sendable`.
public enum OutgoingMessage {
    /// Goes to `CometChatSession.sendTextMessage`.
    case text(TextMessage)
    /// Goes to `CometChatSession.sendMediaMessage`.
    case media(MediaMessage)
    /// Goes to `CometChatSession.sendCustomMessage`.
    case custom(CustomMessage)

    /// The message, whatever its kind.
    public var message: BaseMessage {
        switch self {
        case .text(let message): message
        case .media(let message): message
        case .custom(let message): message
        }
    }
}

/// Where a draft is going — the view model's receiver fields (VM:361-366) and what its
/// send paths read besides the draft.
///
/// Holds SDK objects, so it is not `Sendable`.
public struct ComposerContext {
    /// A user's uid or a group's guid — the view model's `receiverId`.
    public var receiverId: String
    /// `"user"` or `"group"` — the view model's `receiverType`.
    public var receiverType: String
    /// The thread, or `-1` for none — the view model's `parentMessageId`. Stamped on what is
    /// sent when it is greater than `-1` (VM:947, 967, 1316, 1519).
    public var parentMessageId: Int
    /// The chat's user, for the sticker's quote check (VM:1583-1590).
    public var user: User?
    /// The chat's group, for the sticker's quote check (VM:1592-1594).
    public var group: Group?
    /// The upload batch's id, stamped as `metadata.batchId` on a batch of two or more
    /// messages. `nil` mints a UUID, as Android does for a tray with no live request
    /// (VM:1296).
    public var batchId: String?
    /// The SDK's `Attachment` behind each uploaded tile, by file id. A tile's
    /// ``AttachmentUploadTile/attachment`` value says *that* it uploaded; this is *what*
    /// is sent — the SDK object the upload returned. A tile with no entry here is sent
    /// with an `Attachment` rebuilt from its value.
    public var attachments: [String: Attachment]

    /// A context for `receiverId` of `receiverType`; no thread, no chat objects, no batch
    /// id and no uploaded attachments by default.
    public init(receiverId: String, receiverType: String, parentMessageId: Int = -1,
                user: User? = nil, group: Group? = nil, batchId: String? = nil,
                attachments: [String: Attachment] = [:]) {
        self.receiverId = receiverId
        self.receiverType = receiverType
        self.parentMessageId = parentMessageId
        self.user = user
        self.group = group
        self.batchId = batchId
        self.attachments = attachments
    }
}

/// Send composition — **the only place a draft becomes messages** (plan D3,
/// CometChatCore.md §2). Pure and total: it performs no I/O but the file check a media
/// message needs, reads no store, and every draft yields a defined result — possibly none.
///
/// | Draft | Result | Android |
/// |---|---|---|
/// | text, blank after trimming | nothing | VM:944-951 |
/// | text | one text message: trimmed; `parentMessageId` when > -1; the reply's quote | VM:944-951, 987-990 |
/// | tiles, all `done`, at least one uploaded | one media message per kind, image → video → audio → file; the trimmed caption on the **last** only; the quote on the **first** only; `metadata.batchId` only with two or more | VM:1286-1410 |
/// | tiles otherwise | nothing | VM:1288-1289 |
/// | a voice note | one audio message, `metadata.audioType = "voice_note"`, the quote; nothing if the file is missing or empty | VM:960-973, 1103-1131 |
/// | a sticker | a custom `extension_sticker` message; the quote only when it belongs to this conversation **and** this thread | VM:1497-1540 |
///
/// Mentions are already `<@uid:X>` in the text — each toolkit writes them before this
/// runs. The composer sets no `muid`: the send functions stamp one (plan D3).
public func composeMessages(from draft: ComposerDraft, context: ComposerContext) -> [OutgoingMessage] {
    switch draft.content {
    case .text(let text):
        guard let message = ComposeMessages.textMessage(text, context: context) else { return [] }
        ComposeMessages.quote(draft.replyTo, on: message)
        return [.text(message)]

    case .attachments(let tiles, let caption):
        return ComposeMessages.batch(tiles, caption: caption, replyTo: draft.replyTo, context: context)
            .map { .media($0) }

    case .voiceNote(let file, let contentType):
        guard let message = ComposeMessages.mediaMessage(file, contentType: contentType, context: context)
        else { return [] }
        var metadata = message.metaData ?? [:]
        metadata[ComposeMessages.audioTypeKey] = ComposeMessages.audioTypeVoiceNote
        message.metaData = metadata
        ComposeMessages.quote(draft.replyTo, on: message)
        return [.media(message)]

    case .sticker(let url, let name, let pushNotificationMessage):
        return [.custom(ComposeMessages.stickerMessage(url: url, name: name,
                                                       pushNotificationMessage: pushNotificationMessage,
                                                       replyTo: draft.replyTo, context: context))]
    }
}

/// The building blocks of ``composeMessages(from:context:)``, which the store's
/// `createTextMessage` / `createMediaMessage` share, so the two cannot disagree.
enum ComposeMessages {

    /// `UIKitConstants.JSONKeys.AUDIO_TYPE` / `AUDIO_TYPE_VOICE_NOTE` / `BATCH_ID`.
    static let audioTypeKey = "audioType"
    static let audioTypeVoiceNote = "voice_note"
    static let batchIdKey = "batchId"
    /// `UIKitConstants.MessageType.EXTENSION_STICKER`.
    static let stickerType = "extension_sticker"

    /// Android's `createTextMessage` (VM:944-951): nothing when blank; the trimmed text;
    /// the thread when > -1.
    static func textMessage(_ text: String, context: ComposerContext) -> TextMessage? {
        guard !KotlinText.isBlank(text) else { return nil }
        let message = TextMessage(receiverUid: context.receiverId, text: KotlinText.trim(text),
                                  receiverType: receiverType(context.receiverType))
        if context.parentMessageId > -1 { message.parentMessageId = context.parentMessageId }
        return message
    }

    /// Android's `createMediaMessage` (VM:960-973): nothing when the file is missing or
    /// empty; the thread when > -1.
    static func mediaMessage(_ file: URL, contentType: String, context: ComposerContext) -> MediaMessage? {
        guard fileHasBytes(file) else { return nil }
        let message = MediaMessage(receiverUid: context.receiverId, fileurl: file.absoluteString,
                                   messageType: messageType(contentType),
                                   receiverType: receiverType(context.receiverType))
        if context.parentMessageId > -1 { message.parentMessageId = context.parentMessageId }
        return message
    }

    /// Android's quote (VM:987-990): the replied-to message and its id, unconditionally.
    static func quote(_ replyTo: BaseMessage?, on message: BaseMessage) {
        guard let replyTo else { return }
        message.quotedMessage = replyTo
        message.quotedMessageId = replyTo.id
    }

    /// Android's `sendStagedAttachments` message building (VM:1286-1325).
    static func batch(_ tiles: [AttachmentUploadTile], caption: String?, replyTo: BaseMessage?,
                      context: ComposerContext) -> [MediaMessage] {
        if tiles.isEmpty || tiles.contains(where: { $0.status != .done }) { return [] }
        if !tiles.contains(where: { $0.attachment != nil }) { return [] }

        let buckets = buckets(tiles, context: context)
        let batchId = context.batchId ?? UUID().uuidString
        let batchSize = buckets.count
        let trimmedCaption = caption.map(KotlinText.trim).flatMap { $0.isEmpty ? nil : $0 }

        return buckets.enumerated().map { index, bucket in
            let message = MediaMessage(receiverUid: context.receiverId, fileurl: nil,
                                       messageType: messageType(bucket.type),
                                       receiverType: receiverType(context.receiverType))
            message.attachments = bucket.attachments
            // Caption lives on the last message of the batch only.
            if index == batchSize - 1, let trimmedCaption { message.caption = trimmedCaption }
            if context.parentMessageId > -1 { message.parentMessageId = context.parentMessageId }
            // The quoted reply is attached to the first message only.
            if index == 0 { quote(replyTo, on: message) }
            if batchSize > 1 {
                var metadata = message.metaData ?? [:]
                metadata[batchIdKey] = batchId
                message.metaData = metadata
            }
            return message
        }
    }

    /// Android's `buildBatchBuckets` (VM:1396-1409): one bucket per kind in the fixed order
    /// image → video → audio → file, by the tile's category (the picker it came through),
    /// dropping empty buckets and tiles of any other category.
    static func buckets(_ tiles: [AttachmentUploadTile],
                        context: ComposerContext) -> [(type: String, attachments: [Attachment])] {
        ["image", "video", "audio", "file"].compactMap { type in
            let attachments = tiles.filter { $0.category == type }.compactMap { tile -> Attachment? in
                guard let value = tile.attachment else { return nil }
                return context.attachments[tile.fileId] ?? sdkAttachment(value)
            }
            return attachments.isEmpty ? nil : (type, attachments)
        }
    }

    /// Android's `sendStickerMessage` message building (VM:1497-1540).
    static func stickerMessage(url: String, name: String, pushNotificationMessage: String,
                               replyTo: BaseMessage?, context: ComposerContext) -> CustomMessage {
        let message = CustomMessage(receiverUid: context.receiverId,
                                    receiverType: receiverType(context.receiverType),
                                    customData: ["sticker_url": url, "sticker_name": name],
                                    type: stickerType)
        message.updateConversation = true
        message.metaData = ["incrementUnreadCount": true, "pushNotification": pushNotificationMessage]
        if context.parentMessageId > -1 { message.parentMessageId = context.parentMessageId }
        if let replyTo {
            let quotedMessageId = quotedMessageId(replyTo, user: context.user, group: context.group)
            // Only quoted when it belongs to this conversation and this thread.
            if quotedMessageId > -1, replyTo.parentMessageId == message.parentMessageId {
                message.quotedMessageId = quotedMessageId
                message.quotedMessage = replyTo
            }
        }
        return message
    }

    /// Android's `getQuotedMessageId` (VM:1579-1597): the message's id when it belongs to
    /// the chat's user or group, else -1.
    static func quotedMessageId(_ quoted: BaseMessage, user: User?, group: Group?) -> Int {
        guard let receiver = quoted.receiver else { return -1 }
        if let user, receiver is User {
            let isCorrectConversation = quoted.conversationId.split(separator: "_", omittingEmptySubsequences: false)
                .contains { String($0) == user.uid }
            return isCorrectConversation ? quoted.id : -1
        }
        if let group, let receiverGroup = receiver as? Group {
            return receiverGroup.guid == group.guid ? quoted.id : -1
        }
        return -1
    }

    // MARK: - SDK spelling

    static func receiverType(_ type: String) -> CometChat.ReceiverType {
        type == "group" ? .group : .user
    }

    /// Android puts the content type in the message's `type` string. The iOS SDK's type is
    /// an enum, so a message type (`image`, `video`, `audio`, `file`) maps to its case and
    /// anything else — a MIME type, which the View toolkit passes for image, video and
    /// audio picks (KT:2884-2904) — by its prefix, as a tile's category is.
    static func messageType(_ contentType: String) -> CometChat.MessageType {
        switch contentType {
        case "image": .image
        case "video": .video
        case "audio": .audio
        case "file": .file
        default:
            switch defaultAttachmentCategory(contentType) {
            case "image": .image
            case "video": .video
            case "audio": .audio
            default: .file
            }
        }
    }

    static func fileHasBytes(_ file: URL) -> Bool {
        guard file.isFileURL,
              let size = try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize
        else { return false }
        return size > 0
    }

    static func sdkAttachment(_ value: UploadedAttachment) -> Attachment {
        Attachment(fileName: value.fileName, fileExtension: value.fileExtension,
                   fileMimeType: value.fileMimeType, fileUrl: value.fileUrl)
    }
}
