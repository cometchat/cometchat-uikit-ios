import Foundation
import Observation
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

/// App ID, region and auth key — v5's `AppConstants`, kept in `UserDefaults` the same way. The
/// build's `Secrets.xcconfig` seeds them, so a developer who has one never sees the credentials
/// screen; a device with neither does, exactly as v5's `SceneDelegate` decides.
public struct AppCredentials: Equatable, Sendable {
    public var appID: String
    public var region: String
    public var authKey: String

    public init(appID: String, region: String, authKey: String) {
        self.appID = appID
        self.region = region
        self.authKey = authKey
    }

    private static let keys = (appID: "appID", region: "region", authKey: "authKey")

    public static var stored: AppCredentials? {
        let d = UserDefaults.standard
        guard let appID = d.string(forKey: keys.appID), !appID.isEmpty,
              let region = d.string(forKey: keys.region), !region.isEmpty,
              let authKey = d.string(forKey: keys.authKey), !authKey.isEmpty else { return nil }
        return AppCredentials(appID: appID, region: region, authKey: authKey)
    }

    /// The build's `Secrets.xcconfig` values, when the developer filled one in.
    public static var fromBuild: AppCredentials? {
        guard let c = try? Credentials.load() else { return nil }
        return AppCredentials(appID: c.appID, region: c.region, authKey: c.authKey)
    }

    /// The build's `CC_UID`. Only an automated launch signs in as it (``AppFlow/launchSession``): a
    /// person's launch never uses it, so a build never signs a person in as the developer.
    static var buildUID: String? { (try? Credentials.load())?.uid }

    func save() {
        let d = UserDefaults.standard
        d.set(appID, forKey: Self.keys.appID)
        d.set(region, forKey: Self.keys.region)
        d.set(authKey, forKey: Self.keys.authKey)
    }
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
    /// Whether `start()` has run. It decides the first phase once, at launch.
    private var started = false

    public init(launch: LaunchOptions = .current) {
        self.launch = launch
    }

    // MARK: - Start

    /// Decides the first phase — once. A SwiftUI root's `.task` calls it each time the root
    /// appears again, and a call screen presented full screen takes the root off screen: without
    /// the guard, ending the call started the app over (ENG-40700).
    public func start() async {
        guard !started else { return }
        started = true
        guard let credentials = AppCredentials.stored ?? AppCredentials.fromBuild else {
            phase = .credentials
            return
        }
        await use(credentials)
    }

    /// Initialises the SDK with `credentials` and decides between the sign-in screen and home.
    func use(_ credentials: AppCredentials) async {
        self.credentials = credentials
        // The build's host overrides name the build's app; credentials typed on the screen for
        // another app keep the default hosts.
        let isBuild = credentials == AppCredentials.fromBuild
        do {
            try await CometChatSession.initialize(appID: credentials.appID, region: credentials.region,
                                                  overrideAdminHost: isBuild ? Credentials.adminHost : nil,
                                                  overrideClientHost: isBuild ? Credentials.clientHost : nil,
                                                  enableCalling: true)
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

    func saveCredentials(_ credentials: AppCredentials) async {
        credentials.save()
        await use(credentials)
    }

    public func changeCredentials() {
        phase = .credentials
    }

    /// Back from the credentials screen without saving — possible once there is something to go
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
