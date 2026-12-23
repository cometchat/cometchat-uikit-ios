import Foundation
import Observation
import UIKit
import CometChatCore
import CometChatSDK

// Every app's way in, as the v5 iOS apps have it (SceneDelegate → ChangeAppCredentialsVC →
// LoginWithUidVC → HomeScreenViewController) and Android v6's master app (Splash → AppCredentials
// → Login → Home):
//
//   Splash  →  App credentials  →  Sign in  →  the app's home
//
// The home is the app's own: each app hands its root view (AppFlowRoot) or its root view
// controller the screen to show once signed in. A few launch arguments steer it for the UI
// tests (LaunchOptions.swift).

/// App ID, region and auth key — v5's `AppConstants`. The build's `Secrets.xcconfig` supplies them,
/// so a developer who has one never sees the credentials screen; a build without one asks for them
/// on the credentials screen at each launch. Nothing is stored on the device.
public struct AppCredentials: Equatable, Sendable {
    public var appID: String
    public var region: String
    public var authKey: String

    public init(appID: String, region: String, authKey: String) {
        self.appID = appID
        self.region = region
        self.authKey = authKey
    }

    /// The `UserDefaults` keys older builds stored the three values under.
    private static let legacyKeys = ["appID", "region", "authKey"]

    /// Deletes what an older build stored on the device, and nothing else.
    static func removeStoredValues(from defaults: UserDefaults = .standard) {
        for key in legacyKeys { defaults.removeObject(forKey: key) }
    }

    /// The build's `Secrets.xcconfig` values, when the developer filled one in.
    public static var fromBuild: AppCredentials? {
        guard let c = try? Credentials.load() else { return nil }
        return AppCredentials(appID: c.appID, region: c.region, authKey: c.authKey)
    }

    /// The build's `CC_UID`. Only an automated launch signs in as it (``AppFlow/launchSession``): a
    /// person's launch never uses it, so a build never signs a person in as the developer.
    static var buildUID: String? { (try? Credentials.load())?.uid }
}

/// The flow's state and its transitions, shared with the home screens for the avatar menu.
@MainActor
@Observable
public final class AppFlow {
    public enum Phase: Equatable, Sendable {
        case starting
        case credentials
        case signIn
        case home
        case failed(String)
    }

    public private(set) var phase: Phase = .starting {
        didSet { if phase != oldValue { onPhaseChange?(phase) } }
    }
    private(set) var credentials: AppCredentials?
    private(set) var isBusy = false
    var signInError: String?

    /// Each change of ``phase``, for a UIKit root that swaps its screen on it. A SwiftUI root reads
    /// ``phase`` instead.
    @ObservationIgnored public var onPhaseChange: ((Phase) -> Void)?

    private let launch: LaunchOptions
    /// The app language and Kit direction picked on ``AppPreferencesScreen``.
    public let preferences: AppPreferences
    private let initializeKit: KitInitializer
    private let defaults: UserDefaults
    /// Whether `start()` has run. It decides the first phase once, at launch.
    private var started = false

    /// `CometChatSession.initialize` for these credentials, with the Kit direction. A seam, so the
    /// tests can see what the flow hands the Kit without starting the SDK.
    typealias KitInitializer = @MainActor (_ credentials: AppCredentials, _ isBuild: Bool,
                                           _ layoutDirection: UIUserInterfaceLayoutDirection?) async throws -> Void

    public convenience init(launch: LaunchOptions = .current, preferences: AppPreferences = .shared,
                            defaults: UserDefaults = .standard) {
        self.init(launch: launch, preferences: preferences, defaults: defaults, initializeKit: Self.initializeKit)
    }

    init(launch: LaunchOptions, preferences: AppPreferences, defaults: UserDefaults = .standard,
         initializeKit: @escaping KitInitializer) {
        self.launch = launch
        self.preferences = preferences
        self.defaults = defaults
        self.initializeKit = initializeKit
    }

    /// The build's host overrides name the build's app; credentials typed on the screen for another
    /// app keep the default hosts. The direction goes in here, never through `setLayoutDirection`
    /// before it: `initialize` writes the Kit's direction, so it would replace an earlier one.
    private static func initializeKit(_ credentials: AppCredentials, isBuild: Bool,
                                      layoutDirection: UIUserInterfaceLayoutDirection?) async throws {
        try await CometChatSession.initialize(appID: credentials.appID, region: credentials.region,
                                              overrideAdminHost: isBuild ? Credentials.adminHost : nil,
                                              overrideClientHost: isBuild ? Credentials.clientHost : nil,
                                              enableCalling: true, layoutDirection: layoutDirection)
    }

    // MARK: - Start

