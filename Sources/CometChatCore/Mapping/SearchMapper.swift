import Foundation
import CometChatSDK

/// Every "what does this text say" decision for Search, and **none of them live in a view**.
///
/// That is what keeps `CometChatUI` SDK-free and localisable, and what makes the two toolkits
/// render identical strings. The row classification is here too, so the URL regex and the
/// action/card/unsupported fallbacks exist once rather than once per toolkit.
///
/// Public because the store takes one and a host may substitute it; the decisions are not.
@MainActor
package struct SearchMapper: Sendable {

    /// Who "me" is — for the `"You"` prefix, and for `MessageMapper`'s alignment and receipts.
    /// The store sets it; a seeded store leaves it `nil`, which is why a seeded screen renders
    /// every row as somebody else's (and why a callback matrix over fixtures would pass
    /// vacuously).
    public var currentUserUID: String?

    public init(currentUserUID: String? = nil) {
        self.currentUserUID = currentUserUID
    }

    // MARK: - Conversations

    /// The Chats row. The preview is `ConversationMapper`'s existing one — **reused, not
    /// re-derived**, because the Chats row and the conversation list must agree about what a
    /// conversation's last message says. `textFormatters` is the chain the preview runs — the
    /// store's own, so a Chats row and a message row read a mention the same way; `nil` is the
    /// mapper's default chain.
    public func conversation(_ conversation: CometChatSDK.Conversation,
                             textFormatters: [any CometChatTextFormatter]? = nil) -> ChatConversation? {
        ConversationMapper.map(conversation, currentUserUID: currentUserUID, textFormatters: textFormatters)
    }

    // MARK: - Messages

    /// Which of the six rows a message becomes, and what that row says.
    ///
    /// `formatters` is the store's effective chain — the integrator's `textFormatters`, else the
    /// default — and a text row's body runs it (ENG-40701 / ENG-40702).
    func entry(_ message: BaseMessage, scope: SearchContext,
               formatters: [any CometChatTextFormatter] = []) -> SearchMessageEntry? {
        let chat = MessageMapper.chatMessage(message,
                                             .init(currentUserUID: currentUserUID))
        let kind = Self.kind(of: message, text: chat.text)
        let text = rowText(chat, message: message, kind: kind, scope: scope,
                           formatters: formatters)
        switch kind {
        case .text: return .text(chat, text)
        case .image: return .image(chat, text)
        case .video: return .video(chat, text)
        case .audio: return .audio(chat, text)
        case .document: return .document(chat, text)
        case .link: return .link(chat, text)
        }
    }

    enum RowKind { case text, image, video, audio, document, link }

    /// Android's `MsgAdapter` view types (`CometChatSearchMessageListAdapter.kt:69-84`): the media
    /// types by `message.type`, a `text` message whose body matches the URL regex as a link, and
    /// **everything else as text** — including `Action`, `Card`, custom and interactive messages,
    /// which is what an unrestricted type search surfaces (register S1). The type is the list's
    /// wire type, never the SDK's `messageType` getter, which traps on an edit or delete action.
    static func kind(of message: BaseMessage, text: String?) -> RowKind {
        switch MessageMapper.wireType(message) {
        case "image": return .image
        case "video": return .video
        case "audio": return .audio
        case "file": return .document
        case "text":
            return containsURL(text) ? .link : .text
        default:
            return .text
        }
    }

    /// Android decides a link row with a URL regex over the text of a `text` message.
    /// `NSDataDetector` is the iOS equivalent and finds the same shapes.
    static func containsURL(_ text: String?) -> Bool { firstURL(in: text) != nil }

    static func firstURL(in text: String?) -> String? {
        guard let text, !text.isEmpty,
              let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        return detector.firstMatch(in: text, range: range)?.url?.absoluteString
    }

    // MARK: - Row text

    private func rowText(_ chat: ChatMessage, message: BaseMessage, kind: RowKind,
                         scope: SearchContext,
                         formatters: [any CometChatTextFormatter]) -> SearchRowText {
        SearchRowText(title: title(chat, message: message, scope: scope),
                      subtitle: subtitle(chat, message: message, kind: kind,
                                         formatters: formatters),
                      senderPrefix: senderPrefix(chat, kind: kind, scope: scope),
                      date: date(chat, kind: kind),
                      linkTarget: kind == .link ? Self.firstURL(in: chat.text) : nil)
    }

    /// Global search: the group's name for a group hit; a 1:1 hit is titled with the **other
    /// person** — the receiver when I sent it, the sender when they did. Contextual search: the
    /// sender, or "You".
    ///
    /// The global 1:1 rule is iOS v5's, and a deliberate deviation from Android (Ashfaq,
    /// 2026-10-27; android-bugs.md S37). v5 (`CometChatSearch` text and media rows,
    /// `CometChatSearchListItemAttachments`) reads `isLoggedInUser ? (receiver as? User)?.name :
    /// sender?.name`. Android's `getConversationTitle` always reads `message.sender.name`, so my
    /// own hit is titled with my own name and the conversation is lost (ENG-40703 / ENG-40704).
    /// With no current user the hit cannot be "mine", so it is titled with the sender.
    private func title(_ chat: ChatMessage, message: BaseMessage,
                       scope: SearchContext) -> String {
        if scope.isContextual { return senderName(chat) }
        if chat.isGroupMessage, let group = (message.receiver as? CometChatSDK.Group)?.name {
            return group
        }
        return isMine(chat)
            ? ((message.receiver as? CometChatSDK.User)?.name ?? "")
            : chat.sender.name
    }

    private func isMine(_ chat: ChatMessage) -> Bool {
        currentUserUID != nil && chat.sender.id == currentUserUID
    }

    private func senderName(_ chat: ChatMessage) -> String {
        isMine(chat) ? CometChatStrings.composerYou : chat.sender.name
    }

    /// The `"<Sender>: "` prefix — as a **bare name**; the row composes the separator.
    ///
    /// **Global search only**: a contextual search has no prefix. A text row prefixes in groups
    /// only; the media rows prefix in global search. Both are v5's rules.
    private func senderPrefix(_ chat: ChatMessage, kind: RowKind,
                              scope: SearchContext) -> String? {
        guard !scope.isContextual else { return nil }
        switch kind {
        case .text, .link:
            return chat.isGroupMessage ? senderName(chat) : nil
        case .image, .video, .audio, .document:
            return senderName(chat)
        }
    }

    /// The caption, else the count label, else the single attachment's file name, else the
    /// per-type fallback. The `· N Files` / `· N Audio` suffix appears only when there is **both**
    /// a caption and more than one attachment, and only on the audio and document rows.
    ///
    /// **Formatted here, not in a row** (ENG-40701 / ENG-40702). A text message's body runs the
    /// formatter chain and then ``SearchMarkdown`` — the presentation the plan built for exactly
    /// this, which nothing called — so `**hello** world` reaches the row as "hello world" with
    /// "hello" marked bold, and `[Open](url)` as "Open" marked as a link with its target kept.
    /// A caption has its markdown parsed, as Android's `MultiAttachmentUtils.renderCaption`
    /// does. The labels and fallbacks are plain text.
    private func subtitle(_ chat: ChatMessage, message: BaseMessage, kind: RowKind,
                          formatters: [any CometChatTextFormatter]) -> AttributedString {
        let count = chat.attachments.count

        switch kind {
        case .text, .link:
            if message is TextMessage {
                let body = SearchMarkdown.line(message, formatters: formatters)
                if !body.characters.isEmpty { return body }
            } else if let text = trimmedText(chat) {
                // A card's or an agent's text: Android binds it as it is, with no formatters.
                return AttributedString(text)
            }
            return AttributedString(fallback(chat))
        case .image:
            return caption(chat)
                ?? AttributedString(CometChatStrings.searchImageCount(max(count, 1)))
        case .video:
            return caption(chat)
                ?? AttributedString(CometChatStrings.searchVideoCount(max(count, 1)))
        case .audio, .document:
            let label = kind == .audio
                ? CometChatStrings.searchAudioCount(max(count, 1))
                : CometChatStrings.searchFileCount(max(count, 1))
            if var caption = caption(chat) {
                guard count > 1 else { return caption }
                caption.append(AttributedString(
                    " " + CometChatStrings.searchAttachmentSuffix(label)))
                return caption
            }
            if count == 1, let name = chat.attachments.first?.fileName, !name.isEmpty {
                return AttributedString(name)
            }
            return AttributedString(label)
        }
    }

    /// A media message's caption with its markdown parsed onto one line, or `nil` when it has
    /// none worth showing.
    private func caption(_ chat: ChatMessage) -> AttributedString? {
        guard let text = trimmedText(chat) else { return nil }
        let line = SearchMarkdown.line(AttributedString(text))
        return line.characters.isEmpty ? nil : line
    }

    private func trimmedText(_ chat: ChatMessage) -> String? {
        guard let text = chat.text?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else { return nil }
        return text
    }

    /// `action.message ?? action.action`; a card's text else "Card"; else the generic "Message"
    /// literal, which is what an unrestricted type search surfaces (register S1).
    private func fallback(_ chat: ChatMessage) -> String {
        if let action = chat.strings.action, !action.isEmpty { return action }
        if chat.kind == .card { return CometChatStrings.searchCardFallback }
        return CometChatStrings.searchMessageFallback
    }

    /// **Register S8, copied, and copied in the mapper rather than in the row.**
    ///
    /// `dateTimeFormatter` reaches conversation rows and the sticky day header and **nothing
    /// else**: a message row's date is a hardcoded `dd MMM, yyyy` pattern on Android, and the
    /// attachment row's is a relative format that is different again. The row asks; the mapper
    /// knows which of the two it is being asked for.
    private func date(_ chat: ChatMessage, kind: RowKind) -> String {
        switch kind {
        case .audio, .document:
            return RelativeDateFormatter.string(for: chat.sentAt)
        default:
            return Self.messageDateFormatter.string(from: chat.sentAt)
        }
    }

    /// Android's fixed pattern for a message row. Not `dateTimeFormatter`'s — that is S8.
    private static let messageDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd MMM, yyyy"
        return formatter
    }()
}
