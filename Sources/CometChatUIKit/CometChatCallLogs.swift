import UIKit
import CometChatSDK
import CometChatCore

/// **The call log, natively in UIKit.**
///
/// A `UITableView` over the *shared* `CallLogsStore` — the same store, mapper and refresh rules
/// the SwiftUI toolkit uses, so the two cannot disagree about what to show. Its **names are iOS
/// v5's** (`set(callRequestBuilder:)`, `set(trailView:)`, `set(goToCallLogDetail:)`, the fluent
/// builder); rows are Kit values, `ChatCallLog`, where v5 handed over `Any` (plan D12) —
/// `callLogsStore.sdkCallLog(for:)` gives back the Calls SDK's object.
///
/// ```swift
/// let calls = CometChatCallLogs()
///     .set(goToCallLogDetail: { log, _, _ in
///         navigationController?.pushViewController(CometChatCallLogDetails(callLog: log), animated: true)
///     })
/// ```
///
/// * **The call-back button** rings a 1:1 log's counterpart with the log's call type (plan D6),
///   on `CometChatOutgoingCall` — `CometChatCallPresenter`'s when it is started, else presented
///   from this screen. A group log shows the button only when `set(onCallButtonClicked:)` is set
///   (D13), which replaces the default on every row.
/// * **A tap** is `onItemClick`'s. Without one, the counterpart is looked up and handed to
///   `goToCallLogDetail`, as v5 did; a failed lookup is `onError`'s.
/// * **Refresh** is pull-to-refresh, a call ending and a reconnect — never coming back to the
///   screen (ledger CA11). `onError` also hears a failed refresh that keeps the rows (CA8).
@objc(CometChatCallLogs)
open class CometChatCallLogs: CometChatListBase {

    // MARK: - Data

    /// Shared with the SwiftUI toolkit. Inject one to seed state or share it. Not `@objc`.
    public var callLogsStore: CallLogsStore {
        didSet { if isSetUp, oldValue !== callLogsStore { connectStore() } }
    }

    private var logs: [ChatCallLog] = []
    private var hasMorePages = false
    private var isPaginating = false
    private var lookupTask: Task<Void, Never>?
    private(set) var refreshTask: Task<Void, Never>?

    // MARK: - Configuration (v5 names)

    /// The style every new instance starts from a copy of — v5's static default.
    @objc public static var style = CallLogStyle()
    @objc public var style = CometChatCallLogs.style.copied()
    /// v5's row avatar style. Unset values follow the theme.
    @objc public static var avatarStyle = AvatarStyle()
    @objc public var avatarStyle = CometChatCallLogs.avatarStyle.makeCopy() { didSet { reloadIfLoaded() } }
    /// v5's date style: what it sets wins over `style.listItemSubTitle…`.
    @objc public static var dateStyle = DateStyle()
    @objc public var dateStyle = CometChatCallLogs.dateStyle.copied() { didSet { reloadIfLoaded() } }

    /// v5's static default, which each new screen reads through.
    @MainActor
    public static var dateTimeFormatter: (any CometChatDateTimeFormatter)?

    /// The date line's buckets, after `set(datePattern:)` (ledger CA3).
    public var dateTimeFormatter: (any CometChatDateTimeFormatter)? {
        get { dateTimeFormatterValue ?? Self.dateTimeFormatter }
        set { dateTimeFormatterValue = newValue; reloadIfLoaded() }
    }
    private var dateTimeFormatterValue: (any CometChatDateTimeFormatter)?

    /// Hidden by default: the Kotlin View toolkit's behaviour and v5's look (ledger CA52).
    @objc open var hideSeparator = true { didSet { reloadIfLoaded() } }
    /// Kotlin's `setTitleVisibility(false)`: the bar's title is blank.
    @objc open var hideTitle = false { didSet { if isViewLoaded { applyTitle() } } }

