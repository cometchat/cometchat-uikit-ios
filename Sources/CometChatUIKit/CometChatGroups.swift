import UIKit
import CometChatSDK
import CometChatCore

/// Delegate — the UIKit way to observe the groups list.
@objc(CometChatGroupsDelegate)
public protocol CometChatGroupsDelegate: AnyObject {
    @objc optional func onItemClick(group: CometChatSDK.Group, indexPath: IndexPath)
    @objc optional func onItemLongClick(group: CometChatSDK.Group, indexPath: IndexPath)
    @objc optional func onSelection(groups: [CometChatSDK.Group])
    @objc optional func onError(error: NSError)
    @objc optional func onLoad(groups: [CometChatSDK.Group])
    @objc optional func onEmpty()
    @objc optional func onBack()
}

/// **The groups screen, natively in UIKit.**
///
/// A `UITableView` over the *shared* `GroupsStore` — the same store, mapper and listener chain
/// the SwiftUI toolkit uses, so the two cannot disagree about what to show.
///
/// Its **names are iOS v5's** (`set(listItemView:)`, `set(subtitle:)`, `hideGroupType`,
/// the fluent builder), because its audience migrates from v5, and so is
/// its **behaviour**. A few additions are the Kotlin View toolkit's — cited `K:` below.
///
/// ```swift
/// let groups = CometChatGroups()
///     .set(onItemClick: { group, _ in openChat(with: group) })
/// navigationController?.pushViewController(groups, animated: true)
/// ```
///
/// **A tap joins a public group**, as on v5: it is joined under the "Joining Group" alert
/// and then handed to `onItemClick`; a failure is `onError`'s. A joined group and a password
/// group are `onItemClick` — for a password group check `hasJoined`, ask the password, and
/// call `groupsStore.join(_:password:)`.
@objc(CometChatGroups)
open class CometChatGroups: CometChatListBase {

    // MARK: - Data

    /// Shared with the SwiftUI toolkit. Inject one to seed state or share a session-scoped
    /// store. Not `@objc` (async/await).
    public var groupsStore: GroupsStore

    private var groups: [ChatGroup] = []
    private var hasMorePages = false
    private var selected: Set<String> = []
    private var lastScrollToTopToken = 0
    private var joinTask: Task<Void, Never>?

    /// v5: the alert shown while a tapped public group is being joined.
    public var joiningGroupAlert: UIAlertController?

    // MARK: - Configuration (v5 names)

    /// The style every new instance starts from a copy of — v5's static default.
    @objc public static var style = GroupsStyle()

    @objc public weak var delegate: CometChatGroupsDelegate?
    @objc public var style = CometChatGroups.style.copied()
    /// v5: hides the private / password badge on the avatar.
    @objc open var hideGroupType = false { didSet { reloadIfLoaded() } }
    /// Hidden by default: the Kotlin View toolkit's behaviour (K:188) and v5's look (GR16).
    @objc open var hideSeparator = true { didSet { reloadIfLoaded() } }
    /// Swift enum, so not `@objc`.
    public var selectionMode: SelectionMode = .disabled {
        didSet { reloadIfLoaded(); updateSelectionChrome() }
    }

    private var onItemClick: ((CometChatSDK.Group, IndexPath) -> Void)?
    private var onItemLongClick: ((CometChatSDK.Group, IndexPath) -> Void)?
    private var onSelectionHandler: (([CometChatSDK.Group]) -> Void)?
    private var onSelectedItemProceedHandler: (([CometChatSDK.Group]) -> Void)?
    private var onLoadHandler: (([CometChatSDK.Group]) -> Void)?
    private var onEmptyHandler: (() -> Void)?
    private var onErrorHandler: ((CometChatSDK.CometChatException) -> Void)?
    private var onBackHandler: (() -> Void)?

    private var listItemView: ((CometChatSDK.Group) -> UIView)?
    private var leadingViewProvider: ((CometChatSDK.Group) -> UIView)?
    private var titleViewProvider: ((CometChatSDK.Group) -> UIView)?
    private var subtitleViewProvider: ((CometChatSDK.Group) -> UIView)?
    private var trailingViewProvider: ((CometChatSDK.Group) -> UIView)?

    private var optionsProvider: ((CometChatSDK.Group?) -> [CometChatGroupOption])?
    private var addOptionsProvider: ((CometChatSDK.Group?) -> [CometChatGroupOption])?

    private var groupsRequestBuilder: GroupsRequest.GroupsRequestBuilder?
    private var searchRequestBuilder: GroupsRequest.GroupsRequestBuilder?
    private var overflowItem: UIBarButtonItem?
    fileprivate var isTitleVisible = true
    private var backItem: UIBarButtonItem? { didSet { if isViewLoaded { updateSelectionChrome() } } }

    private var searchTask: Task<Void, Never>?
    /// The search field's debounce clock. Replaced by tests.
    var sleep: (Duration) async throws -> Void = { try await Task.sleep(for: $0) }

    private let shimmerView = ListShimmerUIView()
    private let emptyStateView = ListStateUIView(showsRetry: false)
    private let errorStateView = ListStateUIView(showsRetry: true)

    /// The cell class used for rows. Assign a subclass to replace the row wholesale.
    @objc public var listItemCellClass: AnyClass = CometChatGroupListItem.self {
        didSet { registerCell() }
    }

