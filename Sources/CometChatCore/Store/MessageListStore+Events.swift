import Foundation
import CometChatSDK

// What reaches the list from outside: the SDK's listeners through one `SDKEventProxy` (plan D3;
// VM `addListeners`, `:4476-4733`) and the Kit bus (VM `addLocalEventListeners`, `:3964-4466`).

extension MessageListStore {

    // MARK: - Listeners (VM `:3952-4019`, `:4476-4747`)

    /// `addListeners` (VM `:4476-4733`): the message, group, call and connection listeners, under
    /// one id per type, and the thread-events consumer (VM `:4484-4495`; `MessageListStore+ThreadSubscription.swift`).
    func addListeners() {
        listenersTag = listenerID
        addThreadEventListener()
        let proxy = SDKEventProxy(currentUserUID: loggedInUID, messageEvents: true,
                                  includesOwnTyping: true)
        proxy.onEvent = { [weak self] event in
            Task { @MainActor in self?.apply(event) }
        }
        self.proxy = proxy
        sdk.registerListeners(listenerID, proxy)
    }

    /// `removeListeners` (VM `:4738-4747`).
    func removeListeners() {
        removeThreadEventListener()
        guard proxy != nil else { return }
        sdk.registerListeners(listenerID, nil)
        proxy = nil
    }

    /// `addLocalEventListeners` (VM `:3964-4003`): the bus's message, group and call events.
    func addLocalEventListeners() {
        let messageEvents = bus.messageEvents
        let groupEvents = bus.groupEvents
        let callEvents = bus.callEvents
        busSubscriptions.add(Task { [weak self] in
            for await event in messageEvents {
                guard !Task.isCancelled, let self else { return }
                self.handle(event)
            }
        })
        busSubscriptions.add(Task { [weak self] in
            for await event in groupEvents {
                guard !Task.isCancelled, let self else { return }
                self.handle(event)
            }
        })
        busSubscriptions.add(Task { [weak self] in
            for await event in callEvents {
                guard !Task.isCancelled, let self else { return }
                self.handle(event)
            }
        })
    }

    /// `removeLocalEventListeners` (VM `:4010-4019`).
    func removeLocalEventListeners() {
        busSubscriptions.cancelAll()
    }

    /// Android's `onCleared` (VM `:5062-5077`): the stream observation and runs dropped, the service
    /// detached, the shared instance cleared **only if it is still this store's** — a newer store's
    /// `setUser` may already have replaced it — and the listeners removed.
    public func release() {
        stopStreamObservation()
        activeStreamMessages.removeAll()
        processedStreamingRunIDs.removeAll()
        aiStreamService?.detachListener(listenersTag ?? "")
        if isAgentChat, let service = aiStreamService, CometChatAIStreamService.getInstance() === service {
            CometChatAIStreamService.setInstance(nil)
        }
        smartRepliesTimer?.cancel()
        removeLocalEventListeners()
        removeListeners()
    }

    // MARK: - SDK events