    /// Decides the first phase — once. A SwiftUI root's `.task` calls it each time the root
    /// appears again, and a call screen presented full screen takes the root off screen: without
    /// the guard, ending the call started the app over.
    public func start() async {
        guard !started else { return }
        started = true
        AppCredentials.removeStoredValues(from: defaults)
        guard let credentials = Self.launchCredentials(build: AppCredentials.fromBuild) else {
            phase = .credentials
            return
        }
        await use(credentials)
    }

    /// The credentials a launch runs on: the build's, else none, and the credentials screen asks.
    nonisolated static func launchCredentials(build: AppCredentials?) -> AppCredentials? { build }

    /// Whether push may start at this launch: a person's launch of a build that has credentials and
    /// a provider id.
    public nonisolated static func pushMayStart(isAutomated: Bool, providerID: String?,
                                                build: AppCredentials?) -> Bool {
        !isAutomated && providerID != nil && build != nil
    }

    /// Initialises the SDK with `credentials` and decides between the sign-in screen and home.
    func use(_ credentials: AppCredentials) async {
        self.credentials = credentials
        do {
            try await initializeKit(credentials, credentials == AppCredentials.fromBuild,
                                    preferences.kitDirection.layoutDirection)
        } catch {
            phase = .failed(describe(error))
            return
        }
        if launch.signsOut { try? await CometChatSession.logout() }
        let restored = CometChatSession.loggedInUser.map { $0.uid ?? "" }
        switch Self.launchSession(restoredUID: restored, buildUID: AppCredentials.buildUID,
                                  isBuildCredentials: credentials == AppCredentials.fromBuild, launch: launch) {
        case .keep: phase = .home
        case .showSignIn: phase = .signIn
        case .signIn(let uid): await signIn(uid: uid)
        case .replace(let uid):
            try? await CometChatSession.logout()
            await signIn(uid: uid)
        }
    }

    /// What a launch does about who is signed in.
    enum LaunchSession: Equatable, Sendable {
        /// The restored session stays and the app opens on its home.
        case keep
        /// No session: the sign-in screen shows.
        case showSignIn
        /// No session: sign in as this user without the screen (automation).
        case signIn(uid: String)
        /// A session of another user: sign it out and sign in as this user (automation).
        case replace(with: String)
    }

    /// Decides it, apart from the SDK so it can be asserted on. **A person's launch never uses the
    /// build's `CC_UID`**: with no session it shows the sign-in screen, and with a restored one it
    /// keeps that session, whoever it is, and never signs it out. Only automation — any `--`
    /// argument, which every UI test passes (`--ui-test`, `--sign-out`, `--keep-session`) — signs
    /// in as the build's `CC_UID`, and replaces a session that is another user's unless
    /// `--keep-session` says to keep it. The build's `CC_UID` belongs to the build's own app:
    /// credentials typed on the screen for another app take the sign-in screen, as v5 does.
    nonisolated static func launchSession(restoredUID: String?, buildUID: String?, isBuildCredentials: Bool,
                                          launch: LaunchOptions) -> LaunchSession {
        let uid = launch.isAutomated && isBuildCredentials ? buildUID : nil
        if let restoredUID {
            if let uid, restoredUID != uid, !launch.keepsSession { return .replace(with: uid) }
            return .keep
        }
        if let uid { return .signIn(uid: uid) }
        return .showSignIn
    }

    // MARK: - Credentials

    /// Uses what was typed on the credentials screen for this launch; nothing is stored.
    func useTypedCredentials(_ credentials: AppCredentials) async {
        await use(credentials)
    }

    public func changeCredentials() {
        phase = .credentials
    }

    /// Back from the credentials screen without using what was typed — possible once there is something to go
    /// back to.
    var canCancelCredentials: Bool { credentials != nil }
    func cancelCredentials() {
        phase = CometChatSession.loggedInUser != nil ? .home : .signIn
    }

    // MARK: - Sign in / out

    /// Signs in as `uid`: one picked on the sign-in screen, or the build's `CC_UID` for automation.
    func signIn(uid: String) async {
        guard let credentials, !uid.isEmpty else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            _ = try await CometChatSession.login(uid: uid, authKey: credentials.authKey)
            signInError = nil
            phase = .home
        } catch {
            signInError = describe(error)
            phase = .signIn
        }
    }

    /// v5's Logout: signs out and shows the sign-in screen.
    public func signOut() async {
        try? await CometChatSession.logout()
        phase = .signIn
    }

    // MARK: - Who is signed in

    public var signedInName: String { CometChatSession.loggedInUser?.name ?? CometChatSession.loggedInUser?.uid ?? "" }
    public var signedInUID: String { CometChatSession.loggedInUser?.uid ?? "" }
    public var signedInAvatar: URL? { (CometChatSession.loggedInUser?.avatar).flatMap(URL.init(string:)) }

    /// The app's version — v5's account menu shows it as the menu's title.
    public static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    private func describe(_ error: Error) -> String {
        if let error = error as? CometChatError { return "\(error.code): \(error.message)" }
        return error.localizedDescription
    }
}
