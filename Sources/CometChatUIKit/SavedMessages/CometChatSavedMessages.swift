import UIKit
import CometChatSDK
import CometChatCore

/// **The native UIKit Saved Messages screen** — a real view controller over a plain table, driving
/// the same `SavedMessagesStore` as the SwiftUI toolkit (savedmessages/CometChatUIKit.md).
///
/// v5's names, v5's fluent `set(…)`, `@objc` throughout and v5's `open` override points; the
/// behaviour is the Kotlin View toolkit's: the first load once per instance (SM-SV19), a pushed
/// screen with an inline "Saved Messages", no search, no refresh, unsave by v5's trailing swipe
/// only (§6.1 A13), a silent unsave failure (SM-SV9), no retry on the error state (SM-SV8).
///
/// ```swift
/// let saved = CometChatSavedMessages()
///     .set(onMessageClicked: { message in open(message) })
/// navigationController?.pushViewController(saved, animated: true)
/// ```
@objc(CometChatSavedMessages)
@MainActor
open class CometChatSavedMessages: CometChatListBase {

    // MARK: - Data

    /// v5's name over the shared store (V5SM `:25`). Not `@objc` — an `@Observable` Swift class.
    public var viewModel: SavedMessagesStore

    /// What the table shows — the store's rows as last rendered, diffed by id.
    public internal(set) var rows: [SavedMessageItem] = []

    // MARK: - Configuration (v5's names)

    /// The style every new instance starts from a copy of — v5's static default.
    @objc public static var style = SavedMessagesStyle()
    /// Per instance (tests.md #30).
    @objc public lazy var style: SavedMessagesStyle = CometChatSavedMessages.style.copied()

    /// v5's `dateTimeFormatter` pair (V5SM `:41-42`): the nine buckets, asked through
    /// `ConversationDateText`. Unset is the Kit's relative default.
    public static var dateTimeFormatter: (any CometChatDateTimeFormatter)?
    public lazy var dateTimeFormatter: (any CometChatDateTimeFormatter)? = CometChatSavedMessages.dateTimeFormatter

    /// The cell class used for rows. Assign a subclass to replace the row wholesale.
    @objc public var listItemCellClass: AnyClass = CometChatSavedMessageListItem.self {
        didSet { if isViewLoaded { registerCells() } }
    }

    /// A row was tapped, with the SDK message behind it (V5SM `:50`).
    public var onMessageClicked: ((BaseMessage) -> Void)?
    /// Hides the trailing swipe — the only unsave trigger (V5SM `:56`; SM-D4, §6.1 A13).
    @objc public var hideUnsaveOption = false

    var onBackHandler: (() -> Void)?
    var onErrorHandler: ((CometChatException) -> Void)?
    var onLoadHandler: (([BaseMessage]) -> Void)?
    var onEmptyHandler: (() -> Void)?
    /// `nil` is Android's default chain — a mentions formatter.
    var textFormatters: [any CometChatTextFormatter]?

    // MARK: - Internals

    let shimmerView = SavedMessagesShimmerView()
    let emptyStateView = SavedMessagesStateView()
    let errorStateView = SavedMessagesStateView()
    private var backItem: UIBarButtonItem?
    /// The state last rendered, so the v5 callbacks fire once per transition.
    private var lastRenderedState: PinnedSavedListUIState?
    private var presentedConfirmation: PinSaveConfirmation?
    /// The last toast shown — a test seam, and what an app can read back.
    public private(set) var lastToast: CometChatToastMessage?
    /// The last confirmation alert made — a test seam.
    private(set) var lastConfirmationAlert: UIAlertController?
    private var isSetUp: Bool { isViewLoaded && tableView.dataSource != nil }

    // MARK: - Init

    /// - Parameter viewModel: a store to drive this screen — a seeded one renders its fixture and
    ///   never fetches; `nil` creates one.
    public init(viewModel: SavedMessagesStore? = nil) {
        self.viewModel = viewModel ?? SavedMessagesStore()
        super.init(nibName: nil, bundle: nil)
    }

    /// v5's `init()` (V5SM `:62`).
    @objc public convenience init() {
        self.init(viewModel: nil)
    }

