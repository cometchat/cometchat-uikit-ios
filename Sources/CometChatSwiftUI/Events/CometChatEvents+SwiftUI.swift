import SwiftUI
import CometChatCore
import CometChatSDK

// The Kit event bus in SwiftUI — Android's `LifecycleOwner` helpers
// (`core/events/CometChatEventExtensions.kt`) as view modifiers: six per family
// and forty per event, with Android's names after an inserted `CometChat`
// (`onMessageSent` → `.onCometChatMessageSent`), and each event's fields as the
// closure's arguments, in Android's order.
//
// A modifier subscribes while its view is on screen and stops when the view
// goes — Android's default ON_START…ON_STOP window. Handlers run on the main
// actor. Android's `startEvent` / `stopEvent` parameters have no counterpart: a
// SwiftUI view has one lifetime.
//
// Every per-event modifier is the same two lines over its family modifier, so
// the names and argument lists are checked against Android's by the parity gate
// (events plan tests.md §1, gate 2), not by eye.

extension EnvironmentValues {
    /// The bus the event modifiers below subscribe to. `nil` means
    /// ``CometChatEvents/shared``. Tests and previews set an isolated bus.
    @Entry var cometChatEvents: CometChatEvents? = nil
}

/// Subscribes to one family for as long as the view is on screen.
private struct CometChatEventSubscription<Event>: ViewModifier {
    @Environment(\.cometChatEvents) private var injected
    let stream: KeyPath<CometChatEvents, AsyncStream<Event>>
    let action: @MainActor (Event) -> Void

    func body(content: Content) -> some View {
        content.task {
            let bus = injected ?? .shared
            for await event in bus[keyPath: stream] { action(event) }
        }
    }
}

extension View {
    // MARK: Family modifiers — Android `onMessageEvents` … `onUIEvents`

    /// Every ``CometChatMessageEvent``, while this view is on screen — Android's `onMessageEvents` (:146).
    public func onCometChatMessageEvents(perform action: @escaping @MainActor (CometChatMessageEvent) -> Void) -> some View {
        modifier(CometChatEventSubscription(stream: \.messageEvents, action: action))
    }

    /// Every ``CometChatUserEvent``, while this view is on screen — Android's `onUserEvents` (:168).
    public func onCometChatUserEvents(perform action: @escaping @MainActor (CometChatUserEvent) -> Void) -> some View {
        modifier(CometChatEventSubscription(stream: \.userEvents, action: action))
    }

    /// Every ``CometChatGroupEvent``, while this view is on screen — Android's `onGroupEvents` (:190).
    public func onCometChatGroupEvents(perform action: @escaping @MainActor (CometChatGroupEvent) -> Void) -> some View {
        modifier(CometChatEventSubscription(stream: \.groupEvents, action: action))
    }

    /// Every ``CometChatCallEvent``, while this view is on screen — Android's `onCallEvents` (:212).
    public func onCometChatCallEvents(perform action: @escaping @MainActor (CometChatCallEvent) -> Void) -> some View {
        modifier(CometChatEventSubscription(stream: \.callEvents, action: action))
    }

    /// Every ``CometChatConversationEvent``, while this view is on screen — Android's `onConversationEvents` (:234).
    public func onCometChatConversationEvents(perform action: @escaping @MainActor (CometChatConversationEvent) -> Void) -> some View {
        modifier(CometChatEventSubscription(stream: \.conversationEvents, action: action))
    }

    /// Every ``CometChatUIEvent``, while this view is on screen — Android's `onUIEvents` (:256).
    public func onCometChatUIEvents(perform action: @escaping @MainActor (CometChatUIEvent) -> Void) -> some View {
        modifier(CometChatEventSubscription(stream: \.uiEvents, action: action))
    }

    // MARK: Per-event modifiers — Android `onMessageSent` … `onOpenChat`

    /// Android's `onMessageSent` (:279).
    public func onCometChatMessageSent(perform action: @escaping @MainActor (BaseMessage, MessageStatus) -> Void) -> some View {
        onCometChatMessageEvents { event in
            if case .messageSent(let a, let b) = event { action(a, b) }
        }
    }

