import UIKit

// The UIKit apps' iPad layout — v5's master app's `SplitViewController`
// (`master-app/View Controllers/SplitScreenViewController.swift`, 0ae93423b; picked on `.pad` by
// `SceneDelegate.swift:42-46`). A classic split, as v5's: the home in the primary column, a chat (or
// whatever the home opens) in the secondary beside it, the welcome screen there until then. On a
// compact width — Slide Over, a narrow Split View — the split collapses and what the home opens is
// pushed on the home's own stack, with its back button.

/// A screen the split shows as its detail: the apps' chat, thread and details screens. The split
/// says whether its header's back button shows — hidden beside the sidebar, shown once collapsed
/// (v5 sets `MessagesVC.headerView.hideBackButton`, `:24-36`, `:75-79`). AppSupport sees no toolkit,
/// so the screen applies it to its own header.
@MainActor
public protocol SplitDetail: AnyObject {
    var showsSplitBack: Bool { get set }
}

open class AppSplitViewController: UISplitViewController, UISplitViewControllerDelegate,
                                   UINavigationControllerDelegate {

    /// The home's stack: the primary column, and everything when collapsed.
    public let primaryNavigationController: UINavigationController
    /// The detail column's stack; the welcome screen at its root until something is shown.
    public let secondaryNavigationController = EdgeSwipeNavigationController(rootViewController: ConversationsWelcomeViewController())

    public init(primary: UIViewController) {
        primaryNavigationController = EdgeSwipeNavigationController(rootViewController: primary)
        // The classic split, as v5's (`:46-53`): beside the sidebar in portrait too.
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    open override func viewDidLoad() {
        super.viewDidLoad()
        viewControllers = [primaryNavigationController, secondaryNavigationController]
        delegate = self
        // The home brings its own bars (its tabs each have a stack, as v5's); the home's stack shows
        // none over it — a detail pushed there when collapsed decides its own.
        primaryNavigationController.delegate = self
        primaryNavigationController.setNavigationBarHidden(true, animated: false)
        preferredDisplayMode = .oneBesideSecondary
        presentsWithGesture = true
    }

    /// v5's `splitScreenCallBack` (`:19-37`): beside the sidebar, `detail` replaces what the detail
    /// column showed; collapsed, it is pushed on the home's stack.
    public func show(detail: UIViewController) {
        if isCollapsed || traitCollection.horizontalSizeClass == .compact {
            (detail as? SplitDetail)?.showsSplitBack = true
            primaryNavigationController.pushViewController(detail, animated: true)
        } else {
            (detail as? SplitDetail)?.showsSplitBack = false
            secondaryNavigationController.setViewControllers([detail], animated: false)
        }
    }

    // MARK: - UINavigationControllerDelegate

    open func navigationController(_ navigationController: UINavigationController,
                                   willShow viewController: UIViewController, animated: Bool) {
        if navigationController === primaryNavigationController,
           viewController === navigationController.viewControllers.first {
            navigationController.setNavigationBarHidden(true, animated: animated)
        }
    }

    // MARK: - UISplitViewControllerDelegate

    /// Collapsing: the welcome screen is dropped (v5 `:57-66`); a detail moves onto the home's stack
    /// with its back button, so it is still on screen and can be left. v5 left a detail in the
    /// nested secondary stack with its back button hidden.
    open func splitViewController(_ splitViewController: UISplitViewController,
                                  collapseSecondary secondaryViewController: UIViewController,
                                  onto primaryViewController: UIViewController) -> Bool {
        let shown = secondaryNavigationController.viewControllers
        guard let first = shown.first, !(first is ConversationsWelcomeViewController) else { return true }
        (first as? SplitDetail)?.showsSplitBack = true
        secondaryNavigationController.setViewControllers([ConversationsWelcomeViewController()], animated: false)
        primaryNavigationController.setViewControllers(primaryNavigationController.viewControllers + shown,
                                                       animated: false)
        return true
    }

    /// Expanding: what was pushed on the home's stack moves to the detail column, its back button
    /// hidden; with nothing pushed, a fresh welcome screen (v5 `:68-84`).
    open func splitViewController(_ splitViewController: UISplitViewController,
                                  separateSecondaryFrom primaryViewController: UIViewController) -> UIViewController? {
        let stack = primaryNavigationController.viewControllers
        let pushed = Array(stack.dropFirst())
        if let first = pushed.first {
            primaryNavigationController.setViewControllers(Array(stack.prefix(1)), animated: false)
            (first as? SplitDetail)?.showsSplitBack = false
            secondaryNavigationController.setViewControllers(pushed, animated: false)
        } else {
            secondaryNavigationController.setViewControllers([ConversationsWelcomeViewController()], animated: false)
        }
        return secondaryNavigationController
    }
}
