import UIKit
import CometChatSDK
import CometChatCore

/// Delegate — the UIKit way to observe the AI assistant chat history. Main-actor isolated: the
/// screen calls it on the main thread, so a conforming view controller or coordinator can act on
/// UI directly.
@objc(CometChatAIAssistantChatHistoryDelegate)
@MainActor
public protocol CometChatAIAssistantChatHistoryDelegate: AnyObject {
    /// A row was tapped, with the conversation's root message (Kotlin `setOnItemClickListener`).
    @objc optional func onItemClick(message: BaseMessage, indexPath: IndexPath)
    /// A row was long-pressed — only while a long-click handler replaces the menu (H11).
    @objc optional func onItemLongClick(message: BaseMessage, indexPath: IndexPath)
    /// The New Chat row, with the agent when one is set (Kotlin `setOnNewChatClickListener`).
    @objc optional func onNewChatClick(user: CometChatSDK.User?)
    /// The close item (Kotlin `setOnCloseClickListener`).
    @objc optional func onClose()
    /// A page failed.
    @objc optional func onError(error: NSError)
    @objc optional func onLoad(messages: [BaseMessage])
    @objc optional func onEmpty()
}

/// **The native UIKit AI assistant chat history** — a real view controller over a plain table,
/// driving the same `AIAssistantChatHistoryStore` as the SwiftUI toolkit
/// (aiassistantchathistory/plan.md §6.2).
///
/// v5's names (`CometChatAIAssistanceChatHistory` is a deprecated alias), v5's fluent `set(…)`,
/// `@objc` throughout and `open` override points; the look is v5's — the system bar, its "Chat
/// History" inline (ENG-58000), an `xmark` only at the root of its stack, the New Chat row as a bar
/// under it, the date-grouped table scrolling under both. The behaviour is the Kotlin View
/// toolkit's: the user scope fetches and the group scope does not (H1), the request is built once
/// (H2), a page loads while the user scrolls within two rows of the end (H14), a failed page shows
/// the error state with no retry (H4, H17), Delete confirms with "Delete this conversation?" and a
/// failure toasts (H15, H16) — offered both by v5's trailing swipe and by a long press (plan D5).
///
/// ```swift
/// let history = CometChatAIAssistantChatHistory()
///     .set(user: agent)
///     .set(onMessageClicked: { message in open(parent: message) })
/// present(UINavigationController(rootViewController: history), animated: true)
/// ```
@objc(CometChatAIAssistantChatHistory)
@MainActor
open class CometChatAIAssistantChatHistory: CometChatListBase {

    // MARK: - Data

    /// v5's name over the shared store. Not `@objc` — an `@Observable` Swift class.
    public var viewModel: AIAssistantChatHistoryStore

    /// v5's `user` — the agent. Assigned directly or through ``set(user:parentMessage:withParent:)``;
    /// applied once the view loads.
    @objc public var user: CometChatSDK.User? {
        didSet { if isViewLoaded { applyScope() } }
    }
    /// v5's `group` — built, **not fetched** (H1).
    @objc public var group: CometChatSDK.Group? {
        didSet { if isViewLoaded { applyScope() } }
    }

    /// What the table shows — the store's sections as last rendered.
    public internal(set) var sections: [ChatHistorySection] = []

    // MARK: - Configuration (v5's names)

    /// The style every new instance starts from a copy of — v5's static default.
    @objc public static var style = AiAssistantChatHistoryStyle()
    /// Per instance.
    @objc public lazy var style: AiAssistantChatHistoryStyle = CometChatAIAssistantChatHistory.style.copied()

    /// v5's `dateTimeFormatter` pair: asked for the header's today, yesterday and other-days words.
    public static var dateTimeFormatter: (any CometChatDateTimeFormatter)?
    public lazy var dateTimeFormatter: (any CometChatDateTimeFormatter)? = CometChatAIAssistantChatHistory.dateTimeFormatter

    /// v5's `hideDateSeparator`: the headers go, the rows stay.
    @objc public var hideDateSeparator = false {
        didSet { if isViewLoaded { tableView.reloadData() } }
    }