    // MARK: - Init

    public init(groupsStore: GroupsStore? = nil) {
        self.groupsStore = groupsStore ?? GroupsStore()
        super.init(nibName: nil, bundle: nil)
    }

    /// Objective-C entry point — the common case, with the Kit's own store.
    @objc public convenience override init(nibName: String?, bundle: Bundle?) {
        self.init(groupsStore: nil)
    }

    /// Storyboard support.
    public required init?(coder: NSCoder) {
        self.groupsStore = GroupsStore()
        super.init(coder: coder)
    }

    // MARK: - Lifecycle

    /// **Override point** (v5's `defaultSetup`, V5:346).
    open override func defaultSetup() {
        // v5's chrome: large titles with the field in the navigation item (plan D1). Set
        // before `super`, which lays the table out against it.
        chrome = .navigationBar
        super.defaultSetup()
        title = title ?? CometChatStrings.groups
        installStateViews()
        registerCell()
        tableView.separatorStyle = .none          // the cell draws its own (GR16)
        tableView.dataSource = self
        // v5's pull-to-refresh: page one again.
        let refresh = UIRefreshControl()
        refresh.addTarget(self, action: #selector(onRefreshControlTriggered), for: .valueChanged)
        tableView.refreshControl = refresh
        tableView.delegate = self
        searchBar.delegate = self
        searchController.searchBar.delegate = self
        applyBackButton()
        if let overflowItem { navigationItem.rightBarButtonItems = [overflowItem] }

        groupsStore.onLoad = { [weak self] loaded in
            self?.onLoadHandler?(loaded)
            self?.delegate?.onLoad?(groups: loaded)
        }
        groupsStore.onEmpty = { [weak self] in
            self?.onEmptyHandler?()
            self?.delegate?.onEmpty?()
        }
        groupsStore.onError = { [weak self] error in self?.report(error) }

        updateSelectionChrome()
        showLoadingView()
        observeStore()
        // The builders first, so page one comes from the integrator's.
        if let groupsRequestBuilder { groupsStore.setGroupsRequestBuilder(groupsRequestBuilder) }
        if let searchRequestBuilder { groupsStore.setSearchRequestBuilder(searchRequestBuilder) }
        groupsStore.start()
    }

    open override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if hideNavigationBar { navigationController?.setNavigationBarHidden(true, animated: false) }
        navigationController?.navigationBar.prefersLargeTitles = prefersLargeTitles
        applyNavigationBarStyle()
    }

    /// Hidden by default (K:141). Shown, it is the Kit's own item rather than the system's
    /// back button, because a tap calls `onBack` and **does nothing else** (K:365–367) — the
    /// app decides whether to pop. With no handler set it pops, so the button is never dead.
    private func applyBackButton() {
        navigationItem.hidesBackButton = true
        guard !hideBackButton else { backItem = nil; return }
        let item = UIBarButtonItem(image: style.backIcon ?? UIImage(systemName: "chevron.backward"),
                                   style: .plain, target: self, action: #selector(backTapped))
        item.tintColor = style.backIconTint ?? style.navigationBarItemsTintColor ?? theme.iconTintHighlight
        item.accessibilityLabel = CometChatStrings.goBack
        item.accessibilityIdentifier = "cometchat.back"
        backItem = item
    }

    @objc private func backTapped() {
        if onBackHandler == nil, delegate?.onBack == nil {
            navigationController?.popViewController(animated: true)
            return
        }
        onBackHandler?()
        delegate?.onBack?()
    }

    private var isSetUp: Bool { isViewLoaded && tableView.dataSource != nil }
    private func reloadIfLoaded() { if isSetUp { reloadData() } }

    private func registerCell() {
        tableView.register(listItemCellClass, forCellReuseIdentifier: CometChatGroupListItem.reuseIdentifier)
    }

    /// Bridges `@Observable` into UIKit — re-armed after every change, because
    /// `withObservationTracking` fires once.
    private func observeStore() {
        renderState()
        withObservationTracking {
            _ = groupsStore.state
            _ = groupsStore.connectionNotice
            _ = groupsStore.scrollToTopToken
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.renderState()
                self?.scrollToTopIfNearTop()
                self?.observeStore()
            }
        }
    }

    /// The Kotlin View toolkit's `scrollToTop` (K:566–572): only when the first visible row is
    /// within the first three, and without animation.
    private func scrollToTopIfNearTop() {
        let token = groupsStore.scrollToTopToken
        guard token != lastScrollToTopToken else { return }
        lastScrollToTopToken = token
        guard !groups.isEmpty,
              ScrollRules.returnsToTop(firstVisibleRow: tableView.indexPathsForVisibleRows?.first?.row)
        else { return }
        tableView.scrollToRow(at: IndexPath(row: 0, section: 0), at: .top, animated: false)
    }

    // MARK: - Style

