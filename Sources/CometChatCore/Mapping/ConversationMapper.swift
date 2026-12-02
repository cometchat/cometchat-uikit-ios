import Foundation
import CometChatSDK

/// SDK ⇢ pure. The single place SDK types become L1 value types.
///
/// This is where every "what does the preview line say" decision lives, because
/// L1 deliberately owns none of them: it renders `LastMessagePreview.text`, it
/// does not decide that a deleted message reads "This message was deleted" or
/// that our own messages are prefixed "You: ". Keeping those here is what lets
/// the pure layer stay localisable, testable and SDK-free.
///
/// Pure functions throughout — no session, no network — so the whole mapping is
/// unit-testable against hand-built SDK objects.
public enum ConversationMapper {

    // MARK: - Entry point

    /// - Parameter textFormatters: the chain a text message's preview runs, in order, with
    ///   `.conversations` formatting — Android's `textFormatters` on Conversations. `nil` is the
    ///   default chain, a `CometChatMentionsFormatter` (both Android toolkits install one), so
    ///   **every** caller resolves `<@uid:…>` to `@Name` — a row re-mapped on a presence or unread
    ///   change reads the same as the fetched one. `[]` runs nothing and the tokens stay raw, which
    ///   is Android's contract for an empty list (ENG-40716 / ENG-40717).
    @MainActor
    public static func map(_ c: CometChatSDK.Conversation,
                           currentUserUID: String?,
                           typing: TypingState? = nil,
                           textFormatters: [any CometChatTextFormatter]? = nil) -> ChatConversation? {
        // A conversation with no id or no counterparty cannot be rendered or
        // routed to, so it is dropped rather than shown as a blank row.
        guard let id = c.conversationId else { return nil }
        guard let kind = kind(from: c) else { return nil }

        return ChatConversation(
            id: id,
            kind: kind,
            title: title(for: kind),
            avatarURL: avatarURL(for: kind),
            // An agentic chat shows no subtitle at all (CLI:205–209) — B17.
            lastMessage: preview(c.lastMessage, currentUserUID: currentUserUID,
                                 isAgentic: isAgentic(kind), textFormatters: textFormatters),
            unreadCount: max(0, c.unreadMessageCount),
            updatedAt: Date(timeIntervalSince1970: updatedAt(c)),
            typing: typing,
            receipt: receipt(for: c.lastMessage, currentUserUID: currentUserUID),
            // KNOWN GAP. `CometChatSDK.Conversation` exposes no muted flag —
            // its fields are conversationId / conversationType / lastMessage /
            // conversationWith / unreadMessageCount / updatedAt / tags /
            // unreadMentionsCount / lastReadMessageId / latestMessageId, and
            // that is all. Mute state lives in the notifications API, so it
            // needs a second source joined in here. L1 renders the muted bell
            // already; this mapper simply cannot answer the question yet.
            isMuted: false,
            // The SDK's sentinel is 0, not nil (`Conversation.pinnedAt`), and `pinnedBy` is a
            // non-optional empty string when nothing pinned it.
            pinnedAt: c.pinnedAt > 0 ? Date(timeIntervalSince1970: c.pinnedAt) : nil,
            pinnedBy: c.pinnedBy.isEmpty ? nil : c.pinnedBy
        )
    }

    /// The row's time — `updatedAt`, as Android (`CometChatConversationListItem.kt:368-370`) and v5
    /// (`ConversationsUtils.swift:32`) read it. The iOS SDK (4.1.9) returns a sent media message with
    /// `updatedAt` 0, and `getConversationFromMessage` copies it, so the sender's own row read
    /// "1 Jan 70" after sending a photo or video; the last message's `sentAt` stands in for a 0.
    static func updatedAt(_ c: CometChatSDK.Conversation) -> TimeInterval {
        if c.updatedAt > 0 { return c.updatedAt }
        return TimeInterval(c.lastMessage?.sentAt ?? 0)
    }

    // MARK: - Counterparty

