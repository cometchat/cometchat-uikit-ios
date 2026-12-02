import Foundation

// Sample VALUES for the group-members list, below the pure layer. Values only — never a
// formatted chip or "You": the row's words are `GroupMembersText`'s to write.

extension ChatGroupMember {
    /// The uid the samples treat as the logged-in user, and the owner of `sampleGroup`.
    public static let sampleViewerID = "me"
    public static let sampleOwnerID = "alice"

    /// An owner, an admin, a moderator, participants, the viewer's own row, an online and a
    /// blocked member.
    public static let samples: [ChatGroupMember] = [
        .init(id: "alice", name: "Alice Nguyen", avatarURL: URL(string: "poc://avatar/alice"),
              isOnline: true, scope: .admin),
        .init(id: "bob", name: "Bob Martinez", isOnline: true, scope: .admin),
        .init(id: "carla", name: "Carla Souza", scope: .moderator),
        .init(id: "me", name: "Maya Patel", isOnline: true, scope: .moderator),
        .init(id: "dan", name: "Dan Okafor", isOnline: true, isBlockedByMe: true, scope: .participant),
        .init(id: "elodie", name: "Élodie Martin", scope: .participant),
    ]

    public static let sampleExtremes: [ChatGroupMember] = [
        .init(id: "x1",
              name: "A member whose name is far longer than the row can possibly display beside "
                  + "a scope chip without truncating, on any phone that has ever shipped",
              isOnline: true, scope: .admin),
        .init(id: "x2", name: "日本語のメンバー", scope: .moderator),
        .init(id: "x3", name: "أحمد محمود", isOnline: true, scope: .participant),
        .init(id: "x4", name: "🎉 emoji only 🚀🔥", scope: .participant),
    ]

    public static func sampleMany(_ n: Int) -> [ChatGroupMember] {
        let scopes: [GroupMemberScope] = [.participant, .participant, .moderator, .admin]
        return (0..<n).map { i in
            .init(id: "m\(i)", name: "Member \(i)", isOnline: i % 3 == 0, scope: scopes[i % scopes.count])
        }
    }
}

extension ChatGroup {
    /// The group the member samples belong to: Alice owns it.
    public static let sampleForMembers = ChatGroup(
        id: "design", name: "Design Team", type: .private, membersCount: 6, hasJoined: true,
        scope: .moderator, ownerUID: ChatGroupMember.sampleOwnerID)
}
