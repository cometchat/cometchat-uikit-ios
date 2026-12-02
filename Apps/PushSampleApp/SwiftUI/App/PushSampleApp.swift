import SwiftUI
import AppSupport
import AppSupportPush
import CometChatSwiftUI
import CometChatSDK

// The SwiftUI push sample app: splash → app credentials → sign in (AppSupport) → five tabs.
// Android v6's `sample-app-compose-push`: in-app calls plus APNs and VoIP — a message rings the
// phone as a notification (reply from it, or tap to open the chat or its thread) and a call rings
// on CallKit (AppSupportPush).
//
// Consumes the Kit as a PACKAGE, so it can only touch the public API — the same constraint the
// Storybook has, applied to L2.
@main
struct PushSampleApp: App {
    /// Push starts in `didFinishLaunching` and the APNs callbacks land on the delegate, which a
    /// SwiftUI app reaches only through one.
    @UIApplicationDelegateAdaptor(PushSampleAppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    @State private var flow = AppFlow()

    var body: some Scene {
        WindowGroup {
            // One presenter for the calls the Kit places or answers, over every phase — so a call
            // answered on CallKit also shows over the sign-in screen.
            AppFlowRoot(flow: flow) { SwiftUIHome(flow: flow) }
                .cometChatCallPresenter()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { ChatPushIntegration.sceneDidBecomeActive() }
        }
    }
}

final class PushSampleAppDelegate: NSObject, UIApplicationDelegate {

    /// CometChat SDK code reads `UIApplication.shared.delegate.window` directly. Without this
    /// property that is an unrecognized selector and the app crashes — seen on an iPhone XR just
    /// after a call ended, 2026-10-19. A SwiftUI app's windows belong to its scenes, so it stays nil.
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        #if DEBUG
        // The Kit's own log, on the console with the SDKs' — NSLog, so the lines keep their order.
        CometChatLog.minimumLevel = .debug
        CometChatLog.sink = ConsoleLogSink()
        DebugLogFile.append("--- launch, app state \(application.applicationState.rawValue)")
        #endif
        // Synchronously, before this returns — PushIntegration.startIfConfigured says why.
        PushIntegration.startIfConfigured()
        return true
    }

    func application(_ application: UIApplication,
                     didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        ChatPushIntegration.didRegisterForRemoteNotifications(deviceToken: deviceToken)
    }

    func application(_ application: UIApplication,
                     didFailToRegisterForRemoteNotificationsWithError error: Error) {
        ChatPushIntegration.didFailToRegisterForRemoteNotifications(error: error)
    }

    func application(_ application: UIApplication,
                     didReceiveRemoteNotification userInfo: [AnyHashable: Any],
                     fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
        ChatPushIntegration.didReceiveRemoteNotification(userInfo: userInfo)
        completionHandler(.newData)
    }
}
