import UIKit
import CometChatSDK
import CometChatCore

/// The reaction list's callbacks — a delegate **and** fluent setters, as the message list ships
/// both. `onReactionListItemClick` is the list's existing name for this row
/// (`MessageListTypes.swift:128`).
@objc(CometChatReactionListDelegate)
@MainActor
public protocol CometChatReactionListDelegate: AnyObject {
    /// A row was tapped — after the removal starts, on my own row.
    @objc optional func onReactionListItemClick(reaction: CometChatSDK.Reaction, message: BaseMessage)
    /// The last reaction is gone; dismiss the sheet.
    @objc optional func onEmpty()
    /// A fetch failed.
    @objc optional func onError(error: NSError)
}

/// **The reaction list, natively in UIKit** — a strip of tabs ("All N", then one per emoji) over a
/// 1 pt line over the people who reacted.
///
/// Behaviour is the Android View toolkit's `CometChatReactionList` (`KRL`) over the shared
/// ``CometChatReactionListStore``; the look, the type (a `UIViewController`, presented as a
/// `.medium()` sheet with a grabber) and the names are v5's:
///
/// ```swift
/// let list = CometChatReactionList()
///     .set(message: message)
///     .set(onEmpty: { [weak self] in self?.dismiss(animated: true) })
/// list.sheetPresentationController?.detents = [.medium()]
/// list.sheetPresentationController?.prefersGrabberVisible = true
/// present(list, animated: true)
/// ```
///
/// ## Where v6 differs from v5
///
/// The sheet **opens on All**; a tab tap **moves the underline only** and the rows change on the
/// next scroll to the end (RL1); my row reads "You"; `set(onClick:)` is **additive** — my row is
/// removed and the callback fires; removal waits for the SDK and fails silently (RL23); the All
/// count can drop twice after my removal (RL3); the host dismisses on `onEmpty`.
@objc(CometChatReactionList)
@MainActor
open class CometChatReactionList: UIViewController {

    // MARK: - Style (v5: V5RL:15-24)

    /// The default style every list created afterwards copies — v5's static.
    @objc public static var style = ReactionListStyle()
    /// The default row avatar every list created afterwards copies — v5's static. Unset values
    /// follow the theme: `extendedPrimary500`, white `heading4Bold` initials.
    @objc public static var avatarStyle = AvatarStyle()

    /// This list's style.
    @objc public var style: ReactionListStyle = CometChatReactionList.style.copyStyle() {
        didSet { if isViewLoaded { setupStyle(); reloadData() } }
    }
    /// This list's row avatar — what the rows apply (``ReactionListStyle/avatarStyle`` is not).
    @objc public var avatarStyle: AvatarStyle = CometChatReactionList.avatarStyle.makeCopy() {
        didSet { if isViewLoaded { reloadData() } }
    }

    // MARK: - Flags

    /// v5's name for Compose's `hideLoadingState`: loading shows nothing under the strip.
    @objc public var disableLoadingState = false
    /// Compose's `hideErrorState`: an error shows nothing under the strip.
    @objc public var disableErrorState = false
    /// Hides the separators between rows. Default `true`, the Kotlin toolkit's effective value;
    /// the line under the strip always draws.
    @objc public var hideSeparator = true {
        didSet { if isViewLoaded { reloadData() } }
    }

    // MARK: - Data (the View toolkit's getters)

    /// The message whose reactions are listed.
    @objc public internal(set) var message: BaseMessage?
    /// The builder each tab's request starts from.
    @objc public internal(set) var reactionRequestBuilder: ReactionsRequestBuilder?
    /// The tab selected once the message is set.
    @objc public internal(set) var defaultReaction: String?
    /// The state, shared with the SwiftUI toolkit. One per controller unless ``set(store:)``.
    public internal(set) var store = CometChatReactionListStore()

    // MARK: - Slots and views

