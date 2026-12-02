import SwiftUI
import AppSupport
import CometChatSwiftUI
import CometChatSDK

// The SwiftUI AI sample app: splash → app credentials → sign in (AppSupport) → the AI agents
// list → an agent's chat. Android v6's `ai-sample-app-compose`: no calls UI, no push, the Kit's
// default theme.
//
// Consumes the Kit as a PACKAGE, so it can only touch the public API.
@main
struct AISampleApp: App {
    /// The Kit's log is switched on in `didFinishLaunching`, which a SwiftUI app reaches only
    /// through a delegate.
    @UIApplicationDelegateAdaptor(AISampleAppDelegate.self) private var appDelegate
    @State private var flow = AppFlow()

    var body: some Scene {
        WindowGroup {
            AppFlowRoot(flow: flow) { AgentsScreen(flow: flow) }
        }
    }
}

final class AISampleAppDelegate: NSObject, UIApplicationDelegate {

    /// CometChat SDK code reads `UIApplication.shared.delegate.window` directly. Without this
    /// property that is an unrecognized selector and the app crashes. A SwiftUI app's windows
    /// belong to its scenes, so it stays nil.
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
