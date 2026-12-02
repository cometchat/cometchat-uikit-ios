import SwiftUI

/// Which parts of the thread header are hidden.
///
/// The `hide*` initialiser parameters remain — they are Compose's surface. This is the
/// SwiftUI-native form, cascading like `.listStyle`:
///
/// ```swift
/// RootView().cometChatThreadHeaderHidden([.replyCount, .threadSubscription])
/// ```
///
/// Hiding ``replyCountBar`` hides the bell with it, as Compose does (android-bugs.md TH-A16).
public struct ThreadHeaderElement: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    /// The parent's reactions. Compose: `hideReactions`.
    public static let reactions          = ThreadHeaderElement(rawValue: 1 << 0)
    /// A group parent's avatar. Compose: `hideAvatar`.
    public static let avatar             = ThreadHeaderElement(rawValue: 1 << 1)
    /// The parent's receipt. Compose: `hideReceipts`.
    public static let receipts           = ThreadHeaderElement(rawValue: 1 << 2)
    /// The count's text — the bar and the bell stay. Compose: `hideReplyCount`.
    public static let replyCount         = ThreadHeaderElement(rawValue: 1 << 3)
    /// The whole bar, bell included. Compose: `hideReplyCountBar`.
    public static let replyCountBar      = ThreadHeaderElement(rawValue: 1 << 4)
    /// The bell. Compose: `hideThreadSubscription`.
    public static let threadSubscription = ThreadHeaderElement(rawValue: 1 << 5)
}

extension EnvironmentValues {
    @Entry public var cometChatHiddenThreadHeaderElements: ThreadHeaderElement = []
}

extension View {
    /// Hides parts of every thread header in this subtree. Unions with the initialiser's `hide*`
    /// flags: a subtree may hide more, never reveal less.
    public func cometChatThreadHeaderHidden(_ elements: ThreadHeaderElement) -> some View {
        environment(\.cometChatHiddenThreadHeaderElements, elements)
    }
}
