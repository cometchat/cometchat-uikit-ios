import SwiftUI
import UIKit

/// The list scaffold's field under `.navigationBar` chrome: a `UISearchController` on the screen's
/// own `navigationItem` — the UIKit toolkit's (`CometChatListBase.setupNavigationBarChrome`), so the
/// two toolkits' Chats, Users, Groups and Group Members fields are one field (ENG-57716).
///
/// The field is the navigation bar's, not a view under it, so the bar's glass and its soft scroll edge
/// effect are the field's background: rows scrolling under it are faded, never cut by a strip, and
/// the large title stays sharp — the system lays both out. Stacked under the title and never hidden
/// on scroll, as v5's.
///
/// Installed by a child view controller with no view of its own to show: SwiftUI adds a
/// representable's controller as a child of the hosting controller of the screen it is in, which is
/// the controller whose `navigationItem` the system bar draws.
///
/// - **Tap-through** (Conversations, plan D3): a tap on the bar calls `onSearchClick`, and the field
///   never edits — its text field takes no touches and `searchBarShouldBeginEditing` answers `false`.
///   Nothing begins editing and nothing is presented, so the Search push lands every time, once per
///   tap. The answer has **no side effect**: UIKit asks it from `canBecomeFirstResponder` too, which
///   is not a tap (swiftui-search-handoff.md, addendum 7).
/// - **Live** (Users, Groups, Group Members): typed into, with `onTextChange` per edit, and
///   `onSearchClick` when editing begins — Android's click, as the field's focus reported it.
///   `isFocused` going `false` (a row tap, `cometChatDismissSearchFocus`) resigns the keyboard. The
///   presentation keeps the navigation bar (`hidesNavigationBarDuringPresentation = false`), the UIKit
///   toolkit's setting: a row tapped while searching pushes a screen whose own bar choice applies, so
///   a chat that hides the bar opens under one back button (addendum 5, item 21).
/// - **Scope buttons** (`cometChatSearchScopes`, ENG-58010): read from the environment, shown as the
///   bar's own scope bar under the field — always, not only while searching — and a tap writes the
///   selection back.
struct ScaffoldSearchControllerHost: UIViewControllerRepresentable {
    let placeholder: String
    let text: String
    let tapThrough: Bool
    let hideEndIcon: Bool
    @Binding var isFocused: Bool
    let onTextChange: ((String) -> Void)?
    let onSearchClick: (() -> Void)?

    func makeUIViewController(context: Context) -> ScaffoldSearchController {
        ScaffoldSearchController()
    }

    func updateUIViewController(_ controller: ScaffoldSearchController, context: Context) {
        controller.apply(self, scopes: context.environment.cometChatSearchScopes)
    }

    static func dismantleUIViewController(_ controller: ScaffoldSearchController, coordinator: ()) {
        controller.uninstall()
    }
}

/// The host's controller: owns the `UISearchController`, installs it on its parent's navigation item,
/// and is the bar's delegate.
@MainActor
final class ScaffoldSearchController: UIViewController, UISearchBarDelegate {

    let searchController = UISearchController(searchResultsController: nil)
    private(set) var field: ScaffoldSearchControllerHost?
    /// The scope buttons the field shows, from `cometChatSearchScopes`; `nil` shows none.
    private(set) var scopes: CometChatSearchScopes?
    /// The navigation item the search controller is on, so it is taken off that one and no other.
    private(set) weak var hostItem: UINavigationItem?
    private let tap = UITapGestureRecognizer()

