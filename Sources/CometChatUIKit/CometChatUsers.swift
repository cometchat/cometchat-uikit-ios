import UIKit
import CometChatSDK
import CometChatCore

/// Delegate — the UIKit way to observe the users list.
@objc(CometChatUsersDelegate)
public protocol CometChatUsersDelegate: AnyObject {
    @objc optional func onItemClick(user: CometChatSDK.User, indexPath: IndexPath)
    @objc optional func onItemLongClick(user: CometChatSDK.User, indexPath: IndexPath)
    /// The selection bar's tick, with everything selected (Android's `onSelection`, K:398–400).
    @objc optional func onSelection(users: [CometChatSDK.User])
    /// Every change of the selection (Android's `onSelectionChange`, K:490–497).
    @objc optional func onSelectionChange(users: [CometChatSDK.User])
    @objc optional func onError(error: NSError)
    @objc optional func onLoad(users: [CometChatSDK.User])
    @objc optional func onEmpty()
    @objc optional func onBack()
}

/// **The users screen, natively in UIKit.**
///
/// A `UITableView` over the *shared* `UsersStore` — the same store, mapper and listener chain the
/// SwiftUI toolkit uses, so the two cannot disagree about what to show.
///
/// Its **names are iOS v5's** (`set(userRequestBuilder:)`, `set(listItemView:)`, `set(subtitle:)`,
/// `hideUserStatus`, `hideSectionHeader`, `onSelectedItemProceed`, the fluent builder), because
/// its audience migrates from v5. Its **behaviour is Android's** — the Kotlin View toolkit's, cited
/// `K:` — through the store: a live search in the navigation bar, 300 ms after the last keystroke;
/// an online user moves to the top; each return to the screen asks for the next page, and leaving
/// it clears the selection (plans/ios-uikit-v6-users-parity/plan.md §4).
///
/// ```swift
/// let users = CometChatUsers()
///     .set(onItemClick: { user, _ in openChat(with: user) })
/// navigationController?.pushViewController(users, animated: true)
/// ```
@objc(CometChatUsers)
open class CometChatUsers: CometChatListBase {

    // MARK: - Data

    /// Shared with the SwiftUI toolkit. Inject one to seed state or share a session-scoped store.
    /// Not `@objc` (it is Swift-only).
    public var usersStore: UsersStore

    private var sections: [UserListSection] = []
    private var hasMorePages = false

    // MARK: - Configuration (v5 names)

    /// The style every new instance starts from a copy of — v5's static default (V5:29).
    @objc public static var style = UsersStyle()
    /// The avatar's look every new instance starts from (V5:30).
    @objc public static var avatarStyle = AvatarStyle()
    /// The presence dot's look every new instance starts from (V5:31).
    @objc public static var statusIndicatorStyle = StatusIndicatorStyle()

    @objc public weak var delegate: CometChatUsersDelegate?
    @objc public var style = CometChatUsers.style.copied()
    @objc public var avatarStyle = CometChatUsers.avatarStyle.makeCopy()
    @objc public var statusIndicatorStyle = CometChatUsers.statusIndicatorStyle.makeCopy()

    /// v5: hides the presence dot.
    @objc open var hideUserStatus = false { didSet { reloadIfLoaded() } }
    /// v5: hides the letter headers.
    @objc open var hideSectionHeader = false { didSet { reloadIfLoaded() } }
    /// Hidden by default: the Kotlin View toolkit's behaviour (K:158) and v5's look.
    @objc open var hideSeparator = true { didSet { reloadIfLoaded() } }
    /// Swift enum, so not `@objc`. A change keeps the selection, as Android's view model does.
    public var selectionMode: SelectionMode = .disabled {
        didSet { reloadIfLoaded(); updateSelectionChrome() }
    }

    private var onItemClick: ((CometChatSDK.User, IndexPath?) -> Void)?
    private var onItemLongClick: ((CometChatSDK.User, IndexPath) -> Void)?
    private var onSelectionHandler: (([CometChatSDK.User]) -> Void)?
    private var onSelectedItemProceedHandler: (([CometChatSDK.User]) -> Void)?
    private var onSelectionChangeHandler: (([CometChatSDK.User]) -> Void)?
    private var onLoadHandler: (([[CometChatSDK.User]]) -> Void)?
    private var onEmptyHandler: (() -> Void)?
    private var onErrorHandler: ((CometChatSDK.CometChatException) -> Void)?
    private var onBackHandler: (() -> Void)?