    private var onItemClick: ((ChatCallLog) -> Void)?
    private var onItemLongClick: ((ChatCallLog, IndexPath) -> Void)?
    /// The row a long click just ran for, so its release is not also a tap (`didSelectRowAt`).
    var longPressedLog: (id: String, at: Date)?
    private var onCallButtonClicked: ((ChatCallLog) -> Void)?
    private var goToCallLogDetail: ((ChatCallLog, CometChatSDK.User?, CometChatSDK.Group?) -> Void)?
    private var onErrorHandler: ((NSError) -> Void)?
    private var onLoadHandler: (([ChatCallLog]) -> Void)?
    private var onEmptyHandler: (() -> Void)?
    private var onBackHandler: (() -> Void)?
    private var datePattern: ((ChatCallLog) -> String)?

    private var listItemView: ((ChatCallLog) -> UIView)?
    private var leadingViewProvider: ((ChatCallLog) -> UIView)?
    private var titleViewProvider: ((ChatCallLog) -> UIView)?
    private var subtitleViewProvider: ((ChatCallLog) -> UIView)?
    private var trailViewProvider: ((ChatCallLog) -> UIView)?
    private var optionsProvider: ((ChatCallLog) -> [CometChatCallOption])?
    private var addOptionsProvider: ((ChatCallLog) -> [CometChatCallOption])?

    private var callRequestBuilder: CallLogsQuery?
    private var overflowItem: UIBarButtonItem?
    private var baseTitle: String?
    private var appliedBarAppearance = false

    let shimmerView = CallLogsShimmerUIView()
    private let emptyStateView = CallLogsStateUIView(showsRetry: false)
    private let errorStateView = CallLogsStateUIView(showsRetry: true)
    /// v5's 44-pt footer spinner while the next page loads (ledger CA22).
    private let footerView = UIView(frame: CGRect(x: 0, y: 0, width: 0, height: 44))
    let footerSpinner = UIActivityIndicatorView(style: .medium)

    /// The cell class used for rows. Assign a subclass to replace the row wholesale.
    @objc public var listItemCellClass: AnyClass = CometChatCallLogListItem.self {
        didSet { if isViewLoaded { registerCell() } }
    }

    /// The coordinator the call-back rings through — `CallCoordinator.shared` unless a test
    /// injects one.
    var callCoordinator: CallCoordinator?
    var coordinator: CallCoordinator { callCoordinator ?? .shared }
    /// The lookup before `goToCallLogDetail`. Replaced by tests.
    lazy var counterpartLookup: CallCounterpartLookup = .chatSDK

    static let customRowIdentifier = "CometChatCallLogListItem.custom"

    // MARK: - Init

    public init(callLogsStore: CallLogsStore? = nil) {
        self.callLogsStore = callLogsStore ?? CallLogsStore()
        super.init(nibName: nil, bundle: nil)
    }

    /// Objective-C entry point — the common case, with the Kit's own store.
    @objc public convenience override init(nibName: String?, bundle: Bundle?) {
        self.init(callLogsStore: nil)
    }

    /// Storyboard support.
    public required init?(coder: NSCoder) {
        self.callLogsStore = CallLogsStore()
        super.init(coder: coder)
    }

    // MARK: - Lifecycle

    /// **Override point** (v5's `defaultSetup`).
    open override func defaultSetup() {
        // v5's chrome: a large title on the host's navigation bar and no search field (gaps.md
        // CX9). Set before `super`, which lays the table out against it.
        chrome = .navigationBar
        hideSearch = true
        super.defaultSetup()
        baseTitle = title ?? CometChatStrings.callLogsTitle
        applyTitle()
        installStateViews()
        registerCell()
        tableView.separatorStyle = .none          // the cell draws its own (CA52)
        tableView.dataSource = self
        tableView.delegate = self
        footerSpinner.translatesAutoresizingMaskIntoConstraints = false
        footerSpinner.hidesWhenStopped = true
        footerSpinner.accessibilityLabel = CometChatStrings.a11yLoadingCallLogs   // not "…conversations"
        footerSpinner.accessibilityIdentifier = CallLogsAccessibilityID.pagingFooter
        footerView.addSubview(footerSpinner)
        NSLayoutConstraint.activate([
            footerSpinner.centerXAnchor.constraint(equalTo: footerView.centerXAnchor),
            footerSpinner.centerYAnchor.constraint(equalTo: footerView.centerYAnchor),
        ])
        // v5's pull-to-refresh: page one again.
        let refresh = UIRefreshControl()
        refresh.addTarget(self, action: #selector(onRefreshControlTriggered), for: .valueChanged)
        tableView.refreshControl = refresh
        applyBackButton()
        applyBarItems()
        connectStore()
    }

    open override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if hideNavigationBar { navigationController?.setNavigationBarHidden(true, animated: false) }
        navigationController?.navigationBar.prefersLargeTitles = prefersLargeTitles
        applyNavigationBarStyle()
        // No reload here: the list does not refetch when it comes back (ledger CA11).
    }

