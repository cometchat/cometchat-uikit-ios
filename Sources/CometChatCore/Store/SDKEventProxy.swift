import Foundation
import CometChatSDK

/// What the store reacts to.
///
/// Mostly `Sendable` value types — no SDK object should cross from the delegate queue to the
/// main actor without a reason. Where a handler needs the SDK object itself — because it builds
/// its row from the message with `CometChatHelper.getConversationFromMessage` rather than
/// re-reading the conversation from the server, or because mapping it runs main-actor
/// formatters — the event carries it in an `SDKBox`, to be opened on the main actor and nowhere
/// else.
enum SDKEvent: Sendable {
    case conversationUpdated(ChatConversation)
    /// `conversationID` is the peer's uid, or the group's guid — not the SDK's `conversationId`.
    /// `isGroup` says which, since a uid and a guid can be the same string.
    case typing(conversationID: String, user: ChatUser?, isTyping: Bool, isGroup: Bool)
    /// `lastActiveAt` is what an offline event means to the message header's
    /// "Last seen"; lists ignore it. `user` is the callback's SDK `User`, as it is now — the
    /// conversations list hands it on as the row's `conversationWith` (Android
    /// `updateUserStatus`, VM:1227-1245), so a chat opened from the row starts from the user's
    /// current status. Read it on the main actor.
    case presence(uid: String, isOnline: Bool, lastActiveAt: Date? = nil, user: SDKBox<CometChatSDK.User>? = nil)
    case connection(ConnectionNotice?)
    /// A member joined, left, was kicked, banned, added or had their scope changed — the event's
    /// group, with its new member count. Sent alongside `groupAction`. The box carries the SDK
    /// object for callbacks that speak SDK types; read it on the main actor.
    case groupChanged(ChatGroup, SDKBox<CometChatSDK.Group>)
    /// The socket (re)connected — the SDK's `connected()`, which also fires on the
    /// first connect, as Android's `onConnected` does.
    case reconnected
    /// A conversation was pinned or unpinned — from this device (the SDK self-echoes the REST
    /// success) or from another one. Android routes both through the same apply helpers, which
    /// are idempotent, so the acting device receiving both is harmless (VM:590–601).
    case conversationPinned(SDKBox<CometChatSDK.Conversation>)
    case conversationUnpinned(SDKBox<CometChatSDK.Conversation>)

    // MARK: Message-level cases (plan D3; CometChatCore.md §4.1)
    //
    // Sent only by a proxy made with `messageEvents: true` — both lists', because each builds
    // its rows from the message itself. The payload stays the SDK object, boxed: the consumer
    // maps it on the main actor, because the mappers run the list's text formatters, which are
    // main-actor (`FormatterUtils`), and the message list keeps the SDK object for its
    // callbacks (`sdkMessage(for:)`).

    /// `onTextMessageReceived`, `onMediaMessageReceived`, `onCustomMessageReceived`,
    /// `onCardMessageReceived` and `onAIAssistantMessageReceived` (VM `:4500-4520`; Android's
    /// conversations VM:604–625). A thread reply arrives here too, with `parentMessageId > 0` —
    /// there is no thread-reply delegate.
    case messageReceived(SDKBox<BaseMessage>)
    /// `onMessageEdited` (VM `:4522`). Android's conversations VM handles edit and delete
    /// identically (VM:625–637), so that list takes both cases in one branch.
    case messageEdited(SDKBox<BaseMessage>)
    /// `onMessageDeleted` (VM `:4548`).
    case messageDeleted(SDKBox<BaseMessage>)
    /// `onMessageModerated` (VM `:4542`).
    case messageModerated(SDKBox<BaseMessage>)
    /// `onMessagePinned` / `Unpinned` / `Saved` / `Unsaved` (VM `:4563-4610`).
    case pinSave(PinSaveEcho)
    /// The four receipt callbacks (VM `:4612-4626`). Values, not a boxed SDK object: the
    /// conversations list patches its row's last message from them too.
    case receipt(MessageReceiptEvent)
    /// `onMessageReactionAdded` / `Removed` (VM `:4636-4642`).
    case reaction(ChatReactionEvent)
    /// A group action — the action message a row can be built from, with the group it happened
    /// in, what kind it was, and whether the acted-on member is us (Android's
    /// `isCurrentUser(…)`, which turns "update" into "remove"). Each list filters: the message
    /// list adds the action message for `joined` / `left` / `kicked` / `banned` /
    /// `scopeChanged` and ignores `added`, because Android's list view model does not override
    /// `onMemberAddedToGroup` (VM `:4647-4686`); the conversations list branches on the kind
    /// and on `affectsMe`.
    ///
    /// `user` is who the callback is about — the joiner, the kicked member, the one whose scope
    /// changed — taken from the callback's own argument. The group-members list needs it; it
    /// is defaulted so every other construction site reads as it did.
    case groupAction(SDKBox<ActionMessage>, SDKBox<CometChatSDK.Group>, GroupAction, affectsMe: Bool,
                     user: SDKBox<CometChatSDK.User>? = nil)
    /// A call the SDK pushed: received, accepted, rejected, cancelled or ended. The
    /// conversations list registers for all five (VM:782–811) and gates them on the
    /// conversation-update settings; the message list matches `.ended` only (VM `:4707`).
    case callActivity(SDKBox<Call>, CallActivity)

