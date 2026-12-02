import UIKit
import CometChatUIKit

/// The sample's theming example — Android v6's `sample-app-kotlin/res/values/colors.xml` and
/// `values-night/colors.xml`: one brand colour (`#6851D6`, `#CFBCFF` in the dark scheme), set once
/// on the shared theme before the first screen is built. Every token built on `primary` — the
/// `extendedPrimary` ramp included — follows it.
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
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0xCF / 255, green: 0xBC / 255, blue: 0xFF / 255, alpha: 1)
                : UIColor(red: 0x68 / 255, green: 0x51 / 255, blue: 0xD6 / 255, alpha: 1)
        }
    }
}
