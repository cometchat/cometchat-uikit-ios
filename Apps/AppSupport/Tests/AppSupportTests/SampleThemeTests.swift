import Foundation
import Testing

/// The sample app's theming example, read from its source because the app has no test target. Its
/// one brand colour is for the light appearance; in dark both toolkits keep the Kit's default
/// primary, so the white text of an outgoing bubble stays readable.
struct SampleThemeTests {

    private static let swiftUI = "SwiftUI"
    private static let uiKit = "UIKit"

    private func themeSource(_ toolkit: String) throws -> String {
        let apps = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: apps.appendingPathComponent("SampleApp/\(toolkit)/Theme/SampleTheme.swift"),
                          encoding: .utf8)
    }

    @Test("In dark, the SwiftUI sample keeps the Kit's default scheme")
    func swiftUIDarkIsTheKitDefault() throws {
        let source = try themeSource(Self.swiftUI)
        #expect(source.contains("dark: .dark"),
                "the SwiftUI sample does not pass the Kit's default dark scheme, so its outgoing bubbles are not the default primary")
        #expect(!source.contains("isDark: true"),
                "the SwiftUI sample derives its own dark scheme, so its outgoing bubbles are not the default primary")
    }

    @Test("In dark, the UIKit sample takes its primary from the Kit's palette")
    func uiKitDarkIsTheKitDefault() throws {
        let source = try themeSource(Self.uiKit)
        #expect(source.contains("CometChatPalette.color(.primary, .dark)"),
                "the UIKit sample does not take its dark primary from the Kit, so its outgoing bubbles are not the default primary")
    }

    @Test("Neither sample sets the light lavender that white text cannot be read on")
    func noLavenderPrimary() throws {
        for toolkit in [Self.swiftUI, Self.uiKit] {
            let source = try themeSource(toolkit)
            #expect(!source.contains("0xCF / 255"),
                    "the \(toolkit) sample sets #CFBCFF in dark: white text on its outgoing bubbles has a contrast of 1.71:1")
            #expect(!source.contains("CFBCFF"), "the \(toolkit) sample still names #CFBCFF as its dark colour")
        }
    }

    @Test("In light, both samples keep their brand colour")
    func lightKeepsTheBrandColour() throws {
        for toolkit in [Self.swiftUI, Self.uiKit] {
            #expect(try themeSource(toolkit).contains("red: 0x68 / 255, green: 0x51 / 255, blue: 0xD6 / 255"),
                    "the \(toolkit) sample no longer sets #6851D6 in light")
        }
    }
}
