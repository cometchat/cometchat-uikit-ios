import UIKit
import SwiftUI
import AppSupport
import AppSupportPush
import CometChatCore
import CometChatUIKit

// The UIKit push sample app: a UIKit app as v5's push sample is — an app delegate, a scene delegate
// that builds the window, and view controllers from there down. Android v6's `sample-app-kotlin-push`:
// in-app calls plus APNs and VoIP (AppSupportPush). Splash, app credentials and
// sign in are the shared SwiftUI screens (AppSupport), hosted; from the home's tabs on there is
// no SwiftUI except the group flows (Shared/Groups/GroupFlows.swift).
@main
final class AppDelegate: UIResponder, UIApplicationDelegate {

    /// CometChat SDK code reads `UIApplication.shared.delegate.window` directly. Without this
    /// property that is an unrecognized selector and the app crashes — seen on an iPhone XR just
    /// after a call ended, 2026-10-19. The scene's window belongs to `SceneDelegate`.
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

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        window.rootViewController = AppFlowViewController(flow: AppFlow())
        window.makeKeyAndVisible()
        self.window = window
        // The calls the Kit places or answers, shown as a UIKit app shows them — over whatever
        // screen is on top, from sign-in on.
        CometChatCallPresenter.shared.start()
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        ChatPushIntegration.sceneDidBecomeActive()
    }
}

/// The window's root: the shared onboarding until the flow reaches `.home`, then the home's tabs.
/// It swaps its one child on each change of the flow's phase.
final class AppFlowViewController: UIViewController {
    private let flow: AppFlow
    private var shown: UIViewController?
    private var showsHome = false

    init(flow: AppFlow) {
        self.flow = flow
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        flow.onPhaseChange = { [weak self] phase in self?.show(phase) }
        show(flow.phase)
    }

    private func show(_ phase: AppFlow.Phase) {
        let home = phase == .home
        // The onboarding host follows the phase by itself; it is replaced only to go home or back.
        guard shown == nil || home != showsHome else { return }
        showsHome = home
        let next: UIViewController = home
            ? Self.home(flow: flow)
            : UIHostingController(rootView: AppFlowRoot(flow: flow))
        shown?.willMove(toParent: nil)
        shown?.view.removeFromSuperview()
        shown?.removeFromParent()
        addChild(next)
        next.view.frame = view.bounds
        next.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(next.view)
        next.didMove(toParent: self)
        shown = next
    }

    /// The home's tabs; on iPad beside the detail column, as v5 (`SceneDelegate.swift:42-46`).
    private static func home(flow: AppFlow) -> UIViewController {
        let tabs = UIKitHomeController(flow: flow)
        guard UIDevice.current.userInterfaceIdiom == .pad else { return tabs }
        let split = AppSplitViewController(primary: tabs)
        if LaunchOptions.current.splitCompact { split.traitOverrides.horizontalSizeClass = .compact }
        return split
    }
}