    /// Which group callback fired. The branches differ (Android VM:674–758), so the kind
    /// travels with the event rather than being guessed from the action message.
    enum GroupAction: Sendable {
        case joined, left, kicked, banned, added
        /// Sent for the groups list alone (Android groups VM:425–432). The message list and the
        /// conversations list have no handler for it on Android, so both ignore it here.
        case unbanned
        case scopeChanged(to: String)
    }

    /// Which call callback fired. The message list acts on `.ended` alone; the conversations
    /// list treats all five the same, so the kind is carried rather than guessed.
    enum CallActivity: Sendable { case received, accepted, rejected, cancelled, ended }
}

/// A pin / save echo from the SDK (CometChatCore.md §4.3). Applied by `message-list/pin-save`.
struct PinSaveEcho: Sendable {
    enum Kind: Sendable { case pinned, unpinned, saved, unsaved }
    let kind: Kind
    let message: SDKBox<BaseMessage>
}

/// A delivery or read receipt, as values (VM `handleMessageReceipt`, `:4908-4936`).
struct MessageReceiptEvent: Hashable, Sendable {
    enum Kind: Hashable, Sendable { case delivered, read, deliveredToAll, readByAll }
    let kind: Kind
    /// The receipt's message id — the SDK's `messageId` string, as an id; `0` when not numeric.
    let messageID: MessageID
    let senderUID: String?
    let receiverID: String
    let receiverIsGroup: Bool
    /// Seconds since 1970; `0` when the SDK sent none.
    let deliveredAt: Double
    let readAt: Double
}

/// A reaction added to or removed from a message (VM `:5016-5060`) — not the SDK's
/// `ReactionEvent`, whose name the SDK owns.
struct ChatReactionEvent: Hashable, Sendable {
    let isAdded: Bool
    /// `reaction.messageId`; `nil` when the event carries no reaction.
    let messageID: MessageID?
    let conversationID: String?
}

/// Adapts the SDK's `@objc` delegates into one `Sendable` event stream.
///
/// Exists because the delegates are `@objc` (so the conformer must be an
/// `NSObject`, which a `@MainActor @Observable` store should not be), and
/// because callbacks arrive on an unspecified queue carrying non-`Sendable`
/// SDK classes. Converting to values *here* solves both at once.
///
/// It is a **pure adapter**: it decides which event a callback is and which conversation it
/// belongs to, and nothing else. Every behavioural gate — threaded replies, custom-message
/// filtering, the conversation-update settings — lives in the store, on the main actor, where
/// Android's ViewModel keeps it and where a test can drive it (Android VM:1424–1455).
final class SDKEventProxy: NSObject, @unchecked Sendable {
    /// Set once before the proxy is registered; read from delegate queues.
    var onEvent: (@Sendable (SDKEvent) -> Void)?
    private let currentUserUID: String?
    /// Whether the message-level cases are sent — both lists', so the presence-only stores keep
    /// receiving exactly what they did.
    private let messageEvents: Bool
    /// Whether the logged-in user's own typing is forwarded. The message list's alone: Android's
    /// list adds any typist for the chat (VM `:4991-5008`), while a list that draws a row per
    /// conversation must never light up its own row.
    private let includesOwnTyping: Bool
    /// Whether the SDK's interactive messages — forms, schedulers, custom-interactive — are sent as
    /// `messageReceived`. The thread header's alone (batch plan §6.1 A6: every reply kind counts), so
    /// every other store's stream is exactly what it was.
    private let interactiveMessages: Bool

