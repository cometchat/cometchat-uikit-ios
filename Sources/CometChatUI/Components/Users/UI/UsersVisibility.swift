import SwiftUI

/// Which parts of the users screen are hidden.
///
/// The `hide*` initialiser parameters remain — they are the Android-parity surface. This is the
/// SwiftUI-native form, cascading like `.listStyle`:
///
/// ```swift
/// RootView().cometChatUsersHidden([.statusIndicator, .separator])
/// CometChatUsers().cometChatUsersHidden(.stickyHeader)
/// ```
public struct UsersElement: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let toolbar         = UsersElement(rawValue: 1 << 0)
    public static let backIcon        = UsersElement(rawValue: 1 << 1)
    public static let searchBox       = UsersElement(rawValue: 1 << 2)
    /// The bar's title. Compose: `hideTitle` passes an empty one.
    public static let title           = UsersElement(rawValue: 1 << 3)
    /// The presence dot. Android: `hideStatusIndicator`.
    public static let statusIndicator = UsersElement(rawValue: 1 << 4)
    /// The letter section headers. Android: `hideStickyHeader`.
    public static let stickyHeader    = UsersElement(rawValue: 1 << 5)
    public static let separator       = UsersElement(rawValue: 1 << 6)
    public static let loadingState    = UsersElement(rawValue: 1 << 7)
    public static let emptyState      = UsersElement(rawValue: 1 << 8)
    public static let errorState      = UsersElement(rawValue: 1 << 9)
}

extension EnvironmentValues {
    @Entry public var cometChatHiddenUsersElements: UsersElement = []
}

extension View {
    /// Hides parts of every Users screen in this subtree. Unions with the initialiser's `hide*`
    /// flags: a subtree may hide more, never reveal less.
    public func cometChatUsersHidden(_ elements: UsersElement) -> some View {
        environment(\.cometChatHiddenUsersElements, elements)
    }
}