    /// Android's `onMessageEdited` (:293).
    public func onCometChatMessageEdited(perform action: @escaping @MainActor (BaseMessage, MessageStatus) -> Void) -> some View {
        onCometChatMessageEvents { event in
            if case .messageEdited(let a, let b) = event { action(a, b) }
        }
    }

    /// Android's `onMessageDeleted` (:307).
    public func onCometChatMessageDeleted(perform action: @escaping @MainActor (BaseMessage) -> Void) -> some View {
        onCometChatMessageEvents { event in
            if case .messageDeleted(let a) = event { action(a) }
        }
    }

    /// Android's `onMessagePinned` (:321).
    public func onCometChatMessagePinned(perform action: @escaping @MainActor (BaseMessage) -> Void) -> some View {
        onCometChatMessageEvents { event in
            if case .messagePinned(let a) = event { action(a) }
        }
    }

    /// Android's `onMessageUnpinned` (:335).
    public func onCometChatMessageUnpinned(perform action: @escaping @MainActor (BaseMessage) -> Void) -> some View {
        onCometChatMessageEvents { event in
            if case .messageUnpinned(let a) = event { action(a) }
        }
    }

    /// Android's `onMessageSaved` (:349).
    public func onCometChatMessageSaved(perform action: @escaping @MainActor (BaseMessage) -> Void) -> some View {
        onCometChatMessageEvents { event in
            if case .messageSaved(let a) = event { action(a) }
        }
    }

    /// Android's `onMessageUnsaved` (:363).
    public func onCometChatMessageUnsaved(perform action: @escaping @MainActor (BaseMessage) -> Void) -> some View {
        onCometChatMessageEvents { event in
            if case .messageUnsaved(let a) = event { action(a) }
        }
    }

    /// Android's `onMessageRead` (:377).
    public func onCometChatMessageRead(perform action: @escaping @MainActor (BaseMessage) -> Void) -> some View {
        onCometChatMessageEvents { event in
            if case .messageRead(let a) = event { action(a) }
        }
    }

    /// A text, media or custom message received — Android's `onMessageReceived` (:391),
    /// which covers all three `…Received` events.
    public func onCometChatMessageReceived(perform action: @escaping @MainActor (BaseMessage) -> Void) -> some View {
        onCometChatMessageEvents { event in
            switch event {
            case .textMessageReceived(let message): action(message)
            case .mediaMessageReceived(let message): action(message)
            case .customMessageReceived(let message): action(message)
            default: break
            }
        }
    }

    /// Android's `onTextMessageReceived` (:409).
    public func onCometChatTextMessageReceived(perform action: @escaping @MainActor (TextMessage) -> Void) -> some View {
        onCometChatMessageEvents { event in
            if case .textMessageReceived(let a) = event { action(a) }
        }
    }

    /// Android's `onMediaMessageReceived` (:423).
    public func onCometChatMediaMessageReceived(perform action: @escaping @MainActor (MediaMessage) -> Void) -> some View {
        onCometChatMessageEvents { event in
            if case .mediaMessageReceived(let a) = event { action(a) }
        }
    }

    /// Android's `onCustomMessageReceived` (:437).
    public func onCometChatCustomMessageReceived(perform action: @escaping @MainActor (CustomMessage) -> Void) -> some View {
        onCometChatMessageEvents { event in
            if case .customMessageReceived(let a) = event { action(a) }
        }
    }

    /// Android's `onTypingStarted` (:451).
    public func onCometChatTypingStarted(perform action: @escaping @MainActor (TypingIndicator) -> Void) -> some View {
        onCometChatMessageEvents { event in
            if case .typingStarted(let a) = event { action(a) }
        }
    }

    /// Android's `onTypingEnded` (:465).
    public func onCometChatTypingEnded(perform action: @escaping @MainActor (TypingIndicator) -> Void) -> some View {
        onCometChatMessageEvents { event in
            if case .typingEnded(let a) = event { action(a) }
        }
    }