    /// The store's callbacks, the query, then page one — so page one comes from the
    /// integrator's query (ledger CA1). `start()` is idempotent.
    private func connectStore() {
        callLogsStore.onLoad = { [weak self] loaded in self?.onLoadHandler?(loaded) }
        callLogsStore.onEmpty = { [weak self] in self?.onEmptyHandler?() }
        callLogsStore.onError = { [weak self] error in self?.report(error) }
        showLoadingView()
        observeStore()
        if let callRequestBuilder { callLogsStore.set(query: callRequestBuilder) }
        callLogsStore.start()
    }

    private var isSetUp: Bool { isViewLoaded && tableView.dataSource != nil }
    private func reloadIfLoaded() { if isSetUp { reloadData() } }

    private func registerCell() {
        tableView.register(listItemCellClass, forCellReuseIdentifier: CometChatCallLogListItem.reuseIdentifier)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: Self.customRowIdentifier)
    }

    /// Bridges `@Observable` into UIKit — re-armed after every change, because
    /// `withObservationTracking` fires once.
    private func observeStore() {
        renderState()
        withObservationTracking {
            _ = callLogsStore.state
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeStore() }
        }
    }

    private func applyTitle() {
        let shown = hideTitle ? "" : (baseTitle ?? CometChatStrings.callLogsTitle)
        title = shown
        navigationItem.title = shown
    }

    // MARK: - Bar

    /// Hidden by default (ledger CA55). Shown, it is the Kit's own item rather than the system's
    /// back button, because a tap calls `onBack` and does nothing else; with no handler set it
    /// pops, so the button is never dead (the Groups rule).
    private func applyBackButton() {
        navigationItem.hidesBackButton = true
        guard !hideBackButton else { navigationItem.leftBarButtonItems = nil; return }
        let item = UIBarButtonItem(image: style.backIcon ?? UIImage(systemName: "chevron.backward"),
                                   style: .plain, target: self, action: #selector(backTapped))
        item.tintColor = style.backIconTint ?? style.navigationBarItemsTintColor ?? theme.iconTintPrimary
        item.accessibilityLabel = CometChatStrings.goBack
        item.accessibilityIdentifier = "cometchat.back"
        navigationItem.leftBarButtonItems = [item]
    }

    /// Tinted item by item: on iOS 26 a bar button does not take the bar's tint (traps.md).
    private func applyBarItems() {
        if let item = overflowItem, item.tintColor == nil {
            item.tintColor = style.navigationBarItemsTintColor ?? theme.iconTintPrimary
        }
        navigationItem.rightBarButtonItems = overflowItem.map { [$0] }
    }

    @objc private func backTapped() {
        guard let onBackHandler else {
            navigationController?.popViewController(animated: true)
            return
        }
        onBackHandler()
    }

    // MARK: - Style

    /// **Override point** (v5's `setupStyle`).
    open override func setupStyle() {
        super.setupStyle()
        let background = style.backgroundColor ?? theme.background1
        view.backgroundColor = background
        tableView.backgroundColor = background
        view.layer.borderWidth = style.borderWidth
        view.layer.borderColor = (style.borderColor ?? .clear).cgColor
        view.layer.cornerRadius = style.cornerRadius

        // v5's `CometChatShimmerView`: a `backgroundColor04` base, a `backgroundColor03` band.
        shimmerView.surface = style.shimmerColor ?? theme.background4
        shimmerView.highlight = theme.background3
        // v5's list-base paging spinner, the v4 palette's `accent600` (`ActivityIndicator.swift:31`).
        footerSpinner.color = theme.composerConstant(.messageListSpinner)
        // v5's empty art is an SF Symbol in the neutral tint (V5CL:113); its error art is its own.
        apply(to: emptyStateView,
              image: UIImage(systemName: "phone.fill")?.withRenderingMode(.alwaysTemplate), tint: theme.neutral300,
              title: CometChatStrings.callLogsEmptyTitle, subtitle: CometChatStrings.callLogsEmptySubtitle,
              titleFont: style.emptyTitleTextFont, titleColor: style.emptyTitleTextColor,
              subtitleFont: style.emptySubTitleFont, subtitleColor: style.emptySubTitleTextColor)
        apply(to: errorStateView,
              image: CometChatAsset.errorState.uiImage, tint: nil,
              title: CometChatStrings.callLogsErrorTitle, subtitle: CometChatStrings.callLogsErrorSubtitle,
              titleFont: style.errorTitleTextFont, titleColor: style.errorTitleTextColor,
              subtitleFont: style.errorSubTitleFont, subtitleColor: style.errorSubTitleTextColor)

        let retry = errorStateView.retryButton
        retry.setTitleColor(style.retryButtonTextColor ?? theme.primaryButtonText, for: .normal)
        retry.titleLabel?.font = style.retryButtonTextFont ?? theme.buttonMedium
        retry.backgroundColor = style.retryButtonBackgroundColor ?? theme.primaryButtonBackground
        retry.layer.borderColor = (style.retryButtonBorderColor ?? .clear).cgColor
        retry.layer.borderWidth = style.retryButtonBorderWidth
        retry.layer.cornerRadius = style.retryButtonCornerRadius >= 0 ? style.retryButtonCornerRadius : 8

        if isViewLoaded, tableView.dataSource != nil { applyBackButton(); applyBarItems() }
        applyNavigationBarStyle()
    }

    private func apply(to view: CallLogsStateUIView, image: UIImage?, tint: UIColor?,
                       title: String, subtitle: String,
                       titleFont: UIFont?, titleColor: UIColor?,
                       subtitleFont: UIFont?, subtitleColor: UIColor?) {
        view.imageView.image = image
        if let tint { view.imageView.tintColor = tint }
        view.titleLabel.text = title
        view.titleLabel.font = titleFont ?? theme.heading4Bold                    // V5CLS:86, 66
        view.titleLabel.textColor = titleColor ?? theme.textPrimary
        view.subtitleLabel.text = subtitle
        view.subtitleLabel.font = subtitleFont ?? theme.bodyRegular
        view.subtitleLabel.textColor = subtitleColor ?? theme.textSecondary
    }

    /// The navigation bar's own colours — v5's `styleNavigationBar()`, through the one glass gate
    /// (`CometChatGroups.navigationBarFill`). A `toolbarSeparatorColor` draws the bar's bottom line
    /// in it, through this screen's own bar appearance.
    @objc open func applyNavigationBarStyle() {
        let fill = Self.navigationBarFill(style: style, theme: theme,
                                          reduceTransparency: UIAccessibility.isReduceTransparencyEnabled)
        var title: [NSAttributedString.Key: Any] = [.foregroundColor: style.titleColor ?? theme.textPrimary]
        if let font = style.titleFont { title[.font] = font }
        var large: [NSAttributedString.Key: Any] = [.foregroundColor: style.largeTitleColor ?? theme.textPrimary]
        if let font = style.largeTitleFont { large[.font] = font }
        if let separator = style.toolbarSeparatorColor {
            let appearance = UINavigationBarAppearance()
            appearance.configureWithDefaultBackground()
            if let fill { appearance.backgroundColor = fill }
            appearance.shadowColor = separator
            appearance.titleTextAttributes = title
            appearance.largeTitleTextAttributes = large
            navigationItem.standardAppearance = appearance
            navigationItem.scrollEdgeAppearance = appearance
            appliedBarAppearance = true
        } else if appliedBarAppearance {
            // Only what this screen set is taken back; a host's own appearance stays.
            navigationItem.standardAppearance = nil
            navigationItem.scrollEdgeAppearance = nil
            appliedBarAppearance = false
        }
        guard let bar = navigationController?.navigationBar else { return }
        if let fill { bar.barTintColor = fill }
        bar.tintColor = style.navigationBarItemsTintColor ?? theme.iconTintPrimary
        bar.titleTextAttributes = title
        bar.largeTitleTextAttributes = large
    }

    /// The bar's fill, or `nil` to leave the bar to the system. The only place this screen asks
    /// whether the bar is Liquid Glass.
    static func navigationBarFill(style: CallLogStyle, theme: CometChatUIKitTheme,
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
        emptyStateView.accessibilityIdentifier = "cometchat.callLogs.empty"
        errorStateView.accessibilityIdentifier = "cometchat.callLogs.error"
        // Retry starts again from page one (ledger CA7).
        errorStateView.onRetry = { [weak self] in self?.callLogsStore.retry() }
        hideStateViews()
    }

    /// **Override point.** v5's `StateView` look; a view given to `set(emptyView:)` wins.
    open override func showEmptyView() {
        hideStateViews()
        UIAccessibility.post(notification: .announcement, argument: CometChatStrings.a11yNoCallLogs)
        guard !disableEmptyState else { return }
        if let customEmptyView { customEmptyView.isHidden = false } else { emptyStateView.isHidden = false }
    }

    /// **Override point.**
    open override func showErrorView() {
        hideStateViews()
        UIAccessibility.post(notification: .announcement, argument: CometChatStrings.a11yErrorLoadingCallLogs)
        guard !hideErrorView else { return }
        if let customErrorView { customErrorView.isHidden = false } else { errorStateView.isHidden = false }
    }

    /// **Override point.** A shimmer list, not a spinner (V5SH; gaps.md CX10).
    open override func showLoadingView() {
        hideStateViews()
        // Android announces loading whenever it starts, outside its visibility check (K:449).
        UIAccessibility.post(notification: .announcement, argument: CometChatStrings.a11yLoadingCallLogs)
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
        switch callLogsStore.state {
        case .loading:
            show([], more: false, paginating: false)
            showLoadingView()
        case .populated(let list, let more):
            hideStateViews()
            show(list, more: more, paginating: false)
        case .paginating(let list):
            hideStateViews()
            show(list, more: false, paginating: true)
        case .empty:
            show([], more: false, paginating: false)
            showEmptyView()
        case .error:
            show([], more: false, paginating: false)
            showErrorView()
        }
    }

    private func show(_ list: [ChatCallLog], more: Bool, paginating: Bool) {
        logs = list
        hasMorePages = more
        if paginating != isPaginating || tableView.tableFooterView == nil {
            isPaginating = paginating
            if paginating { footerSpinner.startAnimating() } else { footerSpinner.stopAnimating() }
            tableView.tableFooterView = paginating ? footerView : UIView(frame: .zero)
        }
        reloadData()
    }

    private func report(_ error: CometChatError) {
        onErrorHandler?(error.callNSError)
    }

    /// The date line, from Core's mapper: the pattern, then the formatter, then the default.
    func dateText(for log: ChatCallLog) -> String {
        CallLogsText.date(for: log, pattern: datePattern, formatter: dateTimeFormatter)
    }

    /// Plan D13: a group log's button only when someone handles its tap.
    func showsCallButton(for log: ChatCallLog) -> Bool {
        !log.isGroupCall || onCallButtonClicked != nil
    }

    // MARK: - Taps

    /// The call-back button: `onCallButtonClicked` when set. Otherwise a 1:1 log rings its
    /// counterpart with the log's call type through the coordinator, as the call buttons' calls
    /// go (plan D6) — never a group log, whose button only the handler shows (D13).
    func callBack(_ log: ChatCallLog) {
        if let onCallButtonClicked { onCallButtonClicked(log); return }
        guard !log.isGroupCall else { return }
        let party = log.counterpart
        let user = CometChatSDK.User(uid: party.id, name: party.name)
        user.avatar = party.avatarURL?.absoluteString
        let coordinator = self.coordinator
        let ringing = coordinator.placeCall(to: user, kind: log.kind)
        CallScreenPresentation.present(from: self, coordinator: coordinator) {
            CometChatOutgoingCall(ringing: ringing, coordinator: coordinator)
        }
    }

    /// A row tap: `onItemClick`, else v5's lookup and then `goToCallLogDetail`. One lookup at a
    /// time, as v5 held taps off while it ran.
    private func itemTapped(_ log: ChatCallLog) {
        if let onItemClick { onItemClick(log); return }
        guard let goToCallLogDetail, lookupTask == nil else { return }
        let party = log.counterpart
        let lookup = counterpartLookup
        lookupTask = Task { [weak self] in
            if party.isGroup {
                switch await lookup.lookUpGroup(party.id) {
                case .success(let group): goToCallLogDetail(log, nil, group)
                case .failure(let error): self?.report(error)
                }
            } else {
                switch await lookup.lookUpUser(party.id) {
                case .success(let user): goToCallLogDetail(log, user, nil)
                case .failure(let error): self?.report(error)
                }
            }
            self?.lookupTask = nil
        }
    }

    /// Waits for a tap's lookup — for tests.
    func waitForLookup() async { await lookupTask?.value }

    // MARK: - Options

    /// **Override point.** `options` replaces the row's options; `add(options:)` adds to the
    /// default, which is empty — so `options` wins when both are set, as the call log's Kotlin does
    /// (K:352-358; ledger CA54).
    open func configureOptions(for log: ChatCallLog, indexPath: IndexPath) -> [CometChatCallOption] {
        optionsProvider?(log) ?? addOptionsProvider?(log) ?? []
    }

    /// **Override point.** The long-press menu, built from the same options the swipe shows.
    open func configureMenu(for log: ChatCallLog, indexPath: IndexPath) -> UIMenu? {
        let options = configureOptions(for: log, indexPath: indexPath)
        guard !options.isEmpty else { return nil }
        return UIMenu(children: options.map { option in
            UIAction(title: option.title ?? "", image: option.icon,
                     attributes: option.isDestructive ? .destructive : []) { _ in
                option.onClick?(log, indexPath)
            }
        })
    }

    /// **Override point** (v5's). Pull-to-refresh loads page one again.
    @objc open func onRefreshControlTriggered() {
        refreshTask = Task { @MainActor [weak self] in
            await self?.callLogsStore.refresh()
            self?.tableView.refreshControl?.endRefreshing()
        }
    }
}