    /// **Override point** (v5's `setupStyle`, V5:150).
    open override func setupStyle() {
        super.setupStyle()
        let background = style.backgroundColor ?? theme.background1
        view.backgroundColor = background
        tableView.backgroundColor = background
        view.layer.borderWidth = style.borderWidth
        view.layer.borderColor = (style.borderColor ?? .clear).cgColor
        view.layer.cornerRadius = style.cornerRadius
        // v5 clips to the rounding (`roundViewCorners`, `masksToBounds = true`): a layer's radius
        // rounds only its own background, so without it the table paints the square corners.
        view.layer.masksToBounds = style.cornerRadius > 0

        shimmerView.surface = style.shimmerColor ?? theme.background3
        apply(to: emptyStateView,
              image: UIImage(systemName: "person.2.fill")?.withRenderingMode(.alwaysTemplate),
              tint: theme.neutral300,
              title: CometChatStrings.emptyGroupsTitle, subtitle: CometChatStrings.emptyGroupsSubtitle,
              titleFont: style.emptyTitleTextFont, titleColor: style.emptyTitleTextColor,
              subtitleFont: style.emptySubTitleFont, subtitleColor: style.emptySubTitleTextColor)
        // v5's error art, in its own colours; the fixed copy is the View toolkit's (GR20).
        apply(to: errorStateView,
              image: CometChatAsset.errorState.uiImage, tint: nil,
              title: CometChatStrings.errorGroupsTitle, subtitle: CometChatStrings.errorGroupsSubtitle,
              titleFont: style.errorTitleTextFont, titleColor: style.errorTitleTextColor,
              subtitleFont: style.errorSubTitleFont, subtitleColor: style.errorSubTitleTextColor)

        let retry = errorStateView.retryButton
        retry.setTitleColor(style.retryButtonTextColor ?? theme.primaryButtonText, for: .normal)
        retry.titleLabel?.font = style.retryButtonTextFont ?? theme.buttonMedium
        retry.backgroundColor = style.retryButtonBackgroundColor ?? theme.primaryButtonBackground
        retry.layer.borderColor = (style.retryButtonBorderColor ?? .clear).cgColor
        retry.layer.borderWidth = style.retryButtonBorderWidth
        retry.layer.cornerRadius = style.retryButtonCornerRadius >= 0 ? style.retryButtonCornerRadius : 8

        styleSearchBar()
        applyNavigationBarStyle()
    }

    private func apply(to view: ListStateUIView, image: UIImage?, tint: UIColor?,
                       title: String, subtitle: String,
                       titleFont: UIFont?, titleColor: UIColor?,
                       subtitleFont: UIFont?, subtitleColor: UIColor?) {
        view.imageView.image = image
        if let tint { view.imageView.tintColor = tint }
        view.titleLabel.text = title
        view.titleLabel.font = titleFont ?? theme.heading3Bold
        view.titleLabel.textColor = titleColor ?? theme.textPrimary
        view.subtitleLabel.text = subtitle
        view.subtitleLabel.font = subtitleFont ?? theme.bodyRegular
        view.subtitleLabel.textColor = subtitleColor ?? theme.textSecondary
    }

    /// **Override point** (v5's `styleSearchBar`, V5:155).
    @objc open func styleSearchBar() {
        for bar in [searchController.searchBar, searchBar] {
            bar.searchBarStyle = style.searchBarStyle
            if let tint = style.searchTintColor { bar.tintColor = tint }
            if let tint = style.searchBarTintColor { bar.barTintColor = tint }
            let field = bar.searchTextField
            if let background = style.searchBarBackgroundColor { field.backgroundColor = background }
            if let colour = style.searchBarTextColor { field.textColor = colour }
            if let font = style.searchBarTextFont { field.font = font }
            if let colour = style.searchBarPlaceholderTextColor {
                var attributes: [NSAttributedString.Key: Any] = [.foregroundColor: colour]
                if let font = style.searchBarPlaceholderTextFont { attributes[.font] = font }
                field.attributedPlaceholder = NSAttributedString(
                    string: field.placeholder ?? CometChatStrings.search, attributes: attributes)
            }
            if let tint = style.searchIconTintColor, let icon = field.leftView as? UIImageView {
                icon.tintColor = tint
            }
        }
    }

    /// The navigation bar's own colours — v5's `styleNavigationBar()`.
    ///
    /// v5 paints this screen's bar in the list's background (`navigationBarTintColor`,
    /// `GroupsStyle.swift`:77). The Kit tints a system surface but does not repaint Liquid
    /// Glass, so that **default** goes through the one glass gate: on a material bar it is
    /// left to the system; everywhere else it is v5's. A colour the integrator set is applied
    /// on every path (groups plan D2).
    @objc open func applyNavigationBarStyle() {
        guard let bar = navigationController?.navigationBar else { return }
        if let fill = Self.navigationBarFill(style: style, theme: theme,
                                             reduceTransparency: UIAccessibility.isReduceTransparencyEnabled) {
            bar.barTintColor = fill
        }
        bar.tintColor = style.navigationBarItemsTintColor ?? theme.iconTintHighlight
        var title: [NSAttributedString.Key: Any] = [.foregroundColor: style.titleColor ?? theme.textPrimary]
        if let font = style.titleFont { title[.font] = font }
        bar.titleTextAttributes = title
        var large: [NSAttributedString.Key: Any] = [.foregroundColor: style.largeTitleColor ?? theme.textPrimary]
        if let font = style.largeTitleFont { large[.font] = font }
        bar.largeTitleTextAttributes = large
    }

