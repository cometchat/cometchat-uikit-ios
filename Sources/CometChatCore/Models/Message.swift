import Foundation

// L1 value types for the message list (plan §3, CometChatCore.md §1). No SDK types, no UI
// framework: a bubble renders from these alone, which is what makes it storybook-able.
//
// Names never collide with `CometChatSDK` — the SDK owns `BaseMessage`, `TextMessage`,
// `MediaMessage`, `Reaction`, `MessageReceipt` and `ReactionEvent`.

/// A message's server id. `0` until the server has acknowledged a send; a pending message is
/// identified by its `muid` instead.
public typealias MessageID = Int

// MARK: - Kind

/// What a message is, as the SDK's category and type strings — Android's `"category_type"`
/// factory key (`BubbleFactory.kt`) without the stringly-typed concatenation.
///
/// Built from the SDK's own `MessageCategory` / `MessageType` wire names plus the extension
/// types both UI Kits use. An unknown pair is a valid kind: it falls to the unsupported
/// bubble (state 25), never to a crash (bubbles.md §1).
public struct MessageKind: Hashable, Sendable {
    /// The SDK category: `message`, `action`, `call`, `custom`, `interactive`, `agentic`, `card`.
    public let category: String
    /// The SDK type, or an extension type such as `extension_poll`.
    public let type: String

    public init(category: String, type: String) {
        self.category = category
        self.type = type
    }

    public static let text = MessageKind(category: "message", type: "text")
    public static let image = MessageKind(category: "message", type: "image")
    public static let video = MessageKind(category: "message", type: "video")
    public static let audio = MessageKind(category: "message", type: "audio")
    /// An audio message whose metadata marks it a voice note (`audioType == "voice_note"`, or the
    /// legacy `voiceNote == true`). The SDK has no such type: the mapper decides it once, so no
    /// bubble re-derives it (bubbles.md B7).
    public static let voiceNote = MessageKind(category: "message", type: "voice_note")
    public static let file = MessageKind(category: "message", type: "file")
    public static let groupAction = MessageKind(category: "action", type: "groupMember")
    public static let audioCall = MessageKind(category: "call", type: "audio")
    public static let videoCall = MessageKind(category: "call", type: "video")
    public static let meeting = MessageKind(category: "custom", type: "meeting")
    public static let sticker = MessageKind(category: "custom", type: "extension_sticker")
    public static let poll = MessageKind(category: "custom", type: "extension_poll")
    public static let document = MessageKind(category: "custom", type: "extension_document")
    public static let whiteboard = MessageKind(category: "custom", type: "extension_whiteboard")
    public static let card = MessageKind(category: "card", type: "card")
    public static let aiAssistant = MessageKind(category: "agentic", type: "assistant")

    /// Centred, chrome-less rows: group actions and call actions (Android: `CATEGORY_ACTION`,
    /// `CATEGORY_CALL`).
    public var isCentred: Bool { category == "action" || category == "call" }
}

// MARK: - Alignment

/// Where a row sits. Semantic rather than left / right, so right-to-left is the layout
/// direction's concern, not the enum's (plan §3.3).
public enum MessageAlignment: CaseIterable, Hashable, Sendable {
    case incoming, outgoing, centred

    /// Android's `getMessageAlignment` (`MessageListUtils.kt:22`), total: action and call
    /// categories are centred; a sender whose uid equals the logged-in user's is outgoing;
    /// everything else is incoming.
    ///
    /// The comparison is Kotlin's `sender?.uid == currentUser?.uid`, copied: a message with
    /// no sender while nobody is logged in compares `nil == nil` and is outgoing
    /// (android-bugs.md L75).
    public static func of(category: String, senderUID: String?, currentUserUID: String?) -> MessageAlignment {
        if category == "action" || category == "call" { return .centred }
        if senderUID == currentUserUID { return .outgoing }
        return .incoming
    }

    /// The formatters' alignment (`FormattingBubbleAlignment`, Android's
    /// `UIKitConstants.MessageBubbleAlignment`).
    public var formatting: FormattingBubbleAlignment {
        switch self {
        case .incoming: .left
        case .outgoing: .right
        case .centred: .center
        }
    }
}

