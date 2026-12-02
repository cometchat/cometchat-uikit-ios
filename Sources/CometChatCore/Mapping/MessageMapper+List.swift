import Foundation
import CometChatSDK

// SDK ⇢ `ChatMessage`, for the message list (CometChatCore.md §5): the single place a
// `BaseMessage` becomes the value every bubble renders. Every "what does this text say" decision
// is made here, per toolkit where the two Android toolkits disagree (bubbles.md B9,
// android-bugs.md L19): the SwiftUI toolkit takes Compose's text, the UIKit toolkit Kotlin's.
//
// Behaviour is Android v6's at ff3d94b42 — the Compose and Kotlin readings each field cites.

/// Which Android toolkit the list's strings follow — Compose for the SwiftUI toolkit, the Kotlin
/// View toolkit for the UIKit one (android-bugs.md, "Toolkit mapping").
public enum MessageListToolkit: Hashable, Sendable {
    case swiftUI
    case uiKit
}

extension MessageMapper {

    /// What the list's mapping needs beyond the message.
    struct ListContext {
        /// The logged-in user — alignment, receipts, "You", call direction.
        var currentUserUID: String?
        var toolkit: MessageListToolkit = .swiftUI
        /// The list's text formatters — the quoted message runs them (`DefaultReplyView`,
        /// `InternalContentRenderer.kt:2022-2055`).
        var formatters: [any CometChatTextFormatter] = []
        /// The mention-all id the mentions formatter matches; `nil` when mention-all is disabled.
        var mentionAllID: String? = "all"
        /// The streaming placeholders' block lists, by run id — the store folds each run's events
        /// into these (plan §2.3).
        var streams: [Int: AIAssistantStream] = [:]
        var locale: Locale = .current
        var timeZone: TimeZone = .current
    }

    // MARK: - The message

    /// `message` as the list renders it.
    @MainActor
    static func chatMessage(_ message: BaseMessage, _ context: ListContext) -> ChatMessage {
        let kind = kind(of: message)
        let metadata = message.metaData
        let sender = message.sender.map(UserMapper.map) ?? ChatUser(id: "", name: "")
        let alignment = MessageAlignment.of(category: kind.category, senderUID: message.sender?.uid,
                                            currentUserUID: context.currentUserUID)
        let text = text(of: message)
        let custom = customPayload(of: message)
        let media = (message as? MediaMessage).map(messageMedia)
        let extensions = injectedExtensions(metadata)
        let collaborative = collaborativeExtensions(extensions)
        let call = chatCall(message, kind: kind, currentUserUID: context.currentUserUID)
        // Both bubbles read the translation and the link preview off a text message only
        // (`CometChatTextBubble.kt`; Kotlin `textbubble/CometChatTextBubble.kt:316-360`).
        let isText = message is TextMessage
        let translated = isText ? nonEmptyString(metadata?[Self.translatedMessageKey]) : nil
        let moderation = moderationVerdict(message)

        let draft = ChatMessage(
            id: message.id,
            muid: message.muid.isEmpty ? nil : message.muid,
            kind: kind,
            conversationID: message.conversationId,
            parentMessageID: message.parentMessageId > 0 ? message.parentMessageId : nil,
            sender: sender,
            sentAt: Date(timeIntervalSince1970: TimeInterval(message.sentAt)),
            editedAt: date(message.editedAt),
            deletedAt: date(message.deletedAt),
            receipt: receipt(message, currentUserUID: context.currentUserUID),
            sendFailure: sendFailure(metadata),
            deliveredAt: date(message.deliveredAt),
            readAt: date(message.readAt),
            text: text,
            mentions: text.map { mentions(in: $0, mentionedUsers: message.mentionedUsers,
                                          mentionAllID: context.mentionAllID) } ?? [],
            attachments: media?.resolvedAttachments ?? [],
            custom: custom,
            replyCount: message.replyCount,
            quoted: message.quotedMessage.map {
                quotedMessage(from: $0, formatters: context.formatters, alignment: alignment.formatting,
                              currentUserUID: context.currentUserUID)
            },
            threadSubscribed: message.threadSubscribed,
            pinnedAt: date(message.pinnedAt),
            pinnedBy: message.pinnedBy.isEmpty ? nil : message.pinnedBy,
            savedAt: date(message.savedAt),
            reactions: message.reactions.map {
                ChatReaction(emoji: $0.reaction, count: $0.count, reactedByMe: $0.reactedByMe)
            },
            moderation: moderation,
            batch: batch(metadata),
            call: call,
            media: media,
            pollResults: kind == .poll ? pollResults(extensions) : nil,
            collaborativeExtensions: (kind == .document || kind == .whiteboard) ? collaborative : nil,
            isGroupMessage: message.receiverType == .group,
            assistant: assistant(message, streams: context.streams),
            translatedText: translated,
            linkPreview: isText ? linkPreview(extensions, toolkit: context.toolkit) : nil)
        // A group action's sentence is the SDK's own text — Compose's `message.message ?: ""`
        // (`CometChatActionBubble.kt:55-57`).
        let actionText = (message as? ActionMessage).map { $0.message ?? "" }
        return draft.replacing { $0.strings = strings(for: draft, actionText: actionText, context) }
    }