    /// The Kotlin View toolkit's `setEmptyStateVisibility(GONE)` — the base's `disableEmptyState`.
    @objc public var hideEmptyState: Bool {
        get { disableEmptyState }
        set { disableEmptyState = newValue; if isViewLoaded { renderCurrentState() } }
    }
    /// The Kotlin View toolkit's `setErrorStateVisibility(GONE)` — the base's `hideErrorView`.
    @objc public var hideErrorState: Bool {
        get { hideErrorView }
        set { hideErrorView = newValue; if isViewLoaded { renderCurrentState() } }
    }

    /// The cell class used for rows. Assign a subclass to replace the row wholesale.
    @objc public var listItemCellClass: AnyClass = CometChatAIAssistantChatHistoryListItem.self {
        didSet { if isViewLoaded { registerCells() } }
    }

    @objc public weak var delegate: CometChatAIAssistantChatHistoryDelegate?

    /// v5's: a row was tapped, with the SDK message behind it.
    public var onMessageClicked: ((BaseMessage) -> Void)?
    /// v5's: the New Chat row — fired only when an agent is set, as v5 (V5 `:422-426`). The delegate
    /// and ``set(onNewChatClick:)`` fire for every tap, as Android.
    public var onNewChatButtonClicked: ((CometChatSDK.User) -> Void)?

    // MARK: - v5's state views and their text

    @objc public let loadingShimmerView = CometChatAIAssistantChatHistoryShimmerView()
    @objc public let emptyStateView = SavedMessagesStateView()
    @objc public let errorStateView = SavedMessagesStateView()
    /// v5's: the empty art. Default v5's `empty-icon`.
    @objc public var emptyStateImage: UIImage = CometChatAsset.emptyState.uiImage {
        didSet { emptyStateView.iconView.image = emptyStateImage }
    }
    @objc public var emptyStateTitleText: String = CometChatStrings.noConversationHistoryTitle {
        didSet { emptyStateView.titleLabel.text = emptyStateTitleText }
    }
    @objc public var emptyStateSubTitleText: String = CometChatStrings.noConversationHistorySubtitle {
        didSet { emptyStateView.subtitleLabel.text = emptyStateSubTitleText }
    }
    /// v5's: the error art. Default v5's `error-icon`.
    @objc public var errorStateImage: UIImage = CometChatAsset.errorState.uiImage {
        didSet { errorStateView.iconView.image = errorStateImage }
    }
    /// Default "Oops!" — the View toolkit's (H17).
    @objc public var errorStateTitleText: String = CometChatStrings.errorConversationsTitle {
        didSet { errorStateView.titleLabel.text = errorStateTitleText }
    }
    @objc public var errorStateSubTitleText: String = CometChatStrings.messageListErrorSubtitle {
        didSet { errorStateView.subtitleLabel.text = errorStateSubTitleText }
    }

    // MARK: - Internals

