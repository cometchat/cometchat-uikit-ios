import Foundation
import CometChatSDK

// What the list does to a message — delete, flag, react, read, mark unread, translate, copy, edit
// and reply (VM `:956-1122`, `:2946-3464`). Server-first, as Android's (plan D8): the row changes
// only when the server answers, and a failure changes nothing. Each takes the row's value and acts
// on the SDK object behind it; a message the list does not hold is ignored.

extension MessageListStore {

    // MARK: - Options (VM `:979-1053`)

    /// `handleMessageOptionClick` (VM `:979-996`): Copy, Edit, Reply (both ids), Delete (asks first,
    /// through ``MessageListStoreEvent/deleteConfirmationRequest(_:)``), Mark unread and Translate.
    /// `false` for every other option, which the toolkit handles.
    @discardableResult
    public func handleMessageOptionClick(_ optionID: MessageOptionID, message: ChatMessage) -> Bool {
        guard let raw = sdkMessage(for: message) else { return false }
        switch optionID {
        case .copy: copyMessage(raw)
        case .edit: onMessageEdit(message)
        case .reply, .replyToMessage: onMessageReply(message)
        case .delete: emit(.deleteConfirmationRequest(raw))
        case .markAsUnread: markMessageAsUnread(message)
        case .translate: translateMessage(message)
        default: return false
        }
        return true
    }

    /// `copyMessage` (VM `:1013-1035`): a text message's text as the formatters render it in a bubble
    /// (`MESSAGE_BUBBLE`, the right-hand side), to the clipboard; nothing for any other message.
    func copyMessage(_ message: BaseMessage) {
        guard let text = formattedText(message) else { return }
        sdk.copyToClipboard(String(text.characters))
    }

    /// A text message's text as Share sends it: ``formattedText(_:)`` with its markdown drawn
    /// the way the bubble draws it — markers gone, one line per block, a list item behind the
    /// bubble's own marker (`"• "`, `"N. "`). `nil` for any other message.
    ///
    /// Copy keeps the markdown, because the composers turn it back into formatting on paste;
    /// Share leaves the Kit, where nothing reads it. Android shares the markdown as it is
    /// (ML `:2576-2595`, KML `:4212-4227`) — a deliberate deviation (ENG-40693; messagelist
    /// android-bugs.md L302).
    func shareableText(_ message: BaseMessage) -> String? {
        guard let formatted = formattedText(message) else { return nil }
        return BubbleMarkdown.blocks(formatted).map { block in
            let text = String(block.text.characters)
            switch block.kind {
            case .bulletItem: return "• " + text
            case .orderedItem(let number): return "\(number). " + text
            case .paragraph, .codeBlock, .blockquote: return text
            }
        }.joined(separator: "\n")
    }

    /// A text message's text formatted by ``copyTextFormatters`` (else ``textFormatters``) as the
    /// bubble's formatters see it (`MESSAGE_BUBBLE`, the right-hand side) — with none, the raw
    /// text, markdown included; `nil` for any other message.
    func formattedText(_ message: BaseMessage) -> AttributedString? {
        guard let text = message as? TextMessage else { return nil }
        return FormatterUtils.getFormattedText(text, formattingType: .messageBubble, alignment: .right,
                                               text: text.text, formatters: copyTextFormatters ?? textFormatters)
    }

    /// `onMessageEdit` (VM `:3404-3408`): `MessageEdited(IN_PROGRESS)` on the bus, for the composer.
    public func onMessageEdit(_ message: ChatMessage) {
        guard let raw = sdkMessage(for: message) else { return }
        bus.emitMessageEvent(.messageEdited(message: raw, status: .inProgress))
    }

    /// `onMessageReply` (VM `:3427-3431`): `ReplyToMessage(IN_PROGRESS)` on the bus.
    public func onMessageReply(_ message: ChatMessage) {
        guard let raw = sdkMessage(for: message) else { return }
        bus.emitMessageEvent(.replyToMessage(message: raw, status: .inProgress))
    }

