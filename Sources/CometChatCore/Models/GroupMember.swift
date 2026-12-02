import Foundation

/// One row of the group-members list.
///
/// **"Owner" is not a scope.** A member is the group's owner when its `id` is the group's
/// `ownerUID`; the chip and the permission rules both ask that of the group.
public struct ChatGroupMember: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let avatarURL: URL?
    /// Whether the member is online. A block does not hide it, as on iOS v5.
    public let isOnline: Bool
    public let isBlockedByMe: Bool
    public let hasBlockedMe: Bool
    public let scope: GroupMemberScope

    public init(id: String, name: String, avatarURL: URL? = nil, isOnline: Bool = false,
                isBlockedByMe: Bool = false, hasBlockedMe: Bool = false,
                scope: GroupMemberScope = .participant) {
        self.id = id; self.name = name; self.avatarURL = avatarURL
        self.isOnline = isOnline
        self.isBlockedByMe = isBlockedByMe; self.hasBlockedMe = hasBlockedMe
        self.scope = scope
    }
}

public struct GroupMembersError: Equatable, Sendable {
    public let message: String
    public init(_ message: String) { self.message = message }
}

/// Four of the five are Android's `GroupMembersUIState`; `.paginating` is the footer spinner
/// iOS shows while the next page loads. A search that finds nothing is `.empty` (VM:336–340).
///
/// `.empty` can hold a member the screen does not show, and `.populated` can hold none:
/// Android keeps the rows and the state apart, and a member who joins goes into the rows
/// without the state being touched (ledger GM6).
public enum GroupMembersState: Equatable, Sendable {
    case loading
    case populated([ChatGroupMember], hasMore: Bool)
    case paginating([ChatGroupMember])
    case empty
    case error(GroupMembersError)

    public var members: [ChatGroupMember] {
        switch self {
        case .populated(let members, _), .paginating(let members): return members
        case .loading, .empty, .error: return []
        }
    }
}

/// What the screen is asking about — Android's `DialogState`.
public enum GroupMembersDialog: Equatable, Sendable {
    case hidden
    case confirmKick(ChatGroupMember)
    case confirmBan(ChatGroupMember)
    case selectScope(ChatGroupMember, current: GroupMemberScope)
}

/// What may be done to a member, in the order Android lists them (CU:107–131).
public enum GroupMemberAction: String, Equatable, Sendable, CaseIterable {
    case changeScope, ban, kick
}