    /// `internal` so tests drive the pipeline directly; exhaustive, with explicit `break`s for the
    /// events the list ignores.
    func apply(_ event: SDKEvent) {
        guard !isSeeded else { return }
        switch event {
        case .messageReceived(let box):
            // `onAIAssistantMessageReceived` is handled only outside an agent chat (VM `:4516-4520`),
            // where the stream service delivers the reply.
            if box.value is AIAssistantMessage, isAgentChat { return }
            handleIncomingMessage(box.value)

        case .messageEdited(let box):
            // VM `:4522-4540`: the subscription reconcile (`:4524`), then the replace.
            guard isMessageForCurrentChat(box.value) else { return }
            reconcileEditedMessageSubscription(box.value)
            updateMessage(box.value)

        case .messageModerated(let box):
            guard isMessageForCurrentChat(box.value) else { return }
            updateModeratedMessage(box.value)

        case .messageDeleted(let box):
            // VM `:4548-4556`: an agent chat removes deleted messages outright.
            guard isMessageForCurrentChat(box.value) else { return }
            if hideDeleteMessage || isAgentChat { removeMessage(box.value) } else { updateMessage(box.value) }

        case .pinSave(let echo):
            // `applyPinSaveEcho` (VM `:3494-3510`, `:4563-4610`; CometChatCore.md §4.3) — unless the
            // frame is this list's own action, already applied from the REST result (the SDK's
            // `consumePinSaveLocalEcho`, `CometChat.java:746`).
            if pinSaveEchoes.consume(messageID: echo.message.value.id, kind: echo.kind, now: sdk.now()) { return }
            applyPinSaveEcho(echo)

        case .receipt(let receipt):
            handleMessageReceipt(receipt)

        case .typing(let conversationID, let typist, let isTyping, _):
            handleTyping(conversationID: conversationID, user: typist, isTyping: isTyping)

        case .reaction(let reaction):
            handleReaction(messageID: reaction.messageID, conversationID: reaction.conversationID,
                           isAdded: reaction.isAdded)

        case .groupAction(let box, _, let kind, _, _):
            // VM `:4647-4686`: joined, left, kicked, banned and scope changed add the action
            // message. `added` is not one of them — Android's list view model does not override
            // `onMemberAddedToGroup` — and neither is `unbanned`, which it does not override
            // either (the groups list is the one Android listener that does).
            if case .added = kind { return }
            if case .unbanned = kind { return }
            if isMessageForCurrentChat(box.value) { addMessage(box.value) }

        case .callActivity(let box, let kind):
            // VM `:4707-4711`: the call listener's only non-empty callback is the ended one; the
            // other four are empty (`:4691-4705`).
            guard case .ended = kind else { return }
            if isMessageForCurrentChat(box.value) { addMessage(box.value) }

        case .reconnected:
            // `onConnected` (VM `:4716-4725`).
            if !rows.isEmpty {
                fetchMissedMessages()
            } else if !(isAgentChat && parentMessageID == -1) {
                fetchMessages()
            }

        case .connection(let notice):
            connectionNotice = notice

        case .conversationUpdated, .presence, .groupChanged, .conversationPinned,
             .conversationUnpinned:
            // Other stores' events; listed so a new case is a compile error here.
            break
        }
    }

    /// `handleIncomingMessage` (VM `:4785-4896`), in Android's order:
    /// 1. only this chat's messages;
    /// 2. the subscription reconcile (VM `:4796`) — before the filter, so a filtered message still
    ///    stamps and mirrors;
    /// 3. the request's filter, read back off the built request (ENG-38259), then
    ///    ``MessageListPolicy/shouldShowInList``;
    /// 4. in an agent chat, the agent's non-agentic messages are dropped and its final reply replaces
    ///    the stream placeholder of its run (or the only one);
    /// 5. in the main list, another user's thread reply raises its parent's count instead;
    /// 6. only this thread's messages, marked delivered;
    /// 7. appended only at the latest position — else ``hasMoreNewMessages`` (P8); another user's
    ///    message plays the sound, scrolls to the bottom and may schedule smart replies.
    func handleIncomingMessage(_ message: BaseMessage) {
        guard isMessageForCurrentChat(message) else { return }
        reconcileIncomingMessageSubscription(message)
        guard matchesConfiguredFilter(message) else { return }
        let value = row(message).message
        guard policy.shouldShowInList(value) else { return }

        if isAgentChat, message.sender?.uid == user?.uid {
            guard MessageMapper.wireCategory(message) == "agentic" else { return }
            if rows.contains(where: { $0.raw is StreamMessage }), let reply = message as? AIAssistantMessage,
               replaceStream(with: reply) {
                latestMessageID = reply.id
                markAsDelivered(reply)
                return
            }
        }

        if parentMessageID == -1, policy.isThreadedMessage(value) {
            if let me = sdk.loggedInUser(), message.sender?.uid == me.uid { return }
            updateReplyCount(parentMessageID: message.parentMessageId, replyMessageID: message.id)
            return
        }

        guard isThreadedMessageForCurrentChat(message) else { return }
        markAsDelivered(message)
        if isAtLatestPosition {
            addMessage(message)
            latestMessageID = message.id
            if message.sender?.uid != loggedInUID {
                playIncomingMessageSound(value)
                emitScrollToBottom()
                if shouldFetchSmartReplies(message) { scheduleSmartRepliesFetch() }
            }
        } else {
            hasMoreNewMessages = true
            publish()
        }
    }

    /// `handleMessageReceipt` (VM `:4908-4936`): a one-to-one chat takes delivered and read from the
    /// other user; a group takes delivered-to-all and read-by-all for itself.
    func handleMessageReceipt(_ receipt: MessageReceiptEvent) {
        guard !disableReceipt, let current = user?.uid ?? group?.guid else { return }
        if receipt.receiverIsGroup {
            guard receipt.receiverID == current else { return }
            switch receipt.kind {
            case .deliveredToAll: setReceipts(receipt, read: false)
            case .readByAll: setReceipts(receipt, read: true)
            case .delivered, .read: break
            }
        } else {
            guard receipt.senderUID == current else { return }
            switch receipt.kind {
            case .delivered: setReceipts(receipt, read: false)
            case .read: setReceipts(receipt, read: true)
            case .deliveredToAll, .readByAll: break
            }
        }
    }

