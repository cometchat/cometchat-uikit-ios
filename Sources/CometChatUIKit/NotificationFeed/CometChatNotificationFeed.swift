import UIKit
import CometChatSDK
import CometChatCore
import CometChatCardsSwift

/// **The native UIKit notification feed** — a real view controller over a plain table, driving the
/// same `NotificationFeedStore` as the SwiftUI toolkit (notificationfeed/plan.md §7).
///
/// v5's names, v5's fluent `set(…)`, `@objc` throughout and v5's `open` override points
/// (`Components/Notification Feed/`, "V5F"); the behaviour is the Kotlin View toolkit's: chips
/// above the list, delivered on fetch, read after a second on screen, a polled "All" badge, a
/// footer that retries a failed page, Retry on the error state.
///
/// ```swift
/// let feed = CometChatNotificationFeed()
///     .set(onItemClick: { item in open(item) })
/// navigationController?.pushViewController(feed, animated: true)
/// ```
@objc(CometChatNotificationFeed)
@MainActor
open class CometChatNotificationFeed: CometChatListBase {

    // MARK: - Data

    /// v5's name over the shared store. Not `@objc` — an `@Observable` Swift class.
    public internal(set) var viewModel: NotificationFeedStore

    /// What the table shows — the store's rows as last rendered.
    public internal(set) var rows: [ChatNotificationFeedItem] = []

    // MARK: - Configuration (v5's names, V5F `:13-20`)

    /// The style every new instance starts from a copy of — v5's static default.
    @objc public static var style = NotificationFeedStyle()
    /// Per instance.
    @objc public lazy var style: NotificationFeedStyle = CometChatNotificationFeed.style.copied()

    /// The chip rail (V5F `:16`).
    @objc open var showFilterChips = true { didSet { if isViewLoaded { applyChipRail() } } }
    /// The system back button beside the title, when there is something to pop (V5F `:17`; NF-D7).
    @objc open var showBackButton = true { didSet { if isViewLoaded { applyHeader() } } }
    /// The cards' theme: `"auto"`, `"light"` or `"dark"` (V5F `:18`).
    @objc open var cardThemeMode = "auto" { didSet { if isViewLoaded { tableView.reloadData() } } }
    /// The header's text. Default "Notifications".
    @objc open var feedTitle = CometChatStrings.notifications { didSet { if isViewLoaded { applyHeader() } } }

    /// The rows' time text — v5's `dateTimeFormatter` buckets; unset is the Kit's relative default.
    public static var dateTimeFormatter: (any CometChatDateTimeFormatter)?
    public lazy var dateTimeFormatter: (any CometChatDateTimeFormatter)? = CometChatNotificationFeed.dateTimeFormatter

    /// The cell class used for rows. Assign a subclass to replace the row wholesale.
    @objc public var listItemCellClass: AnyClass = NotificationFeedItemCell.self {
        didSet { if isViewLoaded { registerCells() } }
    }

    var onItemClick: ((NotificationFeedItem) -> Void)?
    var onActionClick: ((NotificationFeedItem, CometChatCardActionEvent) -> Void)?
    var onError: ((CometChatException) -> Void)?
    var feedRequestBuilder: NotificationFeedRequest.NotificationFeedRequestBuilder?
    var categoriesRequestBuilder: NotificationCategoriesRequest.NotificationCategoriesRequestBuilder?

    // MARK: - Internals

    let chipsView = NotificationFeedFilterChipsView()
    /// The rail's colour from the top of the screen down to the rail — as SwiftUI's rail background
    /// reaches into the top safe area. On Liquid Glass the bar has no fill of its own, so the header
    /// shows through it in v5's `headerBackgroundColor` (V5F `:86`, `:134`), not the list's colour.
    let railBackdrop = UIView()
    let shimmerView = NotificationFeedShimmerView()
    let emptyStateView = NotificationFeedStateView()
    let errorStateView = NotificationFeedStateView()
    let footerView = NotificationFeedFooterView(frame: CGRect(x: 0, y: 0, width: 0, height: 120))
    let titleLabel = UILabel()
    /// The chip rail's height (V5CH `:58`).
    static let chipRailHeight: CGFloat = 50
    /// The list's top padding (CL `:66`, `contentPadding(top = 4.dp)`).
    static let listTopPadding: CGFloat = 4
    /// Everything under the rail: the state views centre in it. Its top is the rail's bottom, or the
    /// safe area's top when the rail is hidden.
    let contentGuide = UILayoutGuide()
    private var contentTopUnderRail: NSLayoutConstraint?
    private var contentTopAtSafeArea: NSLayoutConstraint?
    private var lastRenderedState: NotificationFeedUIState?
    private var isSetUp: Bool { isViewLoaded && tableView.dataSource != nil }