    /// The bar's fill, or `nil` to leave the bar to the system. The only place this toolkit
    /// asks whether the bar is Liquid Glass.
    static func navigationBarFill(style: GroupsStyle, theme: CometChatUIKitTheme,
                                  reduceTransparency: Bool) -> UIColor? {
        if let explicit = style.navigationBarTintColor { return explicit }
        let isMaterial = GlassRendering.isMaterial(renderPath: theme.renderPath,
                                                   reduceTransparency: reduceTransparency)
        return isMaterial ? nil : (style.backgroundColor ?? theme.background1)
    }

    // MARK: - State views

    private func installStateViews() {
        shimmerView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(shimmerView)
        NSLayoutConstraint.activate([
            shimmerView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            shimmerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            shimmerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            shimmerView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        for state in [emptyStateView, errorStateView] {
            state.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(state)
            NSLayoutConstraint.activate([
                state.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                state.centerYAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerYAnchor),
                state.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 1 / 1.5),
            ])
        }
        // Retry reloads the first unfiltered page, even after a failed search (K:378–380; GR18).
        errorStateView.onRetry = { [weak self] in self?.groupsStore.retry() }
        hideStateViews()
    }

    /// **Override point.** v5's `StateView` look; a view given to `set(emptyView:)` wins.
    open override func showEmptyView() {
        hideStateViews()
        UIAccessibility.post(notification: .announcement, argument: CometChatStrings.noGroups)
        guard !disableEmptyState else { return }
        if let customEmptyView { customEmptyView.isHidden = false } else { emptyStateView.isHidden = false }
    }

    /// **Override point.**
    open override func showErrorView() {
        hideStateViews()
        UIAccessibility.post(notification: .announcement, argument: CometChatStrings.errorLoadingGroups)
        guard !hideErrorView else { return }
        if let customErrorView { customErrorView.isHidden = false } else { errorStateView.isHidden = false }
    }

    /// **Override point.** A shimmer list, not a spinner (K:476–488; GR19).
    open override func showLoadingView() {
        hideStateViews()
        guard !hideLoadingState else { return }
        if let customLoadingView { customLoadingView.isHidden = false } else { shimmerView.isHidden = false }
    }

    open override func hideStateViews() {
        super.hideStateViews()
        shimmerView.isHidden = true
        emptyStateView.isHidden = true
        errorStateView.isHidden = true
    }

    // MARK: - Rendering

    /// **Override point.** v5 subclasses override `reloadData`.
    @objc open func reloadData() {
        tableView.reloadData()
    }

    @objc open override func renderCurrentState() { if isSetUp { renderState() } }

    private func renderState() {
        switch groupsStore.state {
        case .loading:
            groups = []; reloadData(); showLoadingView()
        case .populated(let list, let more):
            hasMorePages = more
            hideStateViews()
            applyRows(list)
        case .paginating(let list):
            hasMorePages = true
            hideStateViews()
            applyRows(list)
        case .empty:
            groups = []; reloadData(); showEmptyView()
        case .error:
            groups = []; reloadData(); showErrorView()
        }
        // A group that is no longer listed cannot stay selected.
        let listed = Set((groupsStore.items + groupsStore.visibleItems).map(\.guid))
        if !selected.isSubset(of: listed), !listed.isEmpty {
            selected.formIntersection(listed)
            updateSelectionChrome()
        }
    }

    private func sdkGroup(_ group: ChatGroup) -> CometChatSDK.Group? {
        groupsStore.sdkGroup(for: group.id)
    }

    private func report(_ error: CometChatError) {
        onErrorHandler?(CometChatException(errorCode: error.code, errorDescription: error.message))
        delegate?.onError?(error: NSError(domain: error.code, code: 0,
                                          userInfo: [NSLocalizedDescriptionKey: error.message]))
    }

    // MARK: - Options

    /// **Override point.** `options` then `addOptions`, both shown (K:541–548; GR15). The
    /// groups list has none of its own.
    @objc open func configureOptions(for group: CometChatSDK.Group, indexPath: IndexPath) -> [CometChatGroupOption] {
        (optionsProvider?(group) ?? []) + (addOptionsProvider?(group) ?? [])
    }

    /// **Override point.** The long-press menu, built from the same options the swipe shows.
    @objc open func configureMenu(for group: CometChatSDK.Group, indexPath: IndexPath) -> UIMenu? {
        let options = configureOptions(for: group, indexPath: indexPath)
        guard !options.isEmpty else { return nil }
        return UIMenu(children: options.map { option in
            UIAction(title: option.title ?? "", image: option.icon,
                     attributes: option.isDestructive ? .destructive : []) { _ in
                option.onClick?(group, indexPath)
            }
        })
    }

    private var hasClickHandler: Bool { onItemClick != nil || delegate?.onItemClick != nil }
    private var hasLongClickHandler: Bool { onItemLongClick != nil || delegate?.onItemLongClick != nil }

    // MARK: - Selection