    init() {
        super.init(nibName: nil, bundle: nil)
        // The UIKit toolkit's settings (`CometChatListBase.searchController`): no dimming, the bar
        // stays during the presentation, and no system Cancel button.
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.hidesNavigationBarDuringPresentation = false
        searchController.automaticallyShowsCancelButton = false
        let bar = searchController.searchBar
        // No background of its own: the field alone, on the bar's.
        bar.searchBarStyle = .minimal
        bar.autocorrectionType = .no
        bar.autocapitalizationType = .none
        bar.delegate = self
        bar.searchTextField.accessibilityIdentifier = "cometchat.search.field"
        tap.addTarget(self, action: #selector(tapped))
        bar.addGestureRecognizer(tap)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// Nothing to draw: the field is the navigation bar's.
    override func loadView() {
        let view = UIView(frame: .zero)
        view.isUserInteractionEnabled = false
        view.isHidden = true
        self.view = view
    }

    override func didMove(toParent parent: UIViewController?) {
        super.didMove(toParent: parent)
        guard let parent, install(on: parent.navigationItem) else { return }
        // SwiftUI adds this controller once the screen's view is in the window, after the navigation
        // bar has laid out for the title alone. Left to the next pass, the list lays out first against
        // that shorter bar; the bar then grows by the field, reads the list as scrolled and collapses
        // the large title (106.5 → 114 pt on an iPhone SE, an inline "Chats"). Laid out now, the bar
        // takes the field — and the list its final inset — before the list's first layout, as when
        // the UIKit toolkit sets its search controller in `viewDidLoad`.
        if let navigation = parent.navigationController, navigation.viewIfLoaded?.window != nil {
            navigation.view.setNeedsLayout()
            navigation.view.layoutIfNeeded()
        }
    }

    override func willMove(toParent parent: UIViewController?) {
        if parent == nil { uninstall() }
        super.willMove(toParent: parent)
    }

    /// Puts the field in `item`, stacked under the title and never hidden on scroll. `false` when it
    /// was there already.
    @discardableResult
    func install(on item: UINavigationItem) -> Bool {
        if hostItem === item, item.searchController === searchController { return false }
        if let hostItem, hostItem !== item { uninstall() }
        item.preferredSearchBarPlacement = .stacked
        item.hidesSearchBarWhenScrolling = false
        item.searchController = searchController
        hostItem = item
        return true
    }

    /// Takes the field off the item it was put on, unless something else has replaced it there.
    func uninstall() {
        if let hostItem, hostItem.searchController === searchController { hostItem.searchController = nil }
        hostItem = nil
    }

    /// The scaffold's current values, and the subtree's scope buttons, applied to the bar.
    func apply(_ field: ScaffoldSearchControllerHost, scopes: CometChatSearchScopes? = nil) {
        self.field = field
        applyScopes(scopes)
        let bar = searchController.searchBar
        bar.placeholder = field.placeholder
        if bar.text != field.text { bar.text = field.text }
        bar.searchTextField.clearButtonMode = field.hideEndIcon ? .never : .whileEditing
        // The tap-through's touches go to the bar's tap, not the text field.
        bar.searchTextField.isUserInteractionEnabled = !field.tapThrough
        tap.isEnabled = field.tapThrough
        if !field.isFocused, bar.searchTextField.isFirstResponder { bar.resignFirstResponder() }
    }

    /// The scope bar: shown always (`.manual`, never tied to the search's activation), its titles and
    /// selection written only when they differ, so a re-render does not rebuild the buttons.
    private func applyScopes(_ scopes: CometChatSearchScopes?) {
        self.scopes = scopes
        let bar = searchController.searchBar
        guard let scopes, let index = scopes.shownIndex else {
            if bar.showsScopeBar { bar.showsScopeBar = false }
            if bar.scopeButtonTitles != nil { bar.scopeButtonTitles = nil }
            return
        }
        searchController.scopeBarActivation = .manual
        if bar.scopeButtonTitles != scopes.titles { bar.scopeButtonTitles = scopes.titles }
        if bar.selectedScopeButtonIndex != index { bar.selectedScopeButtonIndex = index }
        if !bar.showsScopeBar { bar.showsScopeBar = true }
    }

    /// The tap-through's one entry to Search.
    @objc func tapped() {
        field?.onSearchClick?()
    }

    // MARK: UISearchBarDelegate

    /// A question, asked by more than a tap (`canBecomeFirstResponder`) — answered, never acted on.
    func searchBarShouldBeginEditing(_ searchBar: UISearchBar) -> Bool {
        !(field?.tapThrough ?? false)
    }

    func searchBarTextDidBeginEditing(_ searchBar: UISearchBar) {
        field?.isFocused = true
        field?.onSearchClick?()
    }

    func searchBarTextDidEndEditing(_ searchBar: UISearchBar) {
        field?.isFocused = false
    }

    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        field?.onTextChange?(searchText)
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }

    /// A scope button tapped: the selection is the integrator's.
    func searchBar(_ searchBar: UISearchBar, selectedScopeButtonIndexDidChange selectedScope: Int) {
        guard let scopes, scopes.selection.wrappedValue != selectedScope else { return }
        scopes.selection.wrappedValue = selectedScope
    }

    /// Cancel clears: the query goes, and the keyboard with it.
    func searchBarCancelButtonClicked(_ searchBar: UISearchBar) {
        searchBar.text = ""
        field?.onTextChange?("")
        searchBar.resignFirstResponder()
    }
}