    /// Android's `onMessagesDelivered` (:479).
    public func onCometChatMessagesDelivered(perform action: @escaping @MainActor (MessageReceipt) -> Void) -> some View {
        onCometChatMessageEvents { event in
            if case .messagesDelivered(let a) = event { action(a) }
        }
    }

    /// Android's `onMessagesRead` (:493).
    public func onCometChatMessagesRead(perform action: @escaping @MainActor (MessageReceipt) -> Void) -> some View {
        onCometChatMessageEvents { event in
            if case .messagesRead(let a) = event { action(a) }
        }
    }

    /// Android's `onReactionAdded` (:507).
    public func onCometChatReactionAdded(perform action: @escaping @MainActor (ReactionEvent) -> Void) -> some View {
        onCometChatMessageEvents { event in
            if case .reactionAdded(let a) = event { action(a) }
        }
    }

    /// Android's `onReactionRemoved` (:521).
    public func onCometChatReactionRemoved(perform action: @escaping @MainActor (ReactionEvent) -> Void) -> some View {
        onCometChatMessageEvents { event in
            if case .reactionRemoved(let a) = event { action(a) }
        }
    }

    /// Android's `onTransientMessageReceived` (:535).
    public func onCometChatTransientMessageReceived(perform action: @escaping @MainActor (TransientMessage) -> Void) -> some View {
        onCometChatMessageEvents { event in
            if case .transientMessageReceived(let a) = event { action(a) }
        }
    }

    /// Android's `onLiveReaction` (:549).
    public func onCometChatLiveReaction(perform action: @escaping @MainActor (String) -> Void) -> some View {
        onCometChatMessageEvents { event in
            if case .liveReaction(let a) = event { action(a) }
        }
    }

    /// Android's `onUserBlocked` (:565).
    public func onCometChatUserBlocked(perform action: @escaping @MainActor (User) -> Void) -> some View {
        onCometChatUserEvents { event in
            if case .userBlocked(let a) = event { action(a) }
        }
    }

    /// Android's `onUserUnblocked` (:579).
    public func onCometChatUserUnblocked(perform action: @escaping @MainActor (User) -> Void) -> some View {
        onCometChatUserEvents { event in
            if case .userUnblocked(let a) = event { action(a) }
        }
    }

    /// Android's `onGroupCreated` (:595).
    public func onCometChatGroupCreated(perform action: @escaping @MainActor (CometChatSDK.Group) -> Void) -> some View {
        onCometChatGroupEvents { event in
            if case .groupCreated(let a) = event { action(a) }
        }
    }

    /// Android's `onGroupDeleted` (:609).
    public func onCometChatGroupDeleted(perform action: @escaping @MainActor (CometChatSDK.Group) -> Void) -> some View {
        onCometChatGroupEvents { event in
            if case .groupDeleted(let a) = event { action(a) }
        }
    }

    /// Android's `onGroupLeft` (:623).
    public func onCometChatGroupLeft(perform action: @escaping @MainActor (ActionMessage, User, CometChatSDK.Group) -> Void) -> some View {
        onCometChatGroupEvents { event in
            if case .groupLeft(let a, let b, let c) = event { action(a, b, c) }
        }
    }

    /// Android's `onMemberJoined` (:637).
    public func onCometChatMemberJoined(perform action: @escaping @MainActor (User, CometChatSDK.Group) -> Void) -> some View {
        onCometChatGroupEvents { event in
            if case .memberJoined(let a, let b) = event { action(a, b) }
        }
    }

    /// Android's `onMembersAdded` (:651).
    public func onCometChatMembersAdded(perform action: @escaping @MainActor ([ActionMessage], [User], CometChatSDK.Group, User) -> Void) -> some View {
        onCometChatGroupEvents { event in
            if case .membersAdded(let a, let b, let c, let d) = event { action(a, b, c, d) }
        }
    }