    init(currentUserUID: String?, messageEvents: Bool = false, includesOwnTyping: Bool = false,
         interactiveMessages: Bool = false) {
        self.currentUserUID = currentUserUID
        self.messageEvents = messageEvents
        self.includesOwnTyping = includesOwnTyping
        self.interactiveMessages = interactiveMessages
        super.init()
    }

    /// Sends `event()` when this proxy sends message-level cases.
    private func emitMessage(_ event: @autoclosure () -> SDKEvent) {
        if messageEvents { emit(event()) }
    }

    private func emit(_ event: SDKEvent) { onEvent?(event) }

    /// Android's `equalsIgnoreCase`.
    private func isMe(_ user: CometChatSDK.User?) -> Bool {
        guard let uid = user?.uid, let currentUserUID else { return false }
        return uid.lowercased() == currentUserUID.lowercased()
    }
}

// MARK: - Messages

extension SDKEventProxy: CometChatMessageDelegate {
    @objc func onTextMessageReceived(textMessage: TextMessage) {
        emitMessage(.messageReceived(SDKBox(textMessage)))
    }
    @objc func onMediaMessageReceived(mediaMessage: MediaMessage) {
        emitMessage(.messageReceived(SDKBox(mediaMessage)))
    }
    @objc func onCustomMessageReceived(customMessage: CustomMessage) {
        emitMessage(.messageReceived(SDKBox(customMessage)))
    }
    /// Android listens for these two as well (VM:617–623); without them a card or an agent
    /// reply never moved its row until the next full fetch.
    @objc func onCardMessageReceived(cardMessage: CardMessage) {
        emitMessage(.messageReceived(SDKBox(cardMessage)))
    }
    @objc func onAIAssistantMessageReceived(_ message: AIAssistantMessage) {
        emitMessage(.messageReceived(SDKBox(message)))
    }
    /// Forms, schedulers and custom-interactive messages — SDK 4.1.9 has one callback for the three
    /// (`CometChatSDK.swiftinterface:1616`). Sent only by a proxy made with `interactiveMessages: true`
    /// (the thread header's), so the message list's and the conversations' streams are unchanged.
    @objc func onInteractiveMessageReceived(interactiveMessage: InteractiveMessage) {
        if interactiveMessages { emitMessage(.messageReceived(SDKBox(interactiveMessage))) }
    }

    @objc func onMessagesDelivered(receipt: MessageReceipt) {
        emitMessage(.receipt(Self.receipt(receipt, .delivered)))
    }
    @objc func onMessagesRead(receipt: MessageReceipt) {
        emitMessage(.receipt(Self.receipt(receipt, .read)))
    }
    @objc func onMessagesDeliveredToAll(receipt: MessageReceipt) {
        emitMessage(.receipt(Self.receipt(receipt, .deliveredToAll)))
    }
    @objc func onMessagesReadByAll(receipt: MessageReceipt) {
        emitMessage(.receipt(Self.receipt(receipt, .readByAll)))
    }

    @objc func onMessageEdited(message: BaseMessage) {
        emitMessage(.messageEdited(SDKBox(message)))
    }
    @objc func onMessageDeleted(message: BaseMessage) {
        emitMessage(.messageDeleted(SDKBox(message)))
    }
    @objc func onMessageModerated(_ message: BaseMessage) {
        emitMessage(.messageModerated(SDKBox(message)))
    }
    @objc func onMessagePinned(message: BaseMessage) {
        emitMessage(.pinSave(PinSaveEcho(kind: .pinned, message: SDKBox(message))))
    }
    @objc func onMessageUnpinned(message: BaseMessage) {
        emitMessage(.pinSave(PinSaveEcho(kind: .unpinned, message: SDKBox(message))))
    }
    @objc func onMessageSaved(message: BaseMessage) {
        emitMessage(.pinSave(PinSaveEcho(kind: .saved, message: SDKBox(message))))
    }
    @objc func onMessageUnsaved(message: BaseMessage) {
        emitMessage(.pinSave(PinSaveEcho(kind: .unsaved, message: SDKBox(message))))
    }
    @objc func onMessageReactionAdded(reactionEvent: ReactionEvent) {
        emitMessage(.reaction(Self.reaction(reactionEvent, isAdded: true)))
    }
    @objc func onMessageReactionRemoved(reactionEvent: ReactionEvent) {
        emitMessage(.reaction(Self.reaction(reactionEvent, isAdded: false)))
    }

