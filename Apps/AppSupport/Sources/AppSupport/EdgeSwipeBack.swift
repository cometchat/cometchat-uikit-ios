import UIKit
import SwiftUI

// The system's edge-swipe back, kept on for screens that hide the navigation bar or the back
// button. UIKit switches `interactivePopGestureRecognizer` off for both, and the master apps' chat
// screens do both: the Kit's message header is their bar. v5's apps put the gesture back with
// `interactivePopGestureRecognizer?.delegate = self` in `MessagesVC` and `AIAgentChatViewController`
// ("for swipe back gesture"); v6's apps lost that line. It is the app's to do, not the Kit's: the
// Kit never reaches into an integrator's navigation controller.

/// Decides when the system's edge-swipe may start: only with a screen to go back to, and never
/// while the stack is already moving. Without the first, a swipe at the root freezes the stack;
/// without the second, a swipe during a push does.
@MainActor
public final class EdgeSwipeBack: NSObject, UIGestureRecognizerDelegate {

    private weak var navigation: UINavigationController?

    public init(navigation: UINavigationController) {
        self.navigation = navigation
    }

    /// The rule, apart from any controller so it can be asserted on its own.
    nonisolated public static func allows(depth: Int, isTransitioning: Bool) -> Bool {
        depth > 1 && !isTransitioning
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let navigation else { return false }
        return Self.allows(depth: navigation.viewControllers.count,
                           isTransitioning: navigation.transitionCoordinator != nil)
    }
}

/// A navigation controller whose edge-swipe back stays on whatever its screens hide. The UIKit
/// apps' stacks are all this one.
open class EdgeSwipeNavigationController: UINavigationController {
    private var edgeSwipe: EdgeSwipeBack?

    open override func viewDidLoad() {
        super.viewDidLoad()
        let edgeSwipe = EdgeSwipeBack(navigation: self)
        self.edgeSwipe = edgeSwipe
        interactivePopGestureRecognizer?.delegate = edgeSwipe
    }
}

extension View {
    /// Keeps the edge-swipe back on for a pushed screen that hides the navigation bar. SwiftUI's
    /// `NavigationStack` is a `UINavigationController`: the gesture's delegate is put back to the
    /// rule above while the screen shows, and to whatever it was when the screen goes.
    public func edgeSwipeBack() -> some View {
        background(EdgeSwipeBackAnchor().frame(width: 0, height: 0).accessibilityHidden(true))
    }
}

private struct EdgeSwipeBackAnchor: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> EdgeSwipeBackAnchorController { EdgeSwipeBackAnchorController() }
    func updateUIViewController(_ controller: EdgeSwipeBackAnchorController, context: Context) {}
}

/// Zero-size; it only asks its own `navigationController`, which UIKit resolves through the
/// parent chain once the screen is on a stack.
final class EdgeSwipeBackAnchorController: UIViewController {
    private var edgeSwipe: EdgeSwipeBack?
    private weak var gesture: UIGestureRecognizer?
    private weak var previous: UIGestureRecognizerDelegate?

    // Once the push has settled: UIKit gives the gesture its own delegate again while it is
    // pushing, so anything set in `viewWillAppear` is overwritten.
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard let navigation = navigationController,
              let gesture = navigation.interactivePopGestureRecognizer else { return }
        // A swipe that was cancelled brings the screen back without a `viewDidDisappear` first:
        // already ours, nothing to take — taking again would keep our own delegate as the one to
        // give back.
        if let edgeSwipe, gesture.delegate === edgeSwipe { return }
        let edgeSwipe = EdgeSwipeBack(navigation: navigation)
        self.edgeSwipe = edgeSwipe
        self.gesture = gesture
        previous = gesture.delegate
        gesture.delegate = edgeSwipe
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        // Only if it is still ours: a screen pushed over this one has already taken it over, and
        // handed it back when it left.
        if let gesture, gesture.delegate === edgeSwipe { gesture.delegate = previous }
        edgeSwipe = nil
    }
}
