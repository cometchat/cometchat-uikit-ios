import UIKit
import CometChatCore

/// Shared chrome for every list screen — title, search, table, and the
/// loading/empty/error states.
///
/// **Named and shaped after v5's `CometChatListBase`** because that is what
/// migrating apps subclass. The v5 master app's `BannedMembersVC` subclasses this
/// directly to build a variant screen, so the override points below are not
/// speculative — they are the ones already in use (master §5.6).
@objc(CometChatListBase)
open class CometChatListBase: UIViewController {

    // MARK: - Views

    @objc public let tableView = UITableView(frame: .zero, style: .plain)
    @objc public let searchBar = UISearchBar()

    /// Which chrome this screen wears, matching the SwiftUI scaffold's choice.
    ///
    /// `.inList` is the bare `UISearchBar` pinned above the table that every screen shipped
    /// with, and stays the **default**; each screen that wears v5's bar opts in. `.navigationBar` is
    /// v5's: large titles on the host's navigation controller with the field in
    /// `navigationItem.searchController` (conversations plan D1,
    /// `plans/ios-uikit-v6-conversations/chrome.md` §1).
    @objc public enum ListChrome: Int { case inList, navigationBar }
    @objc open var chrome: ListChrome = .inList

    /// v5's `prefersLargeTitles` (`CometChatListBase.swift:125`). Only read with
    /// `.navigationBar` chrome.
    @objc open var prefersLargeTitles = true

    /// The field v5 puts in the navigation item. Built lazily so `.inList` screens never make
    /// one.
    ///
    /// **The bar stays the screen's while the field is active**, with no system close button —
    /// the SwiftUI toolkit's field, and `CometChatSearch`'s (ENG-40705). UIKit's default,
    /// `hidesNavigationBarDuringPresentation = true`, hands the bar's visibility to the search
    /// presentation: a chat pushed from a row while the field was active hid the bar in its
    /// `viewWillAppear`, the presentation put it back, and the chat opened under a second back
    /// button (plans/ios-uikit-v6-search/swiftui-search-handoff.md, addendum 5). v5's master app
    /// sets the same `false` where it pushes a chat from a list's search. Set here, once, so every
    /// list gets it and an integrator can still change it.
    @objc public private(set) lazy var searchController: UISearchController = {
        let controller = UISearchController(searchResultsController: nil)
        controller.obscuresBackgroundDuringPresentation = false
        controller.hidesNavigationBarDuringPresentation = false
        controller.automaticallyShowsCancelButton = false
        return controller
    }()
    @objc public let emptyLabel = UILabel()
    @objc public let errorLabel = UILabel()
    @objc public let activityIndicator = UIActivityIndicatorView(style: .large)
    /// v5's `StateView`s, the base's default empty and error states (WS-07 CNV-1/2).
    let listEmptyStateView = ListStateUIView(showsRetry: false)
    let listErrorStateView = ListStateUIView(showsRetry: true)
    /// v5's row shimmer, for a list that sets `loadingShimmerAvatarSize` (WS-07 CNV-3).
    private(set) var listShimmerView: ListShimmerUIView?

    @objc public var theme = CometChatUIKitTheme.shared

    /// v5's `set(loadingView:)` / `errorView` / `emptyView` — a whole custom view
    /// rather than a builder, matching v5's `UIView` signature. Shown in place of
    /// the built-in label for that state.
    @objc public private(set) var customLoadingView: UIView?
    @objc public private(set) var customErrorView: UIView?
    @objc public private(set) var customEmptyView: UIView?

    // MARK: - Visibility (v5 names — master §5.6)

    @objc open var hideSearch = false { didSet { searchBar.isHidden = hideSearch } }
    @objc open var hideNavigationBar = false
    @objc open var hideBackButton = true
    @objc open var hideErrorView = false
    @objc open var hideLoadingState = false
    @objc open var disableEmptyState = false

    // MARK: - Lifecycle

    open override func viewDidLoad() {
        super.viewDidLoad()
        defaultSetup()
    }

