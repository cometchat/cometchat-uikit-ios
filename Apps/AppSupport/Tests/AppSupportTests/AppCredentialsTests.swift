import Foundation
import Testing
@testable import AppSupport

/// The sample apps take an App ID, Region and Auth Key from the build's `Secrets.xcconfig` or ask
/// for them each launch, and never keep them on the device. `fromBuild` is `nil` here: the test
/// runner has no host app, so its Info.plist has no `CC_APP_ID`.
@MainActor
@Suite("App credentials are never stored", .serialized)
struct AppCredentialsTests {

    private let legacy = ["appID": "old-app", "region": "us", "authKey": "old-key"]
    private let unrelatedKey = "app.kitLayoutDirection"

    private struct Stop: Error {}

    private func makeSuite() -> (defaults: UserDefaults, name: String) {
        let name = "AppCredentialsTests.\(UUID().uuidString)"
        return (UserDefaults(suiteName: name)!, name)
    }

    private func seed(_ defaults: UserDefaults) {
        for (key, value) in legacy { defaults.set(value, forKey: key) }
        defaults.set("rightToLeft", forKey: unrelatedKey)
    }

    private func flow(defaults: UserDefaults, suite: String, handed: Box? = nil) -> AppFlow {
        let launch = LaunchOptions(arguments: ["App"])
        let preferences = AppPreferences(defaults: defaults, domain: suite, launch: launch,
                                         launchLanguages: ["en-US"], setKitDirection: { _ in })
        return AppFlow(launch: launch, preferences: preferences, defaults: defaults) { credentials, _, _ in
            handed?.appIDs.append(credentials.appID)
            throw Stop()
        }
    }

    @MainActor
    final class Box { var appIDs: [String] = [] }

    @Test("removeStoredValues deletes the three old keys and keeps every other key")
    func removeStoredValuesKeepsOthers() {
        let (defaults, name) = makeSuite()
        defer { defaults.removePersistentDomain(forName: name) }
        seed(defaults)

        AppCredentials.removeStoredValues(from: defaults)

        for key in legacy.keys { #expect(defaults.object(forKey: key) == nil, "\(key) is still stored") }
        #expect(defaults.string(forKey: unrelatedKey) == "rightToLeft")
    }

    @Test("removeStoredValues with nothing stored changes nothing")
    func removeStoredValuesWithNothingStored() {
        let (defaults, name) = makeSuite()
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set("rightToLeft", forKey: unrelatedKey)

        AppCredentials.removeStoredValues(from: defaults)

        for key in legacy.keys { #expect(defaults.object(forKey: key) == nil) }
        #expect(defaults.string(forKey: unrelatedKey) == "rightToLeft")
    }

    @Test("A launch deletes the old keys, keeps the other keys and shows the credentials screen")
    func startClearsOldKeys() async {
        let (defaults, name) = makeSuite()
        defer { defaults.removePersistentDomain(forName: name) }
        seed(defaults)
        #expect(AppCredentials.fromBuild == nil)
        let handed = Box()
        let flow = flow(defaults: defaults, suite: name, handed: handed)

        await flow.start()

        for key in legacy.keys { #expect(defaults.object(forKey: key) == nil, "\(key) is still stored") }
        #expect(defaults.string(forKey: unrelatedKey) == "rightToLeft")
        #expect(flow.phase == .credentials)
        #expect(handed.appIDs.isEmpty)
    }

    @Test("The launch takes the build's credentials when there are any, and none otherwise")
    func launchCredentialsAreTheBuilds() {
        let build = AppCredentials(appID: "build-app", region: "eu", authKey: "build-key")
        #expect(AppFlow.launchCredentials(build: build) == build)
        #expect(AppFlow.launchCredentials(build: nil) == nil)
    }

    @Test("Push may start only on a person's launch of a build with credentials and a provider id")
    func pushMayStartRule() {
        let build = AppCredentials(appID: "build-app", region: "eu", authKey: "build-key")
        #expect(AppFlow.pushMayStart(isAutomated: false, providerID: "provider", build: build))
        #expect(!AppFlow.pushMayStart(isAutomated: true, providerID: "provider", build: build))
        #expect(!AppFlow.pushMayStart(isAutomated: false, providerID: nil, build: build))
        #expect(!AppFlow.pushMayStart(isAutomated: false, providerID: "provider", build: nil))
    }

    @Test("Typed credentials are used for the launch and write nothing to the device")
    func typedCredentialsWriteNothing() async {
        let (defaults, name) = makeSuite()
        defer { defaults.removePersistentDomain(forName: name) }
        let handed = Box()
        let flow = flow(defaults: defaults, suite: name, handed: handed)
        let typed = AppCredentials(appID: "typed-app", region: "in", authKey: "typed-key")

        await flow.useTypedCredentials(typed)

        #expect(handed.appIDs == ["typed-app"])
        #expect(flow.credentials == typed)
        for key in legacy.keys { #expect(defaults.object(forKey: key) == nil, "\(key) was written") }
    }
}
