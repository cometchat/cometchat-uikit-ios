import UIKit
import CometChatSDK
import CometChatCore

/// **A conversation's pinned messages, natively in UIKit** — an `open` view controller over
/// `CometChatListBase`, as v5's is.
///
/// Behaviour is Android's Kotlin View toolkit (`chatuikit-kotlin/…/pinnedmessages/`, ff3d94b42) with
/// the rulings of `plans/ios-uikit-v6-pinnedmessages/plan.md` §5, on the shared
/// `PinnedMessagesStore`; names are v5's; the look is v5's.
///
/// * Each row is the message list's own bubble cell, `CometChatMessageBubble`, filled by the shared
///   `MessageBubbleConfigurator` (gaps G2) on the left in its sender's colours, under "name • date".
/// * A tap anywhere on a row is `onMessageClicked` — jump to the message with
///   `CometChatMessageList.goToMessage(withId:)`. The bubble's content is not interactive (D7).
/// * A long press opens Info, Copy, Translate, Unpin and Delete as the store allows (D4) — Info is
///   `CometChatMessageInformation` in a sheet, as the message list opens it; a trailing swipe offers
///   Unpin (D6). Unpin and Delete ask first.
/// * v5's shimmer, empty art and Retry; pull to refresh (D2, D3, D13).
///
/// v5's panel had 26 setters; this keeps the four Android's Kotlin screen has a behaviour for —
/// the conversation, `onMessageClicked`, `textFormatters`, `onBack` — plus `style` and `onError`
/// (ruling D1), and the list base's three state-view setters.
@objc(CometChatPinnedMessages)
@MainActor
open class CometChatPinnedMessages: CometChatListBase, UITableViewDataSource, UITableViewDelegate {

    // MARK: - Style

    /// The default every new screen copies.
    @objc public static var style = PinnedMessagesStyle()
    @objc public var style: PinnedMessagesStyle = CometChatPinnedMessages.style.makeCopy() {
        didSet { if isViewLoaded { setupStyle(); tableView.reloadData() } }
    }

    // MARK: - Visibility

    /// Shown by default — the screen is always pushed (the base's `true` is v5's root-list default).
    @objc open override var hideBackButton: Bool { didSet { if isViewLoaded { applyBackButton() } } }

    // MARK: - State

    /// The screen's store — fetch, unpin, delete, copy, translate and the live events.
    public let pinnedMessagesStore: PinnedMessagesStore

    private var rows: [ChatMessage] = []
    private var onMessageClickedHandler: ((BaseMessage) -> Void)?
    private var onBackHandler: (() -> Void)?
    private var onErrorHandler: ((CometChatSDK.CometChatException) -> Void)?
    private var textFormatters: [any CometChatTextFormatter]?
    private var backItem: UIBarButtonItem?
    private var presentedUnpin: PinSaveConfirmation?
    private var presentedDelete: PinnedMessageDeleteConfirmation?
    /// The conversation set before the view loaded — applied once the store listens, so a pin that
    /// lands while the first page is in flight is not missed.
    private var pendingUser: CometChatSDK.User?
    private var pendingGroup: CometChatSDK.Group?
    private var isStarted = false

    /// The bubbles' audio player and poll vote — one set per screen, as Message Information has.
    private let services = MessageBubbleServices()
    private let shimmerView = PinnedMessagesShimmerUIView()
    private let emptyStateView = ListStateUIView(showsRetry: false)
    private let errorStateView = ListStateUIView(showsRetry: true)

    // MARK: - Init

    /// v5's initialiser — Android's `setUser` / `setGroup`. Pass a user or a group.
    public init(user: CometChatSDK.User? = nil, group: CometChatSDK.Group? = nil,
                pinnedMessagesStore: PinnedMessagesStore? = nil) {
        self.pinnedMessagesStore = pinnedMessagesStore ?? PinnedMessagesStore(toolkit: .uiKit)
        super.init(nibName: nil, bundle: nil)
        hideBackButton = false
        pendingUser = group == nil ? user : nil
        pendingGroup = group
    }

