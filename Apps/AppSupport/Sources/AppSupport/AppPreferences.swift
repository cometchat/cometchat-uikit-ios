import Foundation
import Observation
import UIKit
import CometChatCore

/// The two settings every app in `Apps/` offers for trying the Kit in another language and
/// direction: the **app language** and the **Kit direction** (``AppPreferencesScreen`` shows them).
///
/// They are different things, as the Kit keeps them (`docs/ui-kit/ios/v6/right-to-left.mdx`):
///
/// - The **app language** is the app's own, iOS's per-app language (Settings › the app ›
///   Language). The Kit's strings follow it, and so does the app's direction: Arabic lays the
///   whole app out right to left — the Kit and the app's own screens. iOS reads it once, at launch,
///   so a change shows on the next launch. It is stored where iOS keeps it, `AppleLanguages` in the
///   app's own defaults, and every app declares the Kit's 19 locales (`CFBundleLocalizations`) so
///   iOS can pick them at all. That is also where iOS Settings writes it, so a language picked
///   there is the one read back here (``refreshLanguage()``), never a copy of an earlier pick.
/// - The **Kit direction** is the Kit's global layout direction: Auto follows the app,
///   Left to right / Right to left set it for every Kit component, whatever the language. The app's
///   own screens keep the app's direction.
@MainActor
@Observable
public final class AppPreferences {

    /// The Kit's direction choice.
    public enum KitDirection: String, CaseIterable, Identifiable, Sendable {
        /// Follows the app's own direction: `nil` to the Kit.
        case auto
        case leftToRight
        case rightToLeft

        public var id: String { rawValue }

        /// What the Kit takes: `CometChatSession.initialize(…, layoutDirection:)` and
        /// `CometChatSession.setLayoutDirection(_:)`.
        public var layoutDirection: UIUserInterfaceLayoutDirection? {
            switch self {
            case .auto: nil
            case .leftToRight: .leftToRight
            case .rightToLeft: .rightToLeft
            }
        }

        public var title: String {
            switch self {
            case .auto: AppSupportStrings.directionAuto
            case .leftToRight: AppSupportStrings.directionLeftToRight
            case .rightToLeft: AppSupportStrings.directionRightToLeft
            }
        }
    }

    /// The Kit's 19 locales, the languages the apps declare and offer. The Kit's own catalog has
    /// the same list (`Sources/CometChatCore/Localization/Resources/Localizable.xcstrings`).
    public nonisolated static let kitLocales = ["ar", "de", "en", "en-GB", "es", "fr", "hi", "hu", "ja", "ko", "lt",
                                    "ms", "nl", "pt", "ru", "sv", "tr", "zh", "zh-TW"]

    /// The language's name in that language ("العربية", "Deutsch"), as iOS's own language list
    /// shows it.
    public nonisolated static func displayName(of language: String) -> String {
        let name = Locale(identifier: language).localizedString(forIdentifier: language) ?? language
        return name.prefix(1).uppercased(with: Locale(identifier: language)) + name.dropFirst()
    }

    nonisolated static let languagesKey = "AppleLanguages"
    static let directionKey = "app.kitLayoutDirection"

    /// The language this launch runs in: the one `-AppleLanguages (xx)` names on the command line,
    /// else the one picked here, else `nil` — the device's.
    public private(set) var activeLanguage: String?
    /// The Kit locale this launch runs in, as iOS chose it at launch from the app's languages —
    /// whichever way the language came: the command line, the pick here, or the device's own.
    /// While the app runs in a language of its own, iOS gives it no way to read the device's.
    let runningLocale: String?
    /// The app's own language for the next launch — picked here or in iOS Settings › the app ›
    /// Language — `nil` for the device's.
    public private(set) var language: String?
    public private(set) var kitDirection: KitDirection

    private let defaults: UserDefaults
    /// The app's own defaults domain, where `AppleLanguages` holds the app's language.
    private let domain: String?
    private let applyKitDirection: (UIUserInterfaceLayoutDirection?) -> Void