    /// `message` as a bubble outside the list draws it — the list's own mapping (``chatMessage(_:_:)``)
    /// for a host holding one SDK message: the connected `CometChatMessageBubble`, and the satellites
    /// that draw one (message information's inspected message, the thread header's parent; batch
    /// plan §2.1). `formatters` and `mentionAllID` are the effective ones, as the list resolves them.
    @MainActor
    package static func bubbleMessage(_ message: BaseMessage, currentUserUID: String?,
                                      formatters: [any CometChatTextFormatter], mentionAllID: String?,
                                      toolkit: MessageListToolkit = .swiftUI) -> ChatMessage {
        chatMessage(message, ListContext(currentUserUID: currentUserUID, toolkit: toolkit, formatters: formatters,
                                         mentionAllID: mentionAllID))
    }

    // MARK: - Kind

    /// The message's `(category, type)` — Android's wire names (`BaseMessage.category` / `.type`),
    /// with a voice note surfaced as ``MessageKind/voiceNote`` (bubbles.md B7).
    static func kind(of message: BaseMessage) -> MessageKind {
        let category = wireCategory(message)
        if let media = message as? MediaMessage, media.messageType == .audio, isVoiceNote(media.metaData) {
            return .voiceNote
        }
        return MessageKind(category: category, type: wireType(message))
    }

    /// Android's `message.category`.
    static func wireCategory(_ message: BaseMessage) -> String {
        switch message.messageCategory {
        case .message: "message"
        case .action: "action"
        case .call: "call"
        case .custom: "custom"
        case .interactive: "interactive"
        case .agentic: "agentic"
        case .card: "card"
        @unknown default: ""
        }
    }

    /// Android's `message.type`: a custom or interactive message's own type, a call's call type,
    /// an action's wire type, otherwise the SDK's message type by its wire name.
    static func wireType(_ message: BaseMessage) -> String {
        if let custom = message as? CustomMessage { return custom.type ?? "" }
        if let interactive = message as? InteractiveMessage { return interactive.type ?? "" }
        // A call's type is its message type (`.audio` / `.video`): the SDK's `callType` getter
        // force-unwraps a value only a parsed call has (`Call.swift:41-47`).
        if message is Call { return message.messageType == .video ? "video" : "audio" }
        if let action = message as? ActionMessage { return actionType(action) }
        return switch message.messageType {
        case .text: "text"
        case .image: "image"
        case .video: "video"
        case .audio: "audio"
        case .file: "file"
        case .custom: "custom"
        case .groupMember: "groupMember"
        case .assistant: "assistant"
        case .toolResult: "tool_result"
        case .toolArguments: "tool_arguments"
        case .card: "card"
        @unknown default: ""
        }
    }