// MARK: - Content

/// One file on a message — Android's SDK `Attachment` fields, as values.
public struct ChatAttachment: Hashable, Sendable {
    /// Where the file lives; `nil` while it is uploading.
    public let url: URL?
    public let fileName: String
    public let fileExtension: String
    public let mimeType: String
    /// Bytes; `0` when the SDK does not say.
    public let size: Int

    public init(url: URL?, fileName: String, fileExtension: String = "", mimeType: String, size: Int = 0) {
        self.url = url
        self.fileName = fileName
        self.fileExtension = fileExtension
        self.mimeType = mimeType
        self.size = size
    }
}

/// One reaction on a message: the emoji, how many reacted with it, and whether the
/// logged-in user is one of them (the SDK's `ReactionCount`).
public struct ChatReaction: Hashable, Sendable {
    public let emoji: String
    public let count: Int
    public let reactedByMe: Bool

    public init(emoji: String, count: Int, reactedByMe: Bool) {
        self.emoji = emoji
        self.count = count
        self.reactedByMe = reactedByMe
    }
}

/// A custom message's data, decoded to values so a custom bubble needs no SDK object. The raw
/// message stays reachable through the store (`sdkMessage(for:)`).
public struct CustomPayload: Hashable, Sendable {
    /// The custom type, e.g. `extension_poll` or an integrator's own.
    public let customType: String
    public let data: [String: SuggestionItem.DataValue]

    public init(customType: String, data: [String: SuggestionItem.DataValue]) {
        self.customType = customType
        self.data = data
    }
}

/// The quoted message a reply carries — what the bubble's reply slot shows. Built by the
/// mapper from Android's `resolveMessageContent` (`CometChatMessagePreview.kt:201-260`), which
/// is **not** the composer's reply preview (CometChatCore.md §5.1).
public struct QuotedMessage: Equatable, Sendable {
    public let messageID: MessageID
    /// The quoted sender's name, or "You" for our own.
    public let title: String
    /// One line; formats as `RichTextFormatsAttribute` runs.
    public let subtitle: AttributedString
    /// The glyph before the subtitle — v5's message-preview glyphs, shared with the composer.
    public let glyph: ComposerMessagePreview.TypeGlyph?
    public let isDeleted: Bool

    public init(messageID: MessageID, title: String, subtitle: AttributedString,
                glyph: ComposerMessagePreview.TypeGlyph? = nil, isDeleted: Bool = false) {
        self.messageID = messageID
        self.title = title
        self.subtitle = subtitle
        self.glyph = glyph
        self.isDeleted = isDeleted
    }
}

/// A moderated message's state (state 21). Model richness, not `isDisapproved`.
public enum ModerationVerdict: CaseIterable, Hashable, Sendable {
    case pending, approved, disapproved
}

/// A message sent as part of a multi-attachment batch (state 27): which batch, its position,
/// and the batch size.
public struct BatchMembership: Hashable, Sendable {
    public let id: String
    public let index: Int
    public let size: Int

    public init(id: String, index: Int, size: Int) {
        self.id = id
        self.index = index
        self.size = size
    }
}