    static func kind(from c: CometChatSDK.Conversation) -> ConversationKind? {
        switch c.conversationWith {
        case let user as CometChatSDK.User:
            return .user(map(user))
        case let group as CometChatSDK.Group:
            return .group(map(group))
        default:
            return nil
        }
    }

    /// Delegates to `UserMapper` — one place decides what a user looks like,
    /// so the conversations row and the users list cannot disagree.
    public static func map(_ u: CometChatSDK.User) -> ChatUser {
        UserMapper.map(u)
    }

    public static func map(_ g: CometChatSDK.Group) -> ChatGroup {
        ChatGroup(
            id: g.guid,
            name: g.name ?? g.guid,
            avatarURL: url(g.icon),
            type: groupType(g.groupType),
            membersCount: g.membersCount,
            hasJoined: g.hasJoined,
            scope: g.hasJoined ? groupScope(g.scope) : nil,
            ownerUID: g.owner)
    }

    /// The SDK reports `.participant` for a group the user is not in, so the scope is only
    /// read off a joined group (`map(_:)` above).
    static func groupScope(_ s: CometChatSDK.CometChat.GroupMemberScopeType) -> GroupMemberScope {
        switch s {
        case .admin:     return .admin
        case .moderator: return .moderator
        default:         return .participant
        }
    }

    static func groupType(_ t: CometChatSDK.CometChat.groupType) -> ChatGroup.GroupType {
        switch t {
        case .private:  return .private
        case .password: return .password
        default:        return .public
        }
    }

    // MARK: - Preview line

    /// The last message rendered as one line of text, with its glyph and prefix.
    ///
    /// Android: `ConversationUtils.getFormattedSubtitleText` = `getMessagePrefix` +
    /// `getLastMessageText` (CU:143–160), with `getLastMessageIcon` beside them (CU:74–95).
    /// The three are kept apart here because L1 draws them in Android's order —
    /// receipt, bold prefix, glyph, text (CLI:244–283) — and a single pre-joined string
    /// could not be bolded in the middle.
    ///
    /// `nil` means the row shows no subtitle at all: an agentic chat (B17), which Android
    /// returns from before it draws anything (CLI:205–209).
    ///
    /// A text message's line runs `textFormatters` (`nil` = ``defaultTextFormatters``) and then has
    /// its markdown stripped from **their** output, so a mention reads `@Name` and keeps its marks
    /// on ``LastMessagePreview/formattedText``.
    @MainActor
    static func preview(_ m: CometChatSDK.BaseMessage?,
                        currentUserUID: String?,
                        isAgentic: Bool = false,
                        textFormatters: [any CometChatTextFormatter]? = nil) -> LastMessagePreview? {
        if isAgentic { return nil }

        // No last message at all — "Tap to start conversation" (CU:42–44). It used to be an
        // empty subtitle.
        guard let m else {
            return LastMessagePreview(text: CometChatCoreStrings.startConversationHint)
        }

        if m.deletedAt > 0 {
            return LastMessagePreview(text: CometChatCoreStrings.thisMessageDeleted,
                                      messageType: .deleted,
                                      senderPrefix: senderPrefix(for: m, currentUserUID: currentUserUID),
                                      isDeleted: true)
        }

        return LastMessagePreview(
            formattedText: formattedText(for: m, currentUserUID: currentUserUID,
                                         textFormatters: textFormatters ?? defaultTextFormatters),
            messageType: icon(for: m, currentUserUID: currentUserUID),
            senderPrefix: senderPrefix(for: m, currentUserUID: currentUserUID),
            isDeleted: false)
    }

    /// The chain a caller that names none gets: one `CometChatMentionsFormatter`, as both Android
    /// toolkits install by default (Compose `CometChatConversations.kt:180–190`, Kotlin `:240–245`).
    /// Built once; its conversation span reads only the message and the logged-in user.
    @MainActor static let defaultTextFormatters: [any CometChatTextFormatter] = [CometChatMentionsFormatter()]

