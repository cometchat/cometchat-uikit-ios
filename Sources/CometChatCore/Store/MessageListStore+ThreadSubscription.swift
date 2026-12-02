import Foundation
import CometChatSDK

// Thread subscription in the list (plan D9): the parent, the THREAD_SUBSCRIPTION option's toggle and
// toasts, the `SubscriptionChanged` consumer, and the incoming and edited hooks. The utility —
// toggle, debounce, mirrors, stamping — is the event system's (`CometChatThreadSubscription`,
// events plan D10); the list only calls it. The option's rule and its two labels are
// ``MessageOptionsPolicy``'s (CometChatCore.md §6.1).

extension MessageListStore {

    // MARK: - The parent (Compose `CometChatMessageList.kt:807-813`, `:1230-1232`)

    /// The thread the list shows: the parent message's id, else the deprecated `parentMessageId`
    /// (`-1` in the main list) — Compose's `parentMessage?.id ?: parentMessageId`
    /// (`CometChatMessageList.kt:810`). Thread mode is this being `> 0` (`:813`). Pass it to
    /// ``setUser(_:parentMessageID:gotoMessageID:messagesRequestBuilder:)`` /
    /// ``setGroup(_:parentMessageID:gotoMessageID:messagesRequestBuilder:)``, and the parent itself
    /// to ``setParentMessage(_:)`` whenever it changes.
    public static func effectiveParentMessageID(parentMessage: BaseMessage?, parentMessageID: Int) -> Int {
        parentMessage?.id ?? parentMessageID
    }

    // MARK: - The option (Compose `CometChatMessageList.kt:983-1009`; Kotlin `:4029-4050`)

    /// The THREAD_SUBSCRIPTION option was chosen on `message`: the utility flips its thread — a root's
    /// own, a reply's parent's — from the list's current flag, and the outcome is a toast. The
    /// utility publishes the new state at once and the old one back on failure; the list learns
    /// both from the bus, like every other surface. A toggle the utility refuses (one in flight for
    /// the thread, or one under 400 ms ago) shows nothing.
    ///
    /// Compose reads the flag and the reply-ness off the list's current copy of the message
    /// (`vm.currentMessage`, `:900`); so does this. Nothing happens for a message the list does not
    /// hold — there is no SDK object to toggle.
    public func toggleThreadSubscription(_ message: ChatMessage) {
        guard !isSeeded else { return }
        let current = currentMessage(message)
        guard let raw = sdkMessage(for: current) else { return }
        let currentlySubscribed = current.threadSubscribed
        // A reply already lives in a thread → "in this thread"; a root does not yet (`:993-994`).
        let inThread = raw.parentMessageId != 0
        let utility = threadSubscription
        launch {
            guard let result = await utility.toggle(raw, currentlySubscribed: currentlySubscribed) else { return }
            self.showToast(Self.threadSubscriptionToast(result, inThread: inThread))
        }
    }

    /// The toast for a toggle's outcome (`CometChatMessageList.kt:991-1005`): unsubscribed or
    /// subscribed, each with the `…_no_replies` copy for a root; any failure, the failed copy.
    public static func threadSubscriptionToast(_ result: CometChatThreadSubscription.ToggleResult,
                                               inThread: Bool) -> String {
        switch result {
        case .success(_, let subscribed):
            switch (subscribed, inThread) {
            case (false, true): CometChatStrings.threadUnsubscribedToast
            case (false, false): CometChatStrings.threadUnsubscribedToastNoReplies
            case (true, true): CometChatStrings.threadSubscribedToast
            case (true, false): CometChatStrings.threadSubscribedToastNoReplies
            }
        case .failure:
            CometChatStrings.threadSubscriptionFailed
        }
    }

    // MARK: - Bus in (VM `:4478-4495`)

    /// The `SubscriptionChanged` consumer, started with the listeners (VM `:4484-4495`) and stopped
    /// with them (`:4739-4740`).
    func addThreadEventListener() {
        threadEventsTask?.cancel()
        let events = bus.threadEvents
        threadEventsTask = Task { [weak self] in
            for await event in events {
                guard !Task.isCancelled, let self else { return }
                self.handle(event)
            }
        }
    }

    func removeThreadEventListener() {
        threadEventsTask?.cancel()
        threadEventsTask = nil
    }

    /// A subscription changed on any surface — the header bell, another list's menu, a mirror
    /// (VM `:4486-4494`): the flag is written onto the parent when the ids match and onto every held
    /// message whose thread root is that id. **Nothing is re-emitted** on the bus.
    ///
    /// Android writes the flag onto the objects it holds and emits nothing, because its menu reads
    /// those objects on each long press. The SDK objects here are written the same way; the rows'
    /// values are copies, so they are stamped and republished — the pure list builds its menu from
    /// the published rows (`CometChatMessageList+Menu.swift` `currentMessage`).
    func handle(_ event: CometChatThreadEvent) {
        guard !isSeeded else { return }
        switch event {
        case .subscriptionChanged(let parentMessageID, let subscribed):
            if let parentMessage, parentMessage.id == parentMessageID {
                parentMessage.threadSubscribed = subscribed
            }
            var changed = false
            for index in rows.indices
            where CometChatThreadSubscription.threadRootId(rows[index].raw) == parentMessageID {
                rows[index].raw.threadSubscribed = subscribed
                if rows[index].message.threadSubscribed != subscribed {
                    rows[index].message = rows[index].message.replacing { $0.threadSubscribed = subscribed }
                    changed = true
                }
            }
            if changed { publish() }
        }
    }

    // MARK: - Incoming and edited (VM `:4758-4764`, `:4796`)

    /// `applyIncomingMessageSubscription(message, parentMessage)` (VM `:4796`): stamps a realtime
    /// message the server subscribed this user to (their own, or a reply mentioning them) and
    /// mirrors it; any other reply takes the parent's flag. Runs for every message for this chat,
    /// **before** the request filter — the server subscribed the user whether or not this list
    /// shows the message.
    func reconcileIncomingMessageSubscription(_ message: BaseMessage) {
        threadSubscription.applyIncomingMessageSubscription(message, parentMessage: parentMessage,
                                                            loggedInUserUID: loggedInUID)
    }

    /// `reconcileEditedMessageSubscription` (VM `:4758-4764`): an edit arrives without the flag, so it
    /// keeps what the held copy or the parent knows, and a reply edited to mention this user
    /// subscribes them. Runs before the carry-forward replace — from the SDK edit (`:4524`) and the
    /// Kit's `MessageEdited` SUCCESS (`:4208`).
    ///
    /// The held SDK object is passed, as Android passes its held object. A row whose flag was carried
    /// forward onto its value (CometChatCore.md §4.2) keeps it through the replace's own
    /// carry-forward.
    func reconcileEditedMessageSubscription(_ message: BaseMessage) {
        threadSubscription.applyEditedMessageSubscription(
            message, heldMessage: rows.first { $0.raw.id == message.id }?.raw,
            parentMessage: parentMessage, loggedInUserUID: loggedInUID)
    }
}
