import SwiftUI

/// Which parts of the groups screen are hidden.
///
/// The `hide*` initialiser parameters remain — they are Compose's surface. This is the
/// SwiftUI-native form, cascading like `.listStyle`:
///
/// ```swift
/// RootView().cometChatGroupsHidden([.groupType, .searchBox])
/// ```
public struct GroupsElement: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let toolbar      = GroupsElement(rawValue: 1 << 0)
    public static let title        = GroupsElement(rawValue: 1 << 1)
    public static let backIcon     = GroupsElement(rawValue: 1 << 2)
    public static let searchBox    = GroupsElement(rawValue: 1 << 3)
    /// The private / password badge on the avatar. Compose: `hideGroupType`.
    public static let groupType    = GroupsElement(rawValue: 1 << 4)
    public static let separator    = GroupsElement(rawValue: 1 << 5)
    public static let loadingState = GroupsElement(rawValue: 1 << 6)
    public static let emptyState   = GroupsElement(rawValue: 1 << 7)
    public static let errorState   = GroupsElement(rawValue: 1 << 8)
}

extension EnvironmentValues {
    @Entry public var cometChatHiddenGroupsElements: GroupsElement = []
}

extension View {
    /// Hides parts of every groups screen in this subtree. Unions with the initialiser's
    /// `hide*` flags: a subtree may hide more, never reveal less.
    public func cometChatGroupsHidden(_ elements: GroupsElement) -> some View {
        environment(\.cometChatHiddenGroupsElements, elements)
    }
}