    /// The preview text with the formatter chain run over it. Only a text message's own body runs
    /// it — Android's `message is TextMessage && deletedAt == 0 && text not empty` (KCU:178–181,
    /// CLI:293–296); every other line is the plain ``text(for:currentUserUID:)``.
    @MainActor
    static func formattedText(for m: CometChatSDK.BaseMessage, currentUserUID: String?,
                              textFormatters: [any CometChatTextFormatter]) -> AttributedString {
        guard m.deletedAt == 0, !(m is CometChatSDK.AIAssistantMessage),
              let message = m as? CometChatSDK.TextMessage, !message.text.isEmpty else {
            return AttributedString(text(for: m, currentUserUID: currentUserUID))
        }
        let formatted = FormatterUtils.getFormattedText(message, formattingType: .conversations,
                                                        alignment: .left, text: message.text,
                                                        formatters: textFormatters)
        return PlainTextStripper.strip(formatted)
    }

    /// Android `getLastMessageText` (CU:40–62), case for case.
    static func text(for m: CometChatSDK.BaseMessage, currentUserUID: String? = nil) -> String {
        if m.deletedAt > 0 { return CometChatCoreStrings.thisMessageDeleted }

        switch m {
        case let agent as CometChatSDK.AIAssistantMessage:
            // CU:163–169: the agent's own text, else the label.
            return agent.text.isEmpty ? CometChatCoreStrings.aiAgentMessage : agent.text
        case let text as CometChatSDK.TextMessage:
            // CU:171–180: an empty text reads as a deleted message, not as nothing.
            let body = text.text
            guard !body.isEmpty else { return CometChatCoreStrings.thisMessageDeleted }
            // Markdown is flattened to one line, as Android renders it through
            // `ConversationSubtitleRenderer` (KCU:199). This is the line with **no** formatter
            // run: the preview runs the chain first (`formattedText(for:…)`, G20), which is where
            // a mention token becomes `@Name`.
            return PlainTextStripper.strip(body)
        case let media as CometChatSDK.MediaMessage:
            return mediaLabel(for: media)
        case let custom as CometChatSDK.CustomMessage:
            return customText(for: custom, currentUserUID: currentUserUID)
        case let call as CometChatSDK.Call:
            return callStatus(call, currentUserUID: currentUserUID)
        case let card as CometChatSDK.CardMessage:
            let body = card.text ?? ""
            return body.isEmpty ? CometChatCoreStrings.messageCard : body
        case is CometChatSDK.InteractiveMessage:
            return CometChatCoreStrings.messageTypeNotSupported
        case let action as CometChatSDK.ActionMessage:
            return actionText(for: action)
        default:
            // CU:61 — anything the switch does not know reads as the empty-conversation hint.
            return CometChatCoreStrings.startConversationHint
        }
    }

    /// Android `getMediaMessageText` (CU:182–197): the type's label, **never the caption**
    /// (plan D5; v5 agrees — android-bugs C4), with image split into photo and GIF.
    static func mediaLabel(for m: CometChatSDK.MediaMessage) -> String {
        switch m.messageType {
        case .image: return isGIF(m) ? CometChatCoreStrings.messageGif : CometChatCoreStrings.messageImage
        case .video: return CometChatCoreStrings.messageVideo
        case .audio: return CometChatCoreStrings.messageAudio
        default:     return CometChatCoreStrings.messageDocument
        }
    }

    /// Android asks whether the attachment's printed form contains `.gif`
    /// (`UIKitConstants.MimeType.GIF_EXTENSION`, CU:186–191). The iOS attachment exposes its
    /// parts separately, so the same question is asked of each of them.
    static func isGIF(_ m: CometChatSDK.MediaMessage) -> Bool {
        guard let a = m.attachment else { return false }
        if a.fileExtension.lowercased() == "gif" { return true }
        let printed = "\(a.fileName) \(a.fileUrl) \(a.fileMimeType)".lowercased()
        return printed.contains(".gif") || a.fileMimeType.lowercased() == "image/gif"
    }