    /// **Override point.** v5's `AddMembersVC` overrides exactly this to add its
    /// own chrome after the base has built the list.
    @objc open func defaultSetup() {
        view.backgroundColor = theme.background1
        setupSearchBar()
        setupTableView(style: .plain)
        setupStateViews()
        setupStyle()
    }

    /// **Override point.** v5's `AddMembersVC` calls this with `.grouped`.
    @objc open func setupTableView(style: UITableView.Style) {
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 76, bottom: 0, right: 0)
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 72
        tableView.keyboardDismissMode = .onDrag   // the UIKit answer to "tap outside"
        view.addSubview(tableView)

        // The rows end at the keyboard, as Android's lists resize above it (`adjustResize`); v5
        // embedded the table edge to edge (`CometChatListBase.swift:189` on master-v5), so on a
        // short screen the rows under the keyboard could neither scroll up nor drag it away
        // (ENG-40948). With no keyboard the guide's top is the view's bottom — not the safe
        // area's — so the rows still run under the tab bar and the home indicator (iOS 26 glass),
        // inset as before by `contentInsetAdjustmentBehavior`. The guide has no frame until the
        // view is in a window (it is zero, and the table with it), so the table ends at the view's
        // bottom until it appears — see `viewIsAppearing(_:)`.
        view.keyboardLayoutGuide.usesBottomSafeArea = false
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: tableTopAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableBottomAtView,
        ])
        if underlapsNavigationBar { underlapNavigationBar() }
    }

    /// The table's bottom before the list is in a window, and after it, at the keyboard.
    private lazy var tableBottomAtView = tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
    private lazy var tableBottomAtKeyboard = tableView.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor)

    open override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        // In a window the keyboard guide is live: from here the rows end at the keyboard.
        guard !tableBottomAtKeyboard.isActive, tableBottomAtView.isActive else { return }
        NSLayoutConstraint.deactivate([tableBottomAtView])
        NSLayoutConstraint.activate([tableBottomAtKeyboard])
    }

    /// v5's bar, and the SwiftUI toolkit's: the rows travel **beneath** the navigation bar and
    /// its search field, so iOS 26 has content to draw its glass and scroll edge effect over, and
    /// the large title collapses to the inline one as the list scrolls.
    ///
    /// The table starts at the view's top and takes the bar's height as its content inset, by the
    /// system's own adjustment — the first row rests where it did when the table started below the
    /// bar. Pinned to the safe area instead, nothing ever scrolled under the bar: it showed the
    /// screen's background as a solid band, with no fade and no inline title.
    private func underlapNavigationBar() {
        tableView.contentInsetAdjustmentBehavior = .always
        // The scroll view the bar tracks for its title collapse and its edge effect, named rather
        // than left to the system's guess at the first subview.
        setContentScrollView(tableView, for: .top)
        if #available(iOS 26.0, *) {
            // SOFT, as the SwiftUI toolkit's List gets by default. Under a bar with a stacked
            // field UIKit picks the hard style, a grey band with a hard bottom edge.
            tableView.topEdgeEffect.style = .soft
        }
    }

    /// **Override point.** Used by v5's `AddMembersVC`.
    @objc open func setupStyle() {
        tableView.separatorColor = theme.strokeLight
        emptyLabel.textColor = theme.textSecondary
        errorLabel.textColor = theme.textSecondary
        applyStateViews()
    }

    @discardableResult
    @objc public func set(loadingView: UIView) -> Self {
        customLoadingView = install(loadingView)
        renderCurrentState()
        return self
    }

    @discardableResult
    @objc public func set(errorView: UIView) -> Self {
        customErrorView = install(errorView)
        renderCurrentState()
        return self
    }

    @discardableResult
    @objc public func set(emptyView: UIView) -> Self {
        customEmptyView = install(emptyView)
        renderCurrentState()
        return self
    }

    /// Re-applies the current data state to the views.
    ///
    /// Load-bearing: `install(_:)` touches `self.view`, which forces `viewDidLoad`
    /// — so the state has ALREADY been rendered by the time the custom view is
    /// assigned, and it would sit there hidden forever. Subclasses that own a
    /// state machine override this to re-run it.
    @objc open func renderCurrentState() {}

    /// Centres a custom state view and starts it hidden — the state methods below
    /// decide when it shows.
    private func install(_ view: UIView) -> UIView {
        view.translatesAutoresizingMaskIntoConstraints = false
        view.isHidden = true
        self.view.addSubview(view)
        NSLayoutConstraint.activate([
            view.centerXAnchor.constraint(equalTo: self.view.centerXAnchor),
            view.centerYAnchor.constraint(equalTo: self.view.centerYAnchor),
        ])
        return view
    }

    /// **Override point.** Used by v5's `AddMembersVC`. v5's `StateView` — the image, the title and
    /// the subtitle — as v5's list base drew it for every list (`CometChatListBase.swift`:62-68;
    /// WS-07 CNV-1); a view given to `set(emptyView:)` wins.
    @objc open func showEmptyView() {
        hideStateViews()
        guard !disableEmptyState else { return }
        if let customEmptyView {
            customEmptyView.isHidden = false
        } else {
            installListStateViewsIfNeeded()
            listEmptyStateView.isHidden = false
        }
    }

    /// **Override point.** Used by v5's `AddMembersVC`. v5's `StateView` with its Retry
    /// (`CometChatListBase.swift`:85-94; WS-07 CNV-2); a view given to `set(errorView:)` wins.
    @objc open func showErrorView() {
        hideStateViews()
        guard !hideErrorView else { return }
        if let customErrorView {
            customErrorView.isHidden = false
        } else {
            installListStateViewsIfNeeded()
            listErrorStateView.isHidden = false
        }
    }

    /// **Override point.** A list with a shimmer (`loadingShimmerAvatarSize`) shows it, as v5's
    /// lists do; otherwise the spinner.
    @objc open func showLoadingView() {
        hideStateViews()
        guard !hideLoadingState else { return }
        if let customLoadingView {
            customLoadingView.isHidden = false
        } else if let listShimmerView {
            listShimmerView.isHidden = false
        } else {
            activityIndicator.startAnimating()
        }
    }

    @objc open func hideStateViews() {
        emptyLabel.isHidden = true
        errorLabel.isHidden = true
        listEmptyStateView.isHidden = true
        listErrorStateView.isHidden = true
        listShimmerView?.isHidden = true
        customEmptyView?.isHidden = true
        customErrorView?.isHidden = true
        customLoadingView?.isHidden = true
        activityIndicator.stopAnimating()
    }

    // MARK: - The state views' content (WS-07 CNV-1/2/3)

    /// The empty state's art and copy. A list overrides it with its own; this generic one is what a
    /// list with none — such as a host's subclass — draws.
    var emptyStateContent: ListStateContent {
        ListStateContent(image: CometChatAsset.emptyState.uiImage, tint: nil,
                         title: CometChatStrings.noResultsTitle, subtitle: "")
    }

    /// The error state's art and copy (v5's error art, generic copy).
    var errorStateContent: ListStateContent {
        ListStateContent(image: CometChatAsset.errorState.uiImage, tint: nil,
                         title: CometChatStrings.somethingWentWrong, subtitle: "")
    }

    /// A state view's fonts and colours: the list's own style properties, when it has them.
    func stateViewStyle(error: Bool) -> ListStateStyle { ListStateStyle() }

    /// What Retry does. A list with a store overrides it to reload; the base re-renders.
    func retryFromErrorState() { renderCurrentState() }

    /// The loading shimmer's disc, when the list shows one instead of the spinner (v5's lists).
    var loadingShimmerAvatarSize: CGFloat? { nil }
    /// The shimmer draws v5's conversations row, not the groups row.
    var loadingShimmerIsConversationRow: Bool { false }

    /// The loading shimmer's colour.
    var loadingShimmerColor: UIColor { theme.background3 }

    /// Draws the content and style into the state views. Called from `setupStyle()`, so a theme
    /// change restyles them.
    func applyStateViews() {
        for (view, content, error) in [(listEmptyStateView, emptyStateContent, false),
                                       (listErrorStateView, errorStateContent, true)] {
            let style = stateViewStyle(error: error)
            view.imageView.image = content.image
            if let tint = content.tint { view.imageView.tintColor = tint }
            view.titleLabel.text = content.title
            view.titleLabel.font = style.titleFont ?? theme.heading3Bold
            view.titleLabel.textColor = style.titleColor ?? theme.textPrimary
            view.subtitleLabel.text = content.subtitle
            view.subtitleLabel.isHidden = content.subtitle.isEmpty
            view.subtitleLabel.font = style.subtitleFont ?? theme.bodyRegular
            view.subtitleLabel.textColor = style.subtitleColor ?? theme.textSecondary
        }
        let style = stateViewStyle(error: true)
        let retry = listErrorStateView.retryButton
        retry.setTitleColor(style.retryTextColor ?? theme.primaryButtonText, for: .normal)
        retry.titleLabel?.font = style.retryFont ?? theme.buttonMedium
        retry.backgroundColor = style.retryBackground ?? theme.primaryButtonBackground
        retry.layer.borderColor = (style.retryBorderColor ?? .clear).cgColor
        retry.layer.borderWidth = style.retryBorderWidth
        retry.layer.cornerRadius = style.retryCornerRadius >= 0 ? style.retryCornerRadius : 8
        listShimmerView?.surface = loadingShimmerColor
    }

    /// **Override point.** v5's `AddMembersVC` overrides this to title a picker.
    ///
    /// - Parameter count: the number of **selected** rows, not the number of rows
    ///   loaded. Ambiguity here is not academic: the base first called it from
    ///   `reloadData` with the row count, so a subclass rendering "N selected"
    ///   showed "30 selected" before the user had touched anything. Called on
    ///   selection change and once on setup.
    @objc open func updateNavigationBarTitleWithCount(_ count: Int) {}

    /// The selection bar's leading item, v5's (`CometChatUsers.updateNavigationBarTitleWithCount`,
    /// V5:121–143) and Android's (`CometChatToolbar`: the count right after the discard icon):
    /// **one** button, the discard icon with the number selected beside it, so the count is part of
    /// what discards. The title is left alone — the count is never the title.
    ///
    /// Defaults are v5's and Android's: `xmark` in `iconTintPrimary`, the count in `heading4Bold` /
    /// `textPrimary`.
    func selectionDiscardItem(count: Int, icon: UIImage?, iconTint: UIColor?,
                              countColor: UIColor?, countFont: UIFont?,
                              accessibilityLabel: String, action: Selector) -> UIBarButtonItem {
        var config = UIButton.Configuration.plain()
        config.image = icon ?? UIImage(systemName: "xmark")
        config.imagePadding = 8
        // The image takes the base colour; the title carries its own below.
        config.baseForegroundColor = iconTint ?? theme.iconTintPrimary
        var title = AttributedString("\(count)")
        title.font = countFont ?? theme.heading4Bold
        title.foregroundColor = countColor ?? theme.textPrimary
        config.attributedTitle = title
        let button = UIButton(configuration: config)
        button.addTarget(self, action: action, for: .touchUpInside)
        button.accessibilityLabel = accessibilityLabel
        // A bare "2" tells a screen-reader user nothing: the label says what the button does,
        // the value how many it would discard — the SwiftUI scaffold's pairing.
        button.accessibilityValue = CometChatStrings.selectedCount(count)
        button.accessibilityIdentifier = "cometchat.selection.discard"
        let item = UIBarButtonItem(customView: button)
        item.accessibilityLabel = accessibilityLabel
        item.accessibilityIdentifier = "cometchat.selection.discard"
        return item
    }

    // MARK: -

    private func setupSearchBar() {
        // v5's chrome puts the field in the navigation item instead, and leaves the bar's own
        // colours unset so iOS draws it — glass on 26, v5's opaque bar below (chrome.md §2).
        if chrome == .navigationBar {
            setupNavigationBarChrome()
            return
        }
        searchBar.translatesAutoresizingMaskIntoConstraints = false
        searchBar.searchBarStyle = .minimal
        searchBar.isHidden = hideSearch
        view.addSubview(searchBar)
        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            searchBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            searchBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
    }

    /// v5's `CometChatListBase.swift:355–396`, line for line in what it sets.
    private func setupNavigationBarChrome() {
        searchBar.isHidden = true
        if !hideSearch {
            searchController.searchBar.delegate = searchBar.delegate
            if #available(iOS 16.0, *) {
                navigationItem.preferredSearchBarPlacement = .stacked
            }
            navigationItem.searchController = searchController
            // v5 keeps the field on screen while the list scrolls.
            navigationItem.hidesSearchBarWhenScrolling = false
        }
        guard let navigationController else { return }
        navigationController.navigationBar.prefersLargeTitles = prefersLargeTitles
        navigationItem.largeTitleDisplayMode = prefersLargeTitles ? .always : .never
    }

    /// The table has no search bar above it under `.navigationBar` chrome — the field is in the
    /// navigation controller's bar — so it starts at the view's top, beneath that bar
    /// (`underlapNavigationBar`).
    /// Where the table starts. Internal, so a screen with a fixed bar of its own under the
    /// navigation bar (the AI chat history's New Chat row) starts the table below it.
    var tableTopAnchor: NSLayoutYAxisAnchor {
        chrome == .navigationBar ? view.topAnchor : searchBar.bottomAnchor
    }

    /// Whether the rows travel beneath the navigation bar (``underlapNavigationBar()``). Internal,
    /// for the same screen: v5 starts its table below the New Chat row, so nothing scrolls under.
    var underlapsNavigationBar: Bool { chrome == .navigationBar }

    private func setupStateViews() {
        for label in [emptyLabel, errorLabel] {
            label.translatesAutoresizingMaskIntoConstraints = false
            label.textAlignment = .center
            label.numberOfLines = 0
            label.isHidden = true
            label.adjustsFontForContentSizeCategory = true
            view.addSubview(label)
            NSLayoutConstraint.activate([
                label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                label.centerYAnchor.constraint(equalTo: view.centerYAnchor),
                label.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 32),
            ])
        }
        activityIndicator.translatesAutoresizingMaskIntoConstraints = false
        activityIndicator.hidesWhenStopped = true
        view.addSubview(activityIndicator)
        NSLayoutConstraint.activate([
            activityIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            activityIndicator.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ])
        if let side = loadingShimmerAvatarSize {
            let shimmer = ListShimmerUIView(avatarSize: side, isConversationRow: loadingShimmerIsConversationRow,
                                            label: loadingShimmerLabel,
                                            identifier: "cometchat.list.shimmer")
            shimmer.translatesAutoresizingMaskIntoConstraints = false
            shimmer.isHidden = true
            view.addSubview(shimmer)
            NSLayoutConstraint.activate([
                shimmer.topAnchor.constraint(equalTo: tableTopAnchor),
                shimmer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                shimmer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                shimmer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            ])
            listShimmerView = shimmer
        }
    }

    /// v5's StateView, centred and two-thirds of the screen wide (v5 `StateView.swift`:109-112).
    /// Installed the first time the base itself shows a state, so a list that draws its own state
    /// views never carries these.
    private func installListStateViewsIfNeeded() {
        guard listEmptyStateView.superview == nil else { return }
        listEmptyStateView.accessibilityIdentifier = "cometchat.list.empty"
        listErrorStateView.accessibilityIdentifier = "cometchat.list.error"
        for state in [listEmptyStateView, listErrorStateView] {
            state.translatesAutoresizingMaskIntoConstraints = false
            state.isHidden = true
            view.addSubview(state)
            NSLayoutConstraint.activate([
                state.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                state.centerYAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerYAnchor),
                state.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 1 / 1.5),
            ])
        }
        listErrorStateView.onRetry = { [weak self] in self?.retryFromErrorState() }
    }

    /// What VoiceOver says while the shimmer shows; the list that opts into the shimmer names it.
    var loadingShimmerLabel: String { "" }

    /// Re-resolve fonts and colours when the environment changes — the UIKit
    /// equivalent of SwiftUI reacting to `@Environment`.
    open override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        setupStyle()
        tableView.reloadData()
    }
}