    /// An action's `type` as the server sent it — Android's `message.type`, a plain string. The
    /// server sends a group-member action as `groupMember` and an action on a message (edited,
    /// deleted, pinned, saved…) as `message`. `CometChat.MessageType` has no `message` case, so the
    /// SDK leaves such an action's message type unset, and its `messageType` getter force-unwraps
    /// it (`BaseMessage.swift:118-125`, `ActionMessage.swift:147-149`): never read it for an action.
    /// An action built on the device has no payload; its own action says which kind it is.
    static func actionType(_ action: ActionMessage) -> String {
        if let wire = action.rawMessage?["type"] as? String { return wire }
        return switch action.action {
        case .messageEdited?, .messageDeleted?: "message"
        default: "groupMember"
        }
    }

    /// Compose's `isVoiceNote` (`MultiAttachmentBubbleUtils.kt:164-169`): `metadata.audioType ==
    /// "voice_note"`, else the legacy `metadata.voiceNote`, read as org.json's `optBoolean` — a JSON
    /// `true` or the string "true" in any case.
    static func isVoiceNote(_ metadata: [String: Any]?) -> Bool {
        guard let metadata else { return false }
        if metadata["audioType"] as? String == "voice_note" { return true }
        return optBoolean(metadata["voiceNote"])
    }

    // MARK: - Content

    /// A text message's text, a media message's caption, an AI or card message's text.
    static func text(of message: BaseMessage) -> String? {
        switch message {
        case let text as TextMessage: text.text
        case let media as MediaMessage: media.caption
        case let assistant as AIAssistantMessage: assistant.text
        case let card as CardMessage: card.text
        default: nil
        }
    }

    /// A custom message's `customData` and type; a card message's `getCard()` under
    /// ``ChatCard/cardKey`` (bubbles.md §4.13).
    static func customPayload(of message: BaseMessage) -> CustomPayload? {
        if let custom = message as? CustomMessage {
            return CustomPayload(customType: custom.type ?? "",
                                 data: (custom.customData ?? [:]).mapValues(SuggestionUserJSON.value(from:)))
        }
        if let card = message as? CardMessage {
            var data: [String: SuggestionItem.DataValue] = [:]
            if let schema = card.getCard() { data[ChatCard.cardKey] = SuggestionUserJSON.value(from: schema) }
            return CustomPayload(customType: "card", data: data)
        }
        return nil
    }

    /// A media message's three attachment sources and the thumbnail (bubbles.md B3; Compose
    /// `resolveAttachments` / `thumbnailUrl`, `MultiAttachmentBubbleUtils.kt:117-143`, `:240-256`).
    static func messageMedia(_ message: MediaMessage) -> MessageMedia {
        let thumbnail = (injectedExtensions(message.metaData)?["thumbnail-generation"] as? [String: Any])?["url_medium"]
        return MessageMedia(attachments: (message.attachments ?? []).map(chatAttachment),
                            metadataAttachments: metadataAttachments(message.metaData),
                            attachment: message.attachment.map(chatAttachment),
                            thumbnailURL: MessageMedia.thumbnailURL(urlMedium: thumbnail.map(jsonText)),
                            localPath: nonEmptyString(message.metaData?["path"]))
    }

    static func chatAttachment(_ attachment: Attachment) -> ChatAttachment {
        ChatAttachment(url: attachment.fileUrl.isEmpty ? nil : URL(string: attachment.fileUrl),
                       fileName: attachment.fileName, fileExtension: attachment.fileExtension,
                       mimeType: attachment.fileMimeType, size: Int(attachment.fileSize))
    }

    /// `metadata.attachments[]` — each entry's `url`, `fileName`, `extension`, `mimeType` and `size`
    /// (`MultiAttachmentBubbleUtils.kt:123-143`); none when absent or malformed.
    static func metadataAttachments(_ metadata: [String: Any]?) -> [ChatAttachment] {
        guard let entries = metadata?["attachments"] as? [[String: Any]] else { return [] }
        return entries.map { json in
            let url = json["url"].map(jsonText) ?? ""
            return ChatAttachment(url: url.isEmpty ? nil : URL(string: url),
                                  fileName: json["fileName"].map(jsonText) ?? "",
                                  fileExtension: json["extension"].map(jsonText) ?? "",
                                  mimeType: json["mimeType"].map(jsonText) ?? "",
                                  size: optInt(json["size"]))
        }
    }