    /// Conversation pin and unpin. The SDK put these on the **message** delegate rather than
    /// giving them one of their own (`CometChat.swift:76–79`), which is why they are here and
    /// not beside the group callbacks; Android registers a `ConversationListener` for the same
    /// two events (VM:594–601).
    @objc func onConversationPinned(conversation: CometChatSDK.Conversation) {
        emit(.conversationPinned(SDKBox(conversation)))
    }
    @objc func onConversationUnpinned(conversation: CometChatSDK.Conversation) {
        emit(.conversationUnpinned(SDKBox(conversation)))
    }

    /// A receipt, read on the delegate queue.
    static func receipt(_ r: MessageReceipt, _ kind: MessageReceiptEvent.Kind) -> MessageReceiptEvent {
        MessageReceiptEvent(kind: kind, messageID: Int(r.messageId) ?? 0, senderUID: r.sender?.uid,
                            receiverID: r.receiverId, receiverIsGroup: r.receiverType == .group,
                            deliveredAt: r.deliveredAt, readAt: r.readAt)
    }

    /// A reaction event, read on the delegate queue.
    static func reaction(_ e: ReactionEvent, isAdded: Bool) -> ChatReactionEvent {
        ChatReactionEvent(isAdded: isAdded, messageID: e.reaction?.messageId, conversationID: e.conversationId)
    }

    @objc func onTypingStarted(_ typingDetails: TypingIndicator) { typing(typingDetails, true) }
    @objc func onTypingEnded(_ typingDetails: TypingIndicator) { typing(typingDetails, false) }

    private func typing(_ details: TypingIndicator, _ isTyping: Bool) {
        // Our own typing must never light up our own row, whatever the case of the uid. The
        // message list's proxy keeps it: Android's list view model adds any typist for this
        // chat (VM `:4991-5008`).
        guard includesOwnTyping || !isMe(details.sender) else { return }
        let id = details.receiverType == .group
            ? details.receiverID
            : (details.sender?.uid ?? details.receiverID)
        // Map here, on the delegate queue: the event must carry only Sendable
        // values, and knowing WHO types is what lets a group row say
        // "Alice and Bob are typing…" instead of a bare "typing…".
        let user = details.sender.map(ConversationMapper.map)
        emit(.typing(conversationID: id, user: user, isTyping: isTyping,
                     isGroup: details.receiverType == .group))
    }
}

// MARK: - Presence

extension SDKEventProxy: CometChatUserDelegate {
    @objc func onUserOnline(user: CometChatSDK.User) {
        guard let uid = user.uid else { return }
        emit(.presence(uid: uid, isOnline: true, lastActiveAt: UserMapper.map(user).lastActiveAt, user: SDKBox(user)))
    }
    @objc func onUserOffline(user: CometChatSDK.User) {
        guard let uid = user.uid else { return }
        emit(.presence(uid: uid, isOnline: false, lastActiveAt: UserMapper.map(user).lastActiveAt, user: SDKBox(user)))
    }
}

// MARK: - Groups

