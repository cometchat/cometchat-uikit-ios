import Foundation
import AppSupport
import CometChatCore
import CometChatPushNotificationsSwift
import CometChatPushNotificationsCalls

/// Starts the push glue — VoIP and CallKit (CallPushIntegration.swift) and chat notifications
/// (ChatPushIntegration.swift), through the one Push SDK `initialize`. Once, from
/// `application(_:didFinishLaunchingWithOptions:)`.
///
/// Missing credentials, no provider id (the dashboard's APNs provider for this bundle id, from
/// `Secrets.xcconfig`) or a launch by automation, and the app starts without push: it signs in and
/// chats as the Sample does. The same conditions as the master apps' ringing.
@MainActor
public enum PushIntegration {

    // Rule 1 — hold both strongly. The Push SDK holds its delegate weakly and the coordinator its
    // observers: kept by nothing else, both are gone before the first login — the tokens are never
    // registered, and a call answered on CallKit has nobody to join it.
    private static var delegate: PushDelegate?
    private static var observer: CallPushObserver?

    /// Starts push for the build's own app, when this launch may. Only on a launch by a person:
    /// every UI test passes a `--` argument (LaunchOptions), and none may register a push token or
    /// reach CallKit. Only with a provider id: CI has none. And only for the build's own app,
    /// whose provider it is: credentials typed on the screen are another launch's, and push waits for
    /// the build's.
    ///
    /// Synchronously, before `didFinishLaunching` returns: the Push SDK creates PushKit's registry
    /// here, and iOS hands the VoIP push that launched the app only to a registry that exists by
    /// the end of launch.
    public static func startIfConfigured(router: PushRouter = .shared) {
        let configuredProviderID = Credentials.voipProviderID
        let configuredBuild = AppCredentials.fromBuild
        guard AppFlow.pushMayStart(isAutomated: LaunchOptions.current.isAutomated,
                                   providerID: configuredProviderID, build: configuredBuild),
              let providerID = configuredProviderID, let build = configuredBuild,
              delegate == nil else { return }

        let delegate = PushDelegate(router: router)
        let observer = CallPushObserver()
        self.delegate = delegate
        self.observer = observer

        CometChatPushNotifications.shared.delegate = delegate
        CometChatPushNotifications.shared.initialize(
            config: PNConfiguration.builder(appId: build.appID, region: build.region)
                .providerId(providerID)
                .overrideClientHost(pushHost(Credentials.clientHost))
                // Chat notifications need the person's say; the prompt comes with the first launch.
                // (VoIP pushes and CallKit need no permission.)
                .requestNotificationPermission(true)
                .enableBadgeCount(true)
                .showInAppNotifications(true)
                // The Notification Service Extension's App Group (delivery receipts, the sender's
                // avatar); `CC_PUSH_APP_GROUP` in the Info.plist, from the project's build settings.
                .extensionGroupID(appGroupID)
                // The system call screen: the app's own name and the user's ringtone; calls in
                // Recents, which is also what gives a missed call its entry.
                .callKit(name: nil, iconTemplateImageName: nil, ringtone: nil,
                         includeInRecents: true, supportsVideo: true)
                .build())
        CallCoordinator.shared.addObserver(observer)
    }

    private static var appGroupID: String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "CC_PUSH_APP_GROUP") as? String,
              !value.isEmpty, !value.hasPrefix("$(") else { return nil }
        return value
    }
}
