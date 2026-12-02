import SwiftUI

/// Which parts of the reaction list are hidden.
///
/// The `hide*` initialiser parameters remain — they are the Android-parity surface. This is the
/// SwiftUI-native form, cascading like `.listStyle`:
///
/// ```swift
/// RootView().cometChatReactionListHidden([.loadingState])
/// ```
public struct ReactionListElement: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    /// The separators between rows. Android: `hideSeparator` (default hidden). The line under
    /// the strip is not one of them and always draws.
    public static let itemSeparator = ReactionListElement(rawValue: 1 << 0)
    /// The shimmer. Compose: `hideLoadingState`.
    public static let loadingState = ReactionListElement(rawValue: 1 << 1)
    /// The error text. Compose: `hideErrorState`.
    public static let errorState = ReactionListElement(rawValue: 1 << 2)
}

extension EnvironmentValues {
    @Entry public var cometChatHiddenReactionListElements: ReactionListElement = []
}

extension View {
    /// Hides parts of every reaction list in this subtree. Unions with the initialiser's `hide*`
    /// flags: a subtree may hide more, never reveal less.
    public func cometChatReactionListHidden(_ elements: ReactionListElement) -> some View {
        environment(\.cometChatHiddenReactionListElements, elements)
    }
}
