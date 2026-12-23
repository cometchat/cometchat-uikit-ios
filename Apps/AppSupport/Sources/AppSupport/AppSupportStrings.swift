import Foundation

/// The apps' own words — what the Kit does not ship. In `Resources/Localizable.xcstrings`, in the
/// Kit's 19 locales; v5 had them in English only (`SplitScreenViewController.swift:104`, `:115`).
public enum AppSupportStrings {
    /// The iPad split view's empty detail column: its title.
    public static var welcomeTitle: String {
        s("app_split_welcome_title", "Welcome to your Conversations")
    }

    /// The line under it.
    public static var welcomeSubtitle: String {
        s("app_split_welcome_subtitle",
          "Select a chat from the list to start exploring your messages or begin a new conversation")
    }

    /// The New Group sheet's line under the name field once the name reaches the server's limit
    /// (the master, sample and push sample apps' `GroupNameLimit`).
    public static func groupNameTooLong(maxLength: Int) -> String {
        String.localizedStringWithFormat(s("app_group_name_too_long", "Group name can't be longer than %lld characters."),
                                         maxLength)
    }

    /// The New Group sheet's counter under the name field, "12/100": the name's length and the
    /// limit, in `locale`'s digits ("١٢/١٠٠" under `ar-SA`), without grouping, as the Kit writes its
    /// counts. The app's locale by default, as the Kit's.
    public static func groupNameCounter(count: Int, maxLength: Int, locale: Locale = .autoupdatingCurrent) -> String {
        let number = IntegerFormatStyle<Int>.number.grouping(.never).locale(locale)
        return "\(count.formatted(number))/\(maxLength.formatted(number))"
    }

    // MARK: Language & Direction (AppPreferencesScreen)

    public static var preferencesTitle: String { s("app_preferences_title", "Language & Direction") }
    static var languageHeader: String { s("app_preferences_language", "App language") }
    static var deviceLanguage: String { s("app_preferences_language_device", "Device language") }
    static var languageFooter: String {
        s("app_preferences_language_footer",
          "The Kit and the app's own screens follow this language. It applies the next time the app opens.")
    }
    static var directionHeader: String { s("app_preferences_direction", "Kit direction") }
    static var directionAuto: String { s("app_preferences_direction_auto", "Auto") }
    static var directionLeftToRight: String { s("app_preferences_direction_ltr", "Left to right") }
    static var directionRightToLeft: String { s("app_preferences_direction_rtl", "Right to left") }
    static var directionFooter: String {
        s("app_preferences_direction_footer", "Auto follows the app's language. A change applies to Kit screens opened after it.")
    }
    static var restartTitle: String { s("app_preferences_restart_title", "Reopen the app") }
    /// The language's name goes in between FSI and PDI, so a left-to-right name keeps its place in a
    /// right-to-left sentence.
    static func restartMessage(language: String) -> String {
        String(format: s("app_preferences_restart_message", "Close the app and open it again to see it in %@."),
               "\u{2068}\(language)\u{2069}")
    }
    static var done: String { s("app_done", "Done") }
    static var ok: String { s("app_ok", "OK") }

    // MARK: Sign in, credentials, failure (AppFlowRoot)

    static var signInTitle: String { s("app_signin_title", "Sign in to CometChat") }
    static var chooseSampleUser: String { s("app_signin_choose_user", "Choose a Sample User") }
    static var or: String { s("app_signin_or", "or") }
    static var uid: String { s("app_signin_uid", "UID") }
    static var uidPlaceholder: String { s("app_signin_uid_placeholder", "Enter Your UID") }
    static var `continue`: String { s("app_continue", "Continue") }
    static var change: String { s("app_signin_change", "Change") }
    static var credentialsTitle: String { s("app_credentials_title", "App Credentials") }
    static var region: String { s("app_credentials_region", "Region") }
    static var regionIndia: String { s("app_credentials_region_india", "India") }
    static var appID: String { s("app_credentials_app_id", "App ID") }
    static var appIDPlaceholder: String { s("app_credentials_app_id_placeholder", "Enter the app ID") }
    static var authKey: String { s("app_credentials_auth_key", "Auth Key") }
    static var authKeyPlaceholder: String { s("app_credentials_auth_key_placeholder", "Enter the auth key") }
    static var cancel: String { s("app_cancel", "Cancel") }
    static var credentialsHint: String {
        s("app_credentials_hint", "Find these in the CometChat dashboard, under your app's Credentials.")
    }
    static var appIDRequired: String { s("app_credentials_app_id_required", "The app ID is required.") }
    static var authKeyRequired: String { s("app_credentials_auth_key_required", "The auth key is required.") }
    static var couldNotConnect: String { s("app_flow_failed", "Could not connect") }
    static var changeCredentials: String { s("app_flow_change_credentials", "Change App Credentials") }

    /// The bundle the catalogue is compiled into.
    static let bundle = Bundle.module

    static func s(_ key: String, _ fallback: String) -> String {
        let value = String(localized: String.LocalizationValue(key), table: "Localizable", bundle: bundle, comment: "")
        return value.isEmpty || value == key ? fallback : value
    }
}