    /// Shown instead of the shimmer — **read**, unlike v5 (RL-V3).
    @objc public internal(set) var loadingStateView: UIView?
    /// Shown instead of the error text.
    @objc public internal(set) var errorStateView: UIView?
    /// Replaces the default error text.
    @objc public internal(set) var errorStateText: String?
    /// The row style set by ``set(listItemStyle:)``.
    @objc public internal(set) var listItemStyle: ReactionListItemStyle?

    /// Replaces a whole row; the row stays tappable.
    @objc public internal(set) var listItemView: ((CometChatSDK.Reaction) -> UIView)?
    /// Replaces the avatar.
    @objc public internal(set) var leadingView: ((CometChatSDK.Reaction) -> UIView)?
    /// Replaces "You" or the name.
    @objc public internal(set) var titleView: ((CometChatSDK.Reaction) -> UIView)?
    /// Replaces the line under the name — consulted for every row.
    @objc public internal(set) var subtitleView: ((CometChatSDK.Reaction) -> UIView)?
    /// Replaces the emoji — v5's "tail".
    @objc public internal(set) var tailView: ((CometChatSDK.Reaction) -> UIView)?

    /// The row cell — `CometChatReactionListItem` or a subclass.
    @objc public var listItemCellClass: AnyClass = CometChatReactionListItem.self {
        didSet { if isViewLoaded { registerCells() } }
    }
    /// The tab cell — `ReactionListTabCell` or a subclass.
    @objc public var tabCellClass: AnyClass = ReactionListTabCell.self {
        didSet { if isViewLoaded { registerCells() } }
    }

    @objc public weak var delegate: CometChatReactionListDelegate?

    var onClick: ((CometChatSDK.Reaction, BaseMessage) -> Void)?
    /// Called when the tabs run out — the Kotlin view's first `onEmpty` (`KRL:309-316`). The message
    /// list's presenter sets it so its `onEmpty` runs twice, as Kotlin's does (RL10); the
    /// controller's own `onEmpty` fires once, on the `.empty` state.
    var onTabsEmptied: (() -> Void)?
    var onEmptyHandler: (() -> Void)?
    var onErrorHandler: ((NSError) -> Void)?

    // MARK: - Subviews (internal, as v5's)

    let tabsCollectionView: UICollectionView
    let separatorView = UIView()
    let tableView = UITableView(frame: .zero, style: .plain)
    /// Holds the shimmer or the custom loading view, under the strip.
    let loadingContainer = UIView()
    /// Holds the error text or the custom error view, under the strip.
    let errorContainer = UIView()
    let errorLabel = UILabel()
    let shimmerView = CometChatReactionListShimmer()
    private var separatorHeightConstraint: NSLayoutConstraint?

    // MARK: - Rendered values

    /// The rows drawn, the store's `reactedUsers`.
    private(set) var rows: [ReactedUser] = []
    /// The tabs drawn, the store's `reactionHeaders`.
    private(set) var tabs: [ReactionTab] = []
    private(set) var activeTabIndex = 0
    private var renderedState: ReactionListUIState?
    private var observing = false

    var theme: CometChatUIKitTheme { .shared }

    // MARK: - Init

    public init() {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.minimumLineSpacing = 0
        layout.minimumInteritemSpacing = 0
        tabsCollectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(nibName: nil, bundle: nil)
    }

    /// Not supported: the list is built in code. Traps.
    public required init?(coder: NSCoder) {
        fatalError("CometChatReactionList is built in code; init(coder:) is not supported")
    }

    // MARK: - Override points

    /// **Override point.** Builds, starts the store and issues the first fetch — v5's
    /// `setUpDelegate`, `buildUI`, `fetchReactions` (V5RL:67-72). Call `super`.
    open override func viewDidLoad() {
        super.viewDidLoad()
        buildUI()
        setupStyle()
        startStore()
    }

