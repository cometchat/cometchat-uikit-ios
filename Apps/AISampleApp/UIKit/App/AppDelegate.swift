import UIKit
import SwiftUI
import AppSupport
import CometChatCore

// The UIKit AI sample app: a UIKit app as v5's sample apps are — an app delegate, a scene
// delegate that builds the window, and view controllers from there down. Android v6's
// `ai-sample-app-kotlin`: no calls UI, no push, the Kit's default theme. Splash, app credentials
// and sign in are the shared SwiftUI screens (AppSupport), hosted; from the agents list on there
// is no SwiftUI.
@main
final class AppDelegate: UIResponder, UIApplicationDelegate {

    /// CometChat SDK code reads `UIApplication.shared.delegate.window` directly. Without this
    /// property that is an unrecognized selector and the app crashes. The scene's window belongs
    /// to `SceneDelegate`.
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        #if DEBUG
        // The Kit's own log, on the console with the SDKs' — NSLog, so the lines keep their order.
        CometChatLog.minimumLevel = .debug
        CometChatLog.sink = ConsoleLogSink()
        #endif
        return true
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
    }
}

/// The window's root: the shared onboarding until the flow reaches `.home`, then the agents list.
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
            ? EdgeSwipeNavigationController(rootViewController: AgentsList.make(flow: flow))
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
}