/// Every string a bubble shows about a message, produced by the mapper — a factory holds no
/// string of its own (bubbles.md B9), so the two toolkits cannot disagree on wording. Each
/// is `nil` when it does not apply. Grows additively as the bubble branches land.
public struct MessageText: Equatable, Sendable {
    /// The sender's display name, shown above an incoming bubble in a group.
    public let senderName: String?
    /// The deleted-message line.
    public let tombstone: String?
    /// The "edited" marker.
    public let edited: String?
    /// "1 reply" / "N replies", per toolkit (android-bugs.md L19).
    public let replyCount: String?
    /// A group action's sentence ("Priya added Kabir") or a call's status line.
    public let action: String?
    /// The moderation notice under a disapproved message.
    public let moderationNotice: String?
    /// The legacy image bubble's failed load, with `enableMultipleAttachments` off — Compose's
    /// hardcoded "Failed to load" (`CometChatImageBubble.kt:379`), per toolkit (android-bugs.md L19).
    public let mediaLoadFailed: String?
    /// A sticker's failed load, per toolkit: Compose's hardcoded "Failed to load sticker"
    /// (`StickerMessage.composeLoadFailed`; android-bugs.md L162); none for the Kotlin toolkit.
    public let stickerLoadFailed: String?
    /// A meeting's title, per toolkit: Compose's `customData.title` or hardcoded English, Kotlin's
    /// non-empty title or the localised default (`MeetCall.composeTitle` / `.viewTitle`; L156).
    public let meetingTitle: String?
    /// A meeting's date, `dd MMM, hh:mm a` (`MeetCall.dateText`; L157) — the bubble's subtitle.
    public let meetingDate: String?
    /// A collaborative document's or whiteboard's title, subtitle and button, per toolkit: Compose's
    /// text localised only when it equals an English default, Kotlin's with localised defaults
    /// (`CollaborativeMessage.composeContent` / `.viewContent`; android-bugs.md L19, L171).
    public let collaborativeTitle: String?
    public let collaborativeSubtitle: String?
    public let collaborativeButton: String?
    /// The label over a translation, per toolkit: Compose's hardcoded "Translated message"
    /// (`CometChatTextBubble.kt:373`; android-bugs.md L19), Kotlin's localised
    /// `cometchat_text_translated` (`res/layout/cometchat_text_bubble.xml:150`). `nil` with no
    /// ``ChatMessage/translatedText``.
    public let translated: String?

    public init(senderName: String? = nil, tombstone: String? = nil, edited: String? = nil,
                replyCount: String? = nil, action: String? = nil, moderationNotice: String? = nil,
                mediaLoadFailed: String? = nil, stickerLoadFailed: String? = nil,
                meetingTitle: String? = nil, meetingDate: String? = nil,
                collaborativeTitle: String? = nil, collaborativeSubtitle: String? = nil,
                collaborativeButton: String? = nil, translated: String? = nil) {
        self.senderName = senderName
        self.tombstone = tombstone
        self.edited = edited
        self.replyCount = replyCount
        self.action = action
        self.moderationNotice = moderationNotice
        self.mediaLoadFailed = mediaLoadFailed
        self.stickerLoadFailed = stickerLoadFailed
        self.meetingTitle = meetingTitle
        self.meetingDate = meetingDate
        self.collaborativeTitle = collaborativeTitle
        self.collaborativeSubtitle = collaborativeSubtitle
        self.collaborativeButton = collaborativeButton
        self.translated = translated
    }

    public static let none = MessageText()
}

// MARK: - The message

/// The one value every bubble receives (CometChatCore.md §1.1).
public struct ChatMessage: Identifiable, Equatable, Sendable {
    // Identity
    public let id: MessageID
    /// The client's id for a send, set before the server answers; how an optimistic row is
    /// matched to its echo (dedup `muid` first, then `id` — plan D2).
    public let muid: String?
    public let kind: MessageKind
    /// The conversation the message belongs to (the SDK's conversation id).
    public let conversationID: String
    /// The thread parent's id; `nil` in the main list.
    public let parentMessageID: MessageID?

    // Who and when
    public let sender: ChatUser
    public let sentAt: Date
    public let editedAt: Date?
    public let deletedAt: Date?

    // Receipts
    /// `nil` on an incoming message: receipts are sender-side only.
    public let receipt: ReceiptState?
    /// Why a send failed, when `receipt == .failed`.
    public let sendFailure: CometChatError?
    /// The SDK's timestamps behind the receipt, carried forward across replacements (§4.2).
    public let deliveredAt: Date?
    public let readAt: Date?

    // Content
    public let text: String?
    public let mentions: [CometChatMention]
    public let attachments: [ChatAttachment]
    public let custom: CustomPayload?

    // Threading
    public let replyCount: Int
    public let quoted: QuotedMessage?
    /// The server's flag on fetched copies, then the Kit's mirrors (plan D9).
    public let threadSubscribed: Bool

    // Pin and save (plan D10); `nil` is the SDK's `0` sentinel.
    public let pinnedAt: Date?
    /// The uid of whoever pinned it.
    public let pinnedBy: String?
    public let savedAt: Date?

    // Social, moderation, batching
    public let reactions: [ChatReaction]
    public let moderation: ModerationVerdict?
    public let batch: BatchMembership?