// MARK: - Fluent configuration (v5's shape, with the Kotlin View toolkit's additions)

extension CometChatCallLogs {

    /// A row tap. Replaces the lookup and `goToCallLogDetail`.
    @discardableResult
    public func set(onItemClick: ((ChatCallLog) -> Void)?) -> Self {
        self.onItemClick = onItemClick; return self
    }

    /// A long press. Replaces the options menu.
    @discardableResult
    public func set(onItemLongClick: ((ChatCallLog, IndexPath) -> Void)?) -> Self {
        self.onItemLongClick = onItemLongClick; return self
    }

    /// The call-back button, on every row — group rows included, which show it only when this
    /// is set (plan D13). Replaces the default ring (D6).
    @discardableResult
    public func set(onCallButtonClicked: ((ChatCallLog) -> Void)?) -> Self {
        self.onCallButtonClicked = onCallButtonClicked; reloadIfLoaded(); return self
    }

    /// v5's navigation hook: a row tap with no `onItemClick` looks the counterpart up, then calls
    /// this with the user for a 1:1 log or the group for a group log.
    @discardableResult
    public func set(goToCallLogDetail: ((ChatCallLog, CometChatSDK.User?, CometChatSDK.Group?) -> Void)?) -> Self {
        self.goToCallLogDetail = goToCallLogDetail; return self
    }

