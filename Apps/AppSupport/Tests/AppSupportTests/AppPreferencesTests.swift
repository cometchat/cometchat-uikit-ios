import Foundation
import Testing
import UIKit
@testable import AppSupport

/// The app language and Kit direction every app offers (``AppPreferences``): what is
/// stored, what a relaunch reads back, and what reaches the Kit.
@MainActor
@Suite("App language and Kit direction")
struct AppPreferencesTests {

    /// Each test its own defaults, so nothing leaks into the simulator's app domain or other tests.
    private let suite = "AppPreferencesTests.\(UUID().uuidString)"
    private let defaults: UserDefaults
    private let plain = LaunchOptions(arguments: ["App"])

    init() {
        defaults = UserDefaults(suiteName: suite)!
    }

    /// What is stored in the app's own domain — reading the key through `defaults` would also see
    /// the test run's `-AppleLanguages` argument and the device's global list.
    private func stored(_ key: String) -> Any? {
        defaults.persistentDomain(forName: suite)?[key]
    }

    /// A launch with these settings. `running`: the languages iOS starts this launch in (the
    /// command line's, else the app's pick, else the device's).
    private func preferences(_ launch: LaunchOptions? = nil,
                             kit: ((UIUserInterfaceLayoutDirection?) -> Void)? = nil,
                             running: [String] = ["en-US"]) -> AppPreferences {
        AppPreferences(defaults: defaults, domain: suite, launch: launch ?? plain, launchLanguages: running,
                       setKitDirection: kit ?? { _ in })
    }

    // MARK: Language

    @Test("A fresh install follows the device's language")
    func freshInstall() {
        let p = preferences()
        #expect(p.language == nil)
        #expect(p.activeLanguage == nil)
    }

    @Test("Picking Arabic stores it where iOS reads the app language, and says to reopen")
    func pickingArabicPersists() {
        let p = preferences()
        #expect(p.setLanguage("ar"))
        #expect(p.language == "ar")
        #expect(stored("AppleLanguages") as? [String] == ["ar"])
        // This launch still runs in the language it started in.
        #expect(p.activeLanguage == nil)
    }

    @Test("The next launch reads the picked language back and runs in it")
    func relaunchApplies() {
        preferences().setLanguage("ar")
        let relaunched = preferences(running: ["ar"])
        #expect(relaunched.language == "ar")
        #expect(relaunched.activeLanguage == "ar")
        // Picking the language it already runs in needs no reopening.
        #expect(!relaunched.setLanguage("ar"))
    }

    @Test("Device language removes the app's own choice")
    func deviceLanguageClears() {
        let p = preferences()
        p.setLanguage("de")
        #expect(p.setLanguage(nil) == false)   // this launch already runs in the device's language
        #expect(p.language == nil)
        #expect(stored("AppleLanguages") == nil)
        #expect(preferences().activeLanguage == nil)
    }

    @Test("A launch with -AppleLanguages runs in that language, over the picked one")
    func launchArgumentWins() {
        preferences().setLanguage("de")
        let p = preferences(LaunchOptions(arguments: ["App", "-AppleLanguages", "(ar)"]), running: ["ar"])
        #expect(p.activeLanguage == "ar")
        #expect(p.language == "de")
        #expect(p.setLanguage("ar") == false)
    }

    // MARK: Reopen the app

    @Test("On a device already in Arabic, picking Arabic needs no reopening; English does")
    func pickingTheDevicesLanguage() {
        let p = preferences(running: ["ar-SA", "en-US"])
        #expect(p.activeLanguage == nil)
        #expect(p.setLanguage("ar") == false)
        #expect(p.language == "ar")
        #expect(p.setLanguage("en") == true)
        #expect(p.setLanguage(nil) == false)   // back to the device's: Arabic, as this launch
    }

    @Test("Device language needs no reopening when this launch runs in it, and says to reopen from a language of the app's own")
    func deviceLanguageAgainstThePick() {
        // The app runs in the device's language: going back to it after another pick changes nothing.
        let device = preferences(running: ["de-AT"])
        #expect(device.setLanguage("fr") == true)
        #expect(device.setLanguage(nil) == false)
        // The app runs in German, picked here: it cannot read the device's, so it says to reopen.
        defaults.set(["de"], forKey: "AppleLanguages")
        let p = preferences(running: ["de"])
        #expect(p.activeLanguage == "de")
        #expect(p.setLanguage(nil) == true)
        #expect(p.setLanguage("de") == false)
    }