    /// Mentions in `text`, as the mentions formatter finds them for a bubble (`CometChatMentionsFormatter`
    /// `format`, CMF:435-542): mention-all tokens `<@all:ID>`, then `<@uid:X>` tokens for users in the
    /// message's `mentionedUsers` (bubbles.md B5).
    @MainActor
    static func mentions(in text: String, mentionedUsers: [User], mentionAllID: String?) -> [CometChatMention] {
        let ns = text as NSString
        let whole = NSRange(location: 0, length: ns.length)
        var result: [CometChatMention] = []
        if let mentionAllID {
            let pattern = CometChatMentionsFormatter.compile(
                CometChatMentionsFormatter.generateMentionAllRegexPattern("@", mentionAllID))
            for match in pattern.matches(in: text, range: whole) {
                result.append(CometChatMention(target: .all(id: mentionAllID),
                                               underlyingText: ns.substring(with: match.range),
                                               sourceRange: match.range.location..<NSMaxRange(match.range)))
            }
        }
        guard !mentionedUsers.isEmpty else { return result }
        let pattern = CometChatMentionsFormatter.compile(CometChatMentionsFormatter.defaultRegex("@"))
        for match in pattern.matches(in: text, range: whole) where match.numberOfRanges > 1 {
            let group = match.range(at: 1)
            let uid: String? = group.location == NSNotFound ? nil : ns.substring(with: group)
            guard let user = mentionedUsers.first(where: { javaEquals($0.uid, uid) }) else { continue }
            result.append(CometChatMention(target: .user(uid: uid ?? ""),
                                           underlyingText: ns.substring(with: match.range),
                                           data: SuggestionUserJSON.data(from: user),
                                           sourceRange: match.range.location..<NSMaxRange(match.range)))
        }
        return result
    }

    // MARK: - Receipts

    /// The receipt the row shows, or `nil` for none — Android's `shouldHideReceipt` then
    /// `getMessageReceipt` (Compose `MessageReceiptUtils.kt:27-108`; Kotlin's is identical).
    ///
    /// Hidden: a deleted message, no logged-in user or no sender; a `message` / `interactive`
    /// message not ours; any other category unless its metadata has `incrementUnreadCount` and it
    /// is ours. Otherwise: failed for a metadata `error` or a disapproved message; sending while the
    /// id is 0; then read, delivered, and sent (a `sentAt`, or a pending verdict); else sending.
    static func receipt(_ message: BaseMessage, currentUserUID: String?) -> ReceiptState? {
        guard message.deletedAt == 0, let currentUserUID, let sender = message.sender else { return nil }
        let category = wireCategory(message)
        if category == "message" || category == "interactive" || message.metaData?["incrementUnreadCount"] != nil {
            guard sender.uid == currentUserUID else { return nil }
        } else {
            return nil
        }
        if sendFailure(message.metaData) != nil { return .failed }
        let verdict = moderationVerdict(message)
        return receiptState(verdict: verdict, id: message.id, readAt: message.readAt,
                            deliveredAt: message.deliveredAt, sentAt: Double(message.sentAt))
    }

    /// `getReceipt` (`MessageReceiptUtils.kt:56-72`), given the facts.
    static func receiptState(verdict: ModerationVerdict?, id: MessageID, readAt: Double, deliveredAt: Double,
                             sentAt: Double) -> ReceiptState {
        if verdict == .disapproved { return .failed }
        if id == 0 { return .sending }
        if readAt != 0 { return .read }
        if deliveredAt != 0 { return .delivered }
        if sentAt > 0 || verdict == .pending { return .sent }
        return .sending
    }

    /// The failure the send recorded in the message's metadata — `error` non-empty, with its
    /// `errorCode` (`CometChatSession+Send.swift`, Android's `MessageReceiptUtils.kt:30-38` reads
    /// the same key).
    static func sendFailure(_ metadata: [String: Any]?) -> CometChatError? {
        guard let error = nonEmptyString(metadata?["error"]) else { return nil }
        return CometChatError(code: nonEmptyString(metadata?["errorCode"]) ?? "UNKNOWN", message: error)
    }

