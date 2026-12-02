import SwiftUI

/// Which parts of the call log screen are hidden.
///
/// The `hide*` initialiser parameters remain — they are Compose's surface. This is the
/// SwiftUI-native form, cascading like `.listStyle`:
///
/// ```swift
/// RootView().cometChatCallLogsHidden([.separator, .toolbar])
/// ```
public struct CallLogsElement: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let toolbar      = CallLogsElement(rawValue: 1 << 0)
    public static let title        = CallLogsElement(rawValue: 1 << 1)
    /// Compose: `hideBackButton`.
    public static let backButton   = CallLogsElement(rawValue: 1 << 2)
    public static let separator    = CallLogsElement(rawValue: 1 << 3)
    public static let loadingState = CallLogsElement(rawValue: 1 << 4)
    public static let emptyState   = CallLogsElement(rawValue: 1 << 5)
    public static let errorState   = CallLogsElement(rawValue: 1 << 6)
}

extension EnvironmentValues {
    @Entry public var cometChatHiddenCallLogsElements: CallLogsElement = []
}

extension View {
    /// Hides parts of every call log screen in this subtree. Unions with the initialiser's
    /// `hide*` flags: a subtree may hide more, never reveal less.
    public func cometChatCallLogsHidden(_ elements: CallLogsElement) -> some View {
        environment(\.cometChatHiddenCallLogsElements, elements)
    }
}
