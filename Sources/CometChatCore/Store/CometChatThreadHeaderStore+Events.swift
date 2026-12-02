import Foundation
import CometChatSDK

// What reaches the header from outside: the SDK's message listener through one `SDKEventProxy`
// (VM `addListener`, `:286-376`) and the Kit bus (VM `addLocalEventListeners`, `:380-402`, plus the
// thread events Compose `:188-200` and Kotlin `:320-334` collect in the view).

extension CometChatThreadHeaderStore {

    // MARK: - SDK events

    /// One handler per callback (VM `:302-375`). `internal` so tests drive the pipeline directly.
    func apply(_ event: SDKEvent) {
        guard !isSeeded else { return }
        switch event {
        case .messageReceived(let box): handleMessageReceived(box.value)
        case .messageEdited(let box): handleMessageEdited(box.value)
        case .messageDeleted(let box): handleMessageDeleted(box.value)
        case .receipt(let receipt): handleMessageReceipt(receipt)
        case .reaction(let reaction): handleReaction(isAdded: reaction.isAdded, messageID: reaction.messageID)
        case .pinSave(let echo): applyParentPinSaveChange(echo)
        // Moderation, typing, conversation pins, groups, calls, connection — not listened to (VM).
        case .messageModerated, .typing, .conversationPinned, .conversationUnpinned, .conversationUpdated,
             .presence, .connection, .groupChanged, .reconnected, .groupAction, .callActivity:
            break
        }
    }

    /// `handleMessageReceived` (VM `:425-438`) on v5's rule (§6.1 A6): a reply to this parent counts
    /// **from anyone, me included** — my reply sent from another device arrives here as the socket
    /// echo (Android's own-uid skip, `:429-432`, is not carried; TH-A5) — of every kind the proxy
    /// delivers (TH-A12), **except an AI-assistant reply**, which neither v5 nor Android counts
    /// (TH-A22). Then the parent is republished unchanged.
    func handleMessageReceived(_ message: BaseMessage) {
        guard let parent, message.parentMessageId > 0, message.parentMessageId == parent.id,
              !(message is AIAssistantMessage) else { return }
        countReply(message)
        updateParentMessageInList(message)
    }

    /// `handleUIMessageSent` (VM `:443-449`): my reply to this parent, sent on this device, counted at
    /// `.success` (§3.5) — through the ledger, so its socket echo does not count again.
    func handleUIMessageSent(_ message: BaseMessage) {
        guard let parent, message.parentMessageId > 0, message.parentMessageId == parent.id else { return }
        countReply(message)
    }

    /// Android's `incrementParentMessageReplyCount` (VM `:194-196`), once per reply id
    /// (`MessageListRules.ReplyLedger`; TH-A21).
    private func countReply(_ message: BaseMessage) {
        guard replyLedger.shouldCount(replyID: message.id) else { return }
        state.replyCount += 1
    }

    /// `handleMessageEdited` (VM `:454-468`): the subscription reconciled first — an edit arrives
    /// without the flag, and an edited *reply* that mentions me subscribes me (the utility mirrors it
    /// on the bus, which the thread-events consumer reads back) — then, for the parent, the
    /// carry-forward replace.
    func handleMessageEdited(_ message: BaseMessage) {
        threadSubscription.applyEditedMessageSubscription(
            message, heldMessage: message.id == parent?.id ? parent : nil, parentMessage: parent,
            loggedInUserUID: sdk.loggedInUser()?.uid)
        guard let parent, message.id == parent.id else { return }
        updateParentMessageInList(message)
    }

    /// `handleMessageDeleted` (VM `:473-479`): the deleted payload replaces the parent, which stays as
    /// a tombstone. **A deleted reply stays counted** — no decrement (TH-A13; v5 and the server agree).
    func handleMessageDeleted(_ message: BaseMessage) {
        guard let parent, message.id == parent.id else { return }
        updateParentMessageInList(message)
    }

    /// `handleMessageReceipt` (VM `:484-496`): the stamps written onto the held parent in place, then
    /// republished — as a new value here (TH-A11).
    func handleMessageReceipt(_ receipt: MessageReceiptEvent) {
        guard let parent, receipt.messageID == parent.id else { return }
        if receipt.deliveredAt > 0 { parent.deliveredAt = receipt.deliveredAt }
        if receipt.readAt > 0 { parent.readAt = receipt.readAt }
        updateParentMessageInList(parent)
    }

    /// `handleReactionAdded` / `Removed` (VM `:501-524`): ignored with ``hideReaction``; for the
    /// parent, the **unchanged** parent is republished — the reaction is never merged (TH-A4).
    func handleReaction(isAdded: Bool, messageID: MessageID?) {
        guard !hideReaction, let parent, let messageID, messageID == parent.id else { return }
        updateParentMessageInList(parent)
    }

    /// The pin / save echoes (VM `:246-253`, `:349-375`): applied to the parent only, the list's four
    /// bodies — a pin without a stamp stamps now, in whole seconds; `pinnedBy` only when the echo
    /// has one; unpin and unsave clear. **Nothing goes on the bus** (the list emits those; the header
    /// does not).
    func applyParentPinSaveChange(_ echo: PinSaveEcho) {
        let payload = echo.message.value
        guard let parent, payload.id == parent.id else { return }
        let now = sdk.now().timeIntervalSince1970.rounded(.down)
        switch echo.kind {
        case .pinned:
            parent.pinnedAt = payload.pinnedAt > 0 ? payload.pinnedAt : now
            if !payload.pinnedBy.isEmpty { parent.pinnedBy = payload.pinnedBy }
        case .unpinned:
            parent.pinnedAt = 0
            parent.pinnedBy = ""
        case .saved:
            parent.savedAt = payload.savedAt > 0 ? payload.savedAt : now
        case .unsaved:
            parent.savedAt = 0
        }
        state.parent = map(parent)
    }

    // MARK: - The Kit bus

    /// The Kit's message events (VM `:384-398`): a send at `.success`, an edit at `.success`, a
    /// delete; everything else ignored.
    func handle(_ event: CometChatMessageEvent) {
        guard !isSeeded else { return }
        switch event {
        case .messageSent(let message, .success): handleUIMessageSent(message)
        case .messageEdited(let message, .success): handleMessageEdited(message)
        case .messageDeleted(let message): handleMessageDeleted(message)
        default: break
        }
    }

    /// A thread's subscription changed on any surface (Compose `:188-200`; Kotlin `:320-334`): for this
    /// parent, the held object is stamped and the bell flips — even when the bell is hidden or
    /// replaced. Nothing is re-emitted.
    func handle(_ event: CometChatThreadEvent) {
        guard !isSeeded else { return }
        switch event {
        case .subscriptionChanged(let parentMessageID, let subscribed):
            guard let parent, parent.id == parentMessageID else { return }
            parent.threadSubscribed = subscribed
            if state.threadSubscribed != subscribed { state.threadSubscribed = subscribed }
        }
    }
}
