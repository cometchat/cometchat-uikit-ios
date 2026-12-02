import SwiftUI

/// Which parts of the Saved Messages screen are hidden — the SwiftUI-native form of the
/// `hide*` initialiser parameters, cascading like `.listStyle`:
///
/// ```swift
/// RootView().cometChatSavedMessagesHidden([.loadingState])
/// ```
///
/// Four elements: the screen has no search, no selection, no separator and no receipts. "Unsave"
/// is not an element — it is the absence of `onUnsave`, which removes the trailing swipe.
public struct SavedMessagesElement: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let backIcon     = SavedMessagesElement(rawValue: 1 << 0)
    public static let loadingState = SavedMessagesElement(rawValue: 1 << 1)
    public static let emptyState   = SavedMessagesElement(rawValue: 1 << 2)
    public static let errorState   = SavedMessagesElement(rawValue: 1 << 3)
}

extension EnvironmentValues {
    @Entry public var cometChatHiddenSavedMessagesElements: SavedMessagesElement = []
}

extension View {
    /// Hides parts of every Saved Messages screen in this subtree. Unions with the initialiser's
    /// flags: a subtree may hide more, never reveal less.
    public func cometChatSavedMessagesHidden(_ elements: SavedMessagesElement) -> some View {
        environment(\.cometChatHiddenSavedMessagesElements, elements)
    }
}
