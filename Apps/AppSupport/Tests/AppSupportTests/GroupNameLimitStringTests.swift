import Foundation
import Testing
@testable import AppSupport

/// The New Group sheet's limit message (`GroupNameLimit` in the master, sample and push sample
/// apps) comes from the apps' catalogue, in the Kit's 19 locales, with the limit filled in.
struct GroupNameLimitStringTests {

    private static let locales = ["ar", "de", "en", "en-GB", "es", "fr", "hi", "hu", "ja", "ko", "lt", "ms",
                                  "nl", "pt", "ru", "sv", "tr", "zh", "zh-TW"]
    private static let key = "app_group_name_too_long"

    @Test("English reads the limit into the sentence")
    func english() {
        #expect(AppSupportStrings.groupNameTooLong(maxLength: 100) == "Group name can't be longer than 100 characters.")
    }

    @Test("Every locale translates it and keeps the one number placeholder")
    func everyLocale() throws {
        let english = "Group name can't be longer than %lld characters."
        for locale in Self.locales {
            let path = try #require(AppSupportStrings.bundle.path(forResource: locale, ofType: "lproj"),
                                    "no \(locale).lproj in the bundle")
            let bundle = try #require(Bundle(path: path))
            let value = bundle.localizedString(forKey: Self.key, value: nil, table: "Localizable")
            #expect(value != Self.key, "\(locale) has no \(Self.key)")
            #expect(value.components(separatedBy: "%lld").count == 2, "\(locale) must keep exactly one %lld")
            if !locale.hasPrefix("en") { #expect(value != english, "\(locale) is English") }
            let filled = String(format: value, locale: Locale(identifier: locale), 100)
            #expect(!filled.contains("%"), "\(locale) left a placeholder: \(filled)")
        }
    }

    // MARK: The counter

    @Test("The counter reads \"12/100\" in English")
    func counterEnglish() {
        #expect(AppSupportStrings.groupNameCounter(count: 12, maxLength: 100, locale: Locale(identifier: "en_US")) == "12/100")
        #expect(AppSupportStrings.groupNameCounter(count: 0, maxLength: 1000, locale: Locale(identifier: "en_US")) == "0/1000")
    }

    @Test("The counter takes the locale's digits: Arabic-Indic under ar-SA, Latin under plain ar", arguments: [
        ("ar-SA", "١٢/١٠٠"), ("ar-EG", "١٢/١٠٠"), ("ar", "12/100"), ("hi-IN", "12/100"),
    ])
    func counterDigits(locale: String, expected: String) {
        #expect(AppSupportStrings.groupNameCounter(count: 12, maxLength: 100, locale: Locale(identifier: locale)) == expected)
    }

    @Test("By default the counter follows the app's locale")
    func counterDefaultLocale() {
        #expect(AppSupportStrings.groupNameCounter(count: 7, maxLength: 100)
                == AppSupportStrings.groupNameCounter(count: 7, maxLength: 100, locale: .autoupdatingCurrent))
    }

    /// The three apps with a New Group sheet draw the counter with it, not with `"\(count)/\(limit)"`
    /// in `Text(verbatim:)`, which is Latin digits in every locale.
    @Test("Every New Group sheet draws the locale counter", arguments: ["SampleApp", "MasterApp", "PushSampleApp"])
    func appsUseTheCounter(app: String) throws {
        let apps = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: apps.appendingPathComponent("\(app)/Shared/Groups/GroupFlows.swift"), encoding: .utf8)
        #expect(source.contains("Text(verbatim: GroupNameLimit.counter(name.count))"), "\(app) does not draw the counter")
        #expect(source.contains("AppSupportStrings.groupNameCounter(count: count, maxLength: maxLength)"))
        #expect(!source.contains(#"Text(verbatim: "\(name.count)/"#), "\(app) still draws Latin digits")
    }
}