    // MARK: - Init

    /// - Parameter viewModel: a store to drive this screen — a seeded one renders its fixture and
    ///   never fetches; `nil` creates one.
    public init(viewModel: NotificationFeedStore? = nil) {
        self.viewModel = viewModel ?? NotificationFeedStore()
        super.init(nibName: nil, bundle: nil)
    }

    /// v5's `init()` (V5F `:34`).
    @objc public convenience init() {
        self.init(viewModel: nil)
    }

    /// Storyboard support.
    public required init?(coder: NSCoder) {
        self.viewModel = NotificationFeedStore()
        super.init(coder: coder)
    }

    // MARK: - Lifecycle

    open override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.navigationBar.prefersLargeTitles = false
        navigationItem.largeTitleDisplayMode = .never
        applyNavigationBarStyle()
    }

    /// **Override point** (v5's `defaultSetup`, V5F `:97-115`).
    open override func defaultSetup() {
        chrome = .navigationBar
        prefersLargeTitles = false
        hideSearch = true
        hideBackButton = !showBackButton
        super.defaultSetup()
        tableView.separatorStyle = .none
        tableView.sectionHeaderTopPadding = 0
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 220
        tableView.allowsSelection = true
        let refresh = UIRefreshControl()
        refresh.addTarget(self, action: #selector(onRefreshControlTriggered), for: .valueChanged)
        tableView.refreshControl = refresh
        footerView.retryControl.addTarget(self, action: #selector(retryPagination), for: .touchUpInside)
        errorStateView.retryButton.addTarget(self, action: #selector(retry), for: .touchUpInside)
        registerCells()
        tableView.dataSource = self
        tableView.delegate = self
        installChipRail()
        installStateViews()
        view.bringSubviewToFront(railBackdrop)
        view.bringSubviewToFront(chipsView)
        applyHeader()
        setupStyle()
        showLoadingView()
        setupViewModel()
        viewModel.start()
    }

    /// **Override point**: the store's observation — re-armed after every change, because
    /// `withObservationTracking` fires once.
    @objc open func setupViewModel() {
        observeStore()
    }

    private func observeStore() {
        renderCurrentState()
        withObservationTracking {
            _ = viewModel.uiState
            _ = viewModel.filterChips
            _ = viewModel.activeCategory
            _ = viewModel.isLoadingMore
            _ = viewModel.isPaginationError
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeStore() }
        }
    }

    /// **Override point** (v5's): the cells.
    @objc open func registerCells() {
        tableView.register(listItemCellClass, forCellReuseIdentifier: NotificationFeedItemCell.identifier)
    }

    /// **Override point** (v5's, V5F `:257-260`): pull-to-refresh — the first page again; the
    /// categories are not refetched (NF-B5).
    @objc open func onRefreshControlTriggered() {
        Task { [weak self] in
            await self?.viewModel.refresh()
            self?.tableView.refreshControl?.endRefreshing()
        }
    }

    /// **Override point**: the table, re-read from the store.
    @objc open func reloadData() {
        rows = viewModel.uiState.items
        tableView.reloadData()
    }

    @objc func retry() { viewModel.fetchInitialItems() }
    @objc func retryPagination() { viewModel.fetchNextPage() }

    // MARK: - Header

    /// v5's leading 24-bold title, the bar's own title cleared (V5F `:67-94`); the system back
    /// button beside it when `showBackButton` and there is something to pop.
    private func applyHeader() {
        title = feedTitle
        navigationItem.title = ""
        titleLabel.text = feedTitle
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.accessibilityTraits = .header
        titleLabel.accessibilityIdentifier = "cometchat.notificationFeed.title"
        let item = UIBarButtonItem(customView: titleLabel)
        if #available(iOS 26.0, *) { item.hidesSharedBackground = true }
        navigationItem.leftBarButtonItem = item
        navigationItem.leftItemsSupplementBackButton = true
        navigationItem.hidesBackButton = !showBackButton
    }

    // MARK: - Style

    /// **Override point** (v5's `setupStyle`).
    open override func setupStyle() {
        super.setupStyle()
        let background = style.backgroundColor ?? theme.background2
        view.backgroundColor = style.headerBackgroundColor ?? theme.background1
        railBackdrop.backgroundColor = style.headerBackgroundColor ?? theme.background1
        tableView.backgroundColor = background
        view.layer.borderWidth = style.borderWidth
        view.layer.borderColor = (style.borderColor ?? .clear).cgColor
        view.layer.cornerRadius = style.cornerRadius
        view.clipsToBounds = style.cornerRadius > 0
        titleLabel.font = style.titleFont ?? theme.heading1Bold
        titleLabel.textColor = style.titleColor ?? theme.textPrimary
        navigationItem.leftBarButtonItem?.tintColor = style.navigationBarItemsTintColor ?? theme.iconTintPrimary
        shimmerView.backgroundColor = background
        shimmerView.apply(card: theme.background1, border: theme.strokeLight, bar: theme.background3)

        for (state, title, subtitle, titleFont, titleColor, subtitleFont, subtitleColor) in [
            (emptyStateView, CometChatStrings.notificationFeedEmptyTitle, CometChatStrings.notificationFeedEmptySubtitle,
             style.emptyTitleTextFont, style.emptyTitleTextColor, style.emptySubTitleFont, style.emptySubTitleTextColor),
            (errorStateView, CometChatStrings.errorConversationsTitle,
             CometChatStrings.looksLikeSomethingWentWrongPleaseTryAgain,
             style.errorTitleTextFont, style.errorTitleTextColor, style.errorSubTitleFont, style.errorSubTitleTextColor),
        ] {
            state.backgroundColor = background
            state.titleLabel.text = title
            state.titleLabel.font = titleFont ?? theme.heading3Bold
            state.titleLabel.textColor = titleColor ?? theme.textPrimary
            state.subtitleLabel.text = subtitle
            state.subtitleLabel.font = subtitleFont ?? theme.bodyRegular
            state.subtitleLabel.textColor = subtitleColor ?? theme.textSecondary
        }
        emptyStateView.accessibilityIdentifier = "cometchat.notificationFeed.empty"
        errorStateView.accessibilityIdentifier = "cometchat.notificationFeed.error"
        let retry = errorStateView.retryButton
        retry.isHidden = false
        var config = retry.configuration ?? .plain()
        config.baseForegroundColor = style.retryButtonTextColor ?? theme.primaryButtonText
        config.background.backgroundColor = style.retryButtonBackgroundColor ?? theme.primary
        config.background.cornerRadius = style.retryButtonCornerRadius
        config.background.strokeColor = style.retryButtonBorderColor
        config.background.strokeWidth = style.retryButtonBorderWidth
        let font = style.retryButtonTextFont ?? theme.buttonMedium
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var a = attributes; a.font = font; return a
        }
        retry.configuration = config

        chipsView.style = style
        chipsView.theme = theme
        chipsView.render()
        applyNavigationBarStyle()
        if isSetUp { tableView.reloadData() }
    }

    /// The bar's colours on the fallback path; on Liquid Glass the bar is the system's.
    @objc open func applyNavigationBarStyle() {
        guard let bar = navigationController?.navigationBar else { return }
        let isMaterial = GlassRendering.isMaterial(renderPath: theme.renderPath,
                                                   reduceTransparency: UIAccessibility.isReduceTransparencyEnabled)
        if let fill = style.navigationBarTintColor ?? (isMaterial ? nil : (style.headerBackgroundColor ?? theme.background1)) {
            bar.barTintColor = fill
        }
    }

    // MARK: - Chip rail

    /// Under the bar, above every state (NF-D13): pinned to the safe area's top. The table keeps
    /// the base's layout and scrolls under the rail by its own `contentInset`; the state views
    /// centre in ``contentGuide``. The safe area is left alone — a host may set
    /// `additionalSafeAreaInsets` itself.
    private func installChipRail() {
        railBackdrop.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(railBackdrop)
        chipsView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(chipsView)
        view.addLayoutGuide(contentGuide)
        contentTopUnderRail = contentGuide.topAnchor.constraint(equalTo: chipsView.bottomAnchor)
        contentTopAtSafeArea = contentGuide.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor)
        NSLayoutConstraint.activate([
            chipsView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            chipsView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            chipsView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            chipsView.heightAnchor.constraint(equalToConstant: Self.chipRailHeight),
            railBackdrop.topAnchor.constraint(equalTo: view.topAnchor),
            railBackdrop.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            railBackdrop.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            railBackdrop.bottomAnchor.constraint(equalTo: chipsView.bottomAnchor),
            contentGuide.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            contentGuide.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            contentGuide.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
        ])
        chipsView.onChipSelected = { [weak self] category in self?.viewModel.switchCategory(category) }
        applyChipRail()
    }

    private func applyChipRail() {
        let shown = showFilterChips && !viewModel.filterChips.isEmpty
        chipsView.isHidden = !shown
        railBackdrop.isHidden = !shown
        contentTopAtSafeArea?.isActive = !shown
        contentTopUnderRail?.isActive = shown
        let top = (shown ? Self.chipRailHeight : 0) + Self.listTopPadding
        if tableView.contentInset.top != top {
            // A table at its top stays there: a new inset alone leaves the offset where it was, so
            // the first row would start under the rail.
            let atTop = tableView.contentOffset.y <= -tableView.adjustedContentInset.top + 0.5
            tableView.contentInset.top = top
            tableView.verticalScrollIndicatorInsets.top = top - Self.listTopPadding
            if atTop { tableView.contentOffset.y = -tableView.adjustedContentInset.top }
        }
        chipsView.update(viewModel.filterChips)
    }

    // MARK: - State views

    private func installStateViews() {
        shimmerView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(shimmerView)
        NSLayoutConstraint.activate([
            shimmerView.topAnchor.constraint(equalTo: contentGuide.topAnchor),
            shimmerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            shimmerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            shimmerView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        for state in [emptyStateView, errorStateView] {
            state.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(state)
            NSLayoutConstraint.activate([
                state.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                state.centerYAnchor.constraint(equalTo: contentGuide.centerYAnchor),
                state.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 1 / 1.5),
            ])
        }
        hideStateViews()
    }

    /// **Override point** (v5's): "Nothing here yet"; a view given to `set(emptyView:)` wins.
    open override func showEmptyView() {
        hideStateViews()
        guard !disableEmptyState else { return }
        if let customEmptyView { customEmptyView.isHidden = false } else { emptyStateView.isHidden = false }
    }

    /// **Override point** (v5's): "Oops!" with Android's Retry.
    open override func showErrorView() {
        hideStateViews()
        guard !hideErrorView else { return }
        if let customErrorView { customErrorView.isHidden = false } else { errorStateView.isHidden = false }
    }

    /// **Override point** (v5's): the four shimmer cards (NF-D8).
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

    /// The one place `NotificationFeedUIState` becomes UI, and where `onError` fires — once per
    /// entry into the error state (KF `:351-357`).
    open override func renderCurrentState() {
        guard isSetUp else { return }
        applyChipRail()
        let state = viewModel.uiState
        let isNew = state != lastRenderedState
        lastRenderedState = state
        switch state {
        case .loading:
            rows = []
            tableView.reloadData()
            showLoadingView()
        case .content:
            hideStateViews()
            reloadData()
        case .empty:
            rows = []
            tableView.reloadData()
            showEmptyView()
        case .error(let error):
            rows = []
            tableView.reloadData()
            showErrorView()
            if isNew { onError?(CometChatException(errorCode: error.code, errorDescription: error.message)) }
        }
        renderFooter()
    }

    private func renderFooter() {
        let loading = viewModel.isLoadingMore, error = viewModel.isPaginationError
        footerView.show(loading: loading, error: error, theme: theme)
        let wanted: UIView? = (loading || error) && !rows.isEmpty ? footerView : nil
        if tableView.tableFooterView !== wanted { tableView.tableFooterView = wanted }
    }

    /// The row's time — `nil` when `sentAt` is unset.
    func timeText(for item: ChatNotificationFeedItem) -> String? {
        guard let sentAt = item.sentAt else { return nil }
        return ConversationDateText.string(for: sentAt, formatter: dateTimeFormatter)
    }

    var resolvedCardThemeMode: CometChatCardThemeMode {
        switch cardThemeMode.lowercased() {
        case "light": .light
        case "dark": .dark
        default: .auto
        }
    }
}

