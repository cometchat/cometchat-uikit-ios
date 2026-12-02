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

    /// The bundle the catalogue is compiled into.
    static let bundle = Bundle.module

    static func s(_ key: String, _ fallback: String) -> String {
        let value = String(localized: String.LocalizationValue(key), table: "Localizable", bundle: bundle, comment: "")
        return value.isEmpty || value == key ? fallback : value
    }
}
