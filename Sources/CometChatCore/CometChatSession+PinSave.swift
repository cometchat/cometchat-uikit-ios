import Foundation
import CometChatSDK

// The pin and save feature switches (plan D10) — Android's `CometChatUIKit.isPinMessageEnabled()` /
// `isSaveMessageEnabled()` (`CometChatUIKit.kt:387`, `:394`), which the list's menu is gated on.
// No role gate and no per-list parameter: the SDK's flags are the only switch.

extension CometChatSession {

    /// Whether the app has Pin Message on — the SDK's `isPinMessageEnabled()`. CometChatSDK 4.1.9
    /// answers `false` until the app settings are fetched; Android's SDK treats an absent flag as on.
    public static func isPinMessageEnabled() -> Bool { CometChat.isPinMessageEnabled() }

    /// Whether the app has Save Message on — the SDK's `isSaveMessageEnabled()`, `false` until the
    /// app settings are fetched.
    public static func isSaveMessageEnabled() -> Bool { CometChat.isSaveMessageEnabled() }
}
