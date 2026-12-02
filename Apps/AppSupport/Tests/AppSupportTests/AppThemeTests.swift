import Testing
import UIKit
import CometChatCore
@testable import AppSupport

/// **The apps' colours resolve off the main thread without trapping** (ENG-40950). `AppTheme` is
/// `@MainActor`, and a dynamic provider written in it was main-actor isolated: SwiftUI's
/// asynchronous render thread resolved it and Swift 6 trapped — the crash on the sign-in screen
/// when a sample user was tapped. The colour is built on the main actor, as the screens do, and
/// resolved on a background task, as the renderer does.
@Suite("AppTheme colours resolve off the main thread")
@MainActor
struct AppThemeTests {

    @Test("Every token resolves on a background task, to the palette's light and dark values")
    func resolvesOffMain() async {
        for token in [CometChatPalette.Token.primary, .background1, .textPrimary, .textSecondary, .extendedPrimary100] {
            let color = AppTheme.dynamicColor(token)
            let resolved = await Task.detached {
                (light: color.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)),
                 dark: color.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark)))
            }.value
            #expect(resolved.light == Self.uiColor(CometChatPalette.color(token, .light)), "\(token) light")
            #expect(resolved.dark == Self.uiColor(CometChatPalette.color(token, .dark)), "\(token) dark")
        }
    }

    private static func uiColor(_ c: CometChatPalette.RGBA) -> UIColor {
        UIColor(red: c.red, green: c.green, blue: c.blue, alpha: c.alpha)
    }
}
