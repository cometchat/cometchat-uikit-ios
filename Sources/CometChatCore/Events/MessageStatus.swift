import Foundation

/// The lifecycle stage a message event reports — Android's `MessageStatus`
/// (`core/events/MessageStatus.kt`), same cases, same raw values.
///
/// `@objc` because the UIKit toolkit's v5-named listeners carry it to
/// Objective-C callers.
@objc public enum MessageStatus: Int, Sendable {
    /// The operation has started — for a send, the message is on its way.
    case inProgress = 0
    /// The server accepted the operation.
    case success = 1
    /// The operation failed.
    case error = -1

    /// Android's `MessageStatus.fromInt`: an unknown value reads as `.inProgress`.
    public static func fromInt(_ value: Int) -> MessageStatus {
        MessageStatus(rawValue: value) ?? .inProgress
    }
}