    /// `translateMessage` (VM `:1067-1122`): the message-translation extension, into the device's
    /// language; the first translation, when not empty, is written to the message's
    /// `metadata.translated_message` — on the held SDK object, as Android writes it — and the row
    /// updated. A failure goes to Android's `onError` flow, which no toolkit collects; here, nowhere.
    public func translateMessage(_ message: ChatMessage) {
        guard !isSeeded, let text = sdkMessage(for: message) as? TextMessage else { return }
        let body: [String: Any] = ["msgId": text.id, "text": text.text,
                                   "languages": [Locale.current.language.languageCode?.identifier ?? "en"]]
        launch {
            guard let data = try? await self.sdk.translate(body),
                  let first = (data["translations"] as? [[String: Any]])?.first,
                  let translated = MessageMapper.nonEmptyString(first["message_translated"]) else { return }
            var metadata = text.metaData ?? [:]
            metadata[MessageMapper.translatedMessageKey] = translated
            text.metaData = metadata
            self.updateMessage(text)
            self.emit(.messageTranslated(text))
        }
    }

    // MARK: - Delete, flag, react (VM `:2946-3070`)

    /// `deleteMessage` (VM `:2946-2976`): on success the row is replaced by the deleted message, or
    /// removed with ``hideDeleteMessage``. No `MessageDeleted` is emitted (L3). A failure leaves the row
    /// and reports nothing — Android's error flow has no collector (L24).
    public func deleteMessage(_ message: ChatMessage) {
        guard !isSeeded, let raw = sdkMessage(for: message) else { return }
        deleteState = .inProgress
        launch {
            do {
                let deleted = try await self.repository.deleteMessage(raw)
                if self.hideDeleteMessage { self.removeMessage(deleted) } else { self.updateMessage(deleted) }
                self.deleteState = .success(deleted)
            } catch {
                self.deleteState = .error(Self.error(error))
            }
        }
    }

    /// `resetDeleteState` (VM `:2986`).
    public func resetDeleteState() { deleteState = .idle }

    /// `flagMessage` (VM `:3006-3018`).
    public func flagMessage(_ message: ChatMessage, reason: String, remark: String = "") {
        flagMessage(messageID: message.id, reason: reason, remark: remark)
    }

    /// The same flag by id — what the UIKit list's report dialog hands back, which holds the SDK
    /// message rather than the row (report/CometChatUIKit.md §8).
    package func flagMessage(messageID id: MessageID, reason: String, remark: String = "") {
        guard !isSeeded else { return }
        flagState = .inProgress
        launch {
            do {
                try await self.repository.flagMessage(id, reason: reason, remark: remark)
                self.flagState = .success
            } catch {
                self.flagState = .error(Self.error(error))
            }
        }
    }

    /// `resetFlagState` (VM `:3028`).
    public func resetFlagState() { flagState = .idle }

    /// `addReaction` (VM `:3043-3050`): the row changes only on success; a failure changes and reports
    /// nothing (L1).
    public func addReaction(_ message: ChatMessage, emoji: String) {
        guard !isSeeded else { return }
        let id = message.id
        launch {
            if let updated = try? await self.repository.addReaction(id, emoji: emoji) { self.updateMessage(updated) }
        }
    }

    /// `removeReaction` (VM `:3063-3070`), as ``addReaction(_:emoji:)``.
    public func removeReaction(_ message: ChatMessage, emoji: String) {
        guard !isSeeded else { return }
        let id = message.id
        launch {
            if let updated = try? await self.repository.removeReaction(id, emoji: emoji) { self.updateMessage(updated) }
        }
    }

    // MARK: - Receipts and unread (VM `:3090-3333`)

    /// `markAsDelivered` (VM `:3090-3098`): not with receipts disabled, not without a sender, not for
    /// the logged-in user's own message.
    func markAsDelivered(_ message: BaseMessage) {
        guard !isSeeded, !disableReceipt, let sender = message.sender?.uid, sender != loggedInUID else { return }
        repository.markAsDelivered(message)
    }

    /// `markMessageAsRead` (VM `:3113-3119`).
    public func markMessageAsRead(_ message: ChatMessage) {
        guard !isSeeded, !disableReceipt, let raw = sdkMessage(for: message),
              raw.sender?.uid != sdk.loggedInUser()?.uid else { return }
        launch { try? await self.repository.markAsRead(raw) }
    }