    /// Every failure: a page, a refresh that kept its rows (ledger CA8), a tap's lookup.
    @discardableResult
    @objc public func set(onError: ((NSError) -> Void)?) -> Self {
        self.onErrorHandler = onError; return self
    }

    /// The rows, each time a page or a refresh lands with some.
    @discardableResult
    public func set(onLoad: @escaping ([ChatCallLog]) -> Void) -> Self {
        self.onLoadHandler = onLoad; return self
    }

    @discardableResult
    @objc public func set(onEmpty: @escaping () -> Void) -> Self {
        self.onEmptyHandler = onEmpty; return self
    }

    @discardableResult
    @objc public func set(onBack: @escaping () -> Void) -> Self {
        self.onBackHandler = onBack; return self
    }

    /// What every page comes from, the first included (ledger CA1). A value, so the Kit never
    /// changes yours (CA2). Set after the screen has loaded, the list starts again with it.
    @discardableResult
    public func set(callRequestBuilder: CallLogsQuery) -> Self {
        self.callRequestBuilder = callRequestBuilder
        if isSetUp { callLogsStore.set(query: callRequestBuilder) }
        return self
    }

    /// The date line, written by the host. Wins over `dateTimeFormatter` (ledger CA3).
    @discardableResult
    public func set(datePattern: @escaping (ChatCallLog) -> String) -> Self {
        self.datePattern = datePattern; reloadIfLoaded(); return self
    }