    /// Android `getCustomMessageText` (CU:199–234).
    static func customText(for m: CometChatSDK.CustomMessage, currentUserUID: String?) -> String {
        // The sender's own `conversationText` wins over every label (CU:201–204).
        if let conversationText = m.conversationText, !conversationText.isEmpty {
            return conversationText
        }
        switch m.type {
        case "extension_poll":      return CometChatCoreStrings.messagePoll
        case "extension_sticker":   return CometChatCoreStrings.messageSticker
        case "location":            return CometChatCoreStrings.messageLocation
        case "extension_document":  return CometChatCoreStrings.messageCollaborativeDocument
        case "extension_whiteboard": return CometChatCoreStrings.messageCollaborativeWhiteboard
        case "meeting":
            // CU:213–233. Android recovers the name from the prefix it just built and
            // compares it with the word "You", so a 1:1 meeting — which has no prefix —
            // formats with an empty name. Copied (android-bugs C20).
            let prefix = senderPrefix(for: m, currentUserUID: currentUserUID) ?? ""
            let name = prefix.isEmpty ? "" : String(prefix.prefix(while: { $0 != ":" }))
            return name == CometChatCoreStrings.youTitle
                ? CometChatCoreStrings.meetingInitiatedByYou(name)
                : CometChatCoreStrings.meetingInitiatedByOthers(name)
        default:
            // CU:228–232: the push-notification title, else the raw type, else the
            // deleted-message string.
            if let push = m.metaData?["pushNotification"] as? String, !push.isEmpty {
                return push
            }
            let type = m.type ?? ""
            return type.isEmpty ? CometChatCoreStrings.thisMessageDeleted : type
        }
    }

    /// Android `getActionMessageText` (CU:236–288): the actor's name, the verb, and the
    /// member it was done to.
    static func actionText(for a: CometChatSDK.ActionMessage) -> String {
        let by = (a.actionBy as? CometChatSDK.User)?.name ?? ""
        let on = (a.actionOn as? CometChatSDK.User)?.name ?? ""
        switch a.action {
        case .joined: return "\(by) \(CometChatCoreStrings.actionJoined)"
        case .left:   return "\(by) \(CometChatCoreStrings.actionLeft)"
        case .kicked: return "\(by) \(CometChatCoreStrings.actionKicked) \(on)"
        case .banned: return "\(by) \(CometChatCoreStrings.actionBanned) \(on)"
        case .unbanned: return "\(by) \(CometChatCoreStrings.actionUnbanned) \(on)"
        case .added: return "\(by) \(CometChatCoreStrings.actionAdded) \(on)"
        case .scopeChanged:
            let scope: String
            switch a.newScope {
            case .admin:     scope = CometChatCoreStrings.scopeAdmin
            case .moderator: scope = CometChatCoreStrings.scopeModerator
            default:         scope = CometChatCoreStrings.scopeParticipant
            }
            return "\(by) \(CometChatCoreStrings.actionMade) \(on) \(scope)"
        default:
            // CU:276 and CU:286: the SDK's own sentence, else the deleted-message string.
            // Android's `ACTION_TYPE_MESSAGE` branch (CU:278–285) is dead code — it switches
            // `action.action` against the edit/delete keys inside a branch that already
            // required it to equal `message` — so an edited-message action falls here too
            // (android-bugs C21).
            let message = a.message ?? ""
            return message.isEmpty ? CometChatCoreStrings.thisMessageDeleted : message
        }
    }

