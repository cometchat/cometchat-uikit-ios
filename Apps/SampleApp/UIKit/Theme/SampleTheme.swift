import UIKit
import CometChatUIKit

/// The sample's theming example: one brand colour, `#6851D6` in the light appearance, set once
/// on the shared theme before the first screen is built. Every token built on `primary` (the
/// `extendedPrimary` ramp included) follows it. The dark appearance keeps the Kit's default
/// primary, so outgoing bubbles keep the contrast the Kit is designed for.
@MainActor
enum SampleTheme {
    static func apply() {
        CometChatUIKitTheme.shared.primary = brand()
    }

    /// `nonisolated` on purpose: UIKit and SwiftUI resolve a dynamic colour on whichever thread
    /// renders, SwiftUI's asynchronous render thread among them, and a closure written in this
    /// `@MainActor` enum is main-actor isolated — which Swift 6 traps when it runs off the main
    /// thread. Copy this shape, not an inline closure in `apply()`.
    nonisolated static func brand() -> UIColor {
        UIColor { traits in
            if traits.userInterfaceStyle == .dark {
                let kit = CometChatPalette.color(.primary, .dark)
                return UIColor(red: kit.red, green: kit.green, blue: kit.blue, alpha: kit.alpha)
            }
            return UIColor(red: 0x68 / 255, green: 0x51 / 255, blue: 0xD6 / 255, alpha: 1)
        }
    }
}
