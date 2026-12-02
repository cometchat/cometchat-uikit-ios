import UIKit
import CometChatSDK
import CometChatCore

/// Errors from the message-information screen, the house's delegate shape.
@objc(CometChatMessageInformationDelegate)
@MainActor
public protocol CometChatMessageInformationDelegate: AnyObject {
    /// The receipts could not be fetched — every error, a stale one included when a reused store is
    /// set.
    @objc optional func onError(error: NSError)
}

/// **Message information** — one of my messages as a bubble on top, its delivery and read receipts
/// below — as a native `UIViewController`.
///
/// v5's `CometChatMessageInformation` (`Components/Message Information/` on master-v5) by name and
/// shape: a `CometChatListBase` with a plain table whose header is the bubble, `open` override
/// points, fluent `set(…)`, `@objc`. Behaviour is the Kotlin View toolkit's (dev-v6 fd4ae7b16),
/// through the shared ``CometChatMessageInformationStore`` — the same state machine the SwiftUI
/// sheet uses.
///
/// ```swift
/// let info = CometChatMessageInformation()
/// info.set(message: message)
/// let nav = UINavigationController(rootViewController: info)
/// nav.sheetPresentationController?.detents = [.medium(), .large()]
/// nav.sheetPresentationController?.prefersGrabberVisible = true
/// present(nav, animated: true)
/// ```
///
/// - The bubble is re-rendered through the list's templates, always outgoing, no avatar, no thread
///   view, touch-blocked.
/// - One-to-one: two rows, Read then Delivered, **always both**, dated from the message (MI2, MI9).
///   Group: one row per receipt, server order; live receipts merge in place or insert at the top.
/// - Loading: thirty shimmer rows. Empty and error: nothing — unless a host installs
///   `set(emptyView:)` / `set(errorView:)` (MI-D1). `setOnError` and the delegate **are** called
///   (v5 never called its closure — MI-V3).
/// - No back or close button: the sheet is swiped away (MI-D10).
@objc(CometChatMessageInformation)
@MainActor
open class CometChatMessageInformation: CometChatListBase, UITableViewDataSource, UITableViewDelegate {

    // MARK: - Style

    /// The style every new screen copies — v5's `static style`.
    @objc public static var style = MessageInformationStyle()
    /// The ticks every new screen copies — v5's `static receiptStyle`: an unset read tint is `info`
    /// on this screen (v5 `:20-24`).
    public static var receiptStyle = ReceiptStyle()

    @objc public var style: MessageInformationStyle = CometChatMessageInformation.style.copyStyle() {
        didSet { applyStyleIfLoaded() }
    }
    public var receiptStyle: ReceiptStyle = CometChatMessageInformation.receiptStyle {
        didSet { reloadData() }
    }
    /// The group rows' 40 pt avatar.
    @objc public var avatarStyle = AvatarStyle() { didSet { reloadData() } }
    /// v5's date formatter: its buckets first, then `dd/M/yyyy, h:mm a` (MI-D6).
    public var dateTimeFormatter: (any CometChatDateTimeFormatter)? { didSet { reloadData() } }

    // MARK: - Data

    /// The store — v5's `viewModel`. Not `@objc`: Swift-only types.
    public internal(set) var messageInformationStore: CometChatMessageInformationStore
    @objc public weak var delegate: CometChatMessageInformationDelegate?
    /// The row cell; replace it with a subclass of ``MessageInformationReceiptCell``.
    @objc public var listItemCellClass: AnyClass = MessageInformationReceiptCell.self {
        didSet { if isViewLoaded { registerCells(); reloadData() } }
    }
    /// The inspected message.
    @objc public internal(set) var message: BaseMessage?
    /// The bubble's templates — the UIKit list's vocabulary. Read on the next ``set(message:)`` (MI14).
    public internal(set) var templates: [CometChatMessageTemplate] = []
    /// The bubble's text formatters. Read on the next ``set(message:)`` (MI14).
    public internal(set) var textFormatters: [any CometChatTextFormatter]?

    // MARK: - Slots and callbacks

    var bubbleView: ((BaseMessage) -> UIView)?
    var listItemView: ((BaseMessage, MessageReceipt) -> UIView)?
    var onError: ((CometChatException) -> Void)?

    // MARK: - Internals