    /// The selection toolbar — the navigation bar's own items, so the system draws them. Shown
    /// when a mode is on and something is selected (K:532–539).
    private func updateSelectionChrome() {
        guard isViewLoaded else { return }
        let isSelecting = selectionMode != .disabled && !selected.isEmpty
        updateNavigationBarTitleWithCount(isSelecting ? selected.count : 0)
        guard isSelecting else {
            navigationItem.leftBarButtonItems = backItem.map { [$0] }
            navigationItem.rightBarButtonItems = overflowItem.map { [$0] }
            return
        }
        // Tinted item by item: on iOS 26 a bar button does not take the bar's tint, and a
        // `.done` item is drawn as a filled system-blue button.
        let itemsTint = style.navigationBarItemsTintColor ?? theme.iconTintHighlight
        let discard = selectionDiscardItem(
            count: selected.count, icon: style.discardSelectionIcon,
            iconTint: style.discardSelectionIconTint,
            countColor: style.selectionCountTextColor, countFont: style.selectionCountTextFont,
            accessibilityLabel: CometChatStrings.discardSelection, action: #selector(crossButtonTapped))

        let submit = UIBarButtonItem(
            image: style.submitSelectionIcon ?? UIImage(systemName: "checkmark"),
            style: .plain, target: self, action: #selector(tickButtonTapped))
        submit.tintColor = style.submitSelectionIconTint ?? itemsTint
        submit.accessibilityLabel = CometChatStrings.submitSelectionDescription(selected.count)
        submit.accessibilityIdentifier = "cometchat.selection.submit"

        navigationItem.leftBarButtonItems = [discard]
        navigationItem.rightBarButtonItems = [submit]
    }

    /// **Override point** (v5's). Pull-to-refresh loads page one again.
    @objc open func onRefreshControlTriggered() {
        Task { @MainActor [weak self] in
            await self?.groupsStore.refreshList()
            self?.tableView.refreshControl?.endRefreshing()
        }
    }

    /// **Override point** (v5's tick). `onSelectedItemProceed` with everything picked; the
    /// selection and the mode stay (Android's rule).
    @objc open func tickButtonTapped() {
        guard !selected.isEmpty else { return }
        onSelectedItemProceedHandler?(getSelectedGroups())
    }

    /// **Override point** (v5's cross). Clears the selection; the mode stays.
    @objc open func crossButtonTapped() {
        clearSelection()
    }

    /// In selection mode: the click handler, when there is one, **and** select or deselect,
    /// then `onSelection` with everything selected.
    private func toggle(_ group: ChatGroup, at indexPath: IndexPath) {
        if let raw = sdkGroup(group) { click(raw, at: indexPath) }
        selected = GroupsInteraction.tapped(selected, id: group.id, mode: selectionMode)
        reloadData()
        updateSelectionChrome()
        let picked = getSelectedGroups()
        onSelectionHandler?(picked)
        delegate?.onSelection?(groups: picked)
    }

    // MARK: - Joining

    /// **Override point** (v5's). The alert shown while a tapped public group is being joined.
    @objc open func showJoiningGroupAlert(for group: CometChatSDK.Group) {
        let alert = UIAlertController(title: nil, message: CometChatStrings.v5JoiningGroup, preferredStyle: .alert)
        let spinner = UIActivityIndicatorView(frame: CGRect(x: 30, y: 7, width: 50, height: 50))
        spinner.hidesWhenStopped = true
        spinner.style = .medium
        spinner.color = theme.iconTintSecondary
        spinner.startAnimating()
        alert.view.addSubview(spinner)
        alert.view.accessibilityIdentifier = "cometchat.groups.joining"
        joiningGroupAlert = alert
        present(alert, animated: true)
    }

    /// **Override point** (v5's).
    @objc open func hideJoiningGroupAlert(completion: @escaping () -> Void) {
        guard let alert = joiningGroupAlert, alert.presentingViewController != nil else {
            joiningGroupAlert = nil
            completion()
            return
        }
        joiningGroupAlert = nil
        alert.dismiss(animated: true, completion: completion)
    }

    /// v5's tap on a public group the user is not in: join it under the alert, then open it.
    /// A failure is `onError`'s, and nothing else.
    private func join(_ group: CometChatSDK.Group, at indexPath: IndexPath) {
        showJoiningGroupAlert(for: group)
        joinTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let joined = await self.groupsStore.join(group, password: "")
            self.hideJoiningGroupAlert {
                if let joined { self.click(joined, at: indexPath) }
            }
        }
    }


    /// Waits for a join started by a tap — for tests.
    func waitForJoin() async { await joinTask?.value }

    private func click(_ group: CometChatSDK.Group, at indexPath: IndexPath) {
        onItemClick?(group, indexPath)
        delegate?.onItemClick?(group: group, indexPath: indexPath)
    }

    // MARK: - Search

    /// **Override point** (v5's `onSearch`): an emptied field shows the loaded list at once;
    /// anything else is searched for 600 ms after the last keystroke.
    @objc open func onSearch(text: String) {
        searchTask?.cancel()
        guard !text.isEmpty else {
            searchTask = nil
            groupsStore.search(nil)
            return
        }
        let sleep = self.sleep
        searchTask = Task { [weak self] in
            try? await sleep(.milliseconds(600))
            guard !Task.isCancelled, let self else { return }
            self.groupsStore.search(text)
        }
    }

    /// Waits for a pending field search — for tests.
    func waitForSearch() async { await searchTask?.value }
}

// MARK: - Fluent configuration (v5's shape, with the Kotlin View toolkit's additions)

extension CometChatGroups {

