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
}