    /// Android's `onMemberKicked` (:665).
    public func onCometChatMemberKicked(perform action: @escaping @MainActor (ActionMessage, User, User, CometChatSDK.Group) -> Void) -> some View {
        onCometChatGroupEvents { event in
            if case .memberKicked(let a, let b, let c, let d) = event { action(a, b, c, d) }
        }
    }

    /// Android's `onMemberBanned` (:679).
    public func onCometChatMemberBanned(perform action: @escaping @MainActor (ActionMessage, User, User, CometChatSDK.Group) -> Void) -> some View {
        onCometChatGroupEvents { event in
            if case .memberBanned(let a, let b, let c, let d) = event { action(a, b, c, d) }
        }
    }

    /// Android's `onMemberUnbanned` (:693).
    public func onCometChatMemberUnbanned(perform action: @escaping @MainActor (ActionMessage, User, User, CometChatSDK.Group) -> Void) -> some View {
        onCometChatGroupEvents { event in
            if case .memberUnbanned(let a, let b, let c, let d) = event { action(a, b, c, d) }
        }
    }

    /// Android's `onMemberScopeChanged` (:707).
    public func onCometChatMemberScopeChanged(perform action: @escaping @MainActor (ActionMessage, User, String, String, CometChatSDK.Group) -> Void) -> some View {
        onCometChatGroupEvents { event in
            if case .memberScopeChanged(let a, let b, let c, let d, let e) = event { action(a, b, c, d, e) }
        }
    }

    /// Android's `onOwnershipChanged` (:721).
    public func onCometChatOwnershipChanged(perform action: @escaping @MainActor (CometChatSDK.Group, GroupMember) -> Void) -> some View {
        onCometChatGroupEvents { event in
            if case .ownershipChanged(let a, let b) = event { action(a, b) }
        }
    }

    /// Android's `onOutgoingCall` (:738).
    public func onCometChatOutgoingCall(perform action: @escaping @MainActor (Call) -> Void) -> some View {
        onCometChatCallEvents { event in
            if case .outgoingCall(let a) = event { action(a) }
        }
    }

    /// Android's `onCallAccepted` (:752).
    public func onCometChatCallAccepted(perform action: @escaping @MainActor (Call) -> Void) -> some View {
        onCometChatCallEvents { event in
            if case .callAccepted(let a) = event { action(a) }
        }
    }

    /// Android's `onCallRejected` (:766).
    public func onCometChatCallRejected(perform action: @escaping @MainActor (Call) -> Void) -> some View {
        onCometChatCallEvents { event in
            if case .callRejected(let a) = event { action(a) }
        }
    }

    /// Android's `onCallEnded` (:780).
    public func onCometChatCallEnded(perform action: @escaping @MainActor (Call) -> Void) -> some View {
        onCometChatCallEvents { event in
            if case .callEnded(let a) = event { action(a) }
        }
    }

    /// Android's `onConversationDeleted` (:796).
    public func onCometChatConversationDeleted(perform action: @escaping @MainActor (Conversation) -> Void) -> some View {
        onCometChatConversationEvents { event in
            if case .conversationDeleted(let a) = event { action(a) }
        }
    }

    /// Android's `onActiveChatChanged` (:812).
    public func onCometChatActiveChatChanged(perform action: @escaping @MainActor ([String: String], BaseMessage?, User?, CometChatSDK.Group?, Int) -> Void) -> some View {
        onCometChatUIEvents { event in
            if case .activeChatChanged(let a, let b, let c, let d, let e) = event { action(a, b, c, d, e) }
        }
    }

    /// Android's `onComposeMessage` (:826).
    public func onCometChatComposeMessage(perform action: @escaping @MainActor (String, String) -> Void) -> some View {
        onCometChatUIEvents { event in
            if case .composeMessage(let a, let b) = event { action(a, b) }
        }
    }

    /// Android's `onOpenChat` (:840).
    public func onCometChatOpenChat(perform action: @escaping @MainActor (User?, CometChatSDK.Group?) -> Void) -> some View {
        onCometChatUIEvents { event in
            if case .openChat(let a, let b) = event { action(a, b) }
        }
    }
}