    @discardableResult
    @objc public func set(onItemClick: @escaping (CometChatSDK.Group, IndexPath) -> Void) -> Self {
        self.onItemClick = onItemClick; return self
    }

    @discardableResult
    @objc public func set(onItemLongClick: @escaping (CometChatSDK.Group, IndexPath) -> Void) -> Self {
        self.onItemLongClick = onItemLongClick; return self
    }

    /// Called once, from the selection toolbar's tick, with everything selected (K:373–375).
    /// Called with everything selected each time a row is selected or deselected (v5's).
    @discardableResult
    @objc public func set(onSelection: @escaping ([CometChatSDK.Group]) -> Void) -> Self {
        self.onSelectionHandler = onSelection; return self
    }

    /// Called from the selection bar's tick with everything selected (v5's
    /// `onSelectedItemProceed`). The selection and the mode stay.
    @discardableResult
    @objc public func set(onSelectedItemProceed: @escaping ([CometChatSDK.Group]) -> Void) -> Self {
        self.onSelectedItemProceedHandler = onSelectedItemProceed; return self
    }

    /// v5's spelling of `set(onSelection:)`.
    @discardableResult
    @objc public func onSelection(_ onSelection: @escaping ([CometChatSDK.Group]) -> Void) -> Self {
        set(onSelection: onSelection)
    }

    /// Called with the loaded list each time it changes.
    @discardableResult
    @objc public func set(onLoad: @escaping ([CometChatSDK.Group]) -> Void) -> Self {
        self.onLoadHandler = onLoad; return self
    }

    @discardableResult
    @objc public func set(onEmpty: @escaping () -> Void) -> Self {
        self.onEmptyHandler = onEmpty; return self
    }

    @discardableResult
    @objc public func set(onError: @escaping (CometChatSDK.CometChatException) -> Void) -> Self {
        self.onErrorHandler = onError; return self
    }

    @discardableResult
    @objc public func set(onBack: @escaping () -> Void) -> Self {
        self.onBackHandler = onBack; return self
    }

    /// What every page comes from, the first included. Set after the screen has loaded, it
    /// replaces the list with its own first page.
    @discardableResult
    @objc public func set(groupsRequestBuilder: GroupsRequest.GroupsRequestBuilder) -> Self {
        self.groupsRequestBuilder = groupsRequestBuilder
        if isSetUp { groupsStore.setGroupsRequestBuilder(groupsRequestBuilder) }
        return self
    }

    @discardableResult
    @objc public func set(searchRequestBuilder: GroupsRequest.GroupsRequestBuilder) -> Self {
        self.searchRequestBuilder = searchRequestBuilder
        if isSetUp { groupsStore.setSearchRequestBuilder(searchRequestBuilder) }
        return self
    }

    /// Writes the keyword into the field and searches for it at once (v5's).
    @discardableResult
    @objc public func set(searchKeyword: String) -> Self {
        loadViewIfNeeded()
        searchController.searchBar.text = searchKeyword
        searchBar.text = searchKeyword
        searchTask?.cancel()
        groupsStore.search(searchKeyword.isEmpty ? nil : searchKeyword)
        return self
    }

    /// Row actions, drawn as trailing swipe actions and as the long-press menu.
    @discardableResult
    @objc public func set(options: @escaping (CometChatSDK.Group?) -> [CometChatGroupOption]) -> Self {
        optionsProvider = options; return self
    }

    /// More row actions, shown after `options` (GR15).
    @discardableResult
    @objc public func add(options: @escaping (CometChatSDK.Group?) -> [CometChatGroupOption]) -> Self {
        addOptionsProvider = options; return self
    }

    @discardableResult
    @objc public func set(listItemView: @escaping (CometChatSDK.Group) -> UIView) -> Self {
        self.listItemView = listItemView; reloadIfLoaded(); return self
    }

    @discardableResult
    @objc public func set(leadingView: @escaping (CometChatSDK.Group) -> UIView) -> Self {
        leadingViewProvider = leadingView; reloadIfLoaded(); return self
    }

    @discardableResult
    @objc public func set(titleView: @escaping (CometChatSDK.Group) -> UIView) -> Self {
        titleViewProvider = titleView; reloadIfLoaded(); return self
    }

    /// v5's label for the subtitle slot. Replaces the member line.
    @discardableResult
    @objc public func set(subtitle: @escaping (CometChatSDK.Group) -> UIView) -> Self {
        subtitleViewProvider = subtitle; reloadIfLoaded(); return self
    }

    @discardableResult
    @objc public func set(trailingView: @escaping (CometChatSDK.Group) -> UIView) -> Self {
        trailingViewProvider = trailingView; reloadIfLoaded(); return self
    }

    @discardableResult
    @objc public func set(title: String) -> Self {
        self.title = title; return self
    }

    @discardableResult
    @objc public func set(style: GroupsStyle) -> Self {
        self.style = style; refreshStyle(); return self
    }

    /// Re-applies the style (K:698).
    @objc public func refreshStyle() {
        guard isViewLoaded else { return }
        setupStyle(); reloadIfLoaded(); updateSelectionChrome()
    }

    // MARK: Lists and selection

    /// Loads page one again, replacing the list when it lands.
    @objc public func refreshList() {
        Task { @MainActor in await groupsStore.refreshList() }
    }