    private var listItemView: ((CometChatSDK.User?) -> UIView)?
    private var leadingViewProvider: ((CometChatSDK.User?) -> UIView)?
    private var titleViewProvider: ((CometChatSDK.User?) -> UIView)?
    private var subtitleViewProvider: ((CometChatSDK.User?) -> UIView)?
    private var trailingViewProvider: ((CometChatSDK.User?) -> UIView)?

    private var optionsProvider: ((CometChatSDK.User?) -> [CometChatUserOption])?
    private var addOptionsProvider: ((CometChatSDK.User?) -> [CometChatUserOption])?

    private var overflowItem: UIBarButtonItem?
    private var backItem: UIBarButtonItem? { didSet { if isViewLoaded { updateSelectionChrome() } } }

    /// v5's flags, honoured after the screen has loaded too. Under v5's chrome the field is the
    /// navigation item's, so the base's `searchBar.isHidden` alone changes nothing on screen.
    open override var hideSearch: Bool { didSet { if isViewLoaded { applySearchVisibility() } } }
    open override var hideBackButton: Bool { didSet { if isViewLoaded { applyBackButton() } } }

    private let shimmerView = ListShimmerUIView(showsSubtitle: false, label: CometChatStrings.loadingUsers,
                                                  identifier: "cometchat.users.shimmer")
    private let emptyStateView = ListStateUIView(showsRetry: false)
    private let errorStateView = ListStateUIView(showsRetry: true)

    /// The cell class used for rows. Assign a subclass to replace the row wholesale.
    @objc public var listItemCellClass: AnyClass = CometChatUserListItem.self {
        didSet { registerCells() }
    }

    // MARK: - Init

    /// v5's initialiser (V5:60–65): the request every page comes from.
    public convenience init(usersRequestBuilder: UsersRequest.UsersRequestBuilder) {
        self.init(usersStore: UsersStore(usersRequestBuilder: usersRequestBuilder))
    }

    public init(usersStore: UsersStore? = nil) {
        self.usersStore = usersStore ?? UsersStore()
        super.init(nibName: nil, bundle: nil)
    }

    /// Objective-C entry point — the common case, with the Kit's own store.
    @objc public convenience override init(nibName: String?, bundle: Bundle?) {
        self.init(usersStore: nil)
    }

    /// Storyboard support.
    public required init?(coder: NSCoder) {
        self.usersStore = UsersStore()
        super.init(coder: coder)
    }

    // MARK: - Lifecycle

    /// **Override point** (v5's `defaultSetup`, V5:188).
    open override func defaultSetup() {
        // v5's chrome: large titles with the field in the navigation item (plan D1). Set before
        // `super`, which lays the table out against it.
        chrome = .navigationBar
        super.defaultSetup()
        title = title ?? CometChatStrings.users
        installStateViews()
        registerCells()
        tableView.separatorStyle = .none          // the cell draws its own
        tableView.sectionHeaderTopPadding = 0      // traps.md: or the first letter floats 22 pt down
        tableView.dataSource = self
        tableView.delegate = self
        // Pull to refresh: page one again (plan D8).
        let refresh = UIRefreshControl()
        refresh.addTarget(self, action: #selector(onRefreshControlTriggered), for: .valueChanged)
        tableView.refreshControl = refresh
        searchBar.delegate = self
        searchController.searchBar.delegate = self
        applyBackButton()
        if let overflowItem { navigationItem.rightBarButtonItems = [overflowItem] }

        usersStore.onLoad = { [weak self] users in self?.reportLoad(users) }
        usersStore.onEmpty = { [weak self] in
            self?.onEmptyHandler?()
            self?.delegate?.onEmpty?()
        }
        usersStore.onError = { [weak self] error in self?.report(error) }
        usersStore.onSelectionChange = { [weak self] users in
            self?.onSelectionChangeHandler?(users)
            self?.delegate?.onSelectionChange?(users: users)
        }

        updateSelectionChrome()
        showLoadingView()
        observeStore()
        usersStore.start()
    }

    /// Android's view fetches each time it enters the window (K:1096–1100): the first time page
    /// one, and every return after it the next page (ledger US23).
    open override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        if hideNavigationBar { navigationController?.setNavigationBarHidden(true, animated: false) }
        navigationController?.navigationBar.prefersLargeTitles = prefersLargeTitles
        applyNavigationBarStyle()
        usersStore.attachView()
    }

