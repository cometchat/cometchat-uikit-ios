import UIKit
import CometChatSDK
import CometChatCore

/// Delegate — the UIKit way to observe the members list.
@objc(CometChatGroupMembersDelegate)
public protocol CometChatGroupMembersDelegate: AnyObject {
    @objc optional func onItemClick(groupMember: CometChatSDK.GroupMember, indexPath: IndexPath)
    @objc optional func onItemLongClick(groupMember: CometChatSDK.GroupMember, indexPath: IndexPath)
    @objc optional func onSelection(groupMembers: [CometChatSDK.GroupMember])
    @objc optional func onError(error: NSError)
    @objc optional func onLoad(groupMembers: [CometChatSDK.GroupMember])
    @objc optional func onEmpty()
    @objc optional func onBack()
}

/// **The group-members screen, natively in UIKit.**
///
/// A `UITableView` over the *shared* `GroupMembersStore` — the same store, mapper, permission
/// rules and selection rules the SwiftUI toolkit uses, so the two cannot disagree.
///
/// Its **names and its behaviour are iOS v5's** (`master-v5`): `set(group:)`,
/// `set(trailView:)`, `hideKickMemberOption`, `configureTailView`, `configureMenu`, the fluent
/// builder — and who may do what, what a tap selects, how the confirmations read.
///
/// ```swift
/// let members = CometChatGroupMembers().set(group: group)
/// navigationController?.pushViewController(members, animated: true)
/// ```
///
/// **Who may do what** is read off the viewer's own row: the owner acts on anyone, an admin
/// on moderators and participants, a moderator on participants — and bans nobody.
@objc(CometChatGroupMembers)
open class CometChatGroupMembers: CometChatListBase {

    // MARK: - Data

    /// Shared with the SwiftUI toolkit. Inject one to seed state or share a store. Not
    /// `@objc` (async/await).
    public var groupMembersStore: GroupMembersStore

    private var members: [ChatGroupMember] = []
    private var hasMorePages = false
    /// v5's selection rules, shared with the SwiftUI toolkit.
    private var selection = GroupMembersSelection()
    private var group: CometChatSDK.Group?
    /// What is on screen for the store's dialog.
    private var presentedDialog: GroupMembersDialog = .hidden
    private weak var presentedDialogController: UIViewController?

    // MARK: - Configuration (v5 names)

    /// The style every new instance starts from a copy of — v5's static default.
    @objc public static var style = GroupMembersStyle()

    @objc public weak var delegate: CometChatGroupMembersDelegate?
    @objc public var style = CometChatGroupMembers.style.copied()
    /// v5: hides the presence dot.
    @objc open var hideUserStatus = false { didSet { reloadIfLoaded() } }
    /// v5: hides the presence dot, as `hideUserStatus` does.
    @objc open var disableUserPresence = false { didSet { reloadIfLoaded() } }
    @objc open var hideKickMemberOption = false
    @objc open var hideBanMemberOption = false
    @objc open var hideScopeChangeOption = false
    /// Hidden by default, as on v5.
    @objc open var hideSeparator = true { didSet { reloadIfLoaded() } }

    /// Swift enum, so not `@objc`. A new mode starts with nothing selected; while one is on,
    /// the selection bar is up — the count (from 0), the discard and the tick.
    public var selectionMode: SelectionMode {
        get { selection.mode }
        set {
            selection.setMode(newValue)
            reloadIfLoaded()
            updateSelectionChrome()
        }
    }

    /// v5's name for the tick's callback: called with everything selected, as `onSelection` is.
    public var onSelectedItemProceed: (([CometChatSDK.GroupMember]) -> Void)?

    /// Off: a tap can deselect a member and cannot select another.
    @objc public var isFurtherSelectionEnabled: Bool {
        get { selection.furtherSelectionEnabled }
        set { selection.furtherSelectionEnabled = newValue }
    }

    private var onItemClick: ((CometChatSDK.GroupMember, IndexPath) -> Void)?
    private var onItemLongClick: ((CometChatSDK.GroupMember, IndexPath) -> Void)?
    private var onSelectionHandler: (([CometChatSDK.GroupMember]) -> Void)?
    private var onLoadHandler: (([CometChatSDK.GroupMember]) -> Void)?
    private var onEmptyHandler: (() -> Void)?
    private var onErrorHandler: ((CometChatSDK.CometChatException) -> Void)?
    private var onBackHandler: (() -> Void)?

    private var listItemView: ((CometChatSDK.GroupMember?) -> UIView)?
    private var leadingViewProvider: ((CometChatSDK.GroupMember?) -> UIView)?
    private var titleViewProvider: ((CometChatSDK.GroupMember?) -> UIView)?
    private var subtitleViewProvider: ((CometChatSDK.GroupMember?) -> UIView)?
    private var trailViewProvider: ((CometChatSDK.GroupMember?) -> UIView)?

    private var optionsProvider: ((CometChatSDK.Group, CometChatSDK.GroupMember?) -> [CometChatGroupMemberOption])?
    private var addOptionsProvider: ((CometChatSDK.Group, CometChatSDK.GroupMember?) -> [CometChatGroupMemberOption])?

    private var groupMembersRequestBuilder: GroupMembersRequest.GroupMembersRequestBuilder?
    private var searchRequestBuilder: GroupMembersRequest.GroupMembersRequestBuilder?
    private var excludeOwner = false
    private var overflowItem: UIBarButtonItem?
    private var backItem: UIBarButtonItem? { didSet { if isViewLoaded { updateSelectionChrome() } } }

    private var searchTask: Task<Void, Never>?
    /// The search field's debounce clock. Replaced by tests.
    var sleep: (Duration) async throws -> Void = { try await Task.sleep(for: $0) }

    private let shimmerView = GroupMembersShimmerUIView()
    private let emptyStateView = ListStateUIView(showsRetry: false)
    private let errorStateView = ListStateUIView(showsRetry: true)