    /// **Override point.** Applies the style again, so a style set after `present` applies, as v5
    /// (V5RL:74). Call `super`.
    open override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        setupStyle()
    }

    /// **Override point.** The strip, the line, the rows and the two state containers, with v5's
    /// constraints (V5RL:194-229). Call `super`.
    @objc open func buildUI() {
        let m = ReactionListUIKitMetrics.self
        let strip = tabsCollectionView
        strip.translatesAutoresizingMaskIntoConstraints = false
        strip.backgroundColor = .clear
        strip.showsHorizontalScrollIndicator = false
        strip.showsVerticalScrollIndicator = false
        strip.dataSource = self
        strip.delegate = self

        separatorView.translatesAutoresizingMaskIntoConstraints = false

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 56
        registerCells()

        for container in [loadingContainer, errorContainer] {
            container.translatesAutoresizingMaskIntoConstraints = false
            container.isHidden = true
        }
        errorLabel.translatesAutoresizingMaskIntoConstraints = false
        errorLabel.textAlignment = .center
        errorLabel.numberOfLines = 0
        errorLabel.adjustsFontForContentSizeCategory = true
        errorLabel.accessibilityIdentifier = "cometchat.reactionList.error"
        shimmerView.translatesAutoresizingMaskIntoConstraints = false

        [strip, separatorView, tableView, loadingContainer, errorContainer].forEach(view.addSubview)
        let separatorHeight = separatorView.heightAnchor.constraint(equalToConstant: style.separatorHeight)
        separatorHeightConstraint = separatorHeight
        NSLayoutConstraint.activate([
            strip.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            strip.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            strip.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: m.stripTopInset),
            strip.heightAnchor.constraint(equalToConstant: m.stripHeight),

            separatorHeight,
            separatorView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            separatorView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            separatorView.topAnchor.constraint(equalTo: strip.bottomAnchor),

            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: m.tableInset),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -m.tableInset),
            tableView.topAnchor.constraint(equalTo: separatorView.bottomAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        for container in [loadingContainer, errorContainer] {
            NSLayoutConstraint.activate([
                container.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                container.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                container.topAnchor.constraint(equalTo: separatorView.bottomAnchor),
                container.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            ])
        }
    }

    /// **Override point.** Applies ``style`` over the theme — v5's `setupStyle` (V5RL:165-174).
    /// The sheet's own radius is never touched (RL-V1). Call `super`.
    @objc open func setupStyle() {
        let s = style, t = theme
        view.backgroundColor = s.backgroundColor ?? t.background1
        view.layer.borderWidth = s.borderWidth
        view.layer.borderColor = (s.borderColor ?? t.strokeLight).resolvedColor(with: traitCollection).cgColor
        if s.cornerRadius > 0 {
            view.layer.cornerRadius = s.cornerRadius
            view.layer.masksToBounds = true
        }
        separatorView.backgroundColor = s.separatorColor ?? t.strokeDefault
        separatorHeightConstraint?.constant = s.separatorHeight
        errorLabel.textColor = s.errorTextColor ?? t.textSecondary
        errorLabel.font = s.errorTextFont ?? t.bodyRegular
        errorContainer.backgroundColor = s.backgroundColor ?? t.background1
        loadingContainer.backgroundColor = s.backgroundColor ?? t.background1
        shimmerView.baseColor = t.background4
        shimmerView.highlightColor = t.background3
        tabsCollectionView.reloadData()
    }

    /// **Override point.** Installs the shimmer — or ``loadingStateView`` — under the strip,
    /// unless ``disableLoadingState`` (V5RL:176-185). Call `super`.
    @objc open func showLoadingView() {
        guard !disableLoadingState else { return }
        loadingContainer.subviews.forEach { $0.removeFromSuperview() }
        let loading = loadingStateView ?? shimmerView
        loading.translatesAutoresizingMaskIntoConstraints = false
        loadingContainer.addSubview(loading)
        NSLayoutConstraint.activate([
            loading.leadingAnchor.constraint(equalTo: loadingContainer.leadingAnchor),
            loading.trailingAnchor.constraint(equalTo: loadingContainer.trailingAnchor),
            loading.topAnchor.constraint(equalTo: loadingContainer.topAnchor),
            loading.bottomAnchor.constraint(lessThanOrEqualTo: loadingContainer.bottomAnchor),
        ])
        if loading === shimmerView { shimmerView.startShimmer() }
        loadingContainer.isHidden = false
    }

    /// **Override point.** Removes the loading view (V5RL:187-191). Call `super`.
    @objc open func hideLoadingView() {
        shimmerView.stopShimmer()
        loadingContainer.subviews.forEach { $0.removeFromSuperview() }
        loadingContainer.isHidden = true
    }

    /// **Override point.** Installs the error text — or ``errorStateView`` — over the row area,
    /// unless ``disableErrorState`` (V5RL:148-163). The strip stays. Call `super`.
    @objc open func addErrorView() {
        guard !disableErrorState else { return }
        errorContainer.subviews.forEach { $0.removeFromSuperview() }
        if let custom = errorStateView {
            custom.translatesAutoresizingMaskIntoConstraints = false
            errorContainer.addSubview(custom)
            NSLayoutConstraint.activate([
                custom.leadingAnchor.constraint(equalTo: errorContainer.leadingAnchor),
                custom.trailingAnchor.constraint(equalTo: errorContainer.trailingAnchor),
                custom.topAnchor.constraint(equalTo: errorContainer.topAnchor),
                custom.bottomAnchor.constraint(equalTo: errorContainer.bottomAnchor),
            ])
        } else {
            errorLabel.text = ReactionListText.errorText(errorStateText)
            errorContainer.addSubview(errorLabel)
            let inset = ReactionListUIKitMetrics.errorInset
            NSLayoutConstraint.activate([
                errorLabel.centerYAnchor.constraint(equalTo: errorContainer.centerYAnchor),
                errorLabel.leadingAnchor.constraint(equalTo: errorContainer.leadingAnchor, constant: inset),
                errorLabel.trailingAnchor.constraint(equalTo: errorContainer.trailingAnchor, constant: -inset),
            ])
        }
        errorContainer.isHidden = false
    }

    /// **Override point.** Re-renders the strip and the rows from the store — the house's refresh
    /// hook. Call `super`.
    @objc open func reloadData() {
        guard isViewLoaded else { return }
        tabsCollectionView.reloadData()
        tableView.reloadData()
    }

    // MARK: - The store

    /// Starts the store and issues the first load, in Compose's order: the builder, the message
    /// (which selects All), the default reaction, the fetch (RL2, RL-Q03).
    private func startStore() {
        store.start()
        if let message {
            if let reactionRequestBuilder { store.setReactionsRequestBuilder(reactionRequestBuilder) }
            store.setBaseMessage(message)
            if let defaultReaction { store.setSelectedReaction(defaultReaction) }
            store.fetchReactedUsers()
        }
        observeStore()
    }

    /// Bridges `@Observable` into UIKit, re-armed after every change.
    private func observeStore() {
        let store = self.store
        render()
        withObservationTracking {
            _ = store.uiState
            _ = store.reactionHeaders
            _ = store.reactedUsers
            _ = store.activeTabIndex
        } onChange: { [weak self, weak store] in
            Task { @MainActor in
                guard let self, let store, self.store === store else { return }
                self.observeStore()
            }
        }
    }

    /// Draws the store's values; each state change is handled once.
    func render() {
        if tabs != store.reactionHeaders || activeTabIndex != store.activeTabIndex {
            let emptied = !tabs.isEmpty && store.reactionHeaders.isEmpty
            tabs = store.reactionHeaders
            if emptied { onTabsEmptied?() }
            activeTabIndex = store.activeTabIndex
            tabsCollectionView.reloadData()
        }
        if rows != store.reactedUsers {
            rows = store.reactedUsers
            tableView.reloadData()
        }
        if renderedState != store.uiState {
            renderedState = store.uiState
            handle(store.uiState)
        }
    }

    /// The Kotlin toolkit's `handleStateChange` (`KRL:345-427`).
    private func handle(_ state: ReactionListUIState) {
        switch state {
        case .loading:
            hideErrorView()
            tableView.isHidden = true
            showLoadingView()
        case .content:
            hideLoadingView()
            hideErrorView()
            tableView.isHidden = false
        case .empty:
            hideLoadingView()
            hideErrorView()
            tableView.isHidden = true
            onEmptyHandler?()
            delegate?.onEmpty?()
        case .error(let error):
            hideLoadingView()
            tableView.isHidden = true
            addErrorView()
            let nsError = NSError(domain: error.code, code: 0, userInfo: [NSLocalizedDescriptionKey: error.message])
            onErrorHandler?(nsError)
            delegate?.onError?(error: nsError)
        }
    }

    private func hideErrorView() {
        errorContainer.subviews.forEach { $0.removeFromSuperview() }
        errorContainer.isHidden = true
    }

    func registerCells() {
        tableView.register(listItemCellClass, forCellReuseIdentifier: CometChatReactionListItem.reuseIdentifier)
        tabsCollectionView.register(tabCellClass, forCellWithReuseIdentifier: ReactionListTabCell.reuseIdentifier)
    }

    // MARK: - Actions

    /// A tab tap selects and **does not fetch** (RL1, `KRL:165-173`).
    func selectTab(at index: Int) {
        guard tabs.indices.contains(index) else { return }
        store.setSelectedReaction(tabs[index].id)
    }

    /// My row removes, then every row calls back — the closure and the delegate, additive
    /// (`KRL:176-187`). A row whose SDK object is gone calls nothing.
    func tapRow(at index: Int) {
        guard rows.indices.contains(index), let message = store.baseMessage else { return }
        let user = rows[index]
        if user.isMe { store.removeReaction(message, emoji: user.emoji) }
        guard let reaction = store.sdkReaction(for: user) else { return }
        onClick?(reaction, message)
        delegate?.onReactionListItemClick?(reaction: reaction, message: message)
    }

    /// The very end of the rows — the next page, with no end gate (RL8; the store drops a call
    /// while one is in flight, RL5).
    func reachedLastRow() {
        store.fetchReactedUsers()
    }

    // MARK: - Store replacement

    func replaceStore(_ store: CometChatReactionListStore) {
        self.store = store
        renderedState = nil
        if isViewLoaded { startStore() }
    }
}

