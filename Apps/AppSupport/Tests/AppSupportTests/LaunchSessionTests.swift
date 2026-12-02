import Testing
@testable import AppSupport

/// **The build's `CC_UID` is for automation only** (ENG-40950): a person's launch never signs in as
/// it. Each case has `CC_UID` set (`build`), because that is what used to sign every launch in.
/// A launch is a person's with no arguments, and automation's with any `--` argument — which every
/// UI test passes (`--ui-test`, `--sign-out`, `--keep-session`).
@Suite("Launch session — the build's CC_UID is for automation only")
struct LaunchSessionTests {

    private let build = "build-uid"
    private let person = LaunchOptions(arguments: ["App"])
    private let uiTest = LaunchOptions(arguments: ["App", "--ui-test"])

    private func decide(restored: String? = nil, _ launch: LaunchOptions, isBuild: Bool = true)
        -> AppFlow.LaunchSession {
        AppFlow.launchSession(restoredUID: restored, buildUID: build, isBuildCredentials: isBuild, launch: launch)
    }

    @Test("A plain launch with no session shows the sign-in screen, CC_UID or not")
    func plainLaunchShowsSignIn() {
        #expect(decide(person) == .showSignIn)
    }

    @Test("An automated launch with no session signs in as CC_UID")
    func automatedLaunchSignsIn() {
        #expect(decide(uiTest) == .signIn(uid: build))
    }

    @Test("A plain launch keeps a restored session of another user, and never signs it out")
    func plainLaunchKeepsAnotherUsersSession() {
        #expect(decide(restored: "someone-else", person) == .keep)
        #expect(decide(restored: build, person) == .keep)
    }

    @Test("An automated launch replaces a restored session of another user with CC_UID")
    func automatedLaunchReplacesAnotherUsersSession() {
        #expect(decide(restored: "someone-else", uiTest) == .replace(with: build))
        #expect(decide(restored: build, uiTest) == .keep)
    }

    @Test("--keep-session keeps an automated launch's restored session")
    func keepSessionKeeps() {
        let keep = LaunchOptions(arguments: ["App", "--ui-test", "--keep-session"])
        #expect(decide(restored: "someone-else", keep) == .keep)
    }

    @Test("Credentials typed for another app never use the build's CC_UID, even in automation")
    func otherAppsCredentialsNeverUseCCUID() {
        #expect(decide(uiTest, isBuild: false) == .showSignIn)
        #expect(decide(restored: "someone-else", uiTest, isBuild: false) == .keep)
    }

    @Test("Without a CC_UID nothing signs in by itself, automation included")
    func noCCUID() {
        #expect(AppFlow.launchSession(restoredUID: nil, buildUID: nil, isBuildCredentials: true, launch: uiTest) == .showSignIn)
    }

    @Test("Every argument the UI tests pass is automation")
    func theUITestArgumentsAreAutomation() {
        for arguments in [["--ui-test"], ["--sign-out"], ["--keep-session"], ["--ui-test", "--split-compact"],
                          ["--ui-test", "--ui-test-open-notifications-from-chat"]] {
            #expect(LaunchOptions(arguments: ["App"] + arguments).isAutomated, "\(arguments)")
        }
        #expect(!LaunchOptions(arguments: ["App"]).isAutomated)
    }

    @Test("The Notifications route from a chat is taken only when a UI test asks for it")
    func theNotificationsRouteFromAChatIsOnlyForATestThatAsks() {
        #expect(LaunchOptions(arguments: ["App", "--ui-test", "--ui-test-open-notifications-from-chat"]).opensNotificationsFromChat)
        #expect(!LaunchOptions(arguments: ["App", "--ui-test"]).opensNotificationsFromChat)
        #expect(!LaunchOptions(arguments: ["App"]).opensNotificationsFromChat)
    }
}