    /// Glyph and role for the swipe actions built in the last `configureMenu` call, so the
    /// long-press menu can draw the same items.
    private var menuDetails: [ObjectIdentifier: (glyph: UIImage?, isDestructive: Bool)] = [:]

    /// The cell class used for rows. Assign a subclass to replace the row wholesale.
    @objc public var listItemCellClass: AnyClass = CometChatGroupMemberListItem.self {
        didSet { registerCells() }
    }

    // MARK: - Init

    public init(groupMembersStore: GroupMembersStore? = nil) {
        self.groupMembersStore = groupMembersStore ?? GroupMembersStore()
        super.init(nibName: nil, bundle: nil)
        // v5's default for this screen: Cancel in the bar.
        hideBackButton = false
    }

    /// v5's convenience: `init()` followed by `set(group:)`, with the builder first.
    public convenience init(group: CometChatSDK.Group,
                            groupMembersRequestBuilder: GroupMembersRequest.GroupMembersRequestBuilder? = nil) {
        self.init(groupMembersStore: nil)
        if let groupMembersRequestBuilder { set(groupMemberRequestBuilder: groupMembersRequestBuilder) }
        set(group: group)
    }

    /// Objective-C entry point — the common case, with the Kit's own store.
    @objc public convenience override init(nibName: String?, bundle: Bundle?) {
        self.init(groupMembersStore: nil)
    }

    /// Storyboard support.
    public required init?(coder: NSCoder) {
        self.groupMembersStore = GroupMembersStore()
        super.init(coder: coder)
        hideBackButton = false
    }

    // MARK: - Lifecycle

    /// **Override point** (v5's `defaultSetup`, V5:63).
    open override func defaultSetup() {
        // v5's chrome: a navigation bar with an inline title and the field in the navigation
        // item (plan D5). Set before `super`, which lays the table out against it.
        chrome = .navigationBar
        prefersLargeTitles = false
        super.defaultSetup()
        title = title ?? GroupMembersText.title
        installStateViews()
        registerCells()
        tableView.separatorStyle = .none
        tableView.dataSource = self
        tableView.delegate = self
        searchBar.delegate = self
        searchController.searchBar.delegate = self
        applyBackButton()

        groupMembersStore.onLoad = { [weak self] loaded in
            self?.onLoadHandler?(loaded)
            self?.delegate?.onLoad?(groupMembers: loaded)
        }
        groupMembersStore.onEmpty = { [weak self] in
            self?.onEmptyHandler?()
            self?.delegate?.onEmpty?()
        }
        groupMembersStore.onError = { [weak self] error in self?.report(error) }

        updateSelectionChrome()
        showLoadingView()
        observeStore()
        if let groupMembersRequestBuilder { groupMembersStore.setGroupMembersRequestBuilder(groupMembersRequestBuilder) }
        if let searchRequestBuilder { groupMembersStore.setSearchRequestBuilder(searchRequestBuilder) }
        groupMembersStore.setExcludeOwner(excludeOwner)
        // A group set before the view loaded is handed over, and fetched, now.
        if let group { connect(group) }
    }

