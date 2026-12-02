import SwiftUI
import CometChatSwiftUI

/// The sample's theming example — Android v6's `sample-app-compose/ui/theme/SampleAppTheme` and the
/// XML app's `res/values/colors.xml`: one brand colour (`#6851D6`, `#CFBCFF` in the dark scheme),
/// from which the Kit derives every token built on it. Applied once at the root (SampleApp.swift)
/// with `.cometChatTheme(_:)`, so every Kit screen below picks it up; a screen can still override
/// it for its own subtree.
enum SampleTheme {
    static let theme = CometChatTheme(
        light: .derived(primary: Color(red: 0x68 / 255, green: 0x51 / 255, blue: 0xD6 / 255), isDark: false),
        dark: .derived(primary: Color(red: 0xCF / 255, green: 0xBC / 255, blue: 0xFF / 255), isDark: true),
        name: "Sample")
}