    /// Objective-C entry point; set the conversation with ``set(user:)`` or ``set(group:)``.
    @objc public convenience override init(nibName: String?, bundle: Bundle?) {
        self.init(user: nil, group: nil, pinnedMessagesStore: nil)
    }

    public required init?(coder: NSCoder) {
        self.pinnedMessagesStore = PinnedMessagesStore(toolkit: .uiKit)
        super.init(coder: coder)
        hideBackButton = false
    }

    // MARK: - Setters (v5's names)

    @discardableResult
    @objc public func set(user: CometChatSDK.User) -> Self {
        if isStarted { pinnedMessagesStore.setUser(user) } else { pendingUser = user; pendingGroup = nil }
        return self
    }

    @discardableResult
    @objc public func set(group: CometChatSDK.Group) -> Self {
        if isStarted { pinnedMessagesStore.setGroup(group) } else { pendingGroup = group; pendingUser = nil }
        return self
    }

    /// A row was tapped — v5's `onMessageClicked`, Android's `setOnMessageClickListener`.
    @discardableResult
    @objc public func set(onMessageClicked: @escaping (BaseMessage) -> Void) -> Self {
        onMessageClickedHandler = onMessageClicked; return self
    }

    /// Replaces the mentions formatter for every row and for Copy — Android's `setTextFormatters`.
    @discardableResult
    public func set(textFormatters: [any CometChatTextFormatter]) -> Self {
        self.textFormatters = textFormatters
        pinnedMessagesStore.textFormatters = textFormatters
        return self
    }

    /// The back button — Android's `setOnBackClickListener`. With none set it pops.
    @discardableResult
    @objc public func set(onBack: @escaping () -> Void) -> Self { onBackHandler = onBack; return self }

    @discardableResult
    @objc public func set(onError: @escaping (CometChatSDK.CometChatException) -> Void) -> Self {
        onErrorHandler = onError; return self
    }

    @discardableResult
    @objc public func set(style: PinnedMessagesStyle) -> Self { self.style = style; return self }

    // MARK: - Lifecycle

    /// **Override point** (v5's `defaultSetup`).
    open override func defaultSetup() {
        chrome = .navigationBar
        prefersLargeTitles = false
        hideSearch = true
        super.defaultSetup()
        title = title ?? CometChatStrings.pinnedMessagesTitle
        installStateViews()
        tableView.register(CometChatMessageBubble.self, forCellReuseIdentifier: CometChatMessageBubble.identifier)
        tableView.separatorStyle = .none
        tableView.allowsSelection = true
        tableView.estimatedRowHeight = 80
        tableView.rowHeight = UITableView.automaticDimension
        tableView.dataSource = self
        tableView.delegate = self
        tableView.accessibilityIdentifier = "cometchat.pinnedMessages"
        let refresh = UIRefreshControl()
        refresh.addTarget(self, action: #selector(refreshTriggered), for: .valueChanged)
        tableView.refreshControl = refresh
        applyBackButton()

        pinnedMessagesStore.textFormatters = textFormatters ?? [CometChatMentionsFormatter()]
        pinnedMessagesStore.onError = { [weak self] error in self?.report(error) }
        showLoadingView()
        observeStore()
        pinnedMessagesStore.start()
        isStarted = true
        if let pendingGroup { pinnedMessagesStore.setGroup(pendingGroup) }
        else if let pendingUser { pinnedMessagesStore.setUser(pendingUser) }
        pendingUser = nil; pendingGroup = nil
    }

    open override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if hideNavigationBar { navigationController?.setNavigationBarHidden(true, animated: false) }
        navigationController?.navigationBar.prefersLargeTitles = false
        navigationItem.largeTitleDisplayMode = .never
    }