    open override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if hideNavigationBar { navigationController?.setNavigationBarHidden(true, animated: false) }
        navigationController?.navigationBar.prefersLargeTitles = prefersLargeTitles
        applyBackButton()            // whether the screen was pushed is known only now
        applyNavigationBarStyle()
    }

    /// Setting the group is what loads the list.
    private func connect(_ group: CometChatSDK.Group) {
        groupMembersStore.setGroup(group)
        fetchData()
    }

    /// v5's back control (`setupNavigationBar`): **Cancel** when the screen is the root of its
    /// navigation controller — a modal; when it was pushed, the system's back button, or a
    /// chevron calling `onBack` when a handler is set.
    private func applyBackButton() {
        guard !hideBackButton else {
            navigationItem.hidesBackButton = true
            backItem = nil
            return
        }
        let isPushed = navigationController.map { $0.viewControllers.first !== self } ?? false
        let hasHandler = onBackHandler != nil || delegate?.onBack != nil
        if isPushed, !hasHandler {
            navigationItem.hidesBackButton = false
            backItem = nil
            return
        }
        navigationItem.hidesBackButton = true
        let item: UIBarButtonItem
        if isPushed {
            item = UIBarButtonItem(image: style.backIcon ?? UIImage(systemName: "chevron.left"), style: .plain,
                                   target: self, action: #selector(didTapBackButton))
            item.accessibilityLabel = CometChatStrings.goBack
        } else {
            item = UIBarButtonItem(title: CometChatStrings.cancel, style: .plain, target: self,
                                   action: #selector(didTapBackButton))
        }
        item.tintColor = style.backIconTint ?? style.navigationBarItemsTintColor ?? theme.iconTintHighlight
        item.accessibilityIdentifier = "cometchat.back"
        backItem = item
    }

    /// **Override point** (v5's). `onBack` when one is set; otherwise it pops, or dismisses
    /// when there is nothing to pop.
    @objc open func didTapBackButton() {
        if onBackHandler == nil, delegate?.onBack == nil {
            if let navigationController, navigationController.viewControllers.first !== self {
                navigationController.popViewController(animated: true)
            } else {
                dismiss(animated: true)
            }
            return
        }
        onBackHandler?()
        delegate?.onBack?()
    }

    private var isSetUp: Bool { isViewLoaded && tableView.dataSource != nil }
    private func reloadIfLoaded() { if isSetUp { reloadData() } }

    /// **Override point** (v5's, V5:196).
    @objc open func registerCells() {
        tableView.register(listItemCellClass, forCellReuseIdentifier: CometChatGroupMemberListItem.reuseIdentifier)
    }

    /// Bridges `@Observable` into UIKit — re-armed after every change, because
    /// `withObservationTracking` fires once.
    private func observeStore() {
        renderState()
        renderDialog()
        withObservationTracking {
            _ = groupMembersStore.state
            _ = groupMembersStore.dialog
            _ = groupMembersStore.isLoading
            _ = groupMembersStore.chatGroup
            _ = groupMembersStore.connectionNotice
            _ = groupMembersStore.toast
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeStore() }
        }
        // A failed kick, ban or scope change, and the viewer being banned, are snackbars.
        if let toast = groupMembersStore.toast {
            groupMembersStore.toast = nil
            lastToast = toast
            if viewIfLoaded?.window != nil { CometChatToast.show(toast, on: self) }
        }
    }

    /// The last snackbar shown — a test seam, and what an app can read back.
    public private(set) var lastToast: CometChatToastMessage?

    // MARK: - Style

    /// **Override point** (v5's `setupStyle`, V5:114).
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
              // v5's empty state has a title and no subtitle.
              title: CometChatStrings.groupMembersEmptyTitle, subtitle: "",
              titleFont: style.emptyTitleTextFont, titleColor: style.emptyTitleTextColor,
              subtitleFont: style.emptySubTitleFont, subtitleColor: style.emptySubTitleTextColor)
        // v5's: "Oops!" and its sentence.
        apply(to: errorStateView,
              image: CometChatAsset.errorState.uiImage, tint: nil,
              title: CometChatStrings.errorGroupsTitle,
              subtitle: CometChatStrings.errorGroupsSubtitle,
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

    /// **Override point.** The search field's look.
    @objc open func styleSearchBar() {
        for bar in [searchController.searchBar, searchBar] {
            bar.searchBarStyle = style.searchBarStyle
            let field = bar.searchTextField
            if let background = style.searchBarBackgroundColor { field.backgroundColor = background }
            if let colour = style.searchBarTextColor { field.textColor = colour }
            if let font = style.searchBarTextFont { field.font = font }
            if let colour = style.searchBarPlaceholderTextColor {
                field.attributedPlaceholder = NSAttributedString(
                    string: field.placeholder ?? CometChatStrings.search, attributes: [.foregroundColor: colour])
            }
            if let tint = style.searchIconTintColor, let icon = field.leftView as? UIImageView {
                icon.tintColor = tint
            }
        }
    }

    /// The navigation bar's own colours. v5 paints this screen's bar in the list's background
    /// (V5S:50); the Kit tints a system surface but does not repaint Liquid Glass, so that
    /// **default** goes through the one glass gate. A colour the integrator set is applied on
    /// every path (plan D2).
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

    /// The bar's fill, or `nil` to leave the bar to the system. The only place this screen
    /// asks whether the bar is Liquid Glass.
    static func navigationBarFill(style: GroupMembersStyle, theme: CometChatUIKitTheme,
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
        // v5's Retry: the loading state, then the fetch again.
        errorStateView.onRetry = { [weak self] in self?.onRetryTapped() }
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

    /// **Override point.** v5's five-row shimmer.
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

    /// **Override point** (v5's, V5:136).
    @objc open func reloadData() {
        tableView.reloadData()
    }

    @objc open override func renderCurrentState() { if isSetUp { renderState() } }

    private func renderState() {
        switch groupMembersStore.state {
        case .loading:
            members = []; reloadData(); showLoadingView()
        case .populated(let list, let more):
            hasMorePages = more
            hideStateViews()
            applyRows(list)
        case .paginating(let list):
            hasMorePages = true
            hideStateViews()
            applyRows(list)
        case .empty:
            members = []; reloadData(); showEmptyView()
        case .error:
            members = []; reloadData(); showErrorView()
        }
        // A member who is no longer listed is no longer selected (v5 `remove(groupMember:)`).
        if selection.mode != .disabled, !groupMembersStore.items.isEmpty {
            let listed = Set(groupMembersStore.items.compactMap(\.uid)).union(members.map(\.id))
            selection.keep(only: listed)
        }
    }

    /// **Override point** (v5's). Retry on the error state.
    @objc open func onRetryTapped() {
        Task { @MainActor in await groupMembersStore.retry() }
    }

    private func sdkMember(_ member: ChatGroupMember) -> CometChatSDK.GroupMember? {
        groupMembersStore.sdkMember(for: member.id)
    }

    private func row(for member: CometChatSDK.GroupMember) -> ChatGroupMember {
        members.first { $0.id == member.uid } ?? GroupMemberMapper.map(member)
    }

    private func report(_ error: CometChatError) {
        onErrorHandler?(CometChatException(errorCode: error.code, errorDescription: error.message))
        delegate?.onError?(error: NSError(domain: error.code, code: 0,
                                          userInfo: [NSLocalizedDescriptionKey: error.message]))
    }

    // MARK: - The scope chip

    /// **Override point** (v5's, V5:219). The scope chip for a member's row: "Owner" solid;
    /// "Admin" tinted with a 1-pt border; "Moderator" tinted without; `nil` for a
    /// participant. The colours are the theme's, as on v5; the words are localised.
    @objc open func configureTailView(groupMember: CometChatSDK.GroupMember) -> UIButton? {
        let member = row(for: groupMember)
        let isOwner = member.id == groupMembersStore.chatGroup?.ownerUID
        guard let text = GroupMembersText.chipText(member, isOwner: isOwner) else { return nil }

        var configuration = UIButton.Configuration.plain()
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 12)
        let font = theme.caption1Regular
        let foreground = isOwner ? theme.textWhite : theme.primary
        configuration.attributedTitle = AttributedString(
            text, attributes: AttributeContainer([.font: font, .foregroundColor: foreground]))
        let button = UIButton(configuration: configuration)
        button.backgroundColor = isOwner ? theme.primary : theme.extendedPrimary100
        if !isOwner, member.scope == .admin {
            button.layer.borderWidth = 1
            button.layer.borderColor = theme.primary.cgColor
        }
        // v5's radius: half the label's line height, plus the vertical padding (V5:252).
        button.layer.cornerRadius = font.lineHeight / 2 + 4
        button.clipsToBounds = true
        button.accessibilityIdentifier = "cometchat.groupmembers.chip"
        return button
    }

    // MARK: - Row actions

    /// What a row offers: one of the three stock actions, or an integrator's option.
    enum RowOption {
        case stock(GroupMemberAction)
        case custom(CometChatGroupMemberOption)
    }

    /// v5's rule (`trailingSwipeActionsConfigurationForRowAt`): a non-empty `set(options:)`
    /// takes the stock actions' place; otherwise the stock actions this viewer may take on
    /// this member. **`add(options:)` follows either.** Built for this member, every time.
    func rowOptions(for member: ChatGroupMember) -> [RowOption] {
        let raw = sdkMember(member)
        let group = groupMembersStore.sdkGroup
        let added = group.flatMap { addOptionsProvider?($0, raw) } ?? []
        if let group, let custom = optionsProvider?(group, raw), !custom.isEmpty {
            return (custom + added).map(RowOption.custom)
        }
        let stock = groupMembersStore.options(for: member, disableKick: hideKickMemberOption,
                                              disableBan: hideBanMemberOption,
                                              disableChangeScope: hideScopeChangeOption)
        return stock.map(RowOption.stock) + added.map(RowOption.custom)
    }

    /// **Override point** (v5's). The row's trailing swipe actions — Scope, Ban, Kick in v5's
    /// colours, each only when v5's rules allow it — which are also the items of its
    /// long-press menu.
    @objc open func configureMenu(groupMember: CometChatSDK.GroupMember) -> [UIContextualAction] {
        menuDetails = [:]
        let member = row(for: groupMember)
        return rowOptions(for: member).map { option in
            switch option {
            case .stock(let stock):
                let glyph: UIImage?
                let colour: UIColor
                switch stock {
                case .changeScope:
                    glyph = UIImage(systemName: "arrow.triangle.2.circlepath.circle"); colour = theme.primary
                case .ban:
                    glyph = CometChatAsset.groupsBan.uiImage; colour = theme.warning
                case .kick:
                    glyph = UIImage(systemName: "minus.circle"); colour = theme.error
                }
                let title = GroupMembersText.actionName(stock)
                let action = UIContextualAction(style: .normal, title: title) { [weak self] _, _, done in
                    self?.perform(stock, on: member)
                    done(true)
                }
                action.image = Self.swipeActionImage(glyph, caption: title, font: theme.caption1Medium)
                action.backgroundColor = colour
                menuDetails[ObjectIdentifier(action)] = (glyph, stock != .changeScope)
                return action
            case .custom(let custom):
                let action = UIContextualAction(style: .normal, title: custom.title) { [weak self] _, _, done in
                    guard let self else { return done(false) }
                    // v5: an option of your own whose id is "kick" or "ban" does that, with no
                    // question asked.
                    switch custom.id {
                    case GroupMemberAction.kick.rawValue:
                        Task { @MainActor in await self.groupMembersStore.kick(groupMember) }
                    case GroupMemberAction.ban.rawValue:
                        Task { @MainActor in await self.groupMembersStore.ban(groupMember) }
                    default:
                        custom.onClick?(groupMember, self.groupMembersStore.sdkGroup, 0, custom, self)
                    }
                    done(true)
                }
                action.image = custom.icon
                if let background = custom.backgroundColor { action.backgroundColor = background }
                menuDetails[ObjectIdentifier(action)] = (custom.icon, false)
                return action
            }
        }
    }

    /// Choosing a stock action asks the store for its dialog.
    func perform(_ action: GroupMemberAction, on member: ChatGroupMember) {
        switch action {
        case .kick:        groupMembersStore.showKickConfirmation(member)
        case .ban:         groupMembersStore.showBanConfirmation(member)
        case .changeScope: groupMembersStore.showScopeSelection(member)
        }
    }

    /// v5's look for a swipe action, and its ENG-39532 branch (V5:261–266): before iOS 26
    /// UIKit drops a contextual action's title when the image leaves no room, so the caption
    /// is baked into the image; iOS 26 draws the title itself, so there it is the bare glyph.
    /// An OS branch, not the glass gate (glass.md §3).
    static func swipeActionImage(_ glyph: UIImage?, caption: String, font: UIFont) -> UIImage? {
        guard let glyph else { return nil }
        if #available(iOS 26, *) {
            return glyph.withTintColor(.white, renderingMode: .alwaysOriginal)
        }
        return composed(glyph, caption: caption, font: font)
    }

    /// v5's `UIImage.add(text:imageTint:)` (V5:595–640): a 22-pt glyph over its caption.
    static func composed(_ glyph: UIImage, caption: String, font: UIFont) -> UIImage {
        let text = NSAttributedString(string: caption, attributes: [.font: font, .foregroundColor: UIColor.white])
        let textSize = text.size()
        let glyphSide: CGFloat = 22, spacing: CGFloat = 2
        let size = CGSize(width: ceil(max(textSize.width, glyphSide)) + 8,
                          height: ceil(glyphSide + spacing + textSize.height))
        return UIGraphicsImageRenderer(size: size).image { _ in
            glyph.withTintColor(.white, renderingMode: .alwaysOriginal)
                .draw(in: CGRect(x: (size.width - glyphSide) / 2, y: 0, width: glyphSide, height: glyphSide))
            text.draw(at: CGPoint(x: (size.width - textSize.width) / 2, y: glyphSide + spacing))
        }.withRenderingMode(.alwaysOriginal)
    }

    private var hasClickHandler: Bool { onItemClick != nil || delegate?.onItemClick != nil }
    private var hasLongClickHandler: Bool { onItemLongClick != nil || delegate?.onItemLongClick != nil }

    // MARK: - The store's dialog

    /// Draws `groupMembersStore.dialog`: an alert for the two confirmations, the scope sheet
    /// for a scope change.
    private func renderDialog() {
        let dialog = groupMembersStore.dialog
        guard dialog != presentedDialog else { return }
        presentedDialog = dialog
        if let presented = presentedDialogController {
            presentedDialogController = nil
            presented.dismiss(animated: true)
        }
        switch dialog {
        case .hidden:
            break
        case .confirmKick(let member):
            if let raw = sdkMember(member) { onRemoveMemberSelected(for: raw) }
        case .confirmBan(let member):
            if let raw = sdkMember(member) { onBanMemberSelected(for: raw) }
        case .selectScope(let member, _):
            if let raw = sdkMember(member) { presentScopeChange(for: raw) }
        }
    }

    /// The kick or ban confirmation, as Android asks it: an alert — "Ban Alice ?", "Are You
    /// sure you want to ban Alice?" — with **Yes** and **No**.
    func makeConfirmation(_ action: GroupMemberAction, for groupMember: CometChatSDK.GroupMember) -> UIAlertController {
        let member = row(for: groupMember)
        let sheet = CometChatAlert.controller(title: GroupMembersText.confirmTitle(action, member: member),
                                              message: GroupMembersText.confirmMessage(action, member: member),
                                              style: .alert, theme: theme)
        sheet.addAction(UIAlertAction(title: CometChatStrings.yes, style: .destructive) { [weak self] _ in
            guard let self else { return }
            self.presentedDialog = .hidden
            Task { @MainActor in
                if action == .kick { await self.groupMembersStore.kick(groupMember) }
                else { await self.groupMembersStore.ban(groupMember) }
            }
        })
        sheet.addAction(UIAlertAction(title: CometChatStrings.no, style: .cancel) { [weak self] _ in
            self?.presentedDialog = .hidden
            self?.groupMembersStore.dismissDialog()
        })
        sheet.view.accessibilityIdentifier = "cometchat.groupmembers.confirm"
        return sheet
    }

    /// **Override point** (v5's). Presents the kick confirmation.
    @objc open func onRemoveMemberSelected(for groupMember: CometChatSDK.GroupMember) {
        presentDialog(makeConfirmation(.kick, for: groupMember))
    }

    /// **Override point** (v5's). Presents the ban confirmation.
    @objc open func onBanMemberSelected(for groupMember: CometChatSDK.GroupMember) {
        presentDialog(makeConfirmation(.ban, for: groupMember))
    }

    /// **Override point** (v5's, V5:406 — an empty hook there too). Called when the scope
    /// sheet is about to open.
    open func onScopeChangeSelected(for groupMember: CometChatSDK.GroupMember,
                                    onCancelled: (() -> Void)?,
                                    onCompleted: ((CometChatSDK.GroupMember) -> Void)?) {}

    /// The scope sheet for a member: all three scopes, theirs selected; the ones the viewer
    /// may not give are disabled. Save asks the store, which closes the sheet first.
    func makeScopeChange(for groupMember: CometChatSDK.GroupMember) -> CometChatScopeChange? {
        guard let group = groupMembersStore.sdkGroup else { return nil }
        let sheet = CometChatScopeChange()
        sheet.theme = theme
        sheet.set(group: group, groupMember: groupMember)
        sheet.enabledScopes = groupMembersStore.assignableScopes(for: row(for: groupMember))
        sheet.onScopeSelected = { [weak self] scope in
            guard let self else { return }
            Task { @MainActor in await self.groupMembersStore.changeScope(groupMember, to: scope) }
        }
        sheet.onCancelled = { [weak self] in self?.groupMembersStore.dismissDialog() }
        return sheet
    }

    private func presentScopeChange(for groupMember: CometChatSDK.GroupMember) {
        onScopeChangeSelected(for: groupMember,
                              onCancelled: { [weak self] in self?.groupMembersStore.dismissDialog() },
                              onCompleted: nil)
        guard let sheet = makeScopeChange(for: groupMember) else { return }
        if let presentation = sheet.sheetPresentationController {
            let height = sheet.sheetHeight
            presentation.detents = [.custom { _ in height }]
            presentation.prefersGrabberVisible = true
        }
        sheet.presentationController?.delegate = self
        presentDialog(sheet)
    }

    private func presentDialog(_ controller: UIViewController) {
        presentedDialogController = controller
        // Off screen — a unit test, or a controller not yet in a window — there is nothing to
        // present on; the store's dialog still says what is being asked.
        guard viewIfLoaded?.window != nil else { return }
        present(controller, animated: true)
    }

    // MARK: - Selection

    /// The selection bar — the navigation bar's own items: the discard with the count beside it
    /// (from 0), and a tick. Up whenever a selection mode is on (Android's Kotlin toolkit).
    private func updateSelectionChrome() {
        guard isViewLoaded else { return }
        let isSelecting = selection.isToolbarVisible
        updateNavigationBarTitleWithCount(isSelecting ? selection.ids.count : -1)
        guard isSelecting else {
            navigationItem.leftBarButtonItems = backItem.map { [$0] }
            navigationItem.rightBarButtonItems = overflowItem.map { [$0] }
            return
        }
        // Tinted item by item: on iOS 26 a bar button does not take the bar's tint, and a
        // `.done` item is drawn as a filled system-blue button.
        let itemsTint = style.navigationBarItemsTintColor ?? theme.iconTintHighlight
        let discard = selectionDiscardItem(
            count: selection.ids.count, icon: style.discardSelectionIcon,
            iconTint: style.discardSelectionIconTint,
            countColor: style.selectionCountTextColor, countFont: style.selectionCountTextFont,
            accessibilityLabel: CometChatStrings.discardSelection, action: #selector(crossButtonTapped))

        let submit = UIBarButtonItem(
            image: style.submitSelectionIcon ?? UIImage(systemName: "checkmark"),
            style: .plain, target: self, action: #selector(tickButtonTapped))
        submit.tintColor = style.submitSelectionIconTint ?? itemsTint
        submit.accessibilityLabel = CometChatStrings.a11ySubmitSelectionOfMembers(selection.ids.count)
        submit.accessibilityIdentifier = "cometchat.selection.submit"

        navigationItem.leftBarButtonItems = [discard]
        navigationItem.rightBarButtonItems = [submit]
    }

    /// **Override point** (v5's tick). `onSelection` — and `onSelectedItemProceed` — with
    /// everything selected, in the order it was picked; the selection and the mode stay.
    @objc open func tickButtonTapped() {
        let picked = getSelectedMembers()
        onSelectionHandler?(picked)
        delegate?.onSelection?(groupMembers: picked)
        onSelectedItemProceed?(picked)
    }

    /// **Override point.** The bar's discard: clears the selection and leaves selection mode.
    @objc open func crossButtonTapped() {
        selection.discard()
        reloadIfLoaded()
        updateSelectionChrome()
    }

    // MARK: - Search

    /// **Override point** (v5's `onSearch`). A search runs 600 ms after the last keystroke; an
    /// emptied field ends the search at once and the loaded pages come back.
    @objc open func onSearch(text: String) {
        searchTask?.cancel()
        searchTask = nil
        guard !text.isEmpty else {
            groupMembersStore.search(nil)
            return
        }
        let sleep = self.sleep
        searchTask = Task { [weak self] in
            try? await sleep(.milliseconds(600))
            guard !Task.isCancelled, let self else { return }
            self.groupMembersStore.search(text)
        }
    }

    /// Waits for a pending field search — for tests.
    func waitForSearch() async { await searchTask?.value }
}

// MARK: - Fluent configuration (v5's shape)

extension CometChatGroupMembers {

    /// The group whose members are listed. Setting it loads the list.
    @discardableResult
    @objc public func set(group: CometChatSDK.Group) -> Self {
        self.group = group
        if isSetUp { connect(group) }
        return self
    }

    /// The group whose members are listed (K's `getGroup`).
    @objc public func getGroup() -> CometChatSDK.Group? { group }

    /// The request the list pages on — this group, 30 a page, by default.
    @discardableResult
    @objc public func set(groupMemberRequestBuilder: GroupMembersRequest.GroupMembersRequestBuilder) -> Self {
        groupMembersRequestBuilder = groupMemberRequestBuilder
        if isSetUp { groupMembersStore.setGroupMembersRequestBuilder(groupMemberRequestBuilder) }
        return self
    }

    /// The request a search runs on; the list builder is used when none is set.
    @discardableResult
    @objc public func set(groupMemberSearchRequestBuilder: GroupMembersRequest.GroupMembersRequestBuilder) -> Self {
        searchRequestBuilder = groupMemberSearchRequestBuilder
        if isSetUp { groupMembersStore.setSearchRequestBuilder(groupMemberSearchRequestBuilder) }
        return self
    }

    /// Hides the owner's row. Not v5's.
    @discardableResult
    @objc public func set(excludeOwner: Bool) -> Self {
        self.excludeOwner = excludeOwner
        groupMembersStore.setExcludeOwner(excludeOwner)
        return self
    }

    @discardableResult
    @objc public func set(onItemClick: @escaping (CometChatSDK.GroupMember, IndexPath) -> Void) -> Self {
        self.onItemClick = onItemClick; return self
    }

    @discardableResult
    @objc public func set(onItemLongClick: @escaping (CometChatSDK.GroupMember, IndexPath) -> Void) -> Self {
        self.onItemLongClick = onItemLongClick; return self
    }

    /// Called from the selection bar's tick with everything selected.
    @discardableResult
    @objc public func set(onSelection: @escaping ([CometChatSDK.GroupMember]) -> Void) -> Self {
        onSelectionHandler = onSelection; return self
    }

    /// v5's spelling of `set(onSelection:)`.
    @discardableResult
    @objc public func onSelection(_ onSelection: @escaping ([CometChatSDK.GroupMember]) -> Void) -> Self {
        set(onSelection: onSelection)
    }

    /// The loaded members, each time the list is redrawn.
    @discardableResult
    @objc public func set(onLoad: @escaping ([CometChatSDK.GroupMember]) -> Void) -> Self {
        onLoadHandler = onLoad; return self
    }

    /// Called when the list has nothing to show.
    @discardableResult
    @objc public func set(onEmpty: @escaping () -> Void) -> Self {
        onEmptyHandler = onEmpty; return self
    }

    /// Called for a failed page, a failed search and a failed kick, ban or scope change. A
    /// failed action leaves the list as it was.
    @discardableResult
    @objc public func set(onError: @escaping (CometChatSDK.CometChatException) -> Void) -> Self {
        onErrorHandler = onError; return self
    }

    @discardableResult
    @objc public func set(onBack: @escaping () -> Void) -> Self {
        onBackHandler = onBack
        if isViewLoaded { applyBackButton() }
        return self
    }

    /// Fills the field, and the field's change searches.
    @discardableResult
    @objc public func set(searchKeyword: String) -> Self {
        loadViewIfNeeded()
        searchController.searchBar.text = searchKeyword
        searchBar.text = searchKeyword
        onSearch(text: searchKeyword)
        return self
    }

    /// Row actions that take the stock three's place when there are any. An option whose id is
    /// "kick" or "ban" does that directly.
    @discardableResult
    public func set(options: ((_ group: CometChatSDK.Group, _ groupMember: CometChatSDK.GroupMember?) -> [CometChatGroupMemberOption])?) -> Self {
        optionsProvider = options; return self
    }

    /// Row actions shown after the stock ones, or after `set(options:)`'s.
    @discardableResult
    public func add(options: ((_ group: CometChatSDK.Group, _ groupMember: CometChatSDK.GroupMember?) -> [CometChatGroupMemberOption])?) -> Self {
        addOptionsProvider = options; return self
    }

    @discardableResult
    public func set(listItemView: ((_ groupMember: CometChatSDK.GroupMember?) -> UIView)?) -> Self {
        self.listItemView = listItemView; reloadIfLoaded(); return self
    }

    @discardableResult
    public func set(leadingView: ((_ groupMember: CometChatSDK.GroupMember?) -> UIView)?) -> Self {
        leadingViewProvider = leadingView; reloadIfLoaded(); return self
    }

    @discardableResult
    public func set(titleView: ((_ groupMember: CometChatSDK.GroupMember?) -> UIView)?) -> Self {
        titleViewProvider = titleView; reloadIfLoaded(); return self
    }

    /// A line under the name. The scope chip stays.
    @discardableResult
    public func set(subtitleView: ((_ groupMember: CometChatSDK.GroupMember?) -> UIView)?) -> Self {
        subtitleViewProvider = subtitleView; reloadIfLoaded(); return self
    }

    /// A trailing view, **beside the scope chip**.
    @discardableResult
    public func set(trailView: ((_ groupMember: CometChatSDK.GroupMember?) -> UIView)?) -> Self {
        trailViewProvider = trailView; reloadIfLoaded(); return self
    }

    @discardableResult
    @objc public func set(title: String) -> Self {
        self.title = title
        return self
    }

    @discardableResult
    @objc public func set(style: GroupMembersStyle) -> Self {
        self.style = style; refreshStyle(); return self
    }

    /// Re-applies the style.
    @objc public func refreshStyle() {
        guard isViewLoaded else { return }
        setupStyle(); applyBackButton(); reloadIfLoaded(); updateSelectionChrome()
    }

    // MARK: Lists and selection

    /// **Override point** (v5's, V5:131). Asks the store for the next page.
    @objc open func fetchData() {
        Task { @MainActor in await groupMembersStore.fetchGroupMembers() }
    }

    /// Drops the loaded pages and the search, and loads the first page again.
    @objc public func refreshList() {
        Task { @MainActor in await groupMembersStore.refreshList() }
    }

    /// The selected members, in the order they were picked.
    @objc public func getSelectedMembers() -> [CometChatSDK.GroupMember] {
        selection.order.compactMap { groupMembersStore.sdkMember(for: $0) }
    }

    /// Clears the selection; the mode stays.
    @objc public func clearSelection() {
        selection.clear()
        reloadIfLoaded()
        updateSelectionChrome()
    }

    /// Selects a member, switching the screen to `mode` first.
    public func selectGroupMember(_ groupMember: CometChatSDK.GroupMember, mode: SelectionMode) {
        guard mode != .disabled, let uid = groupMember.uid else { return }
        if selection.mode != mode {
            selection = GroupMembersSelection(mode: mode, ids: selection.order,
                                              furtherSelectionEnabled: selection.furtherSelectionEnabled)
        }
        selection.tap(uid)
        reloadIfLoaded()
        updateSelectionChrome()
    }

    @discardableResult
    @objc public func add(groupMember: CometChatSDK.GroupMember) -> Self {
        groupMembersStore.addItem(groupMember); return self
    }

    @discardableResult
    @objc public func update(groupMember: CometChatSDK.GroupMember) -> Self {
        groupMembersStore.updateItem(groupMember); return self
    }

    @discardableResult
    @objc public func insert(groupMember: CometChatSDK.GroupMember, at index: Int) -> Self {
        groupMembersStore.insertItem(groupMember, at: index)
        return self
    }

    @discardableResult
    @objc public func remove(groupMember: CometChatSDK.GroupMember) -> Self {
        groupMembersStore.removeItem(groupMember); return self
    }

    @discardableResult
    @objc public func clearList() -> Self { groupMembersStore.clearItems(); return self }

    @objc public func size() -> Int { groupMembersStore.itemCount }

    // MARK: Bar

    /// The navigation bar's trailing item. Hidden while the selection toolbar is up.
    @discardableResult
    @objc public func setOverflowMenu(_ item: UIBarButtonItem?) -> Self {
        overflowItem = item
        if isViewLoaded { updateSelectionChrome() }
        return self
    }

    @discardableResult
    @objc public func setSearchPlaceholderText(_ text: String) -> Self {
        searchController.searchBar.placeholder = text
        searchBar.placeholder = text
        return self
    }

    // MARK: Visibility — setters beside v5's `hide…` properties

    @discardableResult
    @objc public func setToolbarVisibility(_ visible: Bool) -> Self {
        hideNavigationBar = !visible
        navigationController?.setNavigationBarHidden(!visible, animated: false)
        return self
    }

    @discardableResult
    @objc public func setSearchBoxVisibility(_ visible: Bool) -> Self {
        hideSearch = !visible
        if isViewLoaded { navigationItem.searchController = visible ? searchController : nil }
        return self
    }

    @discardableResult
    @objc public func setBackIconVisibility(_ visible: Bool) -> Self {
        hideBackButton = !visible
        if isViewLoaded { applyBackButton() }
        return self
    }

    @discardableResult
    @objc public func setSeparatorVisibility(_ visible: Bool) -> Self { hideSeparator = !visible; return self }
    @discardableResult
    @objc public func setUserStatusVisibility(_ visible: Bool) -> Self { hideUserStatus = !visible; return self }
    @discardableResult
    @objc public func setKickMemberOptionVisibility(_ visible: Bool) -> Self { hideKickMemberOption = !visible; return self }
    @discardableResult
    @objc public func setBanMemberOptionVisibility(_ visible: Bool) -> Self { hideBanMemberOption = !visible; return self }
    @discardableResult
    @objc public func setScopeChangeOptionVisibility(_ visible: Bool) -> Self { hideScopeChangeOption = !visible; return self }
    @discardableResult
    @objc public func setEmptyStateVisibility(_ visible: Bool) -> Self { disableEmptyState = !visible; return self }
    @discardableResult
    @objc public func setErrorStateVisibility(_ visible: Bool) -> Self { hideErrorView = !visible; return self }
    @discardableResult
    @objc public func setLoadingStateVisibility(_ visible: Bool) -> Self { hideLoadingState = !visible; return self }

    @discardableResult
    @objc public func set(hideLoadingState: Bool) -> Self { self.hideLoadingState = hideLoadingState; return self }
    @discardableResult
    @objc public func set(hideEmptyState: Bool) -> Self { disableEmptyState = hideEmptyState; return self }
    @discardableResult
    @objc public func set(hideErrorState: Bool) -> Self { hideErrorView = hideErrorState; return self }
}

// MARK: - Table view

extension CometChatGroupMembers: UITableViewDataSource, UITableViewDelegate {

    /// A new list, applied without reloading the table: only the rows that changed change, so a tap
    /// in flight survives (``TableRowUpdates``). The first fill, and anything it declines, reloads.
    private func applyRows(_ rows: [ChatGroupMember]) {
        if !TableRowUpdates.apply(from: members, to: rows, in: tableView,
                                  reconfiguresInPlace: listItemView == nil,
                                  commit: { members = rows }) {
            members = rows
            reloadData()
        }
    }

    open func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        members.count
    }

    open func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let member = members[indexPath.row]
        let raw = sdkMember(member)

        // A whole custom row wins outright.
        if let listItemView, let raw {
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
            withIdentifier: CometChatGroupMemberListItem.reuseIdentifier, for: indexPath) as! CometChatGroupMemberListItem
        // The chip is built from the SDK member where there is one, and from the row
        // otherwise, so a seeded store draws chips too.
        let chip = configureTailView(groupMember: raw ?? GroupMemberMapper.sdkMember(member))
        cell.configure(with: member,
                       isOwner: member.id == groupMembersStore.chatGroup?.ownerUID,
                       viewerUID: groupMembersStore.viewerUID,
                       style: style, theme: theme, hideUserStatus: hideUserStatus || disableUserPresence, chip: chip,
                       selectionMode: selection.mode, isSelected: selection.ids.contains(member.id),
                       showsSeparator: !hideSeparator && indexPath.row < members.count - 1)

        // Region slots receive an SDK `GroupMember` (v5's signature), so they are skipped on
        // a seeded store, which has none.
        if let raw {
            cell.applySlots(leading: leadingViewProvider?(raw), title: titleViewProvider?(raw),
                            subtitle: subtitleViewProvider?(raw), trailing: trailViewProvider?(raw))
        }
        return cell
    }

    /// A tap. With a click handler set it is called and nothing is selected; with none, a
    /// selection mode decides: a tap on a selected member deselects it, single replaces,
    /// multiple adds. `onSelection` is the tick's.
    open func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: false)
        guard indexPath.row < members.count else { return }
        let member = members[indexPath.row]
        if hasClickHandler {
            guard let raw = sdkMember(member) else { return }
            onItemClick?(raw, indexPath)
            delegate?.onItemClick?(groupMember: raw, indexPath: indexPath)
        } else if selection.mode != .disabled {
            selection.tap(member.id)
            reloadData()
            updateSelectionChrome()
        }
    }

    /// A long press: the handler when one is set; otherwise the row's actions, when it has any.
    open func tableView(_ tableView: UITableView,
                        contextMenuConfigurationForRowAt indexPath: IndexPath,
                        point: CGPoint) -> UIContextMenuConfiguration? {
        guard indexPath.row < members.count, let raw = sdkMember(members[indexPath.row]) else { return nil }
        if hasLongClickHandler {
            onItemLongClick?(raw, indexPath)
            delegate?.onItemLongClick?(groupMember: raw, indexPath: indexPath)
            return nil
        }
        guard let menu = contextMenu(for: raw) else { return nil }
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in menu }
    }

    /// The long-press menu: `configureMenu`'s actions, so an override changes both.
    func contextMenu(for groupMember: CometChatSDK.GroupMember) -> UIMenu? {
        let actions = configureMenu(groupMember: groupMember)
        guard !actions.isEmpty else { return nil }
        return UIMenu(children: actions.map { action in
            let details = menuDetails[ObjectIdentifier(action)]
            return UIAction(title: action.title ?? "",
                            image: details?.glyph?.withRenderingMode(.alwaysTemplate),
                            attributes: details?.isDestructive == true ? .destructive : []) { _ in
                action.handler(action, UIView(), { _ in })
            }
        })
    }

    /// The row's actions as trailing swipe actions — v5's place for them. A full swipe never
    /// fires the first one.
    open func tableView(_ tableView: UITableView,
                        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath)
    -> UISwipeActionsConfiguration? {
        guard indexPath.row < members.count, let raw = sdkMember(members[indexPath.row]) else { return nil }
        let actions = configureMenu(groupMember: raw)
        guard !actions.isEmpty else { return nil }
        let configuration = UISwipeActionsConfiguration(actions: actions)
        configuration.performsFirstActionWithFullSwipe = false
        return configuration
    }

    /// Pagination, the UIKit way: the last row about to appear, while there is more.
    open func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell,
                        forRowAt indexPath: IndexPath) {
        guard hasMorePages, indexPath.row == members.count - 1 else { return }
        fetchData()
    }
}

// MARK: - Search field

extension CometChatGroupMembers: UISearchBarDelegate {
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

// MARK: - The scope sheet, swiped away

extension CometChatGroupMembers: UIAdaptivePresentationControllerDelegate {
    /// Closing the sheet any way dismisses the store's dialog.
    public func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        presentedDialogController = nil
        presentedDialog = .hidden
        groupMembersStore.dismissDialog()
    }
}