    /// A text or media message's moderation status; `nil` for every other message and for an
    /// unknown status (Compose `getModerationStatus`, `MessageReceiptUtils.kt:110-116`).
    static func moderationVerdict(_ message: BaseMessage) -> ModerationVerdict? {
        let status: String
        switch message {
        case let text as TextMessage: status = text.moderationStatus
        case let media as MediaMessage: status = media.moderationStatus
        default: return nil
        }
        switch status.lowercased() {
        case "pending": return .pending
        case "approved": return .approved
        case "disapproved": return .disapproved
        default: return nil
        }
    }

    // MARK: - Extensions and the rest

    /// `metadata.batchId` when non-empty (`MultiAttachmentBubbleUtils.kt:175-177`). The wire carries
    /// no position or size — Android groups by list adjacency (`MessageListEntries.batchPosition`) —
    /// so both are left 0.
    static func batch(_ metadata: [String: Any]?) -> BatchMembership? {
        guard let id = nonEmptyString(metadata?["batchId"]) else { return nil }
        return BatchMembership(id: id, index: 0, size: 0)
    }

    /// `metadata.@injected.extensions`.
    static func injectedExtensions(_ metadata: [String: Any]?) -> [String: Any]? {
        (metadata?["@injected"] as? [String: Any])?["extensions"] as? [String: Any]
    }

    /// The whiteboard and document entries, as the collaborative bubble reads them
    /// (`CometChatCollaborativeBubble.kt:451-481`); `nil` when nothing is injected.
    static func collaborativeExtensions(_ extensions: [String: Any]?) -> CollaborativeExtensions? {
        guard let extensions else { return nil }
        return CollaborativeExtensions(
            whiteboard: extensions[CollaborativeMessage.whiteboardExtension].map(SuggestionUserJSON.value(from:)),
            document: extensions[CollaborativeMessage.documentExtension].map(SuggestionUserJSON.value(from:)))
    }

    /// `polls.results` (`PollModels.kt:130-132`, `:216-226`): `total` and, per option key, `count`
    /// and the `voters` object's entries, sorted by uid — the SDK hands metadata over as an unordered
    /// dictionary, so the server's order is not recoverable (``PollResults/Option/voters``).
    static func pollResults(_ extensions: [String: Any]?) -> PollResults? {
        guard let results = (extensions?["polls"] as? [String: Any])?["results"] as? [String: Any] else { return nil }
        var options: [String: PollResults.Option] = [:]
        for (key, value) in (results["options"] as? [String: Any]) ?? [:] {
            guard let option = value as? [String: Any] else { continue }
            let voters = ((option["voters"] as? [String: Any]) ?? [:])
                .map { uid, info -> PollResults.Voter in
                    let fields = info as? [String: Any]
                    return PollResults.Voter(uid: uid, name: fields?["name"].map(jsonText),
                                             avatar: fields?["avatar"].map(jsonText))
                }
                .sorted { $0.uid < $1.uid }
            options[key] = PollResults.Option(count: optInt(option["count"]), voters: voters)
        }
        return PollResults(total: optInt(results["total"]), options: options)
    }

    /// The link-preview extension's first link under the toolkit's key — Compose's `linkPreview`
    /// (`CometChatTextBubble.kt:401`, `:419-437`), which the extension never writes (android-bugs.md
    /// L12), or Kotlin's `link-preview` (`textbubble/CometChatTextBubble.kt:316-345`).
    static func linkPreview(_ extensions: [String: Any]?, toolkit: MessageListToolkit) -> LinkPreview? {
        let key = toolkit == .swiftUI ? "linkPreview" : "link-preview"
        guard let links = (extensions?[key] as? [String: Any])?["links"] as? [[String: Any]],
              let first = links.first else { return nil }
        func text(_ field: String) -> String { first[field].map(jsonText) ?? "" }
        return LinkPreview(title: text("title"), description: text("description"), url: text("url"),
                           imageURL: first["image"].map(jsonText), faviconURL: first["favicon"].map(jsonText))
    }