    /// `setDeliveryReceipts` / `setReadReceipts` (VM `:4942-4989`); publishes only a change.
    func setReceipts(_ receipt: MessageReceiptEvent, read: Bool) {
        let seconds = read ? receipt.readAt : receipt.deliveredAt
        guard let stamped = MessageListRules.stamp(rows.map(\.message), receiptMessageID: receipt.messageID,
                                                   at: MessageMapper.date(seconds), read: read),
              stamped != rows.map(\.message) else { return }
        for index in rows.indices { rows[index].message = stamped[index] }
        publish()
    }

    /// `handleTypingStarted` / `handleTypingEnded` (VM `:4991-5014`): a start for this chat adds its
    /// sender once; an end removes its sender, whichever chat it names. The proxy drops the
    /// logged-in user's own typing before it gets here.
    func handleTyping(conversationID: String, user typist: ChatUser?, isTyping: Bool) {
        guard let typist else { return }
        if isTyping {
            guard conversationID == (user?.uid ?? group?.guid), !typingUsers.contains(where: { $0.id == typist.id }) else {
                return
            }
            typingUsers.append(typist)
        } else {
            typingUsers.removeAll { $0.id == typist.id }
        }
    }

    /// `handleReactionAdded` / `handleReactionRemoved` (VM `:5016-5060`): a reaction on a held message
    /// refetches it and replaces it — one round trip per event; a failed refetch leaves the row
    /// (L2). There is no disable switch: Android's `setDisableReactions` has no caller, so
    /// `hideReactions` never stops it (L26). An added reaction needs a conversation id; a removed one
    /// does not.
    func handleReaction(messageID: MessageID?, conversationID: String?, isAdded: Bool) {
        guard let messageID, !isSeeded else { return }
        if isAdded, conversationID == nil { return }
        guard rows.contains(where: { $0.message.id == messageID }) else { return }
        launch {
            if let updated = try? await self.repository.getMessage(messageID) { self.updateMessage(updated) }
        }
    }

    // MARK: - Reconnect (VM `:3856-3945`)

    /// `fetchMissedMessages` (VM `:3856-3867`): the action messages since the last row, then the
    /// messages since it.
    func fetchMissedMessages() {
        guard !rows.isEmpty else { return }
        launch {
            await self.updateListByActionMessages()
            await self.fetchNextMessagesOnReconnect()
        }
    }

    /// `updateListByActionMessages` (VM `:3883-3910`): each action's `actionOn` replaces its message —
    /// authoritatively for a pin / save action, with carry-forward for an edit or delete (plan D10).
    func updateListByActionMessages() async {
        guard let lastID = rows.last?.message.id,
              let actions = try? await repository.fetchActionMessages(from: lastID) else { return }
        for case let action as ActionMessage in actions where action.messageCategory == .action {
            guard let target = action.actionOn as? BaseMessage else { continue }
            if Self.isPinSaveAction(action) { replaceMessageAuthoritative(target) } else { updateMessage(target) }
        }
    }

    /// `fetchNextMessagesOnReconnect` (VM `:3925-3945`): the missed messages, appended without
    /// duplicates; a failure leaves ``hasMoreNewMessages`` as it was.
    ///
    /// Android fetches one page and leaves ``latestMessageID`` behind, so the list is no longer at its
    /// latest position and every live message after the reconnect waits for scroll-to-bottom
    /// (uikit-ios#1483 F8). Here pages are fetched until one comes back empty — up to
    /// ``reconnectPageLimit`` — and only then does the newest row become the latest. A gap still
    /// open after the limit, or after a failed page, keeps Android's behaviour: live messages wait,
    /// so none is shown past messages that were never loaded.
    func fetchNextMessagesOnReconnect() async {
        guard let lastID = rows.last?.message.id,
              var page = try? await repository.fetchNextMessages(from: lastID) else { return }
        var fetched = 1
        while !page.isEmpty {
            let before = rows.count
            rows = MessageListRules.appendNewer(page.map(row), to: rows, id: { $0.message.id })
            // A page that adds nothing new would be fetched again for ever.
            guard rows.count > before, fetched < Self.reconnectPageLimit,
                  let newest = rows.last?.message.id,
                  let next = try? await repository.fetchNextMessages(from: newest) else { break }
            page = next
            fetched += 1
        }
        if page.isEmpty, let newest = rows.last { latestMessageID = newest.message.id }
        hasMoreNewMessages = !page.isEmpty
        publish()
    }