    /// The mapper's strings for this message.
    public let strings: MessageText

    /// A call message's status and direction (bubbles.md §4.8); on a meeting, who started it —
    /// its sender — with no status (§4.9, `meetCallType`); `nil` on every other kind.
    public let call: ChatCall?
    /// A media message's attachments as the SDK holds them, and its thumbnail (bubbles.md B3,
    /// §4.2) — what the legacy media bubbles and the grid's first tile read. `nil` on other
    /// messages and in fixtures that need only ``attachments``.
    public let media: MessageMedia?
    /// A poll's results — the polls extension's `metadata.@injected.extensions.polls.results`
    /// (bubbles.md §4.11, `PollMessage.extract`); `nil` on every other kind and when none are injected.
    public let pollResults: PollResults?
    /// A collaborative message's extension entries — `metadata.@injected.extensions`' `whiteboard` and
    /// `document` (bubbles.md §4.12, `CollaborativeMessage.extensionLink`); `nil` on every other kind
    /// and when the metadata injects no extensions.
    public let collaborativeExtensions: CollaborativeExtensions?
    /// The SDK's `receiverType == .group` — Compose's `isGroupMessage` (`CometChatMessageBubble.kt:378`),
    /// which keeps an AI reply's container filled in a group (``AIAssistantReply/drawsClearContainer(_:)``).
    public let isGroupMessage: Bool
    /// An `agentic` / `assistant` message's elements, or the streaming placeholder's state
    /// (bubbles.md §4.15); `nil` on every other kind. An AI message the mapper sent without one
    /// draws its ``text``, as Compose's empty-elements fallback does.
    public let assistant: AIAssistantReply?
    /// The message-translation extension's result — `metadata.translated_message`, which the store's
    /// Translate option writes (Android VM `translateMessage`, `:1067-1122`); `nil` when untranslated.
    public let translatedText: String?
    /// The link-preview extension's first link, per toolkit (android-bugs.md L12): Compose reads the
    /// key `linkPreview`, which the extension never writes, so the SwiftUI mapper never finds one;
    /// Kotlin reads `link-preview` (`textbubble/CometChatTextBubble.kt:316-345`). Text messages only.
    public let linkPreview: LinkPreview?

    public init(id: MessageID, muid: String? = nil, kind: MessageKind, conversationID: String,
                parentMessageID: MessageID? = nil, sender: ChatUser, sentAt: Date,
                editedAt: Date? = nil, deletedAt: Date? = nil,
                receipt: ReceiptState? = nil, sendFailure: CometChatError? = nil,
                deliveredAt: Date? = nil, readAt: Date? = nil,
                text: String? = nil, mentions: [CometChatMention] = [],
                attachments: [ChatAttachment] = [], custom: CustomPayload? = nil,
                replyCount: Int = 0, quoted: QuotedMessage? = nil, threadSubscribed: Bool = false,
                pinnedAt: Date? = nil, pinnedBy: String? = nil, savedAt: Date? = nil,
                reactions: [ChatReaction] = [], moderation: ModerationVerdict? = nil,
                batch: BatchMembership? = nil, strings: MessageText = .none, call: ChatCall? = nil,
                media: MessageMedia? = nil, pollResults: PollResults? = nil,
                collaborativeExtensions: CollaborativeExtensions? = nil, isGroupMessage: Bool = false,
                 assistant: AIAssistantReply? = nil, translatedText: String? = nil,
                 linkPreview: LinkPreview? = nil) {
        self.id = id; self.muid = muid; self.kind = kind; self.conversationID = conversationID
        self.parentMessageID = parentMessageID; self.sender = sender; self.sentAt = sentAt
        self.editedAt = editedAt; self.deletedAt = deletedAt
        self.receipt = receipt; self.sendFailure = sendFailure
        self.deliveredAt = deliveredAt; self.readAt = readAt
        self.text = text; self.mentions = mentions; self.attachments = attachments; self.custom = custom
        self.replyCount = replyCount; self.quoted = quoted; self.threadSubscribed = threadSubscribed
        self.pinnedAt = pinnedAt; self.pinnedBy = pinnedBy; self.savedAt = savedAt
        self.reactions = reactions; self.moderation = moderation; self.batch = batch
        self.strings = strings
        self.call = call
        self.media = media
        self.pollResults = pollResults
        self.collaborativeExtensions = collaborativeExtensions
        self.isGroupMessage = isGroupMessage
        self.assistant = assistant
        self.translatedText = translatedText
        self.linkPreview = linkPreview
    }

