import Foundation
import Testing
@testable import AppSupport

/// The sample apps never keep an App ID, Region or Auth Key on the device. On a device where an
/// earlier launch stored them, a launch of a build without its own credentials asks for them again
/// and deletes what was stored.
@MainActor
@Suite("App credentials are not remembered between launches", .serialized)
struct StoredCredentialsRegressionTests {

    @Test("A launch ignores and deletes credentials an earlier launch stored")
    func launchIgnoresAndDeletesStoredCredentials() async {
        // What an earlier launch left behind, in the domain the app itself uses.
        let device = UserDefaults.standard
        let stored = ["appID": "typed-app", "region": "us", "authKey": "typed-key"]
        for (key, value) in stored { device.set(value, forKey: key) }

        let suite = "AppCredentialsRelaunch.\(UUID().uuidString)"
        defer {
            for key in stored.keys { device.removeObject(forKey: key) }
            UserDefaults().removePersistentDomain(forName: suite)
        }

        // The next launch. The Kit is stubbed: it records what it is handed and never starts the SDK.
        struct Stop: Error {}
        var handedToKit: [String] = []
        let launch = LaunchOptions(arguments: ["App"])
        let preferences = AppPreferences(defaults: UserDefaults(suiteName: suite)!, domain: suite, launch: launch,
                                         launchLanguages: ["en-US"], setKitDirection: { _ in })
        let flow = AppFlow(launch: launch, preferences: preferences) { credentials, _, _ in
            handedToKit.append(credentials.appID)
            throw Stop()
        }
        await flow.start()

        #expect(handedToKit.isEmpty,
                "the launch skipped the credentials screen and started the Kit with the stored App ID \(handedToKit)")
        #expect(flow.phase == .credentials,
                "the launch must show the credentials screen, but its phase is \(flow.phase)")
        let left = stored.keys.filter { device.object(forKey: $0) != nil }.sorted()
        #expect(left.isEmpty, "the launch left these credentials on the device: \(left)")
        // The setup this relies on: the test runner is a build without credentials of its own.
        #expect(AppCredentials.fromBuild == nil)
    }
}
