import Foundation

/// The logged-in user's standing in a group. `nil` on a `ChatGroup` the user has not joined.
///
/// The raw values are the SDK's scope strings, which is what a scope-changed callback carries.
public enum GroupMemberScope: String, Sendable, CaseIterable {
    case participant, moderator, admin
}

public struct GroupsError: Equatable, Sendable {
    public let message: String
    public init(_ message: String) { self.message = message }
}

/// One value, not `isLoading` / `items` / `error` flags.
///
/// Four of the five are Android's `GroupsUIState` (`Loading`, `Content`, `Empty`, `Error`).
/// `.paginating` is the footer spinner iOS shows while the next page loads; Android shows
/// nothing there. There is no "search found nothing" case: Android's view model reports a
/// search with no result as `Empty` (VM:217–219).
///
/// `.populated` can hold **no rows**. Android keeps the list and the state in two streams, and
/// removing the last group empties the first without touching the second — its list is then
/// showing, and blank (groups ledger GR25).
public enum GroupsState: Equatable, Sendable {
    case loading
    case populated([ChatGroup], hasMore: Bool)
    case paginating([ChatGroup])
    case empty
    case error(GroupsError)

    public var groups: [ChatGroup] {
        switch self {
        case .populated(let groups, _), .paginating(let groups): return groups
        case .loading, .empty, .error: return []
        }
    }
}