    /// Row actions, drawn as trailing swipe actions and as the long-press menu.
    @discardableResult
    public func set(options: ((ChatCallLog) -> [CometChatCallOption])?) -> Self {
        optionsProvider = options; return self
    }

    /// More row actions, shown after `options`.
    @discardableResult
    public func add(options: ((ChatCallLog) -> [CometChatCallOption])?) -> Self {
        addOptionsProvider = options; return self
    }

    /// The whole row.
    @discardableResult
    public func set(listItemView: ((ChatCallLog) -> UIView)?) -> Self {
        self.listItemView = listItemView; reloadIfLoaded(); return self
    }

    /// Replaces the avatar.
    @discardableResult
    public func set(leadingView: ((ChatCallLog) -> UIView)?) -> Self {
        leadingViewProvider = leadingView; reloadIfLoaded(); return self
    }

    /// Replaces the name.
    @discardableResult
    public func set(titleView: ((ChatCallLog) -> UIView)?) -> Self {
        titleViewProvider = titleView; reloadIfLoaded(); return self
    }

    /// Replaces the direction icon and the date.
    @discardableResult
    public func set(subtitleView: ((ChatCallLog) -> UIView)?) -> Self {
        subtitleViewProvider = subtitleView; reloadIfLoaded(); return self
    }

