import Foundation
import SwiftUI
import Testing
import UIKit
@testable import AppSupport

/// The screens before sign-in (sign in, app credentials, the failure to connect) and the
/// Language & Direction screen read every word from the AppSupport catalogue, and the
/// ways in for an app's own menu and for a launch build what they say.
@MainActor
@Suite("AppSupport screens' strings and entry points")
struct AppSupportScreenStringsTests {

    /// The catalogue's English value for `key`.
    private func english(_ key: String) throws -> String {
        let path = try #require(AppSupportStrings.bundle.path(forResource: "en", ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))
        return bundle.localizedString(forKey: key, value: nil, table: "Localizable")
    }

    @Test("Each accessor reads its own catalogue key")
    func accessorsReadTheirKeys() throws {
        let pairs: [(String, String)] = [
            (AppSupportStrings.preferencesTitle, "app_preferences_title"),
            (AppSupportStrings.languageHeader, "app_preferences_language"),
            (AppSupportStrings.deviceLanguage, "app_preferences_language_device"),
            (AppSupportStrings.languageFooter, "app_preferences_language_footer"),
            (AppSupportStrings.directionHeader, "app_preferences_direction"),
            (AppSupportStrings.directionAuto, "app_preferences_direction_auto"),
            (AppSupportStrings.directionLeftToRight, "app_preferences_direction_ltr"),
            (AppSupportStrings.directionRightToLeft, "app_preferences_direction_rtl"),
            (AppSupportStrings.directionFooter, "app_preferences_direction_footer"),
            (AppSupportStrings.restartTitle, "app_preferences_restart_title"),
            (AppSupportStrings.done, "app_done"),
            (AppSupportStrings.ok, "app_ok"),
            (AppSupportStrings.signInTitle, "app_signin_title"),
            (AppSupportStrings.chooseSampleUser, "app_signin_choose_user"),
            (AppSupportStrings.or, "app_signin_or"),
            (AppSupportStrings.uid, "app_signin_uid"),
            (AppSupportStrings.uidPlaceholder, "app_signin_uid_placeholder"),
            (AppSupportStrings.continue, "app_continue"),
            (AppSupportStrings.change, "app_signin_change"),
            (AppSupportStrings.credentialsTitle, "app_credentials_title"),
            (AppSupportStrings.region, "app_credentials_region"),
            (AppSupportStrings.regionIndia, "app_credentials_region_india"),
            (AppSupportStrings.appID, "app_credentials_app_id"),
            (AppSupportStrings.appIDPlaceholder, "app_credentials_app_id_placeholder"),
            (AppSupportStrings.authKey, "app_credentials_auth_key"),
            (AppSupportStrings.authKeyPlaceholder, "app_credentials_auth_key_placeholder"),
            (AppSupportStrings.cancel, "app_cancel"),
            (AppSupportStrings.credentialsHint, "app_credentials_hint"),
            (AppSupportStrings.appIDRequired, "app_credentials_app_id_required"),
            (AppSupportStrings.authKeyRequired, "app_credentials_auth_key_required"),
            (AppSupportStrings.couldNotConnect, "app_flow_failed"),
            (AppSupportStrings.changeCredentials, "app_flow_change_credentials"),
        ]
        for (value, key) in pairs {
            let expected = try english(key)
            #expect(value == expected, "\(key)")
            #expect(value != key, "\(key) fell through to its key")
        }
        #expect(Set(pairs.map(\.1)).count == pairs.count, "a key is listed twice")
    }

    @Test("A UIKit app's menu gets the Language & Direction screen in a hosting controller")
    func viewControllerHostsTheScreen() {
        let preferences = AppPreferences(defaults: UserDefaults(suiteName: "screen.\(UUID().uuidString)")!,
                                         launch: LaunchOptions(arguments: ["App"]), setKitDirection: { _ in })
        let controller = AppPreferencesScreen.viewController(preferences: preferences)
        #expect(controller is UIHostingController<AppPreferencesScreen>)
    }

    @Test("An app's flow starts with the preferences it is given, before deciding a phase")
    func flowKeepsItsPreferences() {
        let preferences = AppPreferences(defaults: UserDefaults(suiteName: "flow.\(UUID().uuidString)")!,
                                         launch: LaunchOptions(arguments: ["App"]), setKitDirection: { _ in })
        let flow = AppFlow(launch: LaunchOptions(arguments: ["App"]), preferences: preferences)
        #expect(flow.preferences === preferences)
        #expect(flow.phase == .starting)
    }
}