    /// A call's status and direction (bubbles.md §4.8, `CallTypeUtils.kt:28-30`); a meeting's
    /// direction by its sender (§4.9, `CometChatMeetCallBubble.kt:327-336`); `nil` otherwise.
    static func chatCall(_ message: BaseMessage, kind: MessageKind, currentUserUID: String?) -> ChatCall? {
        if let call = message as? Call {
            let initiator = (call.callInitiator as? User)?.uid
            return ChatCall(status: storedCallStatus(call).flatMap(callStatus), initiatorUID: initiator,
                            currentUserUID: currentUserUID)
        }
        if kind == .meeting {
            return ChatCall(status: nil, initiatorUID: message.sender?.uid, currentUserUID: currentUserUID)
        }
        return nil
    }

    /// The call's status when it has one. The SDK's `callStatus` getter force-unwraps its backing
    /// value (`Call.swift:32-38`), which a call built locally — not parsed from the server — does not
    /// have, so it is read without the getter.
    static func storedCallStatus(_ call: Call) -> CometChat.callStatus? {
        Mirror(reflecting: call).children.first { $0.label == "_callStatus" }?.value as? CometChat.callStatus
    }

    static func callStatus(_ status: CometChat.callStatus) -> ChatCall.Status? {
        switch status {
        case .initiated: .initiated
        case .ongoing: .ongoing
        case .unanswered: .unanswered
        case .rejected: .rejected
        case .busy: .busy
        case .cancelled: .cancelled
        case .ended: .ended
        @unknown default: nil
        }
    }

    /// An AI assistant message's elements, or the streaming placeholder's state — the store's block
    /// list for its run when it has one, else a fresh stream carrying the placeholder's flags
    /// (`RUN_STARTED` in its metadata, `isStreamingInterrupted`).
    static func assistant(_ message: BaseMessage, streams: [Int: AIAssistantStream]) -> AIAssistantReply? {
        if let stream = message as? StreamMessage {
            let runID = stream.runId
            let started = (stream.metaData?[Self.aiAssistantEventTypeKey] as? String) == Self.runStarted
            var state = streams[runID] ?? AIAssistantStream(runID: runID)
            state.hasRunStarted = state.hasRunStarted || started
            state.isInterrupted = state.isInterrupted || stream.isStreamingInterrupted
            return AIAssistantReply(stream: state)
        }
        guard let assistant = message as? AIAssistantMessage else { return nil }
        return AIAssistantReply(elements: (assistant.getElements() ?? []).map(AIAssistantReply.element))
    }

    /// `ai_assistant_event_type` — Android's `UIKitConstants.AIConstants.AI_ASSISTANT_EVENT_TYPE`.
    static let aiAssistantEventTypeKey = "ai_assistant_event_type"
    /// `run_started` — `UIKitConstants.AIAssistantEventType.RUN_STARTED`.
    static let runStarted = "run_started"
    /// `translated_message` — the key the Translate option writes (VM `:1106`).
    static let translatedMessageKey = "translated_message"

    // MARK: - Strings