    /// v5's name for the trailing slot. Replaces the call-back button.
    @discardableResult
    public func set(trailView: ((ChatCallLog) -> UIView)?) -> Self {
        trailViewProvider = trailView; reloadIfLoaded(); return self
    }

    @discardableResult
    @objc public func set(title: String) -> Self {
        baseTitle = title
        if isViewLoaded { applyTitle() } else { self.title = title }
        return self
    }

    @discardableResult
    @objc public func set(style: CallLogStyle) -> Self {
        self.style = style; refreshStyle(); return self
    }

    /// Re-applies the style.
    @objc public func refreshStyle() {
        guard isViewLoaded else { return }
        setupStyle(); reloadIfLoaded()
    }

    /// Kotlin's `refreshCallLogs()`: page one again, replacing the rows when it lands.
    @objc public func refreshCallLogs() {
        refreshTask = Task { @MainActor [weak self] in await self?.callLogsStore.refresh() }
    }

    /// The navigation bar's trailing item — the Groups precedent for Kotlin's `setOverflowMenu`.
    @discardableResult
    @objc public func setOverflowMenu(_ item: UIBarButtonItem?) -> Self {
        overflowItem = item
        if isViewLoaded { applyBarItems() }
        return self
    }

    @objc public func getOverflowMenu() -> UIBarButtonItem? { overflowItem }
}

// MARK: - Table view

extension CometChatCallLogs: UITableViewDataSource, UITableViewDelegate {