    let newChatView = CometChatAIAssistantChatHistoryNewChatView()
    var onCloseHandler: (() -> Void)?
    var onNewChatHandler: (() -> Void)?
    var onItemLongClickHandler: ((BaseMessage) -> Void)?
    var onErrorHandler: ((CometChatException) -> Void)?
    var onLoadHandler: (([BaseMessage]) -> Void)?
    var onEmptyHandler: (() -> Void)?
    var optionsProvider: ((BaseMessage) -> [CometChatAIAssistantChatHistoryOption])?
    var addOptionsProvider: ((BaseMessage) -> [CometChatAIAssistantChatHistoryOption])?
    private lazy var closeItem: UIBarButtonItem = {
        let item = UIBarButtonItem(image: UIImage(systemName: "xmark"), style: .plain,
                                   target: self, action: #selector(didTapClose))
        item.accessibilityLabel = CometChatStrings.a11yClose
        item.accessibilityIdentifier = "cometchat.aiAssistantChatHistory.close"
        return item
    }()
    lazy var longPress = UILongPressGestureRecognizer(target: self, action: #selector(didLongPress(_:)))
    private var appliedUser: String?
    private var appliedGroup: String?
    private var lastRenderedState: ChatHistoryUIState?
    private var presentedConfirmation: ChatHistoryDeleteConfirmation?
    /// The last toast shown — a test seam, and what an app can read back.
    public private(set) var lastToast: CometChatToastMessage?
    /// The last confirmation alert made — a test seam.
    private(set) var lastConfirmationAlert: UIAlertController?
    private var isSetUp: Bool { isViewLoaded && tableView.dataSource != nil }
    /// The area below the New Chat row — where the states centre, as the SwiftUI toolkit's do.
    private let contentGuide = UILayoutGuide()
    /// The bar's inline title attributes as they were before this screen restyled them, kept while
    /// the restyle applies and given back when it stops (``applyNavigationBarStyle()``). `nil`: the
    /// title is not restyled.
    private var titleAttributesBeforeRestyle: TitleAttributes?
    private struct TitleAttributes { let value: [NSAttributedString.Key: Any]? }
    /// "Now" for the header words — a seam the parity harness pins; the clock otherwise.
    var now: () -> Date = { Date() }

    // MARK: - Init

    /// - Parameter viewModel: a store to drive this screen — a seeded one renders its fixture and
    ///   never fetches; `nil` creates one. Keep one per agent: the request is built once (H2).
    public init(viewModel: AIAssistantChatHistoryStore? = nil) {
        self.viewModel = viewModel ?? AIAssistantChatHistoryStore()
        super.init(nibName: nil, bundle: nil)
    }

    /// v5's `init()`.
    @objc public convenience init() {
        self.init(viewModel: nil)
    }

    /// Storyboard support.
    public required init?(coder: NSCoder) {
        self.viewModel = AIAssistantChatHistoryStore()
        super.init(coder: coder)
    }

    // MARK: - Lifecycle

    /// v5 sets the bar's title mode and the close item each time the screen appears (V5 `:154-169`).
    /// The title is inline (``prefersLargeTitles`` is `false`): a large title in a detent sheet
    /// collapses as the table scrolls or the sheet changes detent, and is gone (ENG-58000).
    open override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        viewModel.start()
        navigationController?.navigationBar.prefersLargeTitles = prefersLargeTitles
        navigationItem.largeTitleDisplayMode = prefersLargeTitles ? .always : .never
        configureCloseButton()
        applyNavigationBarStyle()
    }

    /// Compose's `DisposableEffect`: the listeners go while the screen is away.
    open override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        viewModel.stop()
    }

    /// The table spans the screen and its rows travel beneath the navigation bar and the New Chat
    /// row, which is chrome over them (ENG-58000) — the chat screen's composition: the row's height
    /// reaches the table as safe area, and the row is the table's top scroll edge element.
    override var tableTopAnchor: NSLayoutYAxisAnchor { view.topAnchor }
    override var underlapsNavigationBar: Bool { true }

