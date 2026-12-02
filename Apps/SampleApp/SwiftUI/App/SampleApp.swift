import SwiftUI
import AppSupport
import CometChatSwiftUI
import CometChatSDK

// The SwiftUI sample app: splash → app credentials → sign in (AppSupport) → four tabs. Android v6's
// `sample-app-compose`: in-app calls, no push, and a brand theme (SampleTheme.swift).
//
// Consumes the Kit as a PACKAGE, so it can only touch the public API — the same constraint the
// Storybook has, applied to L2.
@main
struct SampleApp: App {
    /// The Kit's log is switched on in `didFinishLaunching`, which a SwiftUI app reaches only
    /// through a delegate.
    @UIApplicationDelegateAdaptor(SampleAppDelegate.self) private var appDelegate
    @State private var flow = AppFlow()

    var body: some Scene {
        WindowGroup {
            // One presenter for the calls the Kit places or answers, over every phase.
            AppFlowRoot(flow: flow) { SwiftUIHome(flow: flow) }
                .cometChatCallPresenter()
                .cometChatTheme(SampleTheme.theme)
        }
    }
}

final class SampleAppDelegate: NSObject, UIApplicationDelegate {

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
        #endif
        return true
    }
}