// MARK: - Strip

extension CometChatReactionList: UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {

    public func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        tabs.count
    }

    public func collectionView(_ collectionView: UICollectionView,
                               cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: ReactionListTabCell.reuseIdentifier,
                                                      for: indexPath)
        (cell as? ReactionListTabCell)?.configure(tab: tabs[indexPath.item], isActive: indexPath.item == activeTabIndex,
                                                   style: style, theme: theme)
        return cell
    }

    public func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        selectTab(at: indexPath.item)
    }

    /// A sixth of the strip × 48 — v5's 50 corrected (RL-V2).
    public func collectionView(_ collectionView: UICollectionView, layout: UICollectionViewLayout,
                               sizeForItemAt indexPath: IndexPath) -> CGSize {
        CGSize(width: collectionView.bounds.width / ReactionListUIKitMetrics.tabsPerWidth,
               height: ReactionListUIKitMetrics.stripHeight)
    }
}

// MARK: - Rows

extension CometChatReactionList: UITableViewDataSource, UITableViewDelegate {

    public func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        rows.count
    }

    public func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: CometChatReactionListItem.reuseIdentifier,
                                                 for: indexPath)
        guard let item = cell as? CometChatReactionListItem else { return cell }
        let user = rows[indexPath.row]
        let raw = store.sdkReaction(for: user)
        if let listItemView, let raw {
            item.install(itemView: listItemView(raw))
            item.accessibilityIdentifier = "cometchat.reactionList.row.\(user.id)"
            return item
        }
        item.avatarStyle = avatarStyle
        item.configure(with: user, style: style, itemStyle: listItemStyle, theme: theme,
                       showsSeparator: !hideSeparator && indexPath.row < rows.count - 1)
        if let raw {
            item.applySlots(leading: leadingView?(raw), title: titleView?(raw),
                            subtitle: subtitleView?(raw), trailing: tailView?(raw))
        }
        return item
    }

    public func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        tapRow(at: indexPath.row)
    }

    public func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        if indexPath.row == rows.count - 1 { reachedLastRow() }
    }
}