    /// The most pages a reconnect fetches to reach the newest message: 300 messages at the
    /// default 30 a page.
    static let reconnectPageLimit = 10

    /// `isPinSaveAction` (VM `:2773-2779`): Android's action keys `pinned`, `unpinned`, `saved`,
    /// `unsaved` (`CometChatConstants.ActionKeys`). CometChatSDK 4.1.9's `actionType` enum has no case
    /// for them, so the action is read off the raw payload.
    static func isPinSaveAction(_ action: ActionMessage) -> Bool {
        let raw = action.rawMessage
        let key = (raw?["data"] as? [String: Any])?["action"] as? String ?? raw?["action"] as? String
        return ["pinned", "unpinned", "saved", "unsaved"].contains(key ?? "")
    }

    // MARK: - Kit bus (VM `:4022-4466`)

    func handle(_ event: CometChatMessageEvent) {
        switch event {
        case .messageSent(let message, let status): handleMessageSentEvent(message, status: status)
        case .messageEdited(let message, let status):
            // VM `:4199-4212`: the subscription reconcile (`:4208`), then the replace.
            guard status == .success, isMessageForCurrentChat(message) else { return }
            reconcileEditedMessageSubscription(message)
            updateMessage(message)
        case .messageDeleted(let message):
            // VM `:4222-4242`.
            guard isMessageForCurrentChat(message) else { return }
            if hideDeleteMessage || isAgentChat { removeMessage(message) } else { updateMessage(message) }
            emit(.messageDeleted(message))
        case .reactionAdded(let reaction):
            handleReaction(messageID: reaction.reaction?.messageId, conversationID: reaction.conversationId, isAdded: true)
        case .reactionRemoved(let reaction):
            handleReaction(messageID: reaction.reaction?.messageId, conversationID: reaction.conversationId, isAdded: false)
        default:
            break
        }
    }

    /// `handleMessageSentEvent` (VM `:4032-4109`).
    func handleMessageSentEvent(_ message: BaseMessage, status: MessageStatus) {
        guard isMessageForCurrentChat(message) else { return }
        if parentMessageID == -1, message.parentMessageId > 0 {
            // A thread reply sent from the main list counts on SUCCESS only (VM `:4042-4048`).
            if status == .success { updateReplyCount(parentMessageID: message.parentMessageId, replyMessageID: message.id) }
            return
        }
        guard isThreadedMessageForCurrentChat(message) else { return }
        switch status {
        case .inProgress:
            addMessage(message)
            clearSmartReplies()
        case .success:
            updateMessageOnSuccess(message)
            latestMessageID = message.id
            if isAgentChat, !agentChatParentMessageIDSet, parentMessageID == -1 {
                // The first send in an agent chat opens its thread (VM `:4069-4093`).
                parentMessageID = message.id
                agentChatParentMessageIDSet = true
                updateIdMap()
                hasMorePreviousMessages = false
                if let user {
                    repository.configureForUser(user, types: messagesTypes, categories: messagesCategories,
                                                parentMessageID: parentMessageID, builder: nil)
                } else if let group {
                    repository.configureForGroup(group, types: messagesTypes, categories: messagesCategories,
                                                 parentMessageID: parentMessageID, builder: nil)
                }
                publish()
            }
            if parentMessageID != -1, isAgentChat, let text = message as? TextMessage { addStreamMessage(text) }
        case .error:
            updateMessage(message)
        }
    }

    /// `updateMessageOnSuccess` (VM `:4171-4189`): matched by `muid` with the receipts carried (a
    /// receipt that won the race keeps its tick, ENG-39520); else by id; else added. Then a
    /// moderation verdict that beat SUCCESS is applied again over SUCCESS's `pending` status, the
    /// receipts kept (L310, ENG-40727 / ENG-40728).
    func updateMessageOnSuccess(_ message: BaseMessage) {
        placeSentMessage(message)
        if message.id > 0, let verdict = earlyModerationVerdicts.removeValue(forKey: message.id) {
            updateModeratedMessage(verdict, keepingReceipts: true)
        }
    }