    // MARK: A language set in iOS Settings

    /// What iOS Settings › the app › Language does: it writes the app's `AppleLanguages` and
    /// nothing of the app's own.
    private func settingsPicks(_ language: String?) {
        if let language { defaults.set([language], forKey: "AppleLanguages") } else { defaults.removeObject(forKey: "AppleLanguages") }
    }

    @Test("A language picked in iOS Settings is the one the next launch shows, not the app's earlier pick")
    func settingsLanguageOnLaunch() {
        preferences().setLanguage("ar")
        settingsPicks("fr")
        let relaunched = preferences(running: ["fr"])
        #expect(relaunched.language == "fr")
        #expect(relaunched.activeLanguage == "fr")
        #expect(!relaunched.setLanguage("fr"))
    }

    @Test("Device language picked in iOS Settings shows as Device language")
    func settingsDeviceLanguageOnLaunch() {
        preferences().setLanguage("ar")
        settingsPicks(nil)
        let relaunched = preferences()
        #expect(relaunched.language == nil)
        #expect(relaunched.activeLanguage == nil)
    }

    @Test("Reading again shows a change made in iOS Settings while the app ran; this launch's language stays")
    func refreshReadsSettings() {
        let p = preferences(running: ["de"])
        p.setLanguage("de")
        settingsPicks("ja")
        #expect(p.language == "de")   // not read yet
        p.refreshLanguage()
        #expect(p.language == "ja")
        settingsPicks(nil)
        p.refreshLanguage()
        #expect(p.language == nil)
        #expect(p.activeLanguage == nil)
        p.refreshLanguage()
        #expect(p.language == nil)
    }

    @Test("A language iOS stores with a region reads as the Kit locale it runs in", arguments: [
        ("ar", "ar"), ("zh-TW", "zh-TW"), ("en-GB", "en-GB"), ("pt-BR", "pt"), ("ar-SA", "ar"), ("de-AT", "de"),
    ])
    func storedLanguageAsKitLocale(stored: String, expected: String) {
        settingsPicks(stored)
        #expect(preferences().language == expected)
    }

    @Test("Without a domain to read there is no language of the app's own")
    func noDomain() {
        settingsPicks("ar")
        #expect(AppPreferences.appLanguage(in: defaults, domain: nil) == nil)
        #expect(AppPreferences.appLanguage(in: defaults, domain: suite) == "ar")
    }

    @Test("A launch in Arabic from the command line takes Arabic as already running")
    func launchArgumentCountsAsRunning() {
        let p = preferences(LaunchOptions(arguments: ["App", "-AppleLanguages", "(ar)"]), running: ["ar"])
        #expect(p.setLanguage("ar") == false)
        #expect(p.setLanguage("fr") == true)
        #expect(p.setLanguage(nil) == true)
    }

    @Test("A device language resolves to the Kit locale iOS runs the app in", arguments: [
        (["ar-SA"], "ar"), (["ar-EG", "en"], "ar"), (["en-IN"], "en-GB"), (["en-US"], "en"), (["en-GB"], "en-GB"), (["pt-BR"], "pt"),
        (["zh-Hant-TW"], "zh-TW"), (["zh-Hans-CN"], "zh"), (["de-AT"], "de"), (["xx", "fr-CA"], "fr"),
    ])
    func kitLocale(languages: [String], expected: String) {
        #expect(AppPreferences.kitLocale(for: languages) == expected)
    }

    @Test("A regional pick runs in its Kit locale: Arabic (Saudi Arabia) on an Arabic launch needs no reopening")
    func regionalPick() {
        #expect(preferences(running: ["ar"]).setLanguage("ar-SA") == false)
    }

    @Test("By default, this launch runs in iOS's own list")
    func defaultLaunchLanguages() {
        let p = AppPreferences(defaults: defaults, launch: plain, setKitDirection: { _ in })
        #expect(p.runningLocale == AppPreferences.kitLocale(for: Locale.preferredLanguages))
    }

