//
//  AppLanguageSetting.swift
//  CometChatPushNotificationSampleApp
//

import UIKit
import CometChatUIKitSwift

/// The master app's language picker: English, العربية (Arabic) or System.
///
/// A language switch flips the whole app, so this picker sets
/// `UIView.appearance().semanticContentAttribute` as well as the kit language.
///
/// "System" follows the device language, so it also follows a launch argument such as
/// `-AppleLanguages (ar)`. English and Arabic are explicit choices and win over it.
enum AppLanguageSetting: String, CaseIterable {

    case english
    case arabic
    case system

    private static let defaultsKey = "appLanguage"

    /// The saved choice. Anything missing or unreadable is `.system`.
    static var current: AppLanguageSetting {
        get {
            UserDefaults.standard.string(forKey: defaultsKey).flatMap(AppLanguageSetting.init(rawValue:)) ?? .system
        }
        set {
            if newValue == .system {
                UserDefaults.standard.removeObject(forKey: defaultsKey)
                UserDefaults.standard.removeObject(forKey: appleLanguagesKey)
            } else {
                UserDefaults.standard.set(newValue.rawValue, forKey: defaultsKey)
                // iOS's own texts (the "Back" and "Cancel" buttons, the permission prompts from
                // InfoPlist.strings) follow the app's preferred language, not the kit locale. iOS
                // reads it at launch, so they switch on the app's next start.
                UserDefaults.standard.set([newValue.kitLocale], forKey: appleLanguagesKey)
            }
        }
    }

    /// The app's own preferred-language list, which iOS uses for its system texts and prompts.
    private static let appleLanguagesKey = "AppleLanguages"

    /// Brings an install whose choice was saved before `AppleLanguages` was written up to date.
    /// iOS still reads it only at the next launch.
    private static func syncAppleLanguages(_ setting: AppLanguageSetting) {
        guard setting != .system else { return }
        let stored = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "")?[appleLanguagesKey] as? [String]
        if stored != [setting.kitLocale] {
            UserDefaults.standard.set([setting.kitLocale], forKey: appleLanguagesKey)
        }
    }

    /// Language names are shown in their own language, whatever the app language is.
    var title: String {
        switch self {
        case .english: return "English"
        case .arabic: return "العربية"
        case .system: return "APP_LANGUAGE_SYSTEM".masterLocalized()
        }
    }

    /// The language the kit is given: the explicit choice, or the device's own when it is one
    /// the kit ships, otherwise English.
    private var kitLocale: String {
        switch self {
        case .english: return Language.english.rawValue
        case .arabic: return Language.arabic.rawValue
        case .system:
            let code = Locale.preferredLanguages.first.flatMap { Locale(identifier: $0).languageCode }
            return code.flatMap { Language(rawValue: $0)?.rawValue } ?? Language.english.rawValue
        }
    }

    /// The app's own direction. System leaves it to the device language.
    private var semanticContentAttribute: UISemanticContentAttribute {
        switch self {
        case .english: return .forceLeftToRight
        case .arabic: return .forceRightToLeft
        case .system: return .unspecified
        }
    }

    /// Sets the kit language and the app's direction from the saved choice. Call it before any
    /// UI is created: appearance values only reach views that are created afterwards.
    static func applyStored() {
        let setting = current
        syncAppleLanguages(setting)
        CometChatLocalize.set(locale: setting.kitLocale)
        if setting == .system {
            // `set(locale:)` saves the language it is given. Forget it, so the kit goes on following the device.
            UserDefaults.standard.removeObject(forKey: "lang")
        }
        UIView.appearance().semanticContentAttribute = setting.semanticContentAttribute
    }

    /// Saves a new choice and applies it. The caller rebuilds the root UI afterwards.
    static func choose(_ setting: AppLanguageSetting) {
        current = setting
        applyStored()
    }
}