    /// Storyboard support.
    public required init?(coder: NSCoder) {
        self.viewModel = SavedMessagesStore()
        super.init(coder: coder)
    }

    // MARK: - Lifecycle

    open override func viewDidLoad() {
        super.viewDidLoad()
    }

    /// The store's listener lives for the store's life (SM-D10), so appearing connects nothing.
    open override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.navigationBar.prefersLargeTitles = prefersLargeTitles
        navigationItem.largeTitleDisplayMode = .never
        applyNavigationBarStyle()
    }

    /// Nothing to disconnect (SM-D10).
    open override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
    }

    /// **Override point** (v5's `defaultSetup`, V5SM `:112-168`).
    open override func defaultSetup() {
        // v5's chrome: a navigation bar with an inline title, no search (V5SM `:116-118`). Set
        // before `super`, which lays the table out against it.
        chrome = .navigationBar
        prefersLargeTitles = false
        hideSearch = true
        // v5's custom chevron replaces the stock button, which must never render beside it.
        hideBackButton = true
        super.defaultSetup()
        updateTitle()

        tableView.separatorStyle = .none                                          // V5SM :99
        tableView.sectionHeaderTopPadding = 0
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 72
        tableView.allowsMultipleSelection = false
        installStateViews()
        registerCells()
        tableView.dataSource = self
        tableView.delegate = self
        installBackItem()
        setupStyle()
        showLoadingView()
        setupViewModel()
        viewModel.start()
        fetchData()
    }

    /// **Override point** (v5's, V5SM `:194`): the title, with no count (SM-D15, SM-SV6) — the
    /// one place a host adds `viewModel.count`.
    @objc open func updateTitle() {
        title = CometChatStrings.savedMessages
        navigationItem.title = title
    }

    /// The base's count hook — a no-op: the title never carries a count (SM-SV6).
    open override func updateNavigationBarTitleWithCount(_ count: Int) {}

    /// **Override point** (v5's, V5SM `:200`): the load — once per instance (SM-SV19); a
    /// subclass may call it again.
    @objc open func fetchData() {
        viewModel.reload()
    }

    /// **Override point** (v5's, V5SM `:205`): the table, re-read from the store.
    @objc open func reloadData() {
        rows = viewModel.uiState == .content ? viewModel.messages : []
        tableView.reloadData()
    }

    /// **Override point** (v5's, V5SM `:239`): the observation over the store — re-armed after
    /// every change, because `withObservationTracking` fires once.
    @objc open func setupViewModel() {
        observeStore()
    }

    private func observeStore() {
        renderCurrentState()
        presentPendingConfirmation()
        showPendingToast()
        withObservationTracking {
            _ = viewModel.uiState
            _ = viewModel.messages
            _ = viewModel.toast
            _ = viewModel.pinSaveConfirmation
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeStore() }
        }
    }

    /// **Kept, feeding nothing** (SM-D6): a failed unsave is silent (SM-SV9), so the Kit never
    /// calls this. A subclass that wants v5's failure toast shows it itself.
    open func unsaveErrorMessage(for error: CometChatException) -> String {
        CometChatStrings.pinSaveGenericError
    }

    /// **Override point** (v5's, V5SM `:278`).
    @objc open func registerCells() {
        tableView.register(listItemCellClass, forCellReuseIdentifier: CometChatSavedMessageListItem.reuseIdentifier)
    }

    // MARK: - Back

    /// v5's chevron (V5SM `:140-168`): `chevron.left`, plain, the bar's item tint, no iOS 26
    /// capsule.
    private func installBackItem() {
        let item = UIBarButtonItem(image: UIImage(systemName: "chevron.left")?.withRenderingMode(.alwaysTemplate),
                                   style: .plain, target: self, action: #selector(didTapBackButton))
        item.accessibilityLabel = CometChatStrings.back
        item.accessibilityIdentifier = "cometchat.back"
        if #available(iOS 26.0, *) { item.hidesSharedBackground = true }
        backItem = item
        navigationItem.hidesBackButton = true
        navigationItem.leftBarButtonItem = item
    }

    /// The chevron: the host's `onBack`, else a pop (SM-D14, §6.1 A14).
    @objc open func didTapBackButton() {
        if let onBackHandler { onBackHandler(); return }
        navigationController?.popViewController(animated: true)
    }

    // MARK: - Style

    /// **Override point** (v5's `setupStyle`, V5SM `:185`): the container, the chevron, the
    /// state views and the shimmer; the cells take the style as they are configured.
    open override func setupStyle() {
        super.setupStyle()
        let background = style.backgroundColor ?? theme.background1
        view.backgroundColor = background
        tableView.backgroundColor = background
        view.layer.borderWidth = style.borderWidth
        view.layer.borderColor = (style.borderColor ?? .clear).cgColor
        view.layer.cornerRadius = style.cornerRadius
        view.clipsToBounds = style.cornerRadius > 0
        backItem?.tintColor = style.navigationBarItemsTintColor ?? theme.iconTintPrimary
        shimmerView.apply(color1: style.shimmerColor1 ?? theme.background3,
                          color2: style.shimmerColor2 ?? theme.background4)

        emptyStateView.iconView.image = CometChatAsset.bookmark.uiImage.withRenderingMode(.alwaysTemplate)
        emptyStateView.iconView.tintColor = theme.neutral300                      // V5SM :124; ListBase :312
        emptyStateView.titleLabel.text = CometChatStrings.noSavedMessages
        emptyStateView.titleLabel.font = style.emptyTitleTextFont ?? theme.heading3Bold
        emptyStateView.titleLabel.textColor = style.emptyTitleTextColor ?? theme.textPrimary
        emptyStateView.subtitleLabel.text = CometChatStrings.noSavedMessagesSubtitle
        emptyStateView.subtitleLabel.font = style.emptySubTitleFont ?? theme.bodyRegular
        emptyStateView.subtitleLabel.textColor = style.emptySubTitleTextColor ?? theme.textSecondary

        errorStateView.iconView.image = CometChatAsset.errorState.uiImage                 // V5SM :122
        errorStateView.titleLabel.text = CometChatStrings.errorConversationsTitle
        errorStateView.titleLabel.font = style.errorTitleTextFont ?? theme.heading3Bold
        errorStateView.titleLabel.textColor = style.errorTitleTextColor ?? theme.textPrimary
        errorStateView.subtitleLabel.text = CometChatStrings.somethingWentWrongPleaseTryAgain
        errorStateView.subtitleLabel.font = style.errorSubTitleFont ?? theme.bodyRegular
        errorStateView.subtitleLabel.textColor = style.errorSubTitleTextColor ?? theme.textSecondary

        applyNavigationBarStyle()
        if isSetUp { tableView.reloadData() }
    }

    /// The bar's colours on the fallback path; on Liquid Glass the bar is the system's (tinted,
    /// never repainted). An explicit `navigationBarTintColor` applies on every path.
    @objc open func applyNavigationBarStyle() {
        guard let bar = navigationController?.navigationBar else { return }
        let isMaterial = GlassRendering.isMaterial(renderPath: theme.renderPath,
                                                   reduceTransparency: UIAccessibility.isReduceTransparencyEnabled)
        if let fill = style.navigationBarTintColor ?? (isMaterial ? nil : (style.backgroundColor ?? theme.background1)) {
            bar.barTintColor = fill
        }
        if !isMaterial {
            bar.titleTextAttributes = [.foregroundColor: style.titleColor ?? theme.textPrimary,
                                       .font: style.titleFont ?? theme.heading4Bold]
        }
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
        hideStateViews()
    }

    /// **Override point.** v5's `StateView` with the bookmark; a view given to `set(emptyView:)` wins.
    open override func showEmptyView() {
        hideStateViews()
        guard !disableEmptyState else { return }
        if let customEmptyView { customEmptyView.isHidden = false } else { emptyStateView.isHidden = false }
    }

    /// **Override point.** "Oops!" with no retry (SM-SV8).
    open override func showErrorView() {
        hideStateViews()
        guard !hideErrorView else { return }
        if let customErrorView { customErrorView.isHidden = false } else { errorStateView.isHidden = false }
    }

    /// **Override point.** v5's ten-row shimmer (SM-D9, §6.1 C5).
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

    /// The one place `PinnedSavedListUIState` becomes UI (CometChatUIKit.md §6), and where v5's
    /// `onLoad` / `onEmpty` / `onError` fire — once per transition.
    open override func renderCurrentState() {
        guard isSetUp else { return }
        let state = viewModel.uiState
        let isNew = state != lastRenderedState
        lastRenderedState = state
        switch state {
        case .loading:
            applyRows([])
            showLoadingView()
        case .content:
            hideStateViews()
            applyRows(viewModel.messages)
            if isNew { onLoadHandler?(viewModel.messages.compactMap { viewModel.sdkMessage(for: $0.id) }) }
        case .empty:
            applyRows([])
            showEmptyView()
            if isNew {
                onEmptyHandler?()
                onLoadHandler?([])
            }
        case .error(let error):
            applyRows([])
            showErrorView()
            if isNew {
                onErrorHandler?(CometChatException(errorCode: error.code, errorDescription: error.message))
            }
        }
    }

    /// The rows, animated by id where the table is on screen — the optimistic removal and its
    /// rollback slide rather than jump (Kotlin's `notifyDataSetChanged`, SM-SV12, is structural).
    func applyRows(_ new: [SavedMessageItem]) {
        let oldIDs = rows.map(\.id), newIDs = new.map(\.id)
        guard tableView.window != nil, !rows.isEmpty, !new.isEmpty, oldIDs != newIDs else {
            rows = new
            tableView.reloadData()
            return
        }
        let diff = newIDs.difference(from: oldIDs)
        var deletions: [IndexPath] = [], insertions: [IndexPath] = []
        for change in diff {
            switch change {
            case .remove(let offset, _, _): deletions.append(IndexPath(row: offset, section: 0))
            case .insert(let offset, _, _): insertions.append(IndexPath(row: offset, section: 0))
            }
        }
        rows = new
        tableView.performBatchUpdates {
            tableView.deleteRows(at: deletions, with: .automatic)
            tableView.insertRows(at: insertions, with: .automatic)
        }
    }

    // MARK: - The confirmation and the toast

    /// v5's `PinSaveConfirmation` alert, as the message list presents it
    /// (`CometChatMessageList+Menu.swift:186-200`): Cancel and a default-styled, preferred
    /// "Unsave"; never dismissed by a tap outside (SM-SV10, SM-D16).
    func makeUnsaveConfirmation(_ confirmation: PinSaveConfirmation) -> UIAlertController {
        let alert = CometChatAlert.controller(title: confirmation.title, message: confirmation.body, style: .alert,
                                              theme: theme)
        alert.addAction(UIAlertAction(title: confirmation.cancelTitle, style: .cancel) { [weak self] _ in
            self?.presentedConfirmation = nil
            self?.viewModel.dismissUnsaveConfirmation()
        })
        let confirm = UIAlertAction(title: confirmation.confirmTitle, style: .default) { [weak self] _ in
            self?.presentedConfirmation = nil
            self?.viewModel.confirmUnsave(confirmation)
        }
        alert.addAction(confirm)
        alert.preferredAction = confirm
        alert.view.accessibilityIdentifier = "cometchat.savedMessages.unsaveConfirmation"
        return alert
    }

    private func presentPendingConfirmation() {
        guard let confirmation = viewModel.pinSaveConfirmation, presentedConfirmation != confirmation else { return }
        presentedConfirmation = confirmation
        let alert = makeUnsaveConfirmation(confirmation)
        lastConfirmationAlert = alert
        if viewIfLoaded?.window != nil, presentedViewController == nil {
            present(alert, animated: true)
        }
    }

    private func showPendingToast() {
        guard let toast = viewModel.toast else { return }
        viewModel.clearToast()
        lastToast = toast
        if viewIfLoaded?.window != nil { CometChatToast.show(toast, on: self) }
    }

    /// The date a row shows: `nil` when `sentAt` is 0 (hidden); otherwise v5's
    /// `dateTimeFormatter` buckets, then the Kit's relative default.
    func dateText(for item: SavedMessageItem) -> String? {
        guard let sentAt = item.sentAt else { return nil }
        return ConversationDateText.string(for: sentAt, formatter: dateTimeFormatter)
    }

    var resolvedTextFormatters: [any CometChatTextFormatter] {
        textFormatters ?? [CometChatMentionsFormatter()]
    }
}