    let bubbleHeader = MessageInformationBubbleHeaderView()
    let shimmerView = MessageInformationShimmerUIView()
    /// The header the table shows: ``bubbleHeader``, or the host's `setBubbleView` view.
    private(set) var headerView: UIView?
    /// The bubble's message, mapped once per ``set(message:)`` (MI14).
    private(set) var bubbleMessage: ChatMessage?
    /// The receipts the table last drew — what a realtime change is diffed against.
    private(set) var renderedReceipts: [ChatReceipt] = []
    /// What the region below the bubble shows.
    private(set) var region: Region = .shimmer
    /// Bumped on ``set(store:)`` so an earlier store's observation goes quiet.
    private var observationGeneration = 0
    /// The logged-in user's uid — tests replace it.
    var loggedInUserUID: () -> String? = { CometChat.getLoggedInUser()?.uid }
    private let services = MessageBubbleServices()

    /// What the region below the bubble shows — Android's matrix (KMI `:329-381`).
    enum Region: Equatable { case shimmer, userBlock, groupRows, nothing }

    // MARK: - Init

    /// Android's `newInstance` / v5's `init()`: a store of its own, its SDK listener registered.
    public init() {
        messageInformationStore = CometChatMessageInformationStore()
        super.init(nibName: nil, bundle: nil)
    }

    @objc public convenience override init(nibName: String?, bundle: Bundle?) {
        self.init()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    // MARK: - Lifecycle

    open override func viewDidLoad() {
        super.viewDidLoad()
        observeStore()
        renderCurrentState()
        reportStaleError()
    }

    /// **Override point** — the hierarchy: v5's navigation-bar chrome, no search, no large titles,
    /// the table with no separators, the bubble as its header.
    open override func defaultSetup() {
        chrome = .navigationBar
        hideSearch = true
        prefersLargeTitles = false
        if title == nil { title = CometChatStrings.messageInfo }
        super.defaultSetup()
        tableView.dataSource = self
        tableView.delegate = self
        tableView.separatorStyle = .none
        tableView.alwaysBounceVertical = true
        tableView.allowsSelection = false
        tableView.estimatedRowHeight = 66
        tableView.sectionHeaderTopPadding = 0
        tableView.accessibilityIdentifier = "cometchat.messageInformation.list"
        registerCells()
        buildBubbleView()
    }

    open override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(hideNavigationBar, animated: false)
        styleNavigationBar()
        if style.cornerRadius > 0 {
            (navigationController ?? self).sheetPresentationController?.preferredCornerRadius = style.cornerRadius
        }
        // The second registration — the store's init made the first (KMI `:785-787`; MI3).
        messageInformationStore.addListener()
    }

