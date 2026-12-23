import UIKit
import AppSupport
import AppSupportPush
import CometChatUIKit
import CometChatSDK

/// The UIKit push sample app's home, straight after sign-in: Android's push sample
/// (`sample-app-kotlin-push/appflow/DefaultComponentAppFlowActivity.kt`) as v5's
/// `HomeScreenViewController` is built — a real `UITabBarController` with a navigation controller
/// per tab: Chats, Calls, Users, Groups and Notifications. A tapped notification lands here (`PushRouter`): the
/// chat, or the thread, opens on the Chats tab. Every tab is a `UIViewController` from the UIKit toolkit. The bar is
/// the system's, so on iOS 26 it is Liquid Glass with the lists travelling beneath it.
final class UIKitHomeController: UITabBarController {
    private let flow: AppFlow

    init(flow: AppFlow) {
        self.flow = flow
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        let chats = UIKitHomeScreens.conversations(flow: flow)
        chats.tabBarItem = UITabBarItem(title: AppStrings.chats, image: UIImage(systemName: "bubble.left.and.bubble.right"),
                                        selectedImage: UIImage(systemName: "bubble.left.and.bubble.right.fill"))
        let calls = UIKitHomeScreens.callLogs()
        calls.tabBarItem = UITabBarItem(title: AppStrings.calls, image: UIImage(systemName: "phone"),
                                        selectedImage: UIImage(systemName: "phone.fill"))
        let users = UIKitHomeScreens.users()
        users.tabBarItem = UITabBarItem(title: AppStrings.users, image: UIImage(systemName: "person"),
                                        selectedImage: UIImage(systemName: "person.fill"))
        let groups = UIKitHomeScreens.groups()
        groups.tabBarItem = UITabBarItem(title: AppStrings.groups, image: UIImage(systemName: "person.2"),
                                         selectedImage: UIImage(systemName: "person.2.fill"))
        let notifications = UIKitHomeScreens.notifications()
        notifications.tabBarItem = UITabBarItem(title: AppStrings.notifications, image: UIImage(systemName: "bell"),
                                                selectedImage: UIImage(systemName: "bell.fill"))
        viewControllers = [chats, calls, users, groups, notifications].map { root in
            let navigation = EdgeSwipeNavigationController(rootViewController: root)
            navigation.delegate = self
            return navigation
        }
        tabBar.tintColor = CometChatUIKitTheme.shared.primary
        // The Kit's `openChat` UI event — a mention tapped in a message, as the React UI Kit
        // opens that user's chat (v5's listener, `CometChatUIEvents`).
        CometChatUIEvents.addListener(Self.listenerID, self)
        // A tapped notification. One that launched the app waits in the router until this home is
        // on screen, and arrives the moment it attaches.
        PushRouter.shared.attach { [weak self] route in self?.open(route) }
    }

    override func didMove(toParent parent: UIViewController?) {
        super.didMove(toParent: parent)
        // The home was swapped out (a sign-out): taps wait for the next one.
        if parent == nil { PushRouter.shared.detach() }
    }

    /// Opens what a notification is about. A chat opens on the Chats tab, over whatever that tab
    /// showed; a reply in a thread opens its thread at the reply.
    private func open(_ route: PushRoute) {
        switch route {
        case .chat(let chat):
            Task { @MainActor [weak self] in
                guard let target = await ChatTarget.resolve(push: chat),
                      let chats = self?.viewControllers?.first as? UINavigationController else { return }
                self?.selectedIndex = 0
                chats.popToRootViewController(animated: false)
                // iPad: beside the tabs, in the split's detail column (`showDetail`).
                if let parent = target.threadParent {
                    let thread = ChatTarget.thread(parent, in: target)
                    chats.showDetail(
                        ThreadViewController(parentMessage: parent, user: thread.user, group: thread.group,
                                             goToMessageID: target.messageID))
                } else {
                    chats.showDetail(
                        UIKitChatViewController(user: target.user, group: target.group,
                                                goToMessageID: target.messageID))
                }
            }
        case .notificationsFeed:
            // A campaign notification: the feed it is part of (the fifth tab).
            selectedIndex = 4
        }
    }

