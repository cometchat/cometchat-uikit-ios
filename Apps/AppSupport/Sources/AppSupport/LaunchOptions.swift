import Foundation

/// The launch arguments the apps read. A person launching the app passes none; the UI tests
/// (MasterAppUITests) pass them to steer the flow. A person's launch never signs in as the build's
/// `CC_UID` — only a launch with a `--` argument does (``AppFlow/launchSession``):
///
///   --ui-test        a launch by a UI test: no VoIP push, and the build's CC_UID signs in
///   --sign-out       forget the session on this launch, so the sign-in screen shows
///   --keep-session   keep a restored session even when it is not the build's CC_UID
///   --split-compact  iPad: the split collapsed, as in Slide Over or a narrow Split View — which a UI
///                    test cannot open (IPadSplitE2ETests)
///   --ui-test-open-notifications-from-chat
///                    UIKit master app: once a chat has first come to rest, the home takes the route a
///                    tapped campaign notification takes, to the Notifications tab — a notification a UI
///                    test cannot deliver (UIKitTabBarReturnTests)
///
/// and one iOS reads itself, which a person may pass too (a scheme's Arguments, or
/// `xcrun simctl launch <device> <bundle id> -AppleLanguages "(ar)"`):
///
///   -AppleLanguages (ar)  this launch in Arabic, or any of the Kit's 19 locales — over the language
///                         picked in the app (``AppPreferences``). One `-`, so not automation.
public struct LaunchOptions: Sendable {
    public var signsOut = false
    public var keepsSession = false
    public var splitCompact = false
    /// `--ui-test-open-notifications-from-chat`: the UIKit master app's home opens the Notifications
    /// tab, as a tapped campaign notification does, once a chat has first come to rest.
    public var opensNotificationsFromChat = false
    /// Any `--` argument: a launch by automation, never by a person. Such a launch does not
    /// register for VoIP push, and is the only one that signs in as the build's `CC_UID`.
    public var isAutomated = false
    /// The first language of `-AppleLanguages (…)`, when the launch names one.
    public var language: String?

    public static let current = LaunchOptions(arguments: CommandLine.arguments)

    public init(arguments: [String]) {
        let flags = arguments.dropFirst()
        signsOut = flags.contains("--sign-out")
        keepsSession = flags.contains("--keep-session")
        splitCompact = flags.contains("--split-compact")
        opensNotificationsFromChat = flags.contains("--ui-test-open-notifications-from-chat")
        isAutomated = flags.contains { $0.hasPrefix("--") }
        if let i = flags.firstIndex(of: "-AppleLanguages"), flags.index(after: i) < flags.endIndex {
            language = Self.firstLanguage(in: flags[flags.index(after: i)])
        }
    }

    /// `(ar)`, `(ar, en)`, `("zh-TW", en)` → its first language; `nil` for an empty list.
    static func firstLanguage(in list: String) -> String? {
        let first = list.trimmingCharacters(in: CharacterSet(charactersIn: "() "))
            .split(separator: ",", maxSplits: 1).first
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "\" \t")) }
        return first?.isEmpty == false ? first : nil
    }
}