    /// v5's custom back item: a `chevron.left` that pops unless `onBack` is set (v5 `:186-214`).
    private func applyBackButton() {
        navigationItem.hidesBackButton = true
        let item = UIBarButtonItem(image: UIImage(systemName: "chevron.left"), style: .plain, target: self,
                                   action: #selector(backTapped))
        item.accessibilityLabel = CometChatStrings.goBack
        item.accessibilityIdentifier = "cometchat.back"
        backItem = item
        navigationItem.leftBarButtonItems = hideBackButton ? nil : [item]
    }

    @objc private func backTapped() {
        if let onBackHandler { onBackHandler(); return }
        navigationController?.popViewController(animated: true)
    }

    @objc private func refreshTriggered() { pinnedMessagesStore.refresh() }

    private func report(_ error: CometChatError) {
        onErrorHandler?(CometChatException(errorCode: error.code, errorDescription: error.message))
    }

    // MARK: - Style

    /// **Override point** (v5's `setupStyle`).
    open override func setupStyle() {
        super.setupStyle()
        let background = style.backgroundColor ?? theme.background1
        view.backgroundColor = background
        tableView.backgroundColor = background
        backItem?.tintColor = style.navigationBarItemsTintColor ?? theme.iconTintHighlight
        configure(emptyStateView, image: CometChatAsset.pinnedEmpty.uiImage,
                  title: CometChatStrings.noPinnedMessages, titleFont: style.emptyTitleTextFont,
                  titleColor: style.emptyTitleTextColor, subtitle: CometChatStrings.noPinnedMessagesSubtitle,
                  subtitleFont: style.emptySubTitleFont, subtitleColor: style.emptySubTitleTextColor)
        configure(errorStateView, image: CometChatAsset.errorState.uiImage,
                  title: CometChatStrings.errorConversationsTitle, titleFont: style.errorTitleTextFont,
                  titleColor: style.errorTitleTextColor, subtitle: CometChatStrings.somethingWentWrongPleaseTryAgain,
                  subtitleFont: style.errorSubTitleFont, subtitleColor: style.errorSubTitleTextColor)
        let retry = errorStateView.retryButton
        retry.setTitleColor(style.retryButtonTextColor ?? theme.primaryButtonText, for: .normal)
        retry.titleLabel?.font = style.retryButtonTextFont ?? theme.buttonMedium
        retry.backgroundColor = style.retryButtonBackgroundColor ?? theme.primaryButtonBackground
        retry.layer.cornerRadius = style.retryButtonCornerRadius
        shimmerView.surface = theme.background3
    }

    private func configure(_ state: ListStateUIView, image: UIImage, title: String, titleFont: UIFont?,
                           titleColor: UIColor?, subtitle: String, subtitleFont: UIFont?, subtitleColor: UIColor?) {
        state.imageView.image = image
        state.titleLabel.text = title
        state.titleLabel.font = titleFont ?? theme.heading3Bold
        state.titleLabel.textColor = titleColor ?? theme.textPrimary
        state.subtitleLabel.text = subtitle
        state.subtitleLabel.font = subtitleFont ?? theme.bodyRegular
        state.subtitleLabel.textColor = subtitleColor ?? theme.textSecondary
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
        errorStateView.onRetry = { [weak self] in self?.pinnedMessagesStore.retry() }
        hideStateViews()
    }

    /// **Override point.** v5's `StateView` with the pin art; a view given to `set(emptyView:)` wins.
    open override func showEmptyView() {
        hideStateViews()
        guard !disableEmptyState else { return }
        if let customEmptyView { customEmptyView.isHidden = false } else { emptyStateView.isHidden = false }
    }

    /// **Override point.** With Retry (D3).
    open override func showErrorView() {
        hideStateViews()
        guard !hideErrorView else { return }
        if let customErrorView { customErrorView.isHidden = false } else { errorStateView.isHidden = false }
    }

    /// **Override point.** v5's bubble shimmer (D2).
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
    @objc open func reloadData() { tableView.reloadData() }

    /// Bridges `@Observable` into UIKit — re-armed after every change, because
    /// `withObservationTracking` fires once.
    private func observeStore() {
        render()
        withObservationTracking {
            _ = pinnedMessagesStore.uiState
            _ = pinnedMessagesStore.messages
            _ = pinnedMessagesStore.isRefreshing
            _ = pinnedMessagesStore.toast
            _ = pinnedMessagesStore.pinSaveConfirmation
            _ = pinnedMessagesStore.deleteConfirmation
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeStore() }
        }
    }