    public var isDeleted: Bool { deletedAt != nil }
    public var isPinned: Bool { pinnedAt != nil }
    public var isSaved: Bool { savedAt != nil }
    /// Compose's call-row type for a call message — `nil` on every other kind. A call the mapper
    /// sent without facts reads as Compose reads an unknown status from someone else: incoming.
    public var callActionType: CallActionType? {
        guard kind.category == "call" else { return nil }
        return CallActionType.of(isVideo: kind == .videoCall, status: call?.status,
                                 initiatedByMe: call?.initiatedByMe ?? false)
    }

    /// The chronological sort key, `(sentAt, id)` — `sentAt` alone is not total (plan §3.1).
    public static func chronological(_ a: ChatMessage, _ b: ChatMessage) -> Bool {
        (a.sentAt, a.id) < (b.sentAt, b.id)
    }
}

// MARK: - Entries

/// A day boundary in the list, with its label already resolved (CometChatCore.md §2).
public struct DateSeparator: Hashable, Sendable {
    /// The start of the day, in the calendar the entries were built with.
    public let day: Date
    public let label: String

    public init(day: Date, label: String) {
        self.day = day
        self.label = label
    }
}

/// One row of the list: a message or a separator. Separators are list members with identity,
/// so they are entries, not decorations (plan §3.2).
public enum MessageListEntry: Identifiable, Equatable, Sendable {
    case message(ChatMessage)
    case dateSeparator(DateSeparator)
    case unreadSeparator

    /// Stable across refetches: a message by its server id, or by its `muid` before it has
    /// one; a separator by its day.
    public var id: String {
        switch self {
        case .message(let m): m.id != 0 ? "m\(m.id)" : "u\(m.muid ?? "")"
        case .dateSeparator(let d): "d\(Int(d.day.timeIntervalSince1970))"
        case .unreadSeparator: "unread"
        }
    }

    public var message: ChatMessage? {
        if case .message(let m) = self { return m }
        return nil
    }
}

// MARK: - State

public enum PaginationDirection: CaseIterable, Hashable, Sendable {
    case older, newer
}

/// Why the list shows its error state (state 3): an older-page fetch, first or later, or a
/// jump to a message — the only two failures that reach it (CometChatCore.md §4, L25).
public struct MessageListError: Error, Equatable, Sendable {
    public enum Source: Hashable, Sendable { case olderPage, jump }
    public let source: Source
    public let error: CometChatError

    public init(source: Source, error: CometChatError) {
        self.source = source
        self.error = error
    }
}

/// The list's state (plan §4). Loaded-but-empty and empty-with-rows are unrepresentable,
/// which Android's data-less four-case `MessageListUIState` admits.
public enum MessageListState: Equatable, Sendable {
    case loading
    case populated([MessageListEntry], hasOlder: Bool, hasNewer: Bool)
    case paginating([MessageListEntry], direction: PaginationDirection)
    case empty
    case error(MessageListError)

    /// The rows on screen, whatever the state.
    public var entries: [MessageListEntry] {
        switch self {
        case .populated(let e, _, _), .paginating(let e, _): e
        case .loading, .empty, .error: []
        }
    }
}

// MARK: - Link preview

/// The link-preview extension's first link — `metadata.@injected.extensions.<key>.links[0]`, read as
/// both Android toolkits read it (`optString` with `""` for the three texts, `null` for the two images).
public struct LinkPreview: Hashable, Sendable {
    public let title: String
    public let description: String
    public let url: String
    public let imageURL: String?
    public let faviconURL: String?

    public init(title: String, description: String, url: String, imageURL: String? = nil, faviconURL: String? = nil) {
        self.title = title
        self.description = description
        self.url = url
        self.imageURL = imageURL
        self.faviconURL = faviconURL
    }
}