    /// v5's name for `refreshList()`.
    @objc public func fetchData() { refreshList() }

    @objc public func getSelectedGroups() -> [CometChatSDK.Group] {
        let loaded = groupsStore.items
        let onlyInSearch = groupsStore.visibleItems.filter { found in
            !loaded.contains { $0.guid == found.guid }
        }
        return (loaded + onlyInSearch).filter { selected.contains($0.guid) }
    }

    @objc public func clearSelection() {
        selected = []
        reloadIfLoaded()
        updateSelectionChrome()
    }

    /// Selects a group and **switches the screen to that mode** (K:785–790). In single mode
    /// it replaces the selection; in multiple it toggles.
    public func selectGroup(_ group: CometChatSDK.Group, mode: SelectionMode) {
        guard mode != .disabled else { return }
        selectionMode = mode
        selected = SelectionLogic.toggled(selected, id: group.guid, mode: mode)
        reloadIfLoaded()
        updateSelectionChrome()
    }

    /// v5's list mutations, which were internal there; public as the Kotlin View toolkit's
    /// list operations are.
    @discardableResult
    @objc public func add(group: CometChatSDK.Group) -> Self { groupsStore.addItem(group); return self }

    @discardableResult
    @objc public func insert(group: CometChatSDK.Group, at index: Int) -> Self {
        groupsStore.insertItem(group, at: index)
        return self
    }

    @discardableResult
    @objc public func update(group: CometChatSDK.Group) -> Self {
        groupsStore.updateItem(group); return self
    }

    @discardableResult
    @objc public func remove(group: CometChatSDK.Group) -> Self { groupsStore.removeItem(group); return self }

    // MARK: Bar

    /// The navigation bar's trailing item (K:730). Hidden while the selection toolbar is up.
    @discardableResult
    @objc public func setOverflowMenu(_ item: UIBarButtonItem?) -> Self {
        overflowItem = item
        if isViewLoaded { updateSelectionChrome() }
        return self
    }

    @objc public func getOverflowMenu() -> UIBarButtonItem? { overflowItem }

    @discardableResult
    @objc public func setSearchPlaceholderText(_ text: String) -> Self {
        searchController.searchBar.placeholder = text
        searchBar.placeholder = text
        return self
    }

    @objc public func getSearchPlaceholderText() -> String? { searchController.searchBar.placeholder }

    // MARK: Visibility — the Kotlin View toolkit's setters beside v5's `hide…` properties

    @discardableResult
    @objc public func setToolbarVisibility(_ visible: Bool) -> Self {
        hideNavigationBar = !visible
        navigationController?.setNavigationBarHidden(!visible, animated: false)
        return self
    }
    @objc public func getToolbarVisibility() -> Bool { !hideNavigationBar }

    /// Shown by default, as on the Kotlin View toolkit (K:142); v5's default was hidden.
    @discardableResult
    @objc public func setSearchBoxVisibility(_ visible: Bool) -> Self {
        hideSearch = !visible
        if isViewLoaded { navigationItem.searchController = visible ? searchController : nil }
        return self
    }
    @objc public func getSearchBoxVisibility() -> Bool { !hideSearch }

    @discardableResult
    @objc public func setBackIconVisibility(_ visible: Bool) -> Self {
        hideBackButton = !visible
        if isViewLoaded { applyBackButton() }
        return self
    }
    @objc public func getBackIconVisibility() -> Bool { !hideBackButton }

    @discardableResult
    @objc public func setEmptyStateVisibility(_ visible: Bool) -> Self { disableEmptyState = !visible; return self }
    @objc public func getEmptyStateVisibility() -> Bool { !disableEmptyState }

    @discardableResult
    @objc public func setErrorStateVisibility(_ visible: Bool) -> Self { hideErrorView = !visible; return self }
    @objc public func getErrorStateVisibility() -> Bool { !hideErrorView }

    @discardableResult
    @objc public func setLoadingStateVisibility(_ visible: Bool) -> Self { hideLoadingState = !visible; return self }
    @objc public func getLoadingStateVisibility() -> Bool { !hideLoadingState }

    @discardableResult
    @objc public func set(hideLoadingState: Bool) -> Self { self.hideLoadingState = hideLoadingState; return self }
    @discardableResult
    @objc public func set(hideEmptyState: Bool) -> Self { disableEmptyState = hideEmptyState; return self }
    @discardableResult
    @objc public func set(hideErrorState: Bool) -> Self { hideErrorView = hideErrorState; return self }

    @discardableResult
    @objc public func setGroupTypeVisibility(_ visible: Bool) -> Self { hideGroupType = !visible; return self }
    @objc public func getGroupTypeVisibility() -> Bool { !hideGroupType }

    @discardableResult
    @objc public func setSeparatorVisibility(_ visible: Bool) -> Self { hideSeparator = !visible; return self }
    @objc public func getSeparatorVisibility() -> Bool { !hideSeparator }

    /// Hiding blanks the bar's title. **Showing does not bring it back** — the Kotlin View
    /// toolkit's setter only ever writes an empty title (K:943–950; GR23). Set a title again
    /// with `set(title:)`.
    @discardableResult
    @objc public func setTitleVisibility(_ visible: Bool) -> Self {
        isTitleVisible = visible
        if !visible {
            title = ""
            navigationItem.title = ""
        }
        return self
    }
    @objc public func getTitleVisibility() -> Bool { isTitleVisible }
}

// MARK: - Table view

extension CometChatGroups: UITableViewDataSource, UITableViewDelegate {