    open override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        // The last registration only (CVM `:201-204`).
        messageInformationStore.removeListener()
    }

    open override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        sizeHeader()
    }

    open override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        sizeHeader(force: true)
    }

    // MARK: - Override points

    /// **Override point** — registers ``listItemCellClass`` (v5 `:86`).
    @objc open func registerCells() {
        tableView.register(listItemCellClass, forCellReuseIdentifier: MessageInformationReceiptCell.reuseIdentifier)
    }

    /// **Override point** — applies ``style``, the navigation bar included (v5 `:90`).
    @objc open override func setupStyle() {
        let material = GlassRendering.isMaterial(renderPath: theme.renderPath,
                                                 reduceTransparency: UIAccessibility.isReduceTransparencyEnabled)
        // Glass is tinted, never repainted: the default steps aside on Liquid Glass.
        let background = style.backgroundColor ?? (material ? nil : theme.background1)
        view.backgroundColor = background ?? .clear
        tableView.backgroundColor = .clear
        view.layer.borderWidth = style.borderWidth
        view.layer.borderColor = style.borderColor?.cgColor
        bubbleHeader.apply(style, theme: theme)
        shimmerView.surface = theme.background3
        styleNavigationBar()
    }

    /// **Override point** — the bar's tint and title attributes (v5 `:140`). Unset leaves the system
    /// bar — glass on 26, v5's opaque bar below. The large-title and item tints are inert, as v5's.
    @objc open func styleNavigationBar() {
        guard let navigationController else { return }
        let bar = navigationController.navigationBar
        if let tint = style.navigationBarTintColor { bar.barTintColor = tint }
        var attributes: [NSAttributedString.Key: Any] = [:]
        if let color = style.titleColor { attributes[.foregroundColor] = color }
        if let font = style.titleFont { attributes[.font] = font }
        if !attributes.isEmpty { bar.titleTextAttributes = attributes }
    }

    /// **Override point** — the table's header: the host's `setBubbleView` view as given (v5
    /// `:182-184`), else the inspected bubble in v5's container (v5 `:180-199`).
    @objc open func buildBubbleView() {
        guard let message else {
            tableView.tableHeaderView = nil
            headerView = nil
            return
        }
        if let custom = bubbleView?(message) {
            headerView = custom
        } else {
            let mapped = MessageMapper.bubbleMessage(message, currentUserUID: loggedInUserUID(),
                                                     formatters: textFormatters ?? [], mentionAllID: "all",
                                                     toolkit: .uiKit)
            bubbleMessage = mapped
            bubbleHeader.configure(mapped, context: bubbleContext(for: message))
            headerView = bubbleHeader
        }
        sizeHeader(force: true)
    }

    /// **Override point** — MI-D1: a host's empty view, under the bubble; otherwise nothing.
    @objc open override func showEmptyView() {
        guard !disableEmptyState else { return }
        showStateView(customEmptyView, hiding: customErrorView)
    }

    /// **Override point** — MI-D1: a host's error view, under the bubble; otherwise nothing.
    @objc open override func showErrorView() {
        guard !hideErrorView else { return }
        showStateView(customErrorView, hiding: customEmptyView)
    }

    /// **Override point** — the thirty shimmer rows under the bubble, not the base's spinner.
    @objc open override func showLoadingView() {
        hideStateViews()
        guard !hideLoadingState else { return }
        if let customLoadingView {
            setFooter(customLoadingView, height: 200)
        } else {
            setFooter(shimmerView, height: CGFloat(MessageInformationShimmerUIView.rowCount)
                      * MessageInformationShimmerUIView.rowHeight)
        }
    }

    @objc open override func hideStateViews() {
        super.hideStateViews()
        tableView.tableFooterView = nil
    }

    /// **Override point** — the one place the store's state becomes UI; re-run after a custom
    /// state view is installed.
    @objc open override func renderCurrentState() {
        guard isViewLoaded else { return }
        let store = messageInformationStore
        region = Self.region(for: store.uiState, kind: store.conversationKind)
        switch region {
        case .shimmer:
            showLoadingView()
        case .userBlock, .groupRows:
            hideStateViews()
        case .nothing:
            hideStateViews()
            if case .error = store.uiState { showErrorView() } else { showEmptyView() }
        }
        renderedReceipts = store.receipts
        tableView.reloadData()
    }

    /// The title is fixed — nothing to count.
    @objc open override func updateNavigationBarTitleWithCount(_ count: Int) {}

    /// **Override point** — re-renders after a style or slot change.
    @objc open func reloadData() {
        guard isViewLoaded else { return }
        tableView.reloadData()
    }

    // MARK: - Table

    open func numberOfSections(in tableView: UITableView) -> Int { 1 }

    open func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch region {
        case .userBlock: 2
        case .groupRows: renderedReceipts.count
        case .shimmer, .nothing: 0
        }
    }

    open func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        UITableView.automaticDimension
    }

    open func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let dequeued = tableView.dequeueReusableCell(withIdentifier: MessageInformationReceiptCell.reuseIdentifier,
                                                     for: indexPath)
        guard let cell = dequeued as? MessageInformationReceiptCell else { return dequeued }
        cell.theme = theme
        cell.avatarStyle = avatarStyle
        let receipt = receipt(at: indexPath.row)
        if let listItemView, let message, let receipt {
            cell.set(listItemView: listItemView(message, Self.sdkReceipt(receipt)))
            return cell
        }
        let formatter = dateTimeFormatter
        let dateText: (Date) -> String = { MessageReceiptMapper.dateText($0, formatter: formatter) }
        switch region {
        case .userBlock:
            let isRead = indexPath.row == 0
            cell.configureUserRow(kind: isRead ? .read : .delivered,
                                  date: isRead ? userStamp(\.readAt) : userStamp(\.deliveredAt),
                                  style: style, receiptStyle: receiptStyle, dateText: dateText)
        case .groupRows:
            if let receipt, let message {
                cell.configure(receipt: receipt, message: message, style: style, receiptStyle: receiptStyle,
                               dateText: dateText)
            }
        case .shimmer, .nothing:
            break
        }
        return cell
    }

    /// Rows are not selectable (v5 `:376-378`).
    open func tableView(_ tableView: UITableView, willSelectRowAt indexPath: IndexPath) -> IndexPath? { nil }

    /// No swipe actions (v5 `:380-382`).
    open func tableView(_ tableView: UITableView,
                        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        UISwipeActionsConfiguration(actions: [])
    }

    // MARK: - Rendering helpers

    static func region(for state: MessageInformationUIState,
                       kind: MessageInformationConversationKind?) -> Region {
        switch state {
        case .initial, .loading: return .shimmer
        case .loaded:
            switch kind {
            case .user: return .userBlock
            case .group: return .groupRows
            case nil: return .nothing
            }
        case .empty, .error: return kind == .user ? .userBlock : .nothing
        }
    }

    /// The receipt a row draws: the group's, or the one-to-one synthesised one.
    func receipt(at row: Int) -> ChatReceipt? {
        switch region {
        case .groupRows: return renderedReceipts.indices.contains(row) ? renderedReceipts[row] : nil
        case .userBlock: return message.map(MessageReceiptMapper.receipt(from:))
        case .shimmer, .nothing: return nil
        }
    }

    /// A one-to-one stamp, read off the message — never the store's receipts (MI2).
    private func userStamp(_ keyPath: KeyPath<BaseMessage, Double>) -> Date? {
        guard let value = message?[keyPath: keyPath], value > 0 else { return nil }
        return Date(timeIntervalSince1970: value)
    }

    /// An SDK receipt rebuilt from the value, for v5's `setListItemView` closure signature.
    static func sdkReceipt(_ r: ChatReceipt) -> MessageReceipt {
        let sender = User(uid: r.senderUID, name: r.sender?.name ?? "")
        sender.avatar = r.sender?.avatarURL?.absoluteString
        let receipt = MessageReceipt(messageId: String(r.messageID), sender: sender, receiverId: "",
                                     receiverType: .user, receiptType: r.readAt != nil ? .read : .delivered,
                                     timeStamp: Int((r.readAt ?? r.deliveredAt)?.timeIntervalSince1970 ?? 0))
        receipt.deliveredAt = r.deliveredAt?.timeIntervalSince1970 ?? 0
        receipt.readAt = r.readAt?.timeIntervalSince1970 ?? 0
        return receipt
    }

    /// What the configurator fills the header bubble from: always right, no avatar, no thread view,
    /// no interactions (batch plan §2.1).
    func bubbleContext(for raw: BaseMessage) -> BubbleContext {
        let width = view.bounds.width > 0 ? view.bounds.width : UIScreen.main.bounds.width
        let bubbleWidth = width - 2 * (MessageInformationMetrics.bubbleInset - MessageListMetrics.p4)
        var keyed: [MessageKind: CometChatMessageTemplate] = [:]
        for template in templates { keyed[template.kind] = template }
        let formatter = dateTimeFormatter
        var context = BubbleContext(
            templates: keyed, style: CometChatMessageList.style.makeCopy(), theme: theme,
            alignment: { _ in .right },
            maxBubbleWidth: max((bubbleWidth - 2 * MessageListMetrics.p4) / MessageListMetrics.bubbleWidthDivisor, 120),
            hostController: { [weak self] in self },
            presenter: { [weak self] in self },
            services: services,
            sdkMessage: { _ in raw },
            timeText: { message in
                if let custom = formatter?.time(message.sentAt) { return custom }
                let f = DateFormatter()
                f.locale = .current
                f.dateFormat = DateFormatter.dateFormat(fromTemplate: "jmm", options: 0, locale: .current) ?? "h:mm a"
                return f.string(from: message.sentAt)
            })
        context.showsAvatar = { _, _ in false }
        context.hideThreadView = true
        context.currentUserID = loggedInUserUID()
        context.interactions = nil
        context.slotBuilders = nil
        return context
    }

    private func sizeHeader(force: Bool = false) {
        guard isViewLoaded, let headerView else { return }
        let width = tableView.bounds.width > 0 ? tableView.bounds.width : view.bounds.width
        guard width > 0 else { return }
        let height: CGFloat
        if headerView === bubbleHeader {
            height = bubbleHeader.fittingHeight(width: width)
        } else {
            height = headerView.systemLayoutSizeFitting(
                CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
                withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel).height
        }
        if force || tableView.tableHeaderView !== headerView || abs(headerView.frame.height - height) > 0.5
            || abs(headerView.frame.width - width) > 0.5 {
            headerView.frame = CGRect(x: 0, y: 0, width: width, height: max(height, 0))
            tableView.tableHeaderView = headerView
        }
    }

    /// A state view under the bubble, as v5's footer (v5 `:201-238`); nothing without one.
    private func showStateView(_ view: UIView?, hiding other: UIView?) {
        emptyLabel.isHidden = true
        errorLabel.isHidden = true
        activityIndicator.stopAnimating()
        other?.isHidden = true
        guard let view else {
            tableView.tableFooterView = nil
            return
        }
        view.isHidden = false
        setFooter(view, height: 200)
    }

    private func setFooter(_ content: UIView, height: CGFloat) {
        let width = tableView.bounds.width > 0 ? tableView.bounds.width : view.bounds.width
        let container = UIView(frame: CGRect(x: 0, y: 0, width: width, height: height))
        content.removeFromSuperview()
        content.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(content)
        if content === shimmerView {
            NSLayoutConstraint.activate([
                content.topAnchor.constraint(equalTo: container.topAnchor),
                content.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                content.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            ])
        } else {
            NSLayoutConstraint.activate([
                content.centerXAnchor.constraint(equalTo: container.centerXAnchor),
                content.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            ])
        }
        tableView.tableFooterView = container
    }

    private func applyStyleIfLoaded() {
        guard isViewLoaded else { return }
        setupStyle()
        reloadData()
    }

    // MARK: - The store

    /// Bridges the `@Observable` store into the table, re-arming after each change.
    private func observeStore() {
        let generation = observationGeneration
        let store = messageInformationStore
        withObservationTracking {
            _ = store.uiState
            _ = store.receipts
            _ = store.conversationKind
            _ = store.exception
            _ = store.updatedReceiptIndex
            _ = store.addedReceiptIndex
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self, self.observationGeneration == generation else { return }
                self.storeChanged()
                self.observeStore()
            }
        }
    }

    /// The state the last change left — a move into `.error` is a new failure to report.
    private var observedState: MessageInformationUIState?

    /// A change from the store: the realtime shapes animate one row, anything else re-renders.
    func storeChanged() {
        let store = messageInformationStore
        if case .error(let error) = store.uiState, observedState != store.uiState { report(error) }
        observedState = store.uiState
        let newRegion = Self.region(for: store.uiState, kind: store.conversationKind)
        let old = renderedReceipts, new = store.receipts
        guard isViewLoaded, newRegion == region, region == .groupRows else {
            renderCurrentState()
            return
        }
        if new.count == old.count + 1, Array(new.dropFirst()) == old {
            renderedReceipts = new
            tableView.insertRows(at: [IndexPath(row: 0, section: 0)], with: .automatic)
        } else if new.count == old.count {
            let changed = new.indices.filter { new[$0] != old[$0] }
            renderedReceipts = new
            if !changed.isEmpty {
                tableView.reloadRows(at: changed.map { IndexPath(row: $0, section: 0) }, with: .none)
            }
        } else {
            renderCurrentState()
        }
    }

    /// MI7: an exception the store already holds is reported when the screen loads or the store is set.
    private func reportStaleError() {
        observedState = messageInformationStore.uiState
        if let exception = messageInformationStore.exception { report(exception) }
    }

    /// Calls `setOnError` and the delegate (MI-V3: v5 stored its closure and never called it).
    func report(_ error: CometChatError) {
        onError?(CometChatException(errorCode: error.code, errorDescription: error.message))
        delegate?.onError?(error: NSError(domain: "CometChatMessageInformation", code: 0,
                                          userInfo: [NSLocalizedDescriptionKey: error.message,
                                                     "code": error.code]))
    }

    /// Chains a configuration's error closure after the one already set.
    func chain(onError next: @escaping (CometChatException) -> Void) {
        let previous = onError
        onError = { error in previous?(error); next(error) }
    }

    /// Replaces the store and starts observing it.
    func replaceStore(_ store: CometChatMessageInformationStore) {
        messageInformationStore = store
        observationGeneration += 1
        guard isViewLoaded else { return }
        observeStore()
        if let message, store.message !== message { store.setMessage(message) }
        buildBubbleView()
        renderCurrentState()
        reportStaleError()
    }
}