    private func render() {
        switch pinnedMessagesStore.uiState {
        case .loading:
            rows = []; reloadData(); showLoadingView()
        case .content:
            rows = pinnedMessagesStore.messages; hideStateViews(); reloadData()
            if rows.isEmpty { showEmptyView() }
        case .empty:
            rows = []; reloadData(); showEmptyView()
        case .error:
            rows = []; reloadData(); showErrorView()
        }
        if !pinnedMessagesStore.isRefreshing, tableView.refreshControl?.isRefreshing == true {
            tableView.refreshControl?.endRefreshing()
        }
        if let toast = pinnedMessagesStore.toast {
            CometChatToast.show(toast, on: self)
            pinnedMessagesStore.clearToast()
        }
        if let unpin = pinnedMessagesStore.pinSaveConfirmation, presentedUnpin != unpin { presentUnpin(unpin) }
        if let delete = pinnedMessagesStore.deleteConfirmation, presentedDelete != delete { presentDelete(delete) }
    }

    /// v5's `PinSaveConfirmation` alert: Cancel, then Unpin as the preferred, non-destructive action.
    private func presentUnpin(_ confirmation: PinSaveConfirmation) {
        presentedUnpin = confirmation
        let alert = CometChatAlert.controller(title: confirmation.title, message: confirmation.body, style: .alert,
                                              theme: theme)
        alert.addAction(UIAlertAction(title: confirmation.cancelTitle, style: .cancel) { [weak self] _ in
            self?.presentedUnpin = nil
            self?.pinnedMessagesStore.dismissUnpinConfirmation()
        })
        let confirm = UIAlertAction(title: confirmation.confirmTitle, style: .default) { [weak self] _ in
            self?.presentedUnpin = nil
            self?.pinnedMessagesStore.confirmUnpin(confirmation)
        }
        alert.addAction(confirm)
        alert.preferredAction = confirm
        present(alert, animated: true)
    }

    /// The delete confirmation (K `:195-213`) as a system alert, Delete destructive.
    private func presentDelete(_ confirmation: PinnedMessageDeleteConfirmation) {
        presentedDelete = confirmation
        let alert = CometChatAlert.controller(title: confirmation.title, message: confirmation.body, style: .alert,
                                              theme: theme)
        alert.addAction(UIAlertAction(title: confirmation.cancelTitle, style: .cancel) { [weak self] _ in
            self?.presentedDelete = nil
            self?.pinnedMessagesStore.dismissDeleteConfirmation()
        })
        alert.addAction(UIAlertAction(title: confirmation.confirmTitle, style: .destructive) { [weak self] _ in
            self?.presentedDelete = nil
            self?.pinnedMessagesStore.confirmDelete(confirmation)
        })
        present(alert, animated: true)
    }

    // MARK: - Table

    open func numberOfSections(in tableView: UITableView) -> Int { 1 }

    open func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { rows.count }