    /// A new list, applied without reloading the table: only the rows that changed change, so a tap
    /// in flight survives (``TableRowUpdates``). The first fill, and anything it declines, reloads.
    private func applyRows(_ rows: [ChatGroup]) {
        if !TableRowUpdates.apply(from: groups, to: rows, in: tableView,
                                  reconfiguresInPlace: listItemView == nil,
                                  commit: { groups = rows }) {
            groups = rows
            reloadData()
        }
    }

    open func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        groups.count
    }

    open func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let group = groups[indexPath.row]

        // A whole custom row wins outright. (v5's never rendered — its cell removed the
        // container it then embedded into; the Kotlin View toolkit's does, and so does this.)
        if let listItemView, let raw = sdkGroup(group) {
            let cell = UITableViewCell()
            cell.selectionStyle = .none
            cell.backgroundColor = .clear
            let custom = listItemView(raw)
            custom.translatesAutoresizingMaskIntoConstraints = false
            cell.contentView.addSubview(custom)
            NSLayoutConstraint.activate([
                custom.topAnchor.constraint(equalTo: cell.contentView.topAnchor),
                custom.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor),
                custom.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor),
                custom.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor),
            ])
            return cell
        }

        let cell = tableView.dequeueReusableCell(
            withIdentifier: CometChatGroupListItem.reuseIdentifier, for: indexPath) as! CometChatGroupListItem
        cell.configure(with: group, style: style, theme: theme, hideGroupType: hideGroupType,
                       selectionMode: selectionMode, isSelected: selected.contains(group.id),
                       // Never after the last row (the Kotlin adapter's rule).
                       showsSeparator: !hideSeparator && indexPath.row < groups.count - 1)

        // Region slots receive an SDK `Group` (v5's signature), so they are skipped on a
        // seeded store, which has none.
        if let raw = sdkGroup(group) {
            cell.applySlots(leading: leadingViewProvider?(raw), title: titleViewProvider?(raw),
                            subtitle: subtitleViewProvider?(raw), trailing: trailingViewProvider?(raw))
        }
        return cell
    }

    /// A tap: in selection mode it calls the click handler and selects or deselects; outside
    /// it, a joined group and a password group are `onItemClick`'s, and a public group the
    /// user is not in is joined and then opened.
    open func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: false)
        guard indexPath.row < groups.count else { return }
        let group = groups[indexPath.row]
        guard selectionMode == .disabled else { toggle(group, at: indexPath); return }
        guard let raw = sdkGroup(group) else { return }
        switch GroupsInteraction.tap(on: group) {
        case .open:    click(raw, at: indexPath)
        case .join:    join(raw, at: indexPath)
        case .nothing: break
        }
    }

    /// A long press: the handler when one is set — it replaces the menu, in selection mode
    /// too — otherwise the options, when there are any (K:356–362; GR14).
    open func tableView(_ tableView: UITableView,
                        contextMenuConfigurationForRowAt indexPath: IndexPath,
                        point: CGPoint) -> UIContextMenuConfiguration? {
        guard indexPath.row < groups.count, let raw = sdkGroup(groups[indexPath.row]) else { return nil }
        if hasLongClickHandler {
            onItemLongClick?(raw, indexPath)
            delegate?.onItemLongClick?(group: raw, indexPath: indexPath)
            return nil
        }
        guard let menu = configureMenu(for: raw, indexPath: indexPath) else { return nil }
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in menu }
    }

    /// The same options as trailing swipe actions — v5's place for them. A full swipe never
    /// fires the first one.
    open func tableView(_ tableView: UITableView,
                        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath)
    -> UISwipeActionsConfiguration? {
        guard indexPath.row < groups.count, let raw = sdkGroup(groups[indexPath.row]) else { return nil }
        let options = configureOptions(for: raw, indexPath: indexPath)
        guard !options.isEmpty else { return nil }
        let actions = options.map { option -> UIContextualAction in
            let action = UIContextualAction(style: option.isDestructive ? .destructive : .normal,
                                            title: option.title) { _, _, done in
                option.onClick?(raw, indexPath)
                done(true)
            }
            action.image = option.icon
            if let background = option.backgroundColor { action.backgroundColor = background }
            return action
        }
        let configuration = UISwipeActionsConfiguration(actions: actions)
        configuration.performsFirstActionWithFullSwipe = false
        return configuration
    }

    /// Pagination, the UIKit way: the last row about to appear, while there is more.
    open func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell,
                        forRowAt indexPath: IndexPath) {
        guard hasMorePages, indexPath.row == groups.count - 1 else { return }
        Task { @MainActor in await groupsStore.fetchGroups() }
    }
}

// MARK: - Search field

extension CometChatGroups: UISearchBarDelegate {
    open func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        onSearch(text: searchText)
    }

    /// Cancel clears the field without a `textDidChange`; the list must follow it.
    open func searchBarCancelButtonClicked(_ searchBar: UISearchBar) {
        onSearch(text: "")
    }

    open func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }
}
