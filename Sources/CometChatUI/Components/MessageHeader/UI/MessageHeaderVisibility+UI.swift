import SwiftUI

/// Which parts of the message header are hidden.
///
/// The `hide*` initialiser parameters remain — they are Compose's surface. This is
/// the SwiftUI-native form, cascading like `.listStyle`:
///
/// ```swift
/// RootView().cometChatMessageHeaderHidden([.voiceCallButton, .videoCallButton])
/// ```
public struct MessageHeaderElement: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let backIcon          = MessageHeaderElement(rawValue: 1 << 0)
    /// A user's subtitle — presence and last seen. Compose: `hideUserStatus`.
    public static let userStatus        = MessageHeaderElement(rawValue: 1 << 1)
    /// A group's private / password badge — not its member count. Compose: `hideGroupStatus`.
    public static let groupStatus       = MessageHeaderElement(rawValue: 1 << 2)
    public static let voiceCallButton   = MessageHeaderElement(rawValue: 1 << 3)
    public static let videoCallButton   = MessageHeaderElement(rawValue: 1 << 4)
    public static let newChatButton     = MessageHeaderElement(rawValue: 1 << 5)
    public static let chatHistoryButton = MessageHeaderElement(rawValue: 1 << 6)
    public static let menuIcon          = MessageHeaderElement(rawValue: 1 << 7)
}

extension EnvironmentValues {
    @Entry public var cometChatHiddenMessageHeaderElements: MessageHeaderElement = []
}

extension View {
    /// Hides parts of every message header in this subtree. Unions with the
    /// initialiser's `hide*` flags: a subtree may hide more, never reveal less.
    public func cometChatMessageHeaderHidden(_ elements: MessageHeaderElement) -> some View {
        environment(\.cometChatHiddenMessageHeaderElements, elements)
    }
}
