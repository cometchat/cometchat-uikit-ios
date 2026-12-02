import SwiftUI
import CometChatCore

/// Which parts of the search screen are hidden — the house's visibility set, as
/// `ConversationsElement` and `UsersElement` are.
///
/// Android spells these as six `hide*` flags on the component; this is their one iOS form, so a
/// host can hide a part for a whole subtree without threading a flag through every screen.
public struct SearchElement: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let searchBar = SearchElement(rawValue: 1 << 0)
    public static let filterChips = SearchElement(rawValue: 1 << 1)
    public static let sectionHeaders = SearchElement(rawValue: 1 << 2)
    public static let seeMore = SearchElement(rawValue: 1 << 3)
    public static let userStatus = SearchElement(rawValue: 1 << 4)
    public static let groupType = SearchElement(rawValue: 1 << 5)
    public static let stickyDate = SearchElement(rawValue: 1 << 6)
    public static let initialState = SearchElement(rawValue: 1 << 7)
    public static let loadingState = SearchElement(rawValue: 1 << 8)
    public static let emptyState = SearchElement(rawValue: 1 << 9)
    public static let errorState = SearchElement(rawValue: 1 << 10)
}

extension EnvironmentValues {
    @Entry var cometChatSearchHidden: SearchElement = []
}

extension View {
    /// Hide parts of every `CometChatSearch` in this subtree.
    ///
    /// **Union, never override.** A subtree may hide more than its parent did; it may never
    /// silently reveal less. The same rule the other components' visibility modifiers hold.
    public func cometChatSearchHidden(_ elements: SearchElement) -> some View {
        transformEnvironment(\.cometChatSearchHidden) { $0.formUnion(elements) }
    }
}
