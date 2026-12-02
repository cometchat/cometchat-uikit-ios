import Foundation

/// Where a panel raised by ``CometChatUIEvent/showPanel(id:position:content:)``
/// is placed — Android's `CustomUIPosition` (`core/events/CustomUIPosition.kt`).
///
/// `@objc` so the UIKit toolkit can expose it to Objective-C under v5's name,
/// `UIAlignment`.
@objc public enum CustomUIPosition: Int, Sendable {
    case composerTop
    case composerBottom
    case messageListTop
    case messageListBottom
}