    /// The Kit holds the listener weakly, so the home of a signed-out session drops out by
    /// itself, and the next one replaces it under the same id.
    private static let listenerID = "sample-home"
}

extension UIKitHomeController: CometChatUIEventListener {
    /// The chat opens on the Chats tab, over whatever that tab showed.
    func openChat(user: User?, group: Group?) {
        guard user != nil || group != nil,
              let chats = viewControllers?.first as? UINavigationController else { return }
        selectedIndex = 0
        chats.popToRootViewController(animated: false)
        chats.showDetail(UIKitChatViewController(user: user, group: group))
    }
}

/// The chat, thread, search and details screens hide the tabs with `hidesBottomBarWhenPushed`, as
/// v5's do. On iPad (iPadOS 18 and later) the tabs are a floating bar at the **top**, which that flag
/// does not reach — the chat opened under the Chats / Calls / Users tabs. Each tab's navigation
/// controller reports its pushes here, and the bar is hidden for exactly the screens that ask for
/// it. On iPhone the flag does this, with the push's own animation — but on iOS 26 and later only
/// on the way in (``holdTabBarUntilBack(showing:in:animated:)``).
extension UIKitHomeController: UINavigationControllerDelegate {
    func navigationController(_ navigationController: UINavigationController,
                              willShow viewController: UIViewController, animated: Bool) {
        guard traitCollection.userInterfaceIdiom == .pad else {
            holdTabBarUntilBack(showing: viewController, in: navigationController, animated: animated)
            return
        }
        let wasHidden = isTabBarHidden
        setTabBarHidden(Self.hidesTabBar(showing: viewController, in: navigationController), animated: animated)
        // A back swipe the user abandons leaves the pushed screen on top: put the bar back as it was.
        navigationController.transitionCoordinator?.notifyWhenInteractionChanges { [weak self] context in
            if context.isCancelled { self?.setTabBarHidden(wasHidden, animated: true) }
        }
    }

    /// iPhone, iOS 26 and later: a screen that asked for the flag has come to rest, the bar already
    /// gone with its push. The bar is now hidden by the tab bar controller as well, so that it is
    /// this controller, not the flag, that brings it back (below).
    func navigationController(_ navigationController: UINavigationController,
                              didShow viewController: UIViewController, animated: Bool) {
        guard traitCollection.userInterfaceIdiom != .pad, #available(iOS 26, *), !isTabBarHidden,
              Self.hidesTabBar(showing: viewController, in: navigationController) else { return }
        setTabBarHidden(true, animated: false)
    }

    /// iPhone, iOS 26 and later: going back to a screen that shows the tabs. Left to the flag, the
    /// floating bar does not travel with the screens: UIKit puts the whole bar at its final place the
    /// moment the edge swipe starts, over the chat being swiped away. Hidden by the tab bar
    /// controller (above), it stays hidden until the screen below has settled and then comes in on
    /// it; a swipe let go early leaves the chat, and its hidden bar, as they were. Without a
    /// transition it shows at once: a pop without an animation, and a tab chosen while a chat shows
    /// (a tapped notification's route, `open(_:)`) — UIKit reports the chosen tab's top screen here,
    /// with no transition, each time a tab is selected. iOS 18's bar slides in with the screen
    /// below, so it is left to the flag there.
    private func holdTabBarUntilBack(showing viewController: UIViewController,
                                     in navigationController: UINavigationController, animated: Bool) {
        guard #available(iOS 26, *), isTabBarHidden,
              !Self.hidesTabBar(showing: viewController, in: navigationController) else { return }
        guard let coordinator = navigationController.transitionCoordinator else {
            setTabBarHidden(false, animated: animated)
            return
        }
        coordinator.animate(alongsideTransition: nil) { [weak self] context in
            if !context.isCancelled { self?.setTabBarHidden(false, animated: true) }
        }
    }

    /// UIKit's rule for the flag: the bar stays hidden while any screen from the one that asked
    /// to the top of the stack is showing.
    static func hidesTabBar(showing viewController: UIViewController,
                            in navigationController: UINavigationController) -> Bool {
        let stack = navigationController.viewControllers
        let shown = stack.firstIndex(of: viewController).map { stack[...$0] } ?? stack[...]
        return shown.contains { $0.hidesBottomBarWhenPushed }
    }
}

