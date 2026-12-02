import SwiftUI

/// Which parts of the group-members screen are hidden.
///
/// The `hide*` and `disable*` initialiser parameters remain — they are Compose's surface.
/// This is the SwiftUI-native form, cascading like `.listStyle`:
///
/// ```swift
/// RootView().cometChatGroupMembersHidden([.banOption, .userStatus])
/// ```
public struct GroupMembersElement: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let toolbar           = GroupMembersElement(rawValue: 1 << 0)
    public static let backButton        = GroupMembersElement(rawValue: 1 << 1)
    public static let search            = GroupMembersElement(rawValue: 1 << 2)
    /// The presence dot on the avatar. Compose: `hideUserStatus`.
    public static let userStatus        = GroupMembersElement(rawValue: 1 << 3)
    public static let separator         = GroupMembersElement(rawValue: 1 << 4)
    public static let loadingState      = GroupMembersElement(rawValue: 1 << 5)
    public static let emptyState        = GroupMembersElement(rawValue: 1 << 6)
    public static let errorState        = GroupMembersElement(rawValue: 1 << 7)
    public static let kickOption        = GroupMembersElement(rawValue: 1 << 8)
    public static let banOption         = GroupMembersElement(rawValue: 1 << 9)
    public static let changeScopeOption = GroupMembersElement(rawValue: 1 << 10)
}

extension EnvironmentValues {
    @Entry public var cometChatHiddenGroupMembersElements: GroupMembersElement = []
}

extension View {
    /// Hides parts of every group-members screen in this subtree. Unions with the
    /// initialiser's flags: a subtree may hide more, never reveal less.
    public func cometChatGroupMembersHidden(_ elements: GroupMembersElement) -> some View {
        environment(\.cometChatHiddenGroupMembersElements, elements)
    }
}
