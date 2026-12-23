import SwiftUI
import CometChatSwiftUI

/// The sample's theming example: one brand colour, `#6851D6`, from which the Kit derives every
/// token built on it in the light scheme. The dark scheme is the Kit's own default (`.dark`), so
/// outgoing bubbles keep the contrast the Kit is designed for. Applied once at the root
/// (SampleApp.swift) with `.cometChatTheme(_:)`, so every Kit screen below picks it up; a screen
/// can still override it for its own subtree.
enum SampleTheme {
    static let theme = CometChatTheme(
        light: .derived(primary: Color(red: 0x68 / 255, green: 0x51 / 255, blue: 0xD6 / 255), isDark: false),
        dark: .dark,
        name: "Sample")
}
