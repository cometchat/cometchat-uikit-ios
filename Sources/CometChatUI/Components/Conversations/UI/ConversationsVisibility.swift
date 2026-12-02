import SwiftUI

/// Which parts of the conversations screen are hidden.
///
/// The twelve `hide*` initialiser parameters remain — they are the Android-parity
/// surface and what the UIKit toolkit and Objective-C façade are built on
/// (master §5.7). This is the **SwiftUI-native form**, cascading exactly like
/// `.buttonStyle` or `.listStyle`:
///
/// ```swift
/// // app root — every Conversations screen beneath it
/// RootView().cometChatConversationsHidden([.receipts, .separator])
///
/// // one screen — nearest declaration wins
/// CometChatConversations().cometChatConversationsHidden(.searchBox)
/// ```
///
/// An `OptionSet` rather than twelve modifiers: one symbol to discover, and the
/// call site reads as a list of decisions instead of a wall of `true`.
public struct ConversationsElement: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let toolbar      = ConversationsElement(rawValue: 1 << 0)
    public static let backIcon     = ConversationsElement(rawValue: 1 << 1)
    public static let searchBox    = ConversationsElement(rawValue: 1 << 2)
    public static let searchEndIcon = ConversationsElement(rawValue: 1 << 3)
    public static let userStatus   = ConversationsElement(rawValue: 1 << 4)
    public static let groupType    = ConversationsElement(rawValue: 1 << 5)
    public static let receipts     = ConversationsElement(rawValue: 1 << 6)
    public static let separator    = ConversationsElement(rawValue: 1 << 7)
    public static let deleteOption = ConversationsElement(rawValue: 1 << 8)
    public static let loadingState = ConversationsElement(rawValue: 1 << 9)
    public static let emptyState   = ConversationsElement(rawValue: 1 << 10)
    public static let errorState   = ConversationsElement(rawValue: 1 << 11)
}

extension EnvironmentValues {
    @Entry public var cometChatHiddenConversationElements: ConversationsElement = []
}

extension View {
    /// Hides parts of every Conversations screen in this subtree.
    ///
    /// Combines with the initialiser's `hide*` flags rather than replacing them:
    /// an element is hidden if **either** says so, so a screen can hide more than
    /// the app-wide default but never silently un-hide what an explicit argument
    /// asked to hide.
    public func cometChatConversationsHidden(_ elements: ConversationsElement) -> some View {
        environment(\.cometChatHiddenConversationElements, elements)
    }
}