// MARK: - Table

extension CometChatNotificationFeed: UITableViewDataSource, UITableViewDelegate {

    open func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        rows.count
    }

    open func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: NotificationFeedItemCell.identifier, for: indexPath)
        guard let feedCell = cell as? NotificationFeedItemCell, indexPath.row < rows.count else { return cell }
        let item = rows[indexPath.row]
        feedCell.configure(with: item, activeCategory: viewModel.activeCategory, timeText: timeText(for: item),
                           style: style, theme: theme, cardThemeMode: resolvedCardThemeMode)
        feedCell.onCardAction = { [weak self] event in
            guard let self, let raw = self.viewModel.sdkItem(for: item.id) else { return }
            self.onActionClick?(raw, event)
        }
        feedCell.onContentSizeChanged = { [weak tableView] in
            UIView.performWithoutAnimation { tableView?.performBatchUpdates(nil) }
        }
        return feedCell
    }

    open func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: false)
        guard indexPath.row < rows.count, let raw = viewModel.sdkItem(for: rows[indexPath.row].id) else { return }
        onItemClick?(raw)
    }

    /// On screen: the read dwell starts; within three rows of the end, the next page
    /// (KF `:330-341`).
    open func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        guard indexPath.row < rows.count else { return }
        viewModel.onItemBecameVisible(rows[indexPath.row])
        if indexPath.row >= rows.count - 3 { viewModel.fetchNextPage() }
    }

    /// Off screen: the dwell no longer counts. The cell's own item, not the index — the rows may
    /// have changed under it.
    open func tableView(_ tableView: UITableView, didEndDisplaying cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        guard let item = (cell as? NotificationFeedItemCell)?.item else { return }
        viewModel.onItemBecameHidden(item)
    }
}
