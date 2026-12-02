import Foundation

/// A transient, non-blocking confirmation — Android's `Toast`.
///
/// A value both toolkits show: the SwiftUI toolkit through `.cometChatToast(_:)`, the
/// UIKit toolkit through `CometChatToast.show(message:on:)`. It carries no title and no
/// action, so it must never report something the user has to act on.
///
/// ```swift
/// @State private var toast: CometChatToastMessage?
/// …
/// toast = CometChatToastMessage(CometChatStrings.downloading)
/// …
/// .cometChatToast($toast)
/// ```
public struct CometChatToastMessage: Identifiable, Hashable, Sendable {

    /// Android's `Toast.LENGTH_SHORT` — 2 s.
    public static let lengthShort: TimeInterval = 2

    /// Fresh per message, so the same text shown twice restarts the timer.
    public let id: UUID
    /// What the toast says, and what VoiceOver announces.
    public var text: String
    /// How long it stays, in seconds.
    public var duration: TimeInterval

    public init(_ text: String, duration: TimeInterval = CometChatToastMessage.lengthShort) {
        self.id = UUID()
        self.text = text
        self.duration = duration
    }
}