extension SDKEventProxy: CometChatGroupDelegate {
    @objc func onGroupMemberJoined(action: ActionMessage, joinedUser: CometChatSDK.User, joinedGroup: Group) {
        groupAction(action, joinedGroup, .joined, affectsMe: isMe(joinedUser), user: joinedUser)
    }
    @objc func onGroupMemberLeft(action: ActionMessage, leftUser: CometChatSDK.User, leftGroup: Group) {
        groupAction(action, leftGroup, .left, affectsMe: isMe(leftUser), user: leftUser)
    }
    @objc func onGroupMemberKicked(action: ActionMessage, kickedUser: CometChatSDK.User,
                                   kickedBy: CometChatSDK.User, kickedFrom: Group) {
        groupAction(action, kickedFrom, .kicked, affectsMe: isMe(kickedUser), user: kickedUser)
    }
    @objc func onGroupMemberBanned(action: ActionMessage, bannedUser: CometChatSDK.User,
                                   bannedBy: CometChatSDK.User, bannedFrom: Group) {
        groupAction(action, bannedFrom, .banned, affectsMe: isMe(bannedUser), user: bannedUser)
    }
    /// Android's groups list is the one listener that overrides this (groups VM:425–432). It is
    /// sent as a `groupAction` only: `groupChanged` is the message header's event, and the
    /// header has never been told about an unban.
    @objc func onGroupMemberUnbanned(action: ActionMessage, unbannedUser: CometChatSDK.User,
                                     unbannedBy: CometChatSDK.User, unbannedFrom: Group) {
        emit(.groupAction(SDKBox(action), SDKBox(unbannedFrom), .unbanned,
                          affectsMe: isMe(unbannedUser), user: SDKBox(unbannedUser)))
    }
    /// **`onMemberAddedToGroup`, not `onGroupMemberAdded`.** The delegate declares the former;
    /// a method named the latter compiles, looks like an override and is never called, which is
    /// why members added to a group used not to appear until the next fetch.
    @objc func onMemberAddedToGroup(action: ActionMessage, addedBy: CometChatSDK.User,
                                    addedUser: CometChatSDK.User, addedTo: Group) {
        groupAction(action, addedTo, .added, affectsMe: isMe(addedUser), user: addedUser)
    }
    /// Android's `onGroupMemberScopeChanged` (VM:725–741; message list VM `:4673-4686`); the v6
    /// proxy had no scope handler at all, so a promotion never reached the row (G23).
    @objc func onGroupMemberScopeChanged(action: ActionMessage, scopeChangeduser: CometChatSDK.User,
                                         scopeChangedBy: CometChatSDK.User, scopeChangedTo: String,
                                         scopeChangedFrom: String, group: Group) {
        groupAction(action, group, .scopeChanged(to: scopeChangedTo),
                    affectsMe: isMe(scopeChangeduser), user: scopeChangeduser)
    }
}

extension SDKEventProxy {
    /// Maps here, on the delegate queue, like every other event. `groupChanged` is the message
    /// header's event; `groupAction` is the lists'.
    private func groupAction(_ action: ActionMessage, _ group: CometChatSDK.Group,
                             _ kind: SDKEvent.GroupAction, affectsMe: Bool,
                             user: CometChatSDK.User) {
        emit(.groupAction(SDKBox(action), SDKBox(group), kind, affectsMe: affectsMe, user: SDKBox(user)))
        emit(.groupChanged(ConversationMapper.map(group), SDKBox(group)))
    }
}

// MARK: - Calls

extension SDKEventProxy: CometChatCallDelegate {
    @objc func onIncomingCallReceived(incomingCall: Call?, error: CometChatException?) {
        callActivity(incomingCall, .received)
    }
    @objc func onOutgoingCallAccepted(acceptedCall: Call?, error: CometChatException?) {
        callActivity(acceptedCall, .accepted)
    }
    @objc func onOutgoingCallRejected(rejectedCall: Call?, error: CometChatException?) {
        callActivity(rejectedCall, .rejected)
    }
    @objc func onIncomingCallCancelled(canceledCall: Call?, error: CometChatException?) {
        callActivity(canceledCall, .cancelled)
    }
    @objc func onCallEndedMessageReceived(endedCall: Call?, error: CometChatException?) {
        callActivity(endedCall, .ended)
    }

    private func callActivity(_ call: Call?, _ kind: SDKEvent.CallActivity) {
        guard let call else { return }
        emit(.callActivity(SDKBox(call), kind))
    }
}

// MARK: - Connection

extension SDKEventProxy: CometChatConnectionDelegate {
    @objc func connected() { emit(.reconnected) }
    /// Android's `onConnectionError` is an explicit no-op (VM:774–776) — the list keeps what it
    /// has and the next `connected()` refreshes it.
    @objc func onConnectionError(error: CometChatException) {
    }
}