    /// Android `CallsUtils.getCallStatus` (CallsUtils.kt:85–131). A **group** call returns the
    /// empty string, so its row shows a glyph and no text (android-bugs C22).
    static func callStatus(_ call: CometChatSDK.Call, currentUserUID: String?) -> String {
        guard call.receiverType == .user else { return "" }
        let mine = isInitiatedByMe(call, currentUserUID: currentUserUID)
        let call_ = CometChatCoreStrings.call
        switch call.callStatus {
        case .initiated:
            return mine ? "\(CometChatCoreStrings.callOutgoing) \(call_)"
                        : "\(CometChatCoreStrings.callIncoming) \(call_)"
        case .ongoing:  return "\(call_) \(CometChatCoreStrings.callAccepted)"
        case .ended:    return "\(call_) \(CometChatCoreStrings.callEnded)"
        case .unanswered:
            return mine ? "\(call_) \(CometChatCoreStrings.callUnanswered)"
                        : "\(CometChatCoreStrings.callMissed) \(call_)"
        case .cancelled:
            return mine ? "\(call_) \(CometChatCoreStrings.callCancelled)"
                        : "\(CometChatCoreStrings.callMissed) \(call_)"
        case .rejected: return "\(call_) \(CometChatCoreStrings.callRejected)"
        case .busy:
            return mine ? "\(call_) \(CometChatCoreStrings.callBusy)"
                        : "\(CometChatCoreStrings.callMissed) \(call_)"
        @unknown default: return ""
        }
    }

    /// Android `CallsUtils.isCallInitiatedByMe` (CallsUtils.kt:62–66).
    static func isInitiatedByMe(_ call: CometChatSDK.Call, currentUserUID: String?) -> Bool {
        guard let currentUserUID,
              let initiator = (call.callInitiator as? CometChatSDK.User)?.uid else { return false }
        return initiator == currentUserUID
    }

    /// Android `CallsUtils.isMissedCall` (CallsUtils.kt:137–153): unanswered, cancelled or
    /// busy, and not started by us. A group call is never missed.
    static func isMissedCall(_ call: CometChatSDK.Call, currentUserUID: String?) -> Bool {
        guard call.receiverType == .user else { return false }
        switch call.callStatus {
        case .unanswered, .cancelled, .busy:
            return !isInitiatedByMe(call, currentUserUID: currentUserUID)
        default: return false
        }
    }

    /// Android `getLastMessageIcon` (CU:74–95). **One** glyph, in this precedence: deleted,
    /// thread reply, then the message's type.
    static func icon(for m: CometChatSDK.BaseMessage, currentUserUID: String? = nil) -> MessageTypeIcon? {
        if m.deletedAt > 0 { return .deleted }
        if m.parentMessageId != 0 { return .thread }

        switch m {
        case let text as CometChatSDK.TextMessage:
            // CU:293–301: a link preview in the metadata, and nothing for plain text.
            return hasLinkPreview(text) ? .link : nil
        case let media as CometChatSDK.MediaMessage:
            switch media.messageType {
            case .image: return isGIF(media) ? .gif : .image
            case .video: return .video
            case .audio: return .audio
            case .file:  return .file
            default:     return nil
            }
        case let custom as CometChatSDK.CustomMessage:
            switch custom.type {
            case "extension_poll":       return .poll
            case "extension_sticker":    return .sticker
            case "location":             return .location
            case "extension_document":   return .collaborativeDocument
            case "extension_whiteboard": return .collaborativeWhiteboard
            default:                     return nil   // including "meeting" (CU:338)
            }
        case let call as CometChatSDK.Call:
            return callIcon(call, currentUserUID: currentUserUID)
        case is CometChatSDK.InteractiveMessage:
            return .deleted   // CU:92 reuses the tombstone drawable
        default:
            return nil        // action messages have none (CU:93)
        }
    }

    /// Android `getCallIcon` (CU:344–362). The kind is `messageType`, not `callType`: the 4.1.9
    /// SDK's `callType` getter traps on a call built with its own `Call(receiverId:callType:
    /// receiverType:)` initialiser (WS-07, as OC-5).
    static func callIcon(_ call: CometChatSDK.Call, currentUserUID: String?) -> MessageTypeIcon {
        let video = call.messageType == .video
        let mine = isInitiatedByMe(call, currentUserUID: currentUserUID)
        let missed = isMissedCall(call, currentUserUID: currentUserUID)
        if video {
            return mine ? .callOutgoingVideo : (missed ? .callMissedVideo : .callIncomingVideo)
        }
        return mine ? .callOutgoingVoice : (missed ? .callMissedVoice : .callIncomingVoice)
    }