    open func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: CometChatMessageBubble.identifier, for: indexPath)
        guard let bubble = cell as? CometChatMessageBubble, rows.indices.contains(indexPath.row) else { return cell }
        let message = rows[indexPath.row]
        // `nil` on a seeded store — the row still draws from its value.
        let raw = pinnedMessagesStore.sdkMessage(for: message)
        let me = pinnedMessagesStore.currentUserID
        MessageBubbleConfigurator(bubbleContext(raw: raw, currentUserID: me)).configure(bubble, with: message)
        // The pinned row: "name • date", no quote (KA `:188-214`); the configurator drew no replies row.
        bubble.set(headerView: header(for: message, currentUserID: me))
        bubble.set(replyView: nil)
        // The row is the tap target; the bubble's content does nothing (D7).
        bubble.contentView.isUserInteractionEnabled = false
        bubble.selectionStyle = .none
        bubble.backgroundColor = .clear
        bubble.accessibilityIdentifier = "cometchat.pinnedMessages.row.\(message.id)"
        bubble.accessibilityTraits.insert(.button)
        return bubble
    }

    open func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: false)
        guard rows.indices.contains(indexPath.row),
              let raw = pinnedMessagesStore.sdkMessage(for: rows[indexPath.row]) else { return }
        onMessageClickedHandler?(raw)
    }

    /// The long-press menu (KA `:298-323`), as the system's context menu.
    open func tableView(_ tableView: UITableView, contextMenuConfigurationForRowAt indexPath: IndexPath,
                        point: CGPoint) -> UIContextMenuConfiguration? {
        guard rows.indices.contains(indexPath.row) else { return nil }
        let message = rows[indexPath.row]
        let options = pinnedMessagesStore.options(for: message)
        guard !options.isEmpty else { return nil }
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
            UIMenu(children: options.map { option in
                let image: UIImage? = switch option.icon {
                case .system(let name)?: UIImage(systemName: name)
                case .asset(let asset)?: asset.uiImage
                case nil: nil
                }
                let action = UIAction(title: option.title, image: image) { _ in
                    // Info is the toolkit's (the store's `select` leaves it).
                    if option.id == .messageInformation { self?.presentInformation(for: message) }
                    else { self?.pinnedMessagesStore.select(option.id, message: message) }
                }
                if option.id == .delete { action.attributes = .destructive }
                action.accessibilityIdentifier = "cometchat.pinnedMessages.option.\(option.id.rawValue)"
                return action
            })
        }
    }

    /// Message Information over the row — the message list's sheet (`CometChatMessageList+Satellites`):
    /// the screen in a navigation controller, a medium / large page sheet with a grabber, the screen's
    /// text formatters, an error to `onError`; the message set last.
    open func presentInformation(for message: ChatMessage) {
        guard let raw = pinnedMessagesStore.sdkMessage(for: message) else { return }
        let screen = CometChatMessageInformation()
        screen.set(textFormatters: pinnedMessagesStore.textFormatters)
        screen.setOnError { [weak self] error in self?.onErrorHandler?(error) }
        screen.set(message: raw)
        let controller = UINavigationController(rootViewController: screen)
        controller.modalPresentationStyle = .pageSheet
        if let sheet = controller.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
            if screen.style.cornerRadius > 0 { sheet.preferredCornerRadius = screen.style.cornerRadius }
        }
        present(controller, animated: true)
    }

    /// v5's trailing swipe: "Unpin message", in the error colour, asking first (ruling D6).
    open func tableView(_ tableView: UITableView,
                        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard rows.indices.contains(indexPath.row), pinnedMessagesStore.canUnpin(rows[indexPath.row]) else { return nil }
        let message = rows[indexPath.row]
        let action = UIContextualAction(style: .destructive, title: CometChatStrings.unpinMessage) { [weak self] _, _, done in
            done(false)
            self?.pinnedMessagesStore.requestUnpin(message)
        }
        action.backgroundColor = style.unpinActionBackgroundColor ?? theme.error
        action.image = UIImage(systemName: "pin.slash")?
            .withTintColor(style.unpinIconTint ?? theme.white, renderingMode: .alwaysOriginal)
        action.accessibilityLabel = CometChatStrings.unpinMessage
        let configuration = UISwipeActionsConfiguration(actions: [action])
        configuration.performsFirstActionWithFullSwipe = false
        return configuration
    }

    /// What a pinned row is filled from (gaps G2, G3): the message list's style and built-in views,
    /// every row on the left with its avatar, the colours its sender's side, no receipt (D11), no
    /// "N replies" row, no gesture — the table owns the tap, the menu and the swipe.
    private func bubbleContext(raw: BaseMessage?, currentUserID: String?) -> BubbleContext {
        let width = tableView.bounds.width > 0 ? tableView.bounds.width : view.bounds.width
        var context = BubbleContext(
            style: CometChatMessageList.style.makeCopy(), theme: theme,
            alignment: { $0.kind.isCentred ? .center : .left },
            maxBubbleWidth: max((width - 2 * MessageListMetrics.p4) / MessageListMetrics.bubbleWidthDivisor, 120),
            hostController: { [weak self] in self },
            presenter: { [weak self] in self },
            services: services,
            sdkMessage: { _ in raw },
            timeText: { message in
                let f = DateFormatter()
                f.locale = .current
                f.dateFormat = DateFormatter.dateFormat(fromTemplate: "jmm", options: 0, locale: .current) ?? "h:mm a"
                return f.string(from: message.sentAt)
            })
        context.colourAlignment = { message in
            if message.kind.isCentred { return .center }
            return PinnedMessagesText.isOwn(message, currentUserID: currentUserID) ? .right : .left
        }
        context.showsAvatar = { _, alignment in alignment == .left }
        context.hideReceipts = true
        context.hideThreadView = true
        context.currentUserID = currentUserID
        context.interactions = nil
        context.slotBuilders = nil
        return context
    }

    // MARK: - Header

    /// "Alice • 01/01/25" — Android's header, v5's name font and colour.
    private func header(for message: ChatMessage, currentUserID: String?) -> UIView {
        let name = UILabel()
        name.text = PinnedMessagesText.senderName(message, currentUserID: currentUserID)
        name.font = style.bubbleHeaderFont ?? theme.caption1Medium
        name.textColor = style.bubbleHeaderTextColor ?? theme.primary
        name.adjustsFontForContentSizeCategory = true
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let stack = UIStackView(arrangedSubviews: [name])
        stack.axis = .horizontal
        stack.spacing = 4
        stack.alignment = .firstBaseline
        let date = PinnedMessagesText.date(message.sentAt)
        if !date.isEmpty {
            for text in [PinnedMessagesText.separator, date] {
                let label = UILabel()
                label.text = text
                label.font = style.bubbleDateFont ?? theme.caption1Regular
                label.textColor = style.bubbleDateTextColor ?? theme.textSecondary
                label.adjustsFontForContentSizeCategory = true
                label.setContentCompressionResistancePriority(.required, for: .horizontal)
                stack.addArrangedSubview(label)
            }
        }
        stack.accessibilityIdentifier = "cometchat.pinnedMessages.row.header"
        return stack
    }
}