    open func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        logs.count
    }

    open func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let log = logs[indexPath.row]

        // A whole custom row wins outright, in a reused cell of its own.
        if let listItemView {
            let cell = tableView.dequeueReusableCell(withIdentifier: Self.customRowIdentifier, for: indexPath)
            cell.contentView.subviews.forEach { $0.removeFromSuperview() }
            cell.selectionStyle = .none
            cell.backgroundColor = .clear
            let custom = listItemView(log)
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

        let dequeued = tableView.dequeueReusableCell(withIdentifier: CometChatCallLogListItem.reuseIdentifier,
                                                     for: indexPath)
        guard let cell = dequeued as? CometChatCallLogListItem else { return dequeued }
        cell.configure(with: log, dateText: dateText(for: log), style: style, dateStyle: dateStyle,
                       avatarStyle: avatarStyle, theme: theme, showsCallButton: showsCallButton(for: log),
                       // Never after the last row (the Kotlin adapter's rule).
                       showsSeparator: !hideSeparator && indexPath.row < logs.count - 1)
        cell.applySlots(leading: leadingViewProvider?(log), title: titleViewProvider?(log),
                        subtitle: subtitleViewProvider?(log), trailing: trailViewProvider?(log))
        cell.onCallBackTapped = { [weak self] in self?.callBack(log) }
        return cell
    }

    open func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: false)
        guard indexPath.row < logs.count else { return }
        let log = logs[indexPath.row]
        // The selection a long press's release delivers is not a tap: the long click consumed
        // the press, as Android's does. Any selection clears the mark.
        defer { longPressedLog = nil }
        if let pressed = longPressedLog, pressed.id == log.id,
           Date().timeIntervalSince(pressed.at) < Self.longPressReleaseWindow { return }
        itemTapped(log)
    }

    /// How long a long press waits for its release's selection.
    static let longPressReleaseWindow: TimeInterval = 10

    /// A long press: the handler when one is set, **and** the options menu when there are any — the
    /// call log's Kotlin calls both (K:312-315). (The Groups list's handler replaces its menu, GR14.)
    open func tableView(_ tableView: UITableView,
                        contextMenuConfigurationForRowAt indexPath: IndexPath,
                        point: CGPoint) -> UIContextMenuConfiguration? {
        guard indexPath.row < logs.count else { return nil }
        let log = logs[indexPath.row]
        let menu = configureMenu(for: log, indexPath: indexPath)
        if let onItemLongClick {
            // With no menu the release would select the row; `didSelectRowAt` skips it.
            if menu == nil { longPressedLog = (log.id, Date()) }
            onItemLongClick(log, indexPath)
        }
        guard let menu else { return nil }
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in menu }
    }

    /// The same options as trailing swipe actions — v5's place for them — and none at all on a
    /// row without options (ledger CA54). A full swipe never fires the first one.
    open func tableView(_ tableView: UITableView,
                        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath)
    -> UISwipeActionsConfiguration? {
        guard indexPath.row < logs.count else { return nil }
        let log = logs[indexPath.row]
        let options = configureOptions(for: log, indexPath: indexPath)
        guard !options.isEmpty else { return nil }
        let actions = options.map { option -> UIContextualAction in
            let action = UIContextualAction(style: option.isDestructive ? .destructive : .normal,
                                            title: option.title) { _, _, done in
                option.onClick?(log, indexPath)
                done(true)
            }
            action.image = option.icon.map { icon in option.iconTint.map { icon.withTintColor($0) } ?? icon }
            if let background = option.backgroundColor { action.backgroundColor = background }
            return action
        }
        let configuration = UISwipeActionsConfiguration(actions: actions)
        configuration.performsFirstActionWithFullSwipe = false
        return configuration
    }

    /// Pagination, the UIKit way: the last row about to appear, while there is more (CA53).
    open func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell,
                        forRowAt indexPath: IndexPath) {
        guard hasMorePages, indexPath.row == logs.count - 1 else { return }
        Task { @MainActor in await callLogsStore.fetchNext() }
    }
}
