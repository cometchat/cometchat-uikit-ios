import CometChatSDK

/// Group events raised by the Kit — Android's `CometChatGroupEvent`
/// (`core/events/CometChatGroupEvent.kt`): the same 10 types and fields.
///
/// Android's `Action` is the iOS SDK's `ActionMessage`.
public enum CometChatGroupEvent {
    case groupCreated(group: Group)
    case groupDeleted(group: Group)
    case groupLeft(action: ActionMessage, user: User, group: Group)
    case memberJoined(user: User, group: Group)
    case membersAdded(actions: [ActionMessage], users: [User], group: Group, addedBy: User)
    case memberKicked(action: ActionMessage, user: User, kickedBy: User, group: Group)
    case memberBanned(action: ActionMessage, user: User, bannedBy: User, group: Group)
    case memberUnbanned(action: ActionMessage, user: User, unbannedBy: User, group: Group)
    case memberScopeChanged(action: ActionMessage, user: User, newScope: String, oldScope: String, group: Group)
    case ownershipChanged(group: Group, newOwner: GroupMember)
}