    @Test("Every language is named in itself")
    func displayNames() {
        #expect(AppPreferences.displayName(of: "ar") == "العربية")
        #expect(AppPreferences.displayName(of: "de") == "Deutsch")
        #expect(AppPreferences.displayName(of: "en") == "English")
        for code in AppPreferences.kitLocales {
            #expect(AppPreferences.displayName(of: code) != code, "\(code) has no name")
        }
    }

    @Test("The reopen message keeps the language's name isolated")
    func restartMessageIsolatesTheName() {
        let message = AppSupportStrings.restartMessage(language: "العربية")
        #expect(message == "Close the app and open it again to see it in \u{2068}العربية\u{2069}.")
    }

    // MARK: Kit direction

    @Test("Auto, Left to right and Right to left are nil, .leftToRight and .rightToLeft to the Kit",
          arguments: [(AppPreferences.KitDirection.auto, UIUserInterfaceLayoutDirection?.none),
                      (.leftToRight, .leftToRight), (.rightToLeft, .rightToLeft)])
    func directionMapping(choice: AppPreferences.KitDirection, expected: UIUserInterfaceLayoutDirection?) {
        #expect(choice.layoutDirection == expected)
        #expect(!choice.title.isEmpty)
    }

    @Test("Changing the direction hands it to setLayoutDirection now and keeps it for the next launch",
          arguments: AppPreferences.KitDirection.allCases)
    func changingDirection(choice: AppPreferences.KitDirection) {
        var handed: [UIUserInterfaceLayoutDirection?] = []
        let p = preferences(kit: { handed.append($0) })
        #expect(p.kitDirection == .auto)
        p.setKitDirection(choice)
        #expect(handed == [choice.layoutDirection])
        #expect(p.kitDirection == choice)
        #expect(preferences().kitDirection == choice)
    }

    @Test("An app that never initialises the Kit hands it the stored direction")
    func applyStored() {
        preferences().setKitDirection(.rightToLeft)
        var handed: [UIUserInterfaceLayoutDirection?] = []
        preferences(kit: { handed.append($0) }).applyStoredKitDirection()
        #expect(handed == [.rightToLeft])
    }

    @Test("A stored value the app no longer knows reads as Auto")
    func unknownStoredDirection() {
        defaults.set("sideways", forKey: "app.kitLayoutDirection")
        #expect(preferences().kitDirection == .auto)
    }

    @Test("The flow passes the stored direction to initialize",
          arguments: [(AppPreferences.KitDirection.auto, UIUserInterfaceLayoutDirection?.none),
                      (.leftToRight, .leftToRight), (.rightToLeft, .rightToLeft)])
    func flowPassesDirectionToInitialize(choice: AppPreferences.KitDirection,
                                         expected: UIUserInterfaceLayoutDirection?) async {
        let p = preferences()
        p.setKitDirection(choice)
        var passed: [UIUserInterfaceLayoutDirection?] = []
        struct Stop: Error {}
        let flow = AppFlow(launch: plain, preferences: p) { _, _, direction in
            passed.append(direction)
            throw Stop()
        }
        await flow.use(AppCredentials(appID: "app", region: "us", authKey: "key"))
        #expect(passed == [expected])
        #expect(flow.phase != .home)
        #expect(flow.preferences === p)
    }
}

/// `-AppleLanguages (…)`, iOS's own launch argument for the app language, as ``LaunchOptions``
/// reads it.
@Suite("Launch argument -AppleLanguages")
struct AppleLanguagesArgumentTests {

    @Test("The first language of the list", arguments: [
        ("(ar)", "ar"), ("(ar, en)", "ar"), ("(\"zh-TW\", en)", "zh-TW"), ("( de )", "de"), ("en-GB", "en-GB"),
    ])
    func parsed(list: String, expected: String) {
        let launch = LaunchOptions(arguments: ["App", "-AppleLanguages", list])
        #expect(launch.language == expected)
        // One dash: iOS's argument, a person's launch, not automation.
        #expect(!launch.isAutomated)
    }