    /// Every string the bubbles show about `message`, per toolkit (bubbles.md B9).
    static func strings(for message: ChatMessage, actionText: String?, _ context: ListContext) -> MessageText {
        let compose = context.toolkit == .swiftUI
        var action: String?
        if message.kind.category == "call" {
            // One rule for both toolkits: iOS v5's (ENG-40715; android-bugs.md L311).
            action = callStatusText(isVideo: message.kind == .videoCall, status: message.call?.status,
                                    initiatedByMe: message.call?.initiatedByMe ?? false)
        }
        var meetingTitle: String?, meetingDate: String?
        if message.kind == .meeting {
            let video = MeetCall.isVideo(message.custom)
            meetingTitle = compose ? MeetCall.composeTitle(message.custom, isVideo: video)
                                   : MeetCall.viewTitle(message.custom, isVideo: video)
            meetingDate = MeetCall.dateText(message.sentAt, locale: context.locale, timeZone: context.timeZone)
        }
        var collaborative: CollaborativeContent?
        if message.kind == .document || message.kind == .whiteboard {
            collaborative = compose
                ? CollaborativeMessage.composeContent(kind: message.kind, custom: message.custom,
                                                      extensions: message.collaborativeExtensions)
                : CollaborativeMessage.viewContent(kind: message.kind, custom: message.custom,
                                                   extensions: message.collaborativeExtensions)
        }
        return MessageText(
            senderName: nil,
            tombstone: nil,
            edited: message.editedAt == nil ? nil : (compose ? composeEdited : CometChatStrings.edited),
            replyCount: message.replyCount > 0
                ? (compose ? composeReplyCount(message.replyCount) : CometChatStrings.threadReplyCount(message.replyCount))
                : nil,
            action: action ?? actionText,
            moderationNotice: message.moderation == .disapproved ? CometChatStrings.moderationBlockMessage : nil,
            mediaLoadFailed: compose && message.kind == .image ? composeFailedToLoad : nil,
            stickerLoadFailed: compose && message.kind == .sticker ? StickerMessage.composeLoadFailed : nil,
            meetingTitle: meetingTitle,
            meetingDate: meetingDate,
            collaborativeTitle: collaborative?.title,
            collaborativeSubtitle: collaborative?.subtitle,
            collaborativeButton: collaborative?.buttonText,
            translated: message.translatedText == nil ? nil : (compose ? composeTranslated : CometChatStrings.textTranslated))
    }

    /// Compose's hardcoded English, in every locale (android-bugs.md L19): "Edited"
    /// (`CometChatTextBubble.kt:257`), "Translated message" (`:373`), "Failed to load"
    /// (`CometChatImageBubble.kt:379`).
    static let composeEdited = "Edited"
    static let composeTranslated = "Translated message"
    static let composeFailedToLoad = "Failed to load"

    /// Compose's thread row: "1 Reply" / "N Replies" (`InternalContentRenderer.kt:1976-1980`; L19).
    static func composeReplyCount(_ count: Int) -> String {
        count == 1 ? "\(count) Reply" : "\(count) Replies"
    }

    /// The call row's label in both toolkits — iOS v5's rule, by the call's **status**
    /// (`CallingExtensionDecorator.getCallActionBubble`, 5.2.3; android-bugs.md L311):
    ///
    /// * `initiated`: "Outgoing Call" when we placed it, "Incoming Call" otherwise;
    /// * `unanswered`: "Missed Call"; `rejected`: "Call Rejected"; `cancelled`: "Call Cancelled";
    ///   `busy`: "Call Busy"; `ended`: "Call Ended"; `ongoing`: "Call accepted";
    /// * an unknown status: "Call Cancelled", as v5's `@unknown default`.
    ///
    /// Only `initiated` depends on who placed the call, and nothing depends on audio or video, so
    /// a cancelled call reads "Call Cancelled" to both people next to its "Outgoing Call" /
    /// "Incoming Call" row. Android labels the settled rows "Voice Call" / "Video Call" (View) or by
    /// direction (Compose) — not copied. The words are the conversation preview's, so both read alike.
    static func callStatusText(isVideo: Bool, status: ChatCall.Status?, initiatedByMe: Bool) -> String {
        let call = CometChatCoreStrings.call
        switch status {
        case .initiated:
            return "\(initiatedByMe ? CometChatCoreStrings.callOutgoing : CometChatCoreStrings.callIncoming) \(call)"
        case .unanswered: return "\(CometChatCoreStrings.callMissed) \(call)"
        case .rejected: return "\(call) \(CometChatCoreStrings.callRejected)"
        case .busy: return "\(call) \(CometChatCoreStrings.callBusy)"
        case .ended: return "\(call) \(CometChatCoreStrings.callEnded)"
        case .ongoing: return "\(call) \(CometChatCoreStrings.callAccepted)"
        case .cancelled, nil: return "\(call) \(CometChatCoreStrings.callCancelled)"
        }
    }

    // MARK: - The quoted message (CometChatCore.md §5.1)