/// The screens of the UIKit home, each wired as v5's sample wires it — one extension per feature
/// (UIKit/Chats, Search, SavedMessages, Users, Groups), so there is one copy of each wiring.
@MainActor
enum UIKitHomeScreens {

    // MARK: Account

    /// v5's avatar menu (`master-app/View Controllers/HomeScreenViewController.swift:318-339`)
    /// without AI Assistants, as Android's sample app has it: titled with the app's version —
    /// Create conversation, Saved Messages, the signed-in user's name (no action), Logout. The
    /// button is the signed-in user's avatar, as v5's is. Each entry pushes onto `navigation()`.
    static func accountButton(flow: AppFlow,
                              navigation: @escaping @MainActor () -> UINavigationController?) -> UIBarButtonItem {
        func action(_ title: String, _ symbol: String,
                    attributes: UIMenuElement.Attributes = [], _ handler: @escaping () -> Void) -> UIAction {
            UIAction(title: title, image: UIImage(systemName: symbol), attributes: attributes) { _ in handler() }
        }
        let menu = UIMenu(title: AppFlow.appVersion, children: [
            action(AppStrings.createConversation, "plus.bubble") {
                guard let navigation = navigation() else { return }
                pushCreateConversation(on: navigation)
            },
            action(AppStrings.savedMessages, "bookmark") {
                guard let navigation = navigation() else { return }
                pushSavedMessages(on: navigation)
            },
            // The app language and the Kit direction, after sign-in too.
            AppPreferencesScreen.menuAction(preferences: flow.preferences) { navigation()?.present($0, animated: true) },
            // v5's entry has an empty handler: the name is shown, not acted on.
            action(flow.signedInName, "person.circle") {},
            action(AppStrings.logout, "rectangle.portrait.and.arrow.right",
                   attributes: .destructive) { Task { await flow.signOut() } },
        ])

        // v5: the avatar at 30 pt, initials in Caption1 medium on the primary colour until the
        // image loads, and the menu as the button's primary action.
        let avatar = CometChatAvatar()
        avatar.style.size = 30
        avatar.style.backgroundColor = CometChatUIKitTheme.shared.primary
        avatar.style.textColor = .white
        avatar.style.textFont = CometChatUIKitTheme.shared.caption1Medium
        avatar.setAvatar(avatarUrl: flow.signedInAvatar?.absoluteString, with: flow.signedInName)
        avatar.isUserInteractionEnabled = false
        let button = UIButton(type: .custom)
        button.addSubview(avatar)
        avatar.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            avatar.widthAnchor.constraint(equalToConstant: 30),
            avatar.heightAnchor.constraint(equalToConstant: 30),
            avatar.centerXAnchor.constraint(equalTo: button.centerXAnchor),
            avatar.centerYAnchor.constraint(equalTo: button.centerYAnchor),
            button.widthAnchor.constraint(equalToConstant: 30),
            button.heightAnchor.constraint(equalToConstant: 30),
        ])
        button.menu = menu
        button.showsMenuAsPrimaryAction = true
        button.accessibilityLabel = flow.signedInName
        return UIBarButtonItem(customView: button)
    }

    // MARK: Calls

    /// The call log, as v5's sample wires it: a row looks its counterpart up, then
    /// `goToCallLogDetail` pushes the details. The call-back button rings by itself, and
    /// the home's `CometChatCallPresenter` shows the call.
    static func callLogs() -> CometChatCallLogs {
        let calls = CometChatCallLogs()
        calls.set(goToCallLogDetail: { [weak calls] log, _, _ in
            let details = CometChatCallLogDetails(callLog: log)
            details.set(onError: { print("uikit call log details error:", $0.localizedDescription) })
            details.hidesBottomBarWhenPushed = true
            calls?.navigationController?.showDetail(details)
        })
        calls.set(onError: { print("uikit call logs error:", $0.localizedDescription) })
        return calls
    }
}