    /// `markLastMessageAsRead` (VM `:3163-3195`) — what reaching the bottom runs. Nothing with
    /// receipts disabled, for the logged-in user's own message, one already read, or one outside this
    /// scope (the main list marks only parent-level messages, a thread only its replies). On success
    /// the row's `readAt` is stamped on a copy, and `MessageRead` goes to ``events`` and the bus.
    public func markLastMessageAsRead(_ message: ChatMessage) {
        guard !isSeeded, !disableReceipt, let raw = sdkMessage(for: message) else { return }
        guard let sender = raw.sender?.uid, sender != loggedInUID else { return }
        guard currentMessage(message).readAt == nil else { return }
        let inScope = parentMessageID == -1 ? raw.parentMessageId == 0 : raw.parentMessageId == parentMessageID
        guard inScope else { return }
        launch {
            do {
                try await self.repository.markAsRead(raw)
                self.updateMessageReadAt(message.id, at: self.sdk.now())
                self.emit(.messageRead(raw))
                self.bus.emitMessageEvent(.messageRead(message: raw))
            } catch {}
        }
    }

    /// `updateMessageReadAt` (VM `:3213-3223`): every row with the id, on a copy.
    func updateMessageReadAt(_ id: MessageID, at timestamp: Date) {
        var changed = false
        for index in rows.indices where rows[index].message.id == id {
            rows[index].message = rows[index].message.replacing {
                $0.readAt = Date(timeIntervalSince1970: timestamp.timeIntervalSince1970.rounded(.down))
                $0.receipt = MessageCarryForward.rederived($0)
            }
            changed = true
        }
        if changed { publish() }
    }

    /// `markMessageAsUnread` (VM `:3235-3251`): on success the "New" separator moves to the message
    /// and the SDK's conversation goes out as `ConversationUpdated`. A failure is only logged.
    public func markMessageAsUnread(_ message: ChatMessage) {
        guard !isSeeded, let raw = sdkMessage(for: message) else { return }
        launch {
            guard let conversation = try? await self.repository.markAsUnread(raw) else { return }
            self.unreadMessageAnchorID = raw.id
            self.publish()
            self.bus.emitConversationEvent(.conversationUpdated(conversation: conversation))
        }
    }

    /// `markConversationRead` (VM `:3272-3319`): the unread count goes to 0 at once. The last message
    /// being the logged-in user's, or receipts being disabled, only announces `MessageRead`; otherwise
    /// the last message is marked read and, on success, `MessageRead` goes to ``events`` and the bus.
    public func markConversationRead() {
        guard !isSeeded, let last = rows.last?.raw else { return }
        unreadCount = 0
        if last.sender?.uid == loggedInUID || disableReceipt {
            bus.emitMessageEvent(.messageRead(message: last))
            return
        }
        launch {
            guard (try? await self.repository.markAsRead(last)) != nil else { return }
            self.emit(.messageRead(last))
            self.bus.emitMessageEvent(.messageRead(message: last))
        }
    }

    /// `resetUnreadCount` (VM `:3331`).
    public func resetUnreadCount() { unreadCount = 0 }

    // MARK: - Others (VM `:3357-3464`)

    /// `fetchMessageSender` (VM `:3357-3385`): the sender's full user, to ``events`` — "Message
    /// privately". A failure is ignored.
    public func fetchMessageSender(_ message: ChatMessage) {
        guard !isSeeded, !message.sender.id.isEmpty else { return }
        let uid = message.sender.id
        launch {
            if let user = try? await self.sdk.getUser(uid) { self.emit(.messageSenderFetched(user)) }
        }
    }

    /// `emitProcessMessageData` (VM `:3460-3464`).
    public func emitProcessMessageData(_ message: ChatMessage) {
        guard let raw = sdkMessage(for: message) else { return }
        emit(.processMessageData(raw))
    }

    /// `playIncomingMessageSound` (VM `:3631-3638`) — `disableSoundForMessages` wins over the custom
    /// sound — through ``MessageListPolicy/shouldPlaySound``.
    func playIncomingMessageSound(_ message: ChatMessage) {
        guard !disableSoundForMessages, policy.shouldPlaySound(message) else { return }
        emit(.playSound)
        sdk.playSound(customSoundForMessages)
    }
}