    @Test("No list, an empty one, or no argument at all: no language")
    func absent() {
        #expect(LaunchOptions(arguments: ["App", "-AppleLanguages"]).language == nil)
        #expect(LaunchOptions(arguments: ["App", "-AppleLanguages", "()"]).language == nil)
        #expect(LaunchOptions(arguments: ["App", "--ui-test"]).language == nil)
    }

    @Test("It sits beside the UI tests' arguments")
    func besideAutomation() {
        let launch = LaunchOptions(arguments: ["App", "--ui-test", "-AppleLanguages", "(ar)", "--sign-out"])
        #expect(launch.language == "ar")
        #expect(launch.isAutomated)
        #expect(launch.signsOut)
    }
}

/// Every app declares the Kit's 19 locales, and the apps' own strings are in all of them.
@Suite("The apps' languages")
struct AppLanguagesTests {

    /// `Apps/`, from this file's place in the checkout (the simulator reads the Mac's files).
    private static let apps = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    static let plists = ["SampleApp", "MasterApp", "AISampleApp", "PushSampleApp"]
        .flatMap { app in ["SwiftUI", "UIKit"].map { "\(app)/\($0)/Config/Info.plist" } } + ["Storybook/Storybook/Info.plist"]

    @Test("The list is the Kit's own catalog's locales")
    func kitLocalesMatchTheKit() throws {
        let catalog = Self.apps.deletingLastPathComponent()
            .appending(path: "Sources/CometChatCore/Localization/Resources/Localizable.xcstrings")
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: catalog)) as? [String: Any]
        let strings = try #require(json?["strings"] as? [String: [String: Any]])
        let chats = try #require(strings["cometchat_chats"]?["localizations"] as? [String: Any])
        #expect(Set(chats.keys) == Set(AppPreferences.kitLocales))
        #expect(AppPreferences.kitLocales.count == 19)
    }

    @Test("Every app's Info.plist lists the 19 Kit locales", arguments: plists)
    func infoPlistDeclaresKitLocales(plist: String) throws {
        let data = try Data(contentsOf: Self.apps.appending(path: plist))
        let info = try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        let declared = try #require(info["CFBundleLocalizations"] as? [String], "\(plist) declares no languages")
        #expect(declared == AppPreferences.kitLocales, "\(plist)")
    }

    @Test("Every app string is in the 19 locales, and translated outside English")
    func everyStringInEveryLocale() throws {
        let catalog = Self.apps.appending(path: "AppSupport/Sources/AppSupport/Resources/Localizable.xcstrings")
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: catalog)) as? [String: Any]
        let keys = try #require((json?["strings"] as? [String: Any])?.keys).sorted()
        #expect(keys.count >= 36)
        let englishPath = try #require(AppSupportStrings.bundle.path(forResource: "en", ofType: "lproj"))
        let english = try #require(Bundle(path: englishPath))
        for locale in AppPreferences.kitLocales {
            let path = try #require(AppSupportStrings.bundle.path(forResource: locale, ofType: "lproj"),
                                    "no \(locale).lproj in the bundle")
            let bundle = try #require(Bundle(path: path))
            for key in keys {
                let value = bundle.localizedString(forKey: key, value: nil, table: "Localizable")
                #expect(value != key && !value.isEmpty, "\(locale) has no \(key)")
            }
            if locale == "ar" {
                #expect(bundle.localizedString(forKey: "app_preferences_title", value: nil, table: "Localizable")
                        == "اللغة والاتجاه")
                #expect(bundle.localizedString(forKey: "app_signin_title", value: nil, table: "Localizable")
                        != english.localizedString(forKey: "app_signin_title", value: nil, table: "Localizable"))
            }
        }
    }

    @Test("The screens before sign-in read the catalogue, not literals")
    func screensReadTheCatalogue() {
        #expect(AppSupportStrings.preferencesTitle == "Language & Direction")
        #expect(AppSupportStrings.signInTitle == "Sign in to CometChat")
        #expect(AppSupportStrings.credentialsTitle == "App Credentials")
        #expect(AppSupportStrings.continue == "Continue")
        #expect(AppSupportStrings.couldNotConnect == "Could not connect")
        #expect(AppSupportStrings.appIDRequired == "The app ID is required.")
        #expect(AppSupportStrings.authKeyRequired == "The auth key is required.")
    }
}