/// v5's `PinnedMessagesShimmerView` (ruling D2): ten rows, a 32-pt disc and a 44-pt block whose width
/// cycles 190, 140, 230, 165.
final class PinnedMessagesShimmerUIView: UIView {
    var surface: UIColor = .systemGray5 { didSet { blocks.forEach { $0.backgroundColor = surface } } }
    private var blocks: [UIView] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        let rows = UIStackView()
        rows.axis = .vertical
        rows.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rows)
        NSLayoutConstraint.activate([
            rows.topAnchor.constraint(equalTo: topAnchor),
            rows.leadingAnchor.constraint(equalTo: leadingAnchor),
            rows.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
        ])
        let widths: [CGFloat] = [190, 140, 230, 165]
        for index in 0..<10 {
            let disc = UIView(); disc.layer.cornerRadius = 16
            let bubble = UIView(); bubble.layer.cornerRadius = 12
            for (view, size) in [(disc, CGSize(width: 32, height: 32)), (bubble, CGSize(width: widths[index % 4], height: 44))] {
                view.translatesAutoresizingMaskIntoConstraints = false
                view.widthAnchor.constraint(equalToConstant: size.width).isActive = true
                view.heightAnchor.constraint(equalToConstant: size.height).isActive = true
                blocks.append(view)
            }
            let row = UIStackView(arrangedSubviews: [disc, bubble])
            row.axis = .horizontal; row.alignment = .top; row.spacing = 8
            row.isLayoutMarginsRelativeArrangement = true
            row.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16)
            rows.addArrangedSubview(row)
        }
        clipsToBounds = true
        isAccessibilityElement = true
        accessibilityLabel = CometChatStrings.pinnedMessagesTitle
        accessibilityIdentifier = "cometchat.pinnedMessages.shimmer"
        blocks.forEach { $0.backgroundColor = surface }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
}
