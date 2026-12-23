import Foundation
import Testing
import UIKit
@testable import AppSupport

/// Language & Direction shows the language iOS Settings › the app › Language set, not
/// the app's earlier pick — the screen reads it again when it appears and when the app comes back
/// to the foreground.
@MainActor
@Suite("Language & Direction reads a language set in iOS Settings")
struct AppPreferencesScreenRefreshTests {

    private let suite = "AppPreferencesScreenRefreshTests.\(UUID().uuidString)"
    private let defaults: UserDefaults

    init() {
        defaults = UserDefaults(suiteName: suite)!
    }

    /// What iOS Settings › the app › Language does: it writes the app's `AppleLanguages` only.
    private func settingsPicks(_ language: String?) {
        if let language { defaults.set([language], forKey: "AppleLanguages") } else { defaults.removeObject(forKey: "AppleLanguages") }
    }

    /// Runs the main run loop until `condition` holds, up to a second.
    private func waitFor(_ condition: () -> Bool) {
        let end = Date().addingTimeInterval(1)
        while !condition(), Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
    }

    @Test("The screen shows Settings' language when it appears, and again when the app comes back to the foreground")
    func appearAndForeground() {
        let preferences = AppPreferences(defaults: defaults, domain: suite, launch: LaunchOptions(arguments: ["App"]),
                                         launchLanguages: ["en-US"], setKitDirection: { _ in })
        preferences.setLanguage("de")
        // Changed in Settings while the screen was not up.
        settingsPicks("ja")
        #expect(preferences.language == "de")

        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 375, height: 667))
        window.rootViewController = AppPreferencesScreen.viewController(preferences: preferences)
        window.isHidden = false
        defer { window.isHidden = true }
        waitFor { preferences.language == "ja" }
        #expect(preferences.language == "ja", "the screen did not read the language when it appeared")

        // Changed in Settings while the app was in the background, the screen still up.
        settingsPicks(nil)
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        #expect(preferences.language == "ja")   // nothing reads it before the app comes back
        NotificationCenter.default.post(name: UIApplication.willEnterForegroundNotification, object: nil)
        waitFor { preferences.language == nil }
        #expect(preferences.language == nil, "the screen did not read the language when the app came back")
    }
}