    /// - Parameters:
    ///   - defaults: where the choices live; the app's own `UserDefaults.standard`.
    ///   - domain: `defaults`' own domain, the app's bundle identifier for `.standard`. The app
    ///     language is read from it alone: through `defaults` `AppleLanguages` is also the device's
    ///     list (the global domain) or a launch argument's.
    ///   - launch: this launch's arguments, for a language set on the command line.
    ///   - launchLanguages: the languages this launch runs in, in order of preference; iOS's own
    ///     list when the app starts.
    ///   - setKitDirection: how a change of direction reaches the Kit while the app runs.
    public init(defaults: UserDefaults = .standard, domain: String? = Bundle.main.bundleIdentifier,
                launch: LaunchOptions = .current,
                launchLanguages: [String] = Locale.preferredLanguages,
                setKitDirection: @escaping (UIUserInterfaceLayoutDirection?) -> Void = { CometChatSession.setLayoutDirection($0) }) {
        self.defaults = defaults
        self.domain = domain
        self.applyKitDirection = setKitDirection
        let stored = Self.appLanguage(in: defaults, domain: domain)
        language = stored
        activeLanguage = launch.language ?? stored
        runningLocale = Self.kitLocale(for: launchLanguages)
        kitDirection = defaults.string(forKey: Self.directionKey).flatMap(KitDirection.init(rawValue:)) ?? .auto
    }

    /// The apps' shared choice, which ``AppFlow`` reads when it initialises the Kit.
    public static let shared = AppPreferences()

    /// Picks the language for the next launch (`nil`: the device's). iOS applies it when the app
    /// starts again; returns whether that is needed, i.e. the Kit locale the pick runs in differs
    /// from this launch's: picking Arabic on a device already in Arabic needs no reopening. The
    /// device's language needs none when this launch already runs in it; while the app runs in a
    /// language of its own it cannot read the device's, so it says to reopen.
    @discardableResult
    public func setLanguage(_ language: String?) -> Bool {
        if let language {
            defaults.set([language], forKey: Self.languagesKey)
        } else {
            defaults.removeObject(forKey: Self.languagesKey)
        }
        self.language = language
        guard let language else { return activeLanguage != nil }
        return Self.kitLocale(for: [language]) != runningLocale
    }

    /// Reads the app's language again: iOS Settings › the app › Language may have changed it while
    /// the app was away. ``AppPreferencesScreen`` calls it when it appears and when the app comes
    /// back to the foreground. This launch's language (``activeLanguage``) stays what it was.
    public func refreshLanguage() {
        let current = Self.appLanguage(in: defaults, domain: domain)
        if current != language { language = current }
    }

    /// The app's own language, as iOS Settings and ``setLanguage(_:)`` store it: the first of
    /// `AppleLanguages` in the app's domain, `nil` when the app follows the device. Settings writes
    /// one of the languages the app declares; any other is read as the Kit locale iOS would run it in.
    nonisolated static func appLanguage(in defaults: UserDefaults, domain: String?) -> String? {
        guard let domain, let first = (defaults.persistentDomain(forName: domain)?[languagesKey] as? [String])?.first
        else { return nil }
        return kitLocales.contains(first) ? first : kitLocale(for: [first])
    }

    /// The Kit locale iOS runs an app in for these preferred languages, as it picks one from the
    /// app's declared languages (`ar-SA` → `ar`, `en-US` → `en`, `en-IN` → `en-GB`).
    nonisolated static func kitLocale(for languages: [String]) -> String? {
        Bundle.preferredLocalizations(from: kitLocales, forPreferences: languages).first
    }

    /// Hands the stored Kit direction to the Kit — for an app that never initialises the Kit (the
    /// Storybook). An app that does passes it to `initialize` instead (``AppFlow``), which would
    /// replace this.
    public func applyStoredKitDirection() {
        applyKitDirection(kitDirection.layoutDirection)
    }

    /// Sets the Kit direction: stored for the next launch's `initialize`, and handed to the Kit
    /// now (`setLayoutDirection`), for the screens opened from here on.
    public func setKitDirection(_ direction: KitDirection) {
        defaults.set(direction.rawValue, forKey: Self.directionKey)
        kitDirection = direction
        applyKitDirection(direction.layoutDirection)
    }
}