    /// Android `checkForLinks` (CU:365–385): `metadata.injected.extensions.link_preview.links`
    /// is a non-empty array.
    static func hasLinkPreview(_ m: CometChatSDK.TextMessage) -> Bool {
        guard let injected = m.metaData?["@injected"] as? [String: Any]
                ?? m.metaData?["injected"] as? [String: Any],
              let extensions = injected["extensions"] as? [String: Any],
              let preview = extensions["link-preview"] as? [String: Any]
                ?? extensions["link_preview"] as? [String: Any],
              let links = preview["links"] as? [Any]
        else { return false }
        return !links.isEmpty
    }

    /// Android `getMessagePrefix` (CU:105–132): **groups only**, never for an action message,
    /// `"You: "` for ours and `"<name>: "` for anyone else's.
    ///
    /// v6 used to show "You" in a 1:1 chat and on action messages as well, which doubled the
    /// actor's name in "Alice joined" rows (G7).
    static func senderPrefix(for m: CometChatSDK.BaseMessage,
                             currentUserUID: String?) -> String? {
        guard m.receiverType == .group else { return nil }
        if m is CometChatSDK.ActionMessage { return nil }
        guard let sender = m.sender else { return nil }
        if let currentUserUID, sender.uid == currentUserUID { return CometChatCoreStrings.youTitle }
        return sender.name ?? sender.uid
    }

    // MARK: - Receipt

    /// Sender-side only, by Android's rule (`MessageReceiptUtils`, MRU:86–108 and :61–72 —
    /// both toolkits identical).
    ///
    /// Shown when the message exists, is not deleted, and was sent by us — for the `message`
    /// and `interactive` categories outright, and for any other category only if the sender
    /// marked it with `incrementUnreadCount`. The state is moderation-first: a disapproved
    /// message reads `.failed`, which v5 also shows (android-bugs C7).
    static func receipt(for m: CometChatSDK.BaseMessage?,
                        currentUserUID: String?) -> ReceiptState? {
        guard let m, !shouldHideReceipt(m, currentUserUID: currentUserUID) else { return nil }
        if moderationStatus(m) == "disapproved" { return .failed }
        if m.id == 0 { return .sending }
        if m.readAt > 0 { return .read }
        if m.deliveredAt > 0 { return .delivered }
        if m.sentAt > 0 || moderationStatus(m) == "pending" { return .sent }
        return .sending
    }

    /// Android `shouldHideReceipt` (MRU:86–108).
    static func shouldHideReceipt(_ m: CometChatSDK.BaseMessage, currentUserUID: String?) -> Bool {
        if m.deletedAt != 0 { return true }
        guard let currentUserUID, let sender = m.sender?.uid else { return true }
        switch m.messageCategory {
        case .message, .interactive:
            return sender != currentUserUID
        default:
            // Any other category needs the sender's own opt-in.
            guard m.metaData?["incrementUnreadCount"] != nil else { return true }
            return sender != currentUserUID
        }
    }

    /// The SDK carries moderation status as a string, and only on text and media messages
    /// (MRU:120–126).
    static func moderationStatus(_ m: CometChatSDK.BaseMessage) -> String {
        switch m {
        case let text as CometChatSDK.TextMessage:  return text.moderationStatus.lowercased()
        case let media as CometChatSDK.MediaMessage: return media.moderationStatus.lowercased()
        default: return "approved"
        }
    }

    // MARK: -

    static func title(for kind: ConversationKind) -> String {
        switch kind {
        case .user(let u):  return u.name
        case .group(let g): return g.name
        }
    }

    static func avatarURL(for kind: ConversationKind) -> URL? {
        switch kind {
        case .user(let u):  return u.avatarURL
        case .group(let g): return g.avatarURL
        }
    }

    /// An agent chat: a 1:1 conversation with an agentic user.
    static func isAgentic(_ kind: ConversationKind) -> Bool {
        if case .user(let u) = kind { return u.isAgentic }
        return false
    }

    static func url(_ s: String?) -> URL? {
        guard let s, !s.isEmpty else { return nil }
        return URL(string: s)
    }
}