    /// …and clears the selection when it leaves it (K:1102–1104; ledger US22).
    open override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        usersStore.detachView()
    }

    /// Hidden by default (K:114). Shown, it is the Kit's own item: a tap calls `onBack` and
    /// nothing else; with no handler it pops, so the button is never dead.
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

    /// The base's `.navigationBar` setup, for a `hideSearch` that changes after it ran.
    private func applySearchVisibility() {
        guard chrome == .navigationBar else { return }   // `.inList`: the base's observer did it
        guard !hideSearch else { navigationItem.searchController = nil; return }
        if #available(iOS 16.0, *) { navigationItem.preferredSearchBarPlacement = .stacked }
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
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

    /// **Override point** (v5's `registerCells`, V5:301).
    @objc open func registerCells() {
        tableView.register(listItemCellClass, forCellReuseIdentifier: CometChatUserListItem.reuseIdentifier)
    }

    /// Bridges `@Observable` into UIKit — re-armed after every change, because
    /// `withObservationTracking` fires once.
    private func observeStore() {
        renderState()
        withObservationTracking {
            _ = usersStore.state
            _ = usersStore.connectionNotice
            _ = usersStore.selectedIDs
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeStore() }
        }
    }

    // MARK: - Style

    /// **Override point** (v5's `setupStyle`, V5:218).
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
              image: UIImage(systemName: "person.fill")?.withRenderingMode(.alwaysTemplate),
              tint: theme.neutral300,
              title: CometChatStrings.emptyUsersTitle, subtitle: CometChatStrings.emptyUsersSubtitle,
              titleFont: style.emptyTitleTextFont, titleColor: style.emptyTitleTextColor,
              subtitleFont: style.emptySubTitleFont, subtitleColor: style.emptySubTitleTextColor)
        // v5's error art, in its own colours; the fixed copy is the Kotlin View toolkit's (KL:90–98).
        apply(to: errorStateView,
              image: CometChatAsset.errorState.uiImage, tint: nil,
              title: CometChatStrings.errorUsersTitle, subtitle: CometChatStrings.errorUsersSubtitle,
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

    /// **Override point** (v5's `styleSearchBar`, V5:226).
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

    /// The navigation bar's own colours — v5's `styleNavigationBar()`. v5 paints the bar in the
    /// list's background; that **default** goes through the one glass gate, so a material bar is
    /// left to the system. A colour the integrator set is applied on every path.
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

    /// The bar's fill, or `nil` to leave the bar to the system. The only place this screen asks
    /// whether the bar is Liquid Glass.
    static func navigationBarFill(style: UsersStyle, theme: CometChatUIKitTheme,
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
        // Retry asks for the next page, not page one (K:388–390).
        errorStateView.onRetry = { [weak self] in self?.usersStore.retry() }
        hideStateViews()
    }

    /// **Override point.** v5's `StateView` look; a view given to `set(emptyView:)` wins.
    open override func showEmptyView() {
        hideStateViews()
        guard !disableEmptyState else { return }
        if let customEmptyView { customEmptyView.isHidden = false } else { emptyStateView.isHidden = false }
    }

    /// **Override point.**
    open override func showErrorView() {
        hideStateViews()
        guard !hideErrorView else { return }
        if let customErrorView { customErrorView.isHidden = false } else { errorStateView.isHidden = false }
    }

    /// **Override point.** A shimmer list, not a spinner (K:206–211), in v5's row look.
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

    /// **Override point.** v5 subclasses override `reloadData` (V5:238).
    @objc open func reloadData() {
        tableView.reloadData()
    }

    @objc open override func renderCurrentState() { if isSetUp { renderState() } }

    private func renderState() {
        guard isSetUp else { return }
        switch usersStore.state {
        case .loading:
            sections = []; reloadData(); showLoadingView()
        case .populated(let list, let more):
            hasMorePages = more
            hideStateViews()
            applySections(list)
        case .paginating(let list):
            hasMorePages = true
            hideStateViews()
            applySections(list)
        case .empty:
            sections = []; reloadData(); showEmptyView()
        case .error:
            sections = []; reloadData(); showErrorView()
        }
        updateSelectionChrome()
    }

    /// New sections, applied without reloading the table: only the rows that changed change, so
    /// a tap in flight survives (``TableRowUpdates``). The first fill, and anything it declines,
    /// reloads.
    private func applySections(_ list: [UserListSection]) {
        if !TableRowUpdates.apply(from: sections.map(\.users), sectionIDs: sections.map(\.id),
                                  to: list.map(\.users), sectionIDs: list.map(\.id), in: tableView,
                                  reconfiguresInPlace: listItemView == nil,
                                  commit: { sections = list }) {
            sections = list
            reloadData()
        }
        // A selection change redraws the rows' checkboxes without a new list.
        if let visible = tableView.indexPathsForVisibleRows, !visible.isEmpty, listItemView == nil {
            tableView.reconfigureRows(at: visible)
        }
    }

    private func sdkUser(_ user: ChatUser) -> CometChatSDK.User? {
        usersStore.sdkUser(for: user.id)
    }

    /// `onLoad` with v5's sectioned shape (V5P:95–99), grouped as the list draws them; the
    /// delegate gets the flat list.
    private func reportLoad(_ users: [CometChatSDK.User]) {
        let byID = Dictionary(users.map { ($0.uid ?? "", $0) }, uniquingKeysWith: { first, _ in first })
        let grouped = UserSectioner.sections(users.map(UserMapper.map)).map { $0.users.compactMap { byID[$0.id] } }
        onLoadHandler?(grouped)
        delegate?.onLoad?(users: users)
    }

    private func report(_ error: CometChatError) {
        onErrorHandler?(CometChatException(errorCode: error.code, errorDescription: error.message))
        delegate?.onError?(error: NSError(domain: error.code, code: 0,
                                          userInfo: [NSLocalizedDescriptionKey: error.message]))
    }

    // MARK: - Options

    /// **Override point.** `options` replaces the (empty) default; otherwise `add(options:)` is
    /// added to it (K:431–441). The users list has none of its own.
    @objc open func configureOptions(for user: CometChatSDK.User, indexPath: IndexPath) -> [CometChatUserOption] {
        if let optionsProvider { return optionsProvider(user) }
        return addOptionsProvider?(user) ?? []
    }

    /// **Override point.** The long-press menu, built from the same options the swipe shows.
    @objc open func configureMenu(for user: CometChatSDK.User, indexPath: IndexPath) -> UIMenu? {
        let options = configureOptions(for: user, indexPath: indexPath)
        guard !options.isEmpty else { return nil }
        return UIMenu(children: options.map { option in
            UIAction(title: option.title ?? "", image: option.icon,
                     attributes: option.isDestructive ? .destructive : []) { [weak self] _ in
                option.perform(for: user, at: indexPath, in: self)
            }
        })
    }

    private var hasLongClickHandler: Bool { onItemLongClick != nil || delegate?.onItemLongClick != nil }

    // MARK: - Selection

    /// The selection toolbar — the navigation bar's own items, so the system draws them. Shown
    /// when a mode is on and something is selected (K:584–591).
    private func updateSelectionChrome() {
        guard isViewLoaded else { return }
        let count = usersStore.selectedIDs.count
        let isSelecting = selectionMode != .disabled && count > 0
        updateNavigationBarTitleWithCount(isSelecting ? count : 0)
        guard isSelecting else {
            navigationItem.leftBarButtonItems = backItem.map { [$0] }
            navigationItem.rightBarButtonItems = overflowItem.map { [$0] }
            return
        }
        // Tinted item by item: on iOS 26 a bar button does not take the bar's tint, and a
        // `.done` item is drawn as a filled system-blue button (traps.md).
        let itemsTint = style.navigationBarItemsTintColor ?? theme.iconTintHighlight
        let discard = selectionDiscardItem(
            count: count, icon: style.discardSelectionIcon, iconTint: style.discardSelectionIconTint,
            countColor: style.selectionCountTextColor, countFont: style.selectionCountTextFont,
            accessibilityLabel: CometChatStrings.discardSelection, action: #selector(crossButtonTapped))

        let submit = UIBarButtonItem(
            image: style.submitSelectionIcon ?? UIImage(systemName: "checkmark"),
            style: .plain, target: self, action: #selector(tickButtonTapped))
        submit.tintColor = style.submitSelectionIconTint ?? itemsTint
        submit.accessibilityLabel = CometChatStrings.submitSelection
        submit.accessibilityIdentifier = "cometchat.selection.submit"

        navigationItem.leftBarButtonItems = [discard]
        navigationItem.rightBarButtonItems = [submit]
    }

    /// **Override point** (v5's). Pull to refresh loads page one again (plan D8).
    @objc open func onRefreshControlTriggered() {
        let task = usersStore.refreshList()
        Task { @MainActor [weak self] in
            await task?.value
            self?.tableView.refreshControl?.endRefreshing()
        }
    }

    /// **Override point** (v5's tick, V5:149). `onSelection` and v5's `onSelectedItemProceed` with
    /// everything picked; the selection and the mode stay (K:398–400).
    @objc open func tickButtonTapped() {
        let picked = getSelectedUsers()
        guard !picked.isEmpty else { return }
        onSelectionHandler?(picked)
        onSelectedItemProceedHandler?(picked)
        delegate?.onSelection?(users: picked)
    }

    /// **Override point** (v5's cross, V5:163). Clears the selection; the mode stays (K:393–395).
    @objc open func crossButtonTapped() {
        clearSelection()
    }

    private func click(_ user: CometChatSDK.User, at indexPath: IndexPath) {
        onItemClick?(user, indexPath)
        delegate?.onItemClick?(user: user, indexPath: indexPath)
    }

    // MARK: - Search

    /// **Override point** (v5's `onSearch`). The store waits 300 ms after the last keystroke
    /// (VM:224–226); an emptied field returns to page one at once.
    @objc open func onSearch(text: String) {
        usersStore.search(text.isEmpty ? nil : text)
    }
}

// MARK: - Fluent configuration (v5's shape, with the Kotlin View toolkit's additions)

extension CometChatUsers {

    @discardableResult
    @objc public func set(onItemClick: @escaping (CometChatSDK.User, IndexPath?) -> Void) -> Self {
        self.onItemClick = onItemClick; return self
    }

    @discardableResult
    @objc public func set(onItemLongClick: @escaping (CometChatSDK.User, IndexPath) -> Void) -> Self {
        self.onItemLongClick = onItemLongClick; return self
    }

    /// The selection bar's tick, with everything selected — Android's `onSelection`
    /// (K:398–400). v5 called this on each toggle; that is now `set(onSelectionChange:)` (plan D6).
    @discardableResult
    @objc public func set(onSelection: @escaping ([CometChatSDK.User]) -> Void) -> Self {
        self.onSelectionHandler = onSelection; return self
    }

    /// v5's second spelling of `set(onSelection:)` (V5:361–367).
    @discardableResult
    @objc public func onSelection(_ onSelection: @escaping ([CometChatSDK.User]) -> Void) -> Self {
        set(onSelection: onSelection)
    }

    /// v5's name for the tick (V5:52) — the same moment as `set(onSelection:)`.
    @discardableResult
    @objc public func set(onSelectedItemProceed: @escaping ([CometChatSDK.User]) -> Void) -> Self {
        self.onSelectedItemProceedHandler = onSelectedItemProceed; return self
    }

    /// Every change of the selection, and its value each time the screen appears (K:490–497).
    /// Objective-C sees it under Kotlin's name, `setOnSelectionChange:`.
    @discardableResult
    @objc public func set(onSelectionChange: @escaping ([CometChatSDK.User]) -> Void) -> Self {
        self.onSelectionChangeHandler = onSelectionChange; return self
    }

    /// The rows, by letter section, when the screen becomes content (K:528–540) — v5's shape.
    @discardableResult
    @objc public func set(onLoad: @escaping ([[CometChatSDK.User]]) -> Void) -> Self {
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

    /// v5's `set(userRequestBuilder:)` (V5P:13–17): the request every page comes from. Set after
    /// the first page it applies from the next one — nothing is cleared or refetched (US24).
    @discardableResult
    @objc public func set(userRequestBuilder: UsersRequest.UsersRequestBuilder) -> Self {
        usersStore.setUsersRequestBuilder(userRequestBuilder); return self
    }

    /// What a search uses instead of the list's builder.
    @discardableResult
    @objc public func set(searchRequestBuilder: UsersRequest.UsersRequestBuilder?) -> Self {
        usersStore.setSearchRequestBuilder(searchRequestBuilder); return self
    }

    /// Into the field, and searched for (K:1028–1031).
    @discardableResult
    @objc public func set(searchKeyword: String) -> Self {
        loadViewIfNeeded()
        searchController.searchBar.text = searchKeyword
        searchBar.text = searchKeyword
        onSearch(text: searchKeyword)
        return self
    }

    @discardableResult
    @objc public func set(options: ((CometChatSDK.User?) -> [CometChatUserOption])?) -> Self {
        optionsProvider = options; return self
    }

    @discardableResult
    @objc public func add(options: ((CometChatSDK.User?) -> [CometChatUserOption])?) -> Self {
        addOptionsProvider = options; return self
    }

    /// Replaces the whole row. The Kit wires **no** tap, long press, swipe or selection to it —
    /// the view handles its own, as on both Android toolkits (ledger US4).
    @discardableResult
    @objc public func set(listItemView: ((CometChatSDK.User?) -> UIView)?) -> Self {
        self.listItemView = listItemView; reloadIfLoaded(); return self
    }

    @discardableResult
    @objc public func set(leadingView: ((CometChatSDK.User?) -> UIView)?) -> Self {
        leadingViewProvider = leadingView; reloadIfLoaded(); return self
    }

    @discardableResult
    @objc public func set(titleView: ((CometChatSDK.User?) -> UIView)?) -> Self {
        titleViewProvider = titleView; reloadIfLoaded(); return self
    }

    /// v5's name for the subtitle slot (V5P:35–39). The stock row has no subtitle; this adds one.
    @discardableResult
    @objc public func set(subtitle: ((CometChatSDK.User?) -> UIView)?) -> Self {
        subtitleViewProvider = subtitle; reloadIfLoaded(); return self
    }

    @discardableResult
    @objc public func set(trailingView: ((CometChatSDK.User?) -> UIView)?) -> Self {
        trailingViewProvider = trailingView; reloadIfLoaded(); return self
    }

    @discardableResult
    @objc public func set(title: String) -> Self {
        self.title = title
        return self
    }

    @discardableResult
    @objc public func set(style: UsersStyle) -> Self {
        self.style = style; refreshStyle(); return self
    }

    @objc public func refreshStyle() {
        guard isViewLoaded else { return }
        setupStyle(); applyBackButton(); reloadIfLoaded(); updateSelectionChrome()
    }

    @discardableResult
    public func set(selectionMode: SelectionMode) -> Self {
        self.selectionMode = selectionMode; return self
    }

    // MARK: Lists and selection

    /// Kotlin's `refreshUsers()` (K:1092–1094): page one again.
    @objc public func refreshUsers() { usersStore.refreshList() }

    /// **Override point** (v5's `fetchData`, V5:232): the next page.
    @objc open func fetchData() { usersStore.fetchUsers() }

    @objc public func getSelectedUsers() -> [CometChatSDK.User] { usersStore.selectedUsers }

    @objc public func clearSelection() { usersStore.clearSelection() }

    /// Kotlin's `selectUser` (K:679–682): the rule of `mode`, or of the screen's mode.
    public func selectUser(_ user: CometChatSDK.User, mode: SelectionMode? = nil) {
        usersStore.select(user, mode: mode ?? selectionMode)
    }

    /// v5's `add(user:)` — at the top (V5VM:181–187).
    @discardableResult
    @objc public func add(user: CometChatSDK.User) -> Self { usersStore.addUserToTop(user); return self }

    @discardableResult
    @objc public func update(user: CometChatSDK.User) -> Self { usersStore.updateUser(user); return self }

    @discardableResult
    @objc public func remove(user: CometChatSDK.User) -> Self { usersStore.removeUser(user); return self }

    // MARK: Bar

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

    @discardableResult
    @objc public func setTitleTextColor(_ color: UIColor) -> Self {
        style.titleColor = color; style.largeTitleColor = color
        if isViewLoaded { applyNavigationBarStyle() }
        return self
    }

    @discardableResult
    @objc public func setSearchInputBackgroundColor(_ color: UIColor) -> Self {
        style.searchBarBackgroundColor = color
        if isViewLoaded { styleSearchBar() }
        return self
    }

    @discardableResult
    @objc public func setSearchInputTextColor(_ color: UIColor) -> Self {
        style.searchBarTextColor = color
        if isViewLoaded { styleSearchBar() }
        return self
    }

    @discardableResult
    @objc public func setSearchInputCornerRadius(_ radius: CGFloat) -> Self {
        for bar in [searchController.searchBar, searchBar] {
            bar.searchTextField.layer.cornerRadius = radius
            bar.searchTextField.clipsToBounds = true
        }
        return self
    }

    @discardableResult
    @objc public func setSearchInputStrokeWidth(_ width: CGFloat) -> Self {
        for bar in [searchController.searchBar, searchBar] { bar.searchTextField.layer.borderWidth = width }
        return self
    }

    @discardableResult
    @objc public func setSearchInputStrokeColor(_ color: UIColor) -> Self {
        for bar in [searchController.searchBar, searchBar] { bar.searchTextField.layer.borderColor = color.cgColor }
        return self
    }

    // MARK: Visibility — the Kotlin View toolkit's setters beside v5's `hide…` properties

    @discardableResult
    @objc public func setToolbarVisibility(_ visible: Bool) -> Self {
        hideNavigationBar = !visible
        navigationController?.setNavigationBarHidden(!visible, animated: false)
        return self
    }
    @objc public func getToolbarVisibility() -> Bool { !hideNavigationBar }

    @discardableResult
    @objc public func setSearchBoxVisibility(_ visible: Bool) -> Self {
        hideSearch = !visible
        return self
    }
    @objc public func getSearchBoxVisibility() -> Bool { !hideSearch }

    @discardableResult
    @objc public func setBackIconVisibility(_ visible: Bool) -> Self {
        hideBackButton = !visible
        return self
    }
    @objc public func getBackIconVisibility() -> Bool { !hideBackButton }

    @discardableResult
    @objc public func setUserStatusVisibility(_ visible: Bool) -> Self { hideUserStatus = !visible; return self }
    @objc public func getUserStatusVisibility() -> Bool { !hideUserStatus }

    @discardableResult
    @objc public func setSeparatorVisibility(_ visible: Bool) -> Self { hideSeparator = !visible; return self }
    @objc public func getSeparatorVisibility() -> Bool { !hideSeparator }

    @discardableResult
    @objc public func setStickyHeaderVisibility(_ visible: Bool) -> Self { hideSectionHeader = !visible; return self }
    @objc public func getStickyHeaderVisibility() -> Bool { !hideSectionHeader }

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
}

// MARK: - Table view

extension CometChatUsers: UITableViewDataSource, UITableViewDelegate {

    open func numberOfSections(in tableView: UITableView) -> Int {
        sections.count
    }

    open func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        sections[section].users.count
    }

    /// The letter header, in v5's look (V5:470–494), pinned by the plain table — Android's sticky
    /// header. Kept while searching: Android sections the results too (KA:240–298).
    open func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        guard !hideSectionHeader, sections.indices.contains(section) else { return nil }
        let title = sections[section].title
        let container = UIView()
        // The letter alone, pinned over the rows, as Contacts draws it; a fill only when asked for.
        container.backgroundColor = style.stickyTitleBackgroundColor
        let label = UILabel()
        label.text = title
        label.font = style.headerTitleFont ?? theme.heading4Medium
        label.textColor = style.headerTitleColor ?? theme.textHighlight
        label.adjustsFontForContentSizeCategory = true
        label.accessibilityTraits.insert(.header)
        label.accessibilityLabel = CometChatStrings.usersSection(title)
        label.accessibilityIdentifier = "cometchat.users.section.\(title)"
        label.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
            label.topAnchor.constraint(equalTo: container.topAnchor, constant: 4),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -4),
        ])
        return container
    }

    /// `open` here — v5 made it `public` and so not overridable (V5:470).
    open func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        hideSectionHeader ? 0 : UITableView.automaticDimension
    }

    open func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let user = sections[indexPath.section].users[indexPath.row]
        let isLastRow = indexPath.section == sections.count - 1
            && indexPath.row == sections[indexPath.section].users.count - 1

        // A whole custom row wins outright, with no taps of its own (US4).
        if let listItemView {
            let cell = UITableViewCell()
            cell.selectionStyle = .none
            cell.backgroundColor = .clear
            let custom = listItemView(sdkUser(user))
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
            withIdentifier: CometChatUserListItem.reuseIdentifier, for: indexPath) as! CometChatUserListItem
        cell.configure(with: user, style: style, avatarStyle: avatarStyle,
                       statusIndicatorStyle: statusIndicatorStyle, theme: theme,
                       hideUserStatus: hideUserStatus, selectionMode: selectionMode,
                       isSelected: usersStore.selectedIDs.contains(user.id),
                       // Never after the last row (KA:217).
                       showsSeparator: !hideSeparator && !isLastRow)

        // Region slots receive the SDK `User` (v5's signature); on a seeded store, which has none,
        // they are handed `nil`, as v5's were for a row it could not resolve.
        let raw = sdkUser(user)
        if leadingViewProvider != nil || titleViewProvider != nil
            || subtitleViewProvider != nil || trailingViewProvider != nil {
            cell.applySlots(leading: leadingViewProvider?(raw), title: titleViewProvider?(raw),
                            subtitle: subtitleViewProvider?(raw), trailing: trailingViewProvider?(raw))
        }
        return cell
    }

    open func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: false)
        guard listItemView == nil, sections.indices.contains(indexPath.section),
              sections[indexPath.section].users.indices.contains(indexPath.row),
              let raw = sdkUser(sections[indexPath.section].users[indexPath.row]) else { return }
        // In a selection mode a tap selects and nothing else (K:412–418).
        guard selectionMode == .disabled else { usersStore.select(raw, mode: selectionMode); return }
        click(raw, at: indexPath)
    }

    open func tableView(_ tableView: UITableView,
                        contextMenuConfigurationForRowAt indexPath: IndexPath,
                        point: CGPoint) -> UIContextMenuConfiguration? {
        guard listItemView == nil, sections.indices.contains(indexPath.section),
              sections[indexPath.section].users.indices.contains(indexPath.row),
              let raw = sdkUser(sections[indexPath.section].users[indexPath.row]) else { return nil }
        // The long press is the callback or the menu — the SwiftUI toolkit cannot have both, and
        // the two toolkits keep one rule.
        if hasLongClickHandler {
            onItemLongClick?(raw, indexPath)
            delegate?.onItemLongClick?(user: raw, indexPath: indexPath)
            return nil
        }
        guard let menu = configureMenu(for: raw, indexPath: indexPath) else { return nil }
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in menu }
    }

    /// The options as trailing swipe actions — v5's shape for them (V5:541–575). A full swipe
    /// never fires the first one. None for a row with no options, or a custom row.
    open func tableView(_ tableView: UITableView,
                        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard listItemView == nil, sections.indices.contains(indexPath.section),
              sections[indexPath.section].users.indices.contains(indexPath.row),
              let raw = sdkUser(sections[indexPath.section].users[indexPath.row]) else { return nil }
        let options = configureOptions(for: raw, indexPath: indexPath)
        guard !options.isEmpty else { return nil }
        let actions = options.map { option in
            let action = UIContextualAction(style: option.isDestructive ? .destructive : .normal,
                                            title: option.title) { [weak self] _, _, done in
                option.perform(for: raw, at: indexPath, in: self)
                done(true)
            }
            if let background = option.backgroundColor { action.backgroundColor = background }
            action.image = option.icon?.withTintColor(option.iconTint ?? .white, renderingMode: .alwaysOriginal)
            return action
        }
        let configuration = UISwipeActionsConfiguration(actions: actions)
        configuration.performsFirstActionWithFullSwipe = false
        return configuration
    }

    /// The very bottom asks for the next page (K:170–176).
    open func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell,
                        forRowAt indexPath: IndexPath) {
        guard hasMorePages, indexPath.section == sections.count - 1,
              indexPath.row == sections[indexPath.section].users.count - 1 else { return }
        usersStore.fetchUsers()
    }
}

// MARK: - Search field

extension CometChatUsers: UISearchBarDelegate {
    open func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        onSearch(text: searchText)
    }

    open func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }
}
