import UIKit
import CometChatUIKit
import AppSupport
import CometChatSDK

/// The account menu's "Create conversation": v5's `CreateConversationVC`
/// (`master-app/…/CometChat Components/CreateConversations.swift`) — "New Chat", Users | Groups
/// segments over a page view of the two lists, the shown list's search in the bar — with
/// Android master's behaviour (`NewChatScreen.kt`): only the groups the user has joined, and the
/// chat takes this screen's place.
///
/// **The chrome is the navigation bar's, as on the Chats and Users tabs** (`CometChatListBase`'s
/// `underlapNavigationBar()`). The title and the shown list's search field are the bar's, and the
/// segments are that field's scope bar, under it in the same bar. The page view spans the screen,
/// so the shown list's rows scroll beneath all three into the bar's soft edge. The segments used
/// to be a control of this screen's above the page view, which started below it: a solid strip
/// between the glass bar and the rows, which never scrolled under it. The twin of the
/// SwiftUI screen's `cometChatSearchScopes`.
final class CreateConversationViewController: UIViewController {

    private static var segments: [String] { [AppStrings.users, AppStrings.groups] }
    /// The selected segment: an index into ``pages``.
    private var selectedIndex = 0

    private lazy var pageViewController: UIPageViewController = {
        let controller = UIPageViewController(transitionStyle: .scroll, navigationOrientation: .horizontal)
        controller.dataSource = self
        controller.delegate = self
        return controller
    }()

    private lazy var usersViewController: CometChatUsers = {
        let users = CometChatUsers()
        users.set(onItemClick: { [weak self] user, _ in self?.open(UIKitChatViewController(user: user, group: nil)) })
        users.set(onError: { print("uikit new chat users error:", $0.errorDescription) })
        users.searchController.hidesNavigationBarDuringPresentation = false
        return users
    }()

    private lazy var groupsViewController: CometChatGroups = {
        let groups = CometChatGroups()
        // Android's `GroupsRequestBuilder().setLimit(30).joinedOnly(true)`.
        groups.set(groupsRequestBuilder: GroupsRequest.GroupsRequestBuilder(limit: 30).set(joinedOnly: true))
        groups.set(onItemClick: { [weak self] group, _ in self?.open(UIKitChatViewController(user: nil, group: group)) })
        groups.set(onError: { print("uikit new chat groups error:", $0.errorCode) })
        groups.searchController.hidesNavigationBarDuringPresentation = false
        return groups
    }()

    private lazy var pages: [CometChatListBase] = [usersViewController, groupsViewController]

    override func viewDidLoad() {
        super.viewDidLoad()
        title = AppStrings.newChat
        navigationItem.largeTitleDisplayMode = .never
        // The shown list's search moves to this item (`showPage`); how the Kit's list shows it on
        // its own item does not come with it. The field stacked under the title and kept on screen
        // while the list scrolls, as on the Chats and Users tabs (`CometChatListBase`).
        navigationItem.preferredSearchBarPlacement = .stacked
        navigationItem.hidesSearchBarWhenScrolling = false
        view.backgroundColor = CometChatUIKitTheme.shared.background1

        // The lists full-bleed, under the bar.
        addChild(pageViewController)
        view.addSubview(pageViewController.view)
        pageViewController.didMove(toParent: self)
        pageViewController.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            pageViewController.view.topAnchor.constraint(equalTo: view.topAnchor),
            pageViewController.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pageViewController.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            pageViewController.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        showPage(animated: false)
    }

    /// The selected segment's list, and its search in this screen's bar, as v5 hands it over —
    /// with the segments as its scope bar, the selected one highlighted. Each list has a search
    /// controller of its own, so the scope bar is set again on the one coming in. `.manual`: the
    /// segments are the screen's, shown always, not only while the field is searched. The bar
    /// tracks that list's table for its title and its edge effect.
    private func showPage(animated: Bool) {
        let page = pages[selectedIndex]
        let search = page.searchController
        // The list is its search bar's delegate, for the text. A scope tap reaches this screen
        // through the controller's updater (`updateSearchResults(for:)`).
        search.searchResultsUpdater = self
        search.scopeBarActivation = .manual
        search.searchBar.scopeButtonTitles = Self.segments
        search.searchBar.selectedScopeButtonIndex = selectedIndex
        search.searchBar.showsScopeBar = true
        navigationItem.searchController = search
        setContentScrollView(page.tableView, for: .top)
        guard pageViewController.viewControllers?.first !== page else { return }
        pageViewController.setViewControllers([page], direction: selectedIndex == 0 ? .reverse : .forward,
                                              animated: animated)
    }

    /// Android's NewChat route: the chat replaces this screen, so back returns to Chats.
    private func open(_ chat: UIViewController) {
        guard let navigation = navigationController else { return }
        // iPad: the chat goes beside the home and this screen leaves the sidebar (AppSupport `showDetail`).
        if navigation.splitViewController is AppSplitViewController {
            navigation.popViewController(animated: false)
            navigation.showDetail(chat)
            return
        }
        navigation.setViewControllers(navigation.viewControllers.dropLast() + [chat], animated: true)
    }
}

extension CreateConversationViewController: UISearchResultsUpdating {
    /// Called for a scope tap, and for every edit of the text: only a new scope changes the page.
    func updateSearchResults(for searchController: UISearchController) {
        let index = searchController.searchBar.selectedScopeButtonIndex
        guard searchController === pages[selectedIndex].searchController, index != selectedIndex,
              pages.indices.contains(index) else { return }
        selectedIndex = index
        showPage(animated: true)
    }
}

extension CreateConversationViewController: UIPageViewControllerDataSource, UIPageViewControllerDelegate {
    func pageViewController(_ pageViewController: UIPageViewController,
                            viewControllerBefore viewController: UIViewController) -> UIViewController? {
        guard let index = pages.firstIndex(where: { $0 === viewController }), index > 0 else { return nil }
        return pages[index - 1]
    }

    func pageViewController(_ pageViewController: UIPageViewController,
                            viewControllerAfter viewController: UIViewController) -> UIViewController? {
        guard let index = pages.firstIndex(where: { $0 === viewController }), index < pages.count - 1 else { return nil }
        return pages[index + 1]
    }

    func pageViewController(_ pageViewController: UIPageViewController, didFinishAnimating finished: Bool,
                            previousViewControllers: [UIViewController], transitionCompleted completed: Bool) {
        guard completed, let shown = pageViewController.viewControllers?.first,
              let index = pages.firstIndex(where: { $0 === shown }) else { return }
        selectedIndex = index
        showPage(animated: false)
    }
}

extension UIKitHomeScreens {
    static func pushCreateConversation(on navigation: UINavigationController) {
        let create = CreateConversationViewController()
        create.hidesBottomBarWhenPushed = true
        navigation.pushViewController(create, animated: true)
    }
}
