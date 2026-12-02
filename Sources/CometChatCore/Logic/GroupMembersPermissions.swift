import Foundation

/// Who may do what to whom on the members list.
///
/// Kick and change-scope follow iOS v5's one ladder: nobody acts on themselves; the owner acts
/// on anyone; an admin on moderators and participants; a moderator on participants. **Ban is
/// Android's**: the same, except that a moderator bans nobody.
public enum GroupMembersPermissions {

    public static func canKick(viewerScope: GroupMemberScope, targetScope: GroupMemberScope,
                               viewerUID: String, targetUID: String, ownerUID: String?) -> Bool {
        acts(viewerScope: viewerScope, on: targetScope, viewerUID: viewerUID, targetUID: targetUID,
             ownerUID: ownerUID)
    }

    public static func canBan(viewerScope: GroupMemberScope, targetScope: GroupMemberScope,
                              viewerUID: String, targetUID: String, ownerUID: String?) -> Bool {
        if ownerUID != viewerUID, viewerScope == .moderator { return false }
        return acts(viewerScope: viewerScope, on: targetScope, viewerUID: viewerUID, targetUID: targetUID,
                    ownerUID: ownerUID)
    }

    public static func canChangeScope(viewerScope: GroupMemberScope, targetScope: GroupMemberScope,
                                      viewerUID: String, targetUID: String, ownerUID: String?) -> Bool {
        acts(viewerScope: viewerScope, on: targetScope, viewerUID: viewerUID, targetUID: targetUID,
             ownerUID: ownerUID)
    }

    private static func acts(viewerScope: GroupMemberScope, on targetScope: GroupMemberScope,
                             viewerUID: String, targetUID: String, ownerUID: String?) -> Bool {
        if viewerUID == targetUID { return false }
        if ownerUID == viewerUID { return true }
        switch viewerScope {
        case .participant: return false
        case .moderator:   return targetScope == .participant
        case .admin:       return targetScope == .moderator || targetScope == .participant
        }
    }

    /// The scopes the sheet lists: always all three, the member's current one among them.
    public static let scopeOptions: [GroupMemberScope] = [.admin, .moderator, .participant]

    /// Whether the viewer may pick `scope` in the sheet: a moderator cannot make an admin.
    public static func canAssign(_ scope: GroupMemberScope, viewerScope: GroupMemberScope,
                                 viewerIsOwner: Bool) -> Bool {
        viewerIsOwner || viewerScope != .moderator || scope != .admin
    }

    /// The viewer's scope: **their own row's**, among the rows on screen — a participant when
    /// that row is not loaded (Android's rule).
    public static func viewerScope(viewerUID: String?, members: [ChatGroupMember]) -> GroupMemberScope {
        guard let viewerUID else { return .participant }
        return members.first { $0.id == viewerUID }?.scope ?? .participant
    }

    /// The actions a row offers, in v5's order: Scope, Ban, Kick.
    public static func options(for member: ChatGroupMember, ownerUID: String?, viewerUID: String?,
                               viewerScope: GroupMemberScope, disableKick: Bool = false,
                               disableBan: Bool = false, disableChangeScope: Bool = false) -> [GroupMemberAction] {
        guard let viewerUID else { return [] }
        func may(_ rule: (GroupMemberScope, GroupMemberScope, String, String, String?) -> Bool) -> Bool {
            rule(viewerScope, member.scope, viewerUID, member.id, ownerUID)
        }
        var actions: [GroupMemberAction] = []
        if !disableChangeScope, may(canChangeScope) { actions.append(.changeScope) }
        if !disableBan, may(canBan) { actions.append(.ban) }
        if !disableKick, may(canKick) { actions.append(.kick) }
        return actions
    }
}