    /// Android's `updateMessageOnSuccess` body (VM `:4171-4189`).
    private func placeSentMessage(_ message: BaseMessage) {
        let matched = message.muid.isEmpty ? nil : rows.first { $0.raw.muid == message.muid }
        if let held = matched ?? rows.first(where: { isRow($0, for: message) }) {
            MessageCarryForward.quote(held: held.raw, payload: message)
        }
        let payload = row(message)
        if !message.muid.isEmpty, let held = rows.first(where: { $0.raw.muid == message.muid }) {
            let reconciled = MessageCarryForward.sendSuccess(held: held.message, payload: payload.message)
            if replaceFirst(Row(message: reconciled, raw: message), where: { $0.raw.muid == message.muid }) { return }
        }
        if !replaceFirst(payload, where: { isRow($0, for: message) }) { addMessage(message) }
    }

    func handle(_ event: CometChatGroupEvent) {
        switch event {
        case .membersAdded(let actions, _, let group, let addedBy):
            // VM `:4266-4284`.
            guard isEventForCurrentGroup(group), parentMessageID == -1 else { return }
            for action in actions {
                if (action.message ?? "").isEmpty {
                    let by = (action.actionBy as? User)?.name ?? addedBy.name ?? ""
                    action.message = "\(by) added \((action.actionOn as? User)?.name ?? "")"
                }
                addMessage(action)
            }
        case .memberKicked(let action, _, _, let group):
            addGroupAction(action, group: group, verb: "kicked")
        case .memberBanned(let action, _, _, let group):
            addGroupAction(action, group: group, verb: "banned")
        case .memberUnbanned(let action, _, _, let group):
            addGroupAction(action, group: group, verb: "unbanned")
        case .memberScopeChanged(let action, _, _, _, let group):
            // VM `:4366-4381`: "<by> made <member> <newScope>".
            guard isEventForCurrentGroup(group), parentMessageID == -1 else { return }
            if (action.message ?? "").isEmpty {
                let by = (action.actionBy as? User)?.name ?? ""
                let member = (action.actionOn as? User)?.name ?? ""
                action.message = "\(by) made \(member) \(Self.scopeName(action.newScope))"
            }
            addMessage(action)
        default:
            break
        }
    }

    /// `handleMemberKickedEvent` / `Banned` / `Unbanned` (VM `:4294-4356`): a group action with no text
    /// is given Android's hard-coded English sentence, "<by> <verb> <member>" (L181), then added.
    func addGroupAction(_ action: ActionMessage, group: Group, verb: String) {
        guard isEventForCurrentGroup(group), parentMessageID == -1 else { return }
        if (action.message ?? "").isEmpty {
            let by = (action.actionBy as? User)?.name ?? ""
            let member = (action.actionOn as? User)?.name ?? ""
            action.message = "\(by) \(verb) \(member)"
        }
        addMessage(action)
    }

    /// Android's `Action.newScope`, the wire name.
    static func scopeName(_ scope: CometChat.GroupMemberScopeType) -> String {
        switch scope {
        case .admin: "admin"
        case .moderator: "moderator"
        case .participant: "participant"
        @unknown default: ""
        }
    }

    /// `isEventForCurrentGroup` (VM `:4250-4256`).
    func isEventForCurrentGroup(_ eventGroup: Group) -> Bool {
        guard let group else { return false }
        return group.guid == eventGroup.guid
    }

    func handle(_ event: CometChatCallEvent) {
        switch event {
        case .outgoingCall(let call):
            // VM `:4395-4403`.
            if isCallForCurrentChat(call) { addMessage(call) }
        case .callAccepted(let call), .callRejected(let call), .callEnded(let call):
            // VM `:4413-4466`: the held call is replaced, else added.
            guard isCallForCurrentChat(call) else { return }
            if !updateItem(call, where: { $0.id == call.id }) { addMessage(call) }
        }
    }

    /// `isCallForCurrentChat` (VM `:3570-3595`): main list only; a one-to-one call to the user, or from
    /// them to the logged-in user; a group call to the group.
    func isCallForCurrentChat(_ call: Call) -> Bool {
        guard parentMessageID == -1 else { return false }
        if let user {
            let initiator = (call.callInitiator as? User)?.uid
            return call.receiverUid == user.uid || (initiator == user.uid && call.receiverUid == loggedInUID)
        }
        if let group { return call.receiverUid == group.guid }
        return false
    }
}
