import Foundation
import CometChatSDK

/// SDK ⇢ pure, for group members.
package enum GroupMemberMapper {

    public static func map(_ member: CometChatSDK.GroupMember) -> ChatGroupMember {
        let user = UserMapper.map(member)
        return ChatGroupMember(id: user.id, name: user.name, avatarURL: user.avatarURL,
                               // No dot for a member the user has blocked, or been blocked by
                               // (Android's Kotlin row).
                               isOnline: member.status != .offline && !user.isBlockedByMe && !user.hasBlockedMe,
                               isBlockedByMe: user.isBlockedByMe, hasBlockedMe: user.hasBlockedMe,
                               scope: ConversationMapper.groupScope(member.scope))
    }

    /// An SDK member for a row — its uid, name, avatar and scope. For a row with no SDK
    /// object behind it: a seeded store's, or one removed since it was drawn.
    public static func sdkMember(_ member: ChatGroupMember) -> CometChatSDK.GroupMember {
        let raw = CometChatSDK.GroupMember(UID: member.id, groupMemberScope: sdkScope(member.scope))
        raw.name = member.name
        raw.avatar = member.avatarURL?.absoluteString
        raw.status = member.isOnline ? .online : .offline
        return raw
    }

    /// The SDK's scope for one of ours.
    public static func sdkScope(_ scope: GroupMemberScope) -> CometChat.GroupMemberScopeType {
        switch scope {
        case .admin:       return .admin
        case .moderator:   return .moderator
        case .participant: return .participant
        }
    }

    /// The SDK's scope for a scope string, as a scope-changed callback carries it. Anything
    /// unrecognised is a participant, which is what Android's `GroupMember` constructor makes
    /// of it.
    public static func scope(_ raw: String) -> GroupMemberScope {
        GroupMemberScope(rawValue: raw.lowercased()) ?? .participant
    }
}