    /// **Override point** (v5's `viewDidLoad` setup).
    open override func defaultSetup() {
        chrome = .navigationBar
        prefersLargeTitles = false
        hideSearch = true
        // Before `super`, whose state views pin below it.
        newChatView.translatesAutoresizingMaskIntoConstraints = false
        newChatView.addTarget(self, action: #selector(didTapNewChat), for: .touchUpInside)
        view.addSubview(newChatView)
        NSLayoutConstraint.activate([
            // Its height is added to the safe area (``updateNewChatInset()``), so its bottom on the
            // safe area's top puts its top at the bar's bottom, at every detent.
            newChatView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            newChatView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            newChatView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        super.defaultSetup()
        title = CometChatStrings.chatHistoryTitle
        navigationItem.title = title

        tableView.separatorStyle = .none
        tableView.sectionHeaderTopPadding = 0
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 44
        tableView.sectionHeaderHeight = UITableView.automaticDimension
        tableView.estimatedSectionHeaderHeight = 28
        tableView.accessibilityIdentifier = "cometchat.aiAssistantChatHistory.list"
        tableView.register(AIAssistantChatHistoryDateHeaderView.self,
                           forHeaderFooterViewReuseIdentifier: AIAssistantChatHistoryDateHeaderView.reuseIdentifier)
        installStateViews()
        registerCells()
        tableView.dataSource = self
        tableView.delegate = self
        tableView.addGestureRecognizer(longPress)
        longPress.isEnabled = onItemLongClickHandler != nil
        setupStyle()
        // Over the table, which the base added after it.
        view.bringSubviewToFront(newChatView)
        if #available(iOS 26.0, *) {
            // The table's top edge effect reaches under the row, in the soft style the base sets,
            // so the rows fade behind it and the bar as one surface.
            let edge = UIScrollEdgeElementContainerInteraction()
            edge.scrollView = tableView
            edge.edge = .top
            newChatView.addInteraction(edge)
        }
        setupViewModel()
        viewModel.start()
        applyScope()
    }

    /// The New Chat row's height goes into this controller's safe area — `additionalSafeAreaInsets`,
    /// UIKit's `safeAreaBar` — so the table takes it as content inset by itself: the rows rest below
    /// the row and scroll under it. Measured from the row's own constraints on every restyle
    /// (``setupStyle()``), outside any layout pass.
    ///
    /// **The table keeps its distance from its top** when the height changes on screen: one at rest
    /// stays at rest below the row, one the user scrolled keeps its place. Changing the inset alone
    /// moves neither reliably.
    private func updateNewChatInset() {
        let fitting = CGSize(width: view.bounds.width, height: UIView.layoutFittingCompressedSize.height)
        let height = newChatView.systemLayoutSizeFitting(fitting, withHorizontalFittingPriority: .required,
                                                         verticalFittingPriority: .fittingSizeLevel).height
        guard abs(additionalSafeAreaInsets.top - height) > 0.5 else { return }
        let distance = tableView.contentOffset.y + tableView.adjustedContentInset.top
        additionalSafeAreaInsets.top = height
        guard view.window != nil else { return }
        view.layoutIfNeeded()
        tableView.contentOffset.y = distance - tableView.adjustedContentInset.top
    }

    /// **Override point**: the observation over the store — re-armed after every change, because
    /// `withObservationTracking` fires once.
    @objc open func setupViewModel() {
        observeStore()
    }

    private func observeStore() {
        renderCurrentState()
        presentPendingConfirmation()
        showPendingToast()
        withObservationTracking {
            _ = viewModel.uiState
            _ = viewModel.sections
            _ = viewModel.toast
            _ = viewModel.deleteConfirmation
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeStore() }
        }
    }

    /// The scope, handed to the store once per change: `setUser` fetches, `setGroup` does not
    /// (VM `:89-104`; H1). Assigning the same agent again does nothing — the store would page (H3).
    private func applyScope() {
        if let user, user.uid != appliedUser {
            appliedUser = user.uid
            viewModel.setUser(user)
        }
        if let group, group.guid != appliedGroup {
            appliedGroup = group.guid
            viewModel.setGroup(group)
        }
    }

    /// **Override point**: the cell class.
    @objc open func registerCells() {
        tableView.register(listItemCellClass, forCellReuseIdentifier: CometChatAIAssistantChatHistoryListItem.reuseIdentifier)
    }

    /// **Override point**: the table, re-read from the store.
    @objc open func reloadData() {
        sections = viewModel.uiState == .content ? viewModel.sections : []
        tableView.reloadData()
    }

    /// The base's count hook — the title never carries a count.
    open override func updateNavigationBarTitleWithCount(_ count: Int) {}

    // MARK: - The bar

    /// v5's rule (V5 `:160-169`): the `xmark` only while the screen is the root of its stack, or has
    /// none, so a pushed history keeps its back button and gains no second way out.
    @objc open func configureCloseButton() {
        let isStackRoot = navigationController.map { $0.viewControllers.first === self } ?? true
        if isStackRoot {
            if navigationItem.leftBarButtonItem == nil { navigationItem.leftBarButtonItem = closeItem }
        } else if navigationItem.leftBarButtonItem === closeItem {
            navigationItem.leftBarButtonItem = nil
        }
    }

    /// The close item: the host's handler, then the delegate; with neither, the screen dismisses.
    @objc open func didTapClose() {
        delegate?.onClose?()
        if let onCloseHandler { onCloseHandler(); return }
        if delegate == nil { dismiss(animated: true) }
    }

    @objc func didTapNewChat() {
        onNewChatHandler?()
        delegate?.onNewChatClick?(user: user)
        if let user { onNewChatButtonClicked?(user) }
    }

    @objc private func didLongPress(_ recognizer: UILongPressGestureRecognizer) {
        guard recognizer.state == .began, let handler = onItemLongClickHandler,
              let indexPath = tableView.indexPathForRow(at: recognizer.location(in: tableView)),
              let message = message(at: indexPath) else { return }
        handler(message)
        delegate?.onItemLongClick?(message: message, indexPath: indexPath)
    }

    // MARK: - Style

    /// **Override point** (v5's `setupStyle`, V5 `:171-205`).
    open override func setupStyle() {
        super.setupStyle()
        let background = style.backgroundColor ?? theme.background1
        view.backgroundColor = background
        tableView.backgroundColor = .clear
        view.layer.borderWidth = style.borderWidth
        view.layer.borderColor = (style.borderColor ?? theme.neutral200).cgColor
        view.layer.cornerRadius = style.cornerRadius
        view.clipsToBounds = style.cornerRadius > 0
        newChatView.apply(style: style, theme: theme)
        // On Liquid Glass the row draws nothing of its own: the edge effect is its material. On
        // the fallback path it is the screen's flat colour, so the rows passing under it are hidden.
        newChatView.backgroundColor = style.newChatBackgroundColor
            ?? (Self.isMaterial(theme) ? .clear : background)
        closeItem.image = style.chatHistoryHeaderCloseIcon ?? UIImage(systemName: "xmark")
        closeItem.tintColor = style.closeIconColor ?? theme.neutral800
        loadingShimmerView.apply(color1: theme.background3, color2: theme.background4)

        emptyStateView.iconView.image = emptyStateImage
        emptyStateView.titleLabel.text = emptyStateTitleText
        emptyStateView.titleLabel.font = style.emptyStateTextFont ?? theme.bodyRegular
        emptyStateView.titleLabel.textColor = style.emptyStateTextColor ?? theme.neutral600
        emptyStateView.subtitleLabel.text = emptyStateSubTitleText
        emptyStateView.subtitleLabel.font = style.emptyStateSubtitleFont ?? theme.caption1Regular
        emptyStateView.subtitleLabel.textColor = style.emptyStateSubtitleColor ?? theme.neutral400

        errorStateView.iconView.image = errorStateImage
        errorStateView.titleLabel.text = errorStateTitleText
        errorStateView.titleLabel.font = style.errorStateTextFont ?? theme.bodyMedium
        errorStateView.titleLabel.textColor = style.errorStateTextColor ?? theme.error
        errorStateView.subtitleLabel.text = errorStateSubTitleText
        errorStateView.subtitleLabel.font = style.errorStateSubtitleFont ?? theme.caption1Regular
        errorStateView.subtitleLabel.textColor = style.errorStateSubtitleColor ?? theme.textSecondary

        updateNewChatInset()
        applyNavigationBarStyle()
        if isSetUp { tableView.reloadData() }
    }

    /// The title attributes and the bar's fill on the fallback path; on Liquid Glass the bar is the
    /// system's (tinted, never repainted). The inline title takes the host's colour and font when it
    /// sets either — the SwiftUI toolkit's rule, `heading4Bold` for a colour alone — and is the
    /// system's otherwise: when neither is set any more, or on Liquid Glass, the bar gets back the
    /// title attributes it had before this screen restyled it. v5's large-title attributes stay for
    /// an app that sets ``prefersLargeTitles`` back to `true`.
    @objc open func applyNavigationBarStyle() {
        guard let bar = navigationController?.navigationBar else { return }
        let isMaterial = Self.isMaterial(theme)
        let restyled = style.headerTitleTextColor != nil || style.headerTitleFont != nil
        if restyled, !isMaterial {
            if titleAttributesBeforeRestyle == nil {
                titleAttributesBeforeRestyle = TitleAttributes(value: bar.titleTextAttributes)
            }
            bar.titleTextAttributes = [.foregroundColor: style.headerTitleTextColor ?? theme.textPrimary,
                                       .font: style.headerTitleFont ?? theme.heading4Bold]
        } else if let before = titleAttributesBeforeRestyle {
            bar.titleTextAttributes = before.value
            titleAttributesBeforeRestyle = nil
        }
        guard !isMaterial else { return }
        if let fill = style.headerBackgroundColor { bar.barTintColor = fill }
        bar.largeTitleTextAttributes = [.foregroundColor: style.headerTitleTextColor ?? theme.textPrimary,
                                        .font: style.headerTitleFont ?? theme.heading1Regular]
    }

    /// Whether the chrome is Liquid Glass — the theme's rendering path and Reduce Transparency.
    private static func isMaterial(_ theme: CometChatUIKitTheme) -> Bool {
        GlassRendering.isMaterial(renderPath: theme.renderPath,
                                  reduceTransparency: UIAccessibility.isReduceTransparencyEnabled)
    }

    // MARK: - State views

    private func installStateViews() {
        view.addLayoutGuide(contentGuide)
        NSLayoutConstraint.activate([
            contentGuide.topAnchor.constraint(equalTo: newChatView.bottomAnchor),
            contentGuide.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            contentGuide.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            contentGuide.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        loadingShimmerView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(loadingShimmerView)
        NSLayoutConstraint.activate([
            loadingShimmerView.topAnchor.constraint(equalTo: newChatView.bottomAnchor),
            loadingShimmerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            loadingShimmerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            loadingShimmerView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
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

    /// **Override point.** v5's `StateView` with `empty-icon`; a view given to `set(emptyView:)` wins.
    open override func showEmptyView() {
        hideStateViews()
        guard !disableEmptyState else { return }
        if let customEmptyView { customEmptyView.isHidden = false } else { emptyStateView.isHidden = false }
    }

    /// v5's.
    @objc open func removeEmptyView() {
        customEmptyView?.isHidden = true
        emptyStateView.isHidden = true
    }

    /// **Override point.** "Oops!" with no retry (H17).
    open override func showErrorView() {
        hideStateViews()
        guard !hideErrorView else { return }
        if let customErrorView { customErrorView.isHidden = false } else { errorStateView.isHidden = false }
    }

    /// v5's.
    @objc open func removeErrorView() {
        customErrorView?.isHidden = true
        errorStateView.isHidden = true
    }

    /// **Override point.** Thirty shimmer rows (H20).
    open override func showLoadingView() {
        hideStateViews()
        guard !hideLoadingState else { return }
        if let customLoadingView { customLoadingView.isHidden = false } else { loadingShimmerView.isHidden = false }
    }

    /// v5's.
    @objc open func removeLoadingView() {
        customLoadingView?.isHidden = true
        loadingShimmerView.isHidden = true
    }

    open override func hideStateViews() {
        super.hideStateViews()
        loadingShimmerView.isHidden = true
        emptyStateView.isHidden = true
        errorStateView.isHidden = true
    }

    // MARK: - Rendering

    /// The one place `ChatHistoryUIState` becomes UI, and where v5's `onLoad` / `onEmpty` /
    /// `onError` fire — once per transition, never for the first state drawn: that is the
    /// never-fetched empty state (H6), which v5 had no callback for.
    open override func renderCurrentState() {
        guard isSetUp else { return }
        let state = viewModel.uiState
        let isNew = lastRenderedState != nil && state != lastRenderedState
        lastRenderedState = state
        switch state {
        case .loading:
            reloadData()
            showLoadingView()
        case .content:
            hideStateViews()
            reloadData()
            if isNew {
                let messages = viewModel.entries.compactMap { viewModel.sdkMessage(for: $0.id) }
                onLoadHandler?(messages)
                delegate?.onLoad?(messages: messages)
            }
        case .empty:
            reloadData()
            showEmptyView()
            if isNew {
                onEmptyHandler?()
                delegate?.onEmpty?()
            }
        case .error(let error):
            reloadData()
            showErrorView()
            if isNew {
                let exception = CometChatException(errorCode: error.code, errorDescription: error.message)
                onErrorHandler?(exception)
                delegate?.onError?(error: NSError(domain: "CometChat", code: 0,
                                                  userInfo: [NSLocalizedDescriptionKey: error.message,
                                                             "code": error.code]))
            }
        }
    }

    // MARK: - Rows and options

    /// The row's entry and its SDK message.
    func entry(at indexPath: IndexPath) -> ChatHistoryEntry? {
        guard sections.indices.contains(indexPath.section),
              sections[indexPath.section].entries.indices.contains(indexPath.row) else { return nil }
        return sections[indexPath.section].entries[indexPath.row]
    }

    func message(at indexPath: IndexPath) -> BaseMessage? {
        entry(at: indexPath).flatMap { viewModel.sdkMessage(for: $0.id) }
    }

    /// **Override point** — the row's actions, **one list for both affordances** (plan D5):
    /// `options` replaces Delete, `addOptions` follows it (C `:347-381`). None while a long-click
    /// handler is set (H11).
    @objc open func configureOptions(for message: BaseMessage) -> [CometChatAIAssistantChatHistoryOption] {
        guard onItemLongClickHandler == nil else { return [] }
        if let optionsProvider { return optionsProvider(message) }
        return [defaultDeleteOption()] + (addOptionsProvider?(message) ?? [])
    }

    /// The built-in Delete: the style's four `deleteOption*` values, then the confirmation.
    func defaultDeleteOption() -> CometChatAIAssistantChatHistoryOption {
        CometChatAIAssistantChatHistoryOption(
            id: CometChatAIAssistantChatHistoryOption.deleteID, title: CometChatStrings.optionDelete,
            icon: style.deleteOptionIcon ?? UIImage(systemName: "trash"),
            titleColor: style.deleteOptionTextColor, titleFont: style.deleteOptionTextFont,
            iconTint: style.deleteOptionIconTint, backgroundColor: style.deleteOptionIconTint ?? theme.error,
            isDestructive: true)
    }

    /// Runs an option: the built-in Delete asks first; the host's run their own handler.
    func perform(_ option: CometChatAIAssistantChatHistoryOption, message: BaseMessage, indexPath: IndexPath) {
        if option.id == CometChatAIAssistantChatHistoryOption.deleteID, option.onClick == nil {
            viewModel.requestDelete(ChatHistoryMapper.entry(message))
        } else {
            option.onClick?(message, indexPath)
        }
    }

    /// **Override point** — the long-press menu over ``configureOptions(for:)``.
    @objc open func configureMenu(for message: BaseMessage, indexPath: IndexPath) -> UIMenu? {
        let options = configureOptions(for: message)
        guard !options.isEmpty else { return nil }
        return UIMenu(children: options.map { option in
            UIAction(title: option.title ?? "", image: option.icon,
                     attributes: option.isDestructive ? .destructive : []) { [weak self] _ in
                self?.perform(option, message: message, indexPath: indexPath)
            }
        })
    }

    // MARK: - The confirmation and the toast

    /// The View toolkit's dialog as a system alert (K `:639-656`): "Delete this conversation?",
    /// Cancel and a destructive Delete; never dismissed by a tap outside.
    func makeDeleteConfirmation(_ confirmation: ChatHistoryDeleteConfirmation) -> UIAlertController {
        let alert = CometChatAlert.controller(title: confirmation.title, message: confirmation.body, style: .alert,
                                              theme: theme)
        alert.addAction(UIAlertAction(title: confirmation.cancelTitle, style: .cancel) { [weak self] _ in
            self?.presentedConfirmation = nil
            self?.viewModel.dismissDeleteConfirmation()
        })
        alert.addAction(UIAlertAction(title: confirmation.confirmTitle, style: .destructive) { [weak self] _ in
            self?.presentedConfirmation = nil
            self?.viewModel.confirmDelete(confirmation)
        })
        alert.view.accessibilityIdentifier = "cometchat.aiAssistantChatHistory.deleteConfirmation"
        return alert
    }

    private func presentPendingConfirmation() {
        guard let confirmation = viewModel.deleteConfirmation, presentedConfirmation != confirmation else { return }
        presentedConfirmation = confirmation
        let alert = makeDeleteConfirmation(confirmation)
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

    /// A header's words — the mapper's, through v5's `dateTimeFormatter`.
    func headerText(for section: ChatHistorySection) -> String {
        ChatHistoryMapper.headerText(for: section.day, now: now(), formatter: dateTimeFormatter)
    }

    /// Kotlin's paging rule (K `:544-566`, H14): while the user is scrolling, within two rows of
    /// the end.
    func pageIfNearEnd() {
        guard tableView.isDragging || tableView.isDecelerating,
              let last = tableView.indexPathsForVisibleRows?.max() else { return }
        let flat = sections.prefix(last.section).reduce(0) { $0 + $1.entries.count } + last.row
        let count = sections.reduce(0) { $0 + $1.entries.count }
        if (count - 1) - flat < 2 { viewModel.fetchMessages() }
    }
}

/// v5's name for the screen (`CometChatAIAssistanceChatHistory.swift`), so a v5 app compiles
/// (plan D11).
@available(*, deprecated, renamed: "CometChatAIAssistantChatHistory")
public typealias CometChatAIAssistanceChatHistory = CometChatAIAssistantChatHistory