    /// The reply slot's quote — Compose's `CometChatMessagePreview` title and `resolveMessageContent`
    /// (`CometChatMessagePreview.kt:78-89`, `:201-260`, custom types `:321-358`):
    ///
    /// * title: the sender's name, or "You" when the sender is the logged-in user — `sender?.uid !=
    ///   loggedInUid`, so no sender and no session is "You" too;
    /// * "This message was deleted" for any deleted message, whatever its type;
    /// * a text message: the formatters' bubble output as plain text, its markdown reduced to one line;
    /// * a media message: the attachment summary;
    /// * a custom message: a label per type, else its conversation text, else the metadata's
    ///   `pushNotification`, else its type;
    /// * a card: its text, else "Card Message";
    /// * anything else: its type.
    ///
    /// The glyph is v5's (appearance), the one the composer's reply preview uses
    /// (``ComposerMapper/replyGlyph(_:)``).
    @MainActor
    static func quotedMessage(from message: BaseMessage, formatters: [any CometChatTextFormatter],
                              alignment: FormattingBubbleAlignment, currentUserUID: String?) -> QuotedMessage {
        let title = message.sender?.uid != currentUserUID ? (message.sender?.name ?? "") : CometChatCoreStrings.youTitle
        return QuotedMessage(messageID: message.id, title: title,
                             subtitle: quotedSubtitle(message, formatters: formatters, alignment: alignment),
                             glyph: ComposerMapper.replyGlyph(message), isDeleted: message.deletedAt > 0)
    }

    @MainActor
    private static func quotedSubtitle(_ message: BaseMessage, formatters: [any CometChatTextFormatter],
                                       alignment: FormattingBubbleAlignment) -> AttributedString {
        if message.deletedAt > 0 { return AttributedString(CometChatCoreStrings.thisMessageDeleted) }
        switch message {
        case let text as TextMessage:
            let formatted = formatters.isEmpty ? text.text
                : String(FormatterUtils.getFormattedText(text, formattingType: .messageBubble, alignment: alignment,
                                                         text: text.text, formatters: formatters).characters)
            return flattenMarkdownForPreview(MarkdownRenderer.parse(formatted))
        case let media as MediaMessage:
            return mediaPreviewSubtitle(media)
        case let custom as CustomMessage:
            let label: String = switch custom.type {
            case "extension_poll": CometChatCoreStrings.poll
            case "extension_sticker": CometChatCoreStrings.messageSticker
            case "extension_document": CometChatCoreStrings.messageDocument
            case "extension_whiteboard": CometChatCoreStrings.collaborativeWhiteboard
            case "meeting": CometChatCoreStrings.meeting
            default: nonEmptyString(custom.conversationText)
                ?? nonEmptyString(custom.metaData?["pushNotification"])
                ?? custom.type ?? ""
            }
            return AttributedString(label)
        case let card as CardMessage:
            return AttributedString(nonEmptyString(card.text) ?? CometChatCoreStrings.messageCard)
        default:
            return AttributedString(wireType(message))
        }
    }

    // MARK: - JSON helpers (org.json's readings)

    static func date(_ seconds: Double) -> Date? {
        seconds > 0 ? Date(timeIntervalSince1970: seconds) : nil
    }

    static func nonEmptyString(_ value: Any?) -> String? {
        guard let value, !(value is NSNull) else { return nil }
        let text = jsonText(value)
        return text.isEmpty ? nil : text
    }

    /// org.json's `optString` text of a value.
    static func jsonText(_ value: Any) -> String {
        if value is NSNull { return "null" }
        return AIAssistantReply.jsonText(value)
    }

    /// org.json's `optInt(key, 0)`: a number truncated, a numeric string parsed, else 0.
    static func optInt(_ value: Any?) -> Int {
        switch value {
        case let n as NSNumber where CFGetTypeID(n) != CFBooleanGetTypeID(): return n.intValue
        case let s as String: return Int(s) ?? Double(s).map { Int($0) } ?? 0
        default: return 0
        }
    }

    /// org.json's `optBoolean(key, false)`: a JSON boolean, or the string "true" in any case.
    static func optBoolean(_ value: Any?) -> Bool {
        switch value {
        case let n as NSNumber where CFGetTypeID(n) == CFBooleanGetTypeID(): return n.boolValue
        case let s as String: return s.lowercased() == "true"
        default: return false
        }
    }
}
