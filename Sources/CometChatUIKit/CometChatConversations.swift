import UIKit
import CometChatSDK
import CometChatCore

/// Delegate — the UIKit way to observe a component.
///
/// Closures are offered too (`set(onItemClick:)`), but a UIKit developer reaches
/// for a delegate first, and Objective-C hosts can only conform to one of these.
@objc(CometChatConversationsDelegate)
public protocol CometChatConversationsDelegate: AnyObject {
    @objc optional func onItemClick(conversation: CometChatSDK.Conversation, indexPath: IndexPath)
    @objc optional func onItemLongClick(conversation: CometChatSDK.Conversation, indexPath: IndexPath)
    @objc optional func onSelection(conversations: [CometChatSDK.Conversation])
    @objc optional func onError(error: NSError)
    @objc optional func onLoad(conversations: [CometChatSDK.Conversation])
    @objc optional func onEmpty()
    @objc optional func onBack()
}

/// **The conversations screen, natively in UIKit.**
///
/// A real `UITableViewController`-style screen over the *shared* `ConversationsStore`
/// — the same store, mapper and listener chain the SwiftUI toolkit uses, so the two
/// cannot disagree about what to show (master §5.7).
///
/// Deliberately **not** shaped like the SwiftUI API. Its audience migrates from
/// v5, so it keeps v5's names and v5's fluent builder:
///
/// ```swift
/// let vc = CometChatConversations()
///     .set(onItemClick: { conversation, indexPath in … })
///     .set(listItemView: { conversation in MyRowView(conversation) })
/// navigationController?.pushViewController(vc, animated: true)
/// ```
@objc(CometChatConversations)
open class CometChatConversations: CometChatListBase {

    // MARK: - Data

    /// Shared with the SwiftUI toolkit. Inject one to seed state or reuse a
    /// session-scoped store across screens.
    /// Not `@objc`: `ConversationsStore` uses `async`/`await` and generics, none
    /// of it Objective-C-representable. This is the documented boundary — ObjC
    /// hosts get every component and every configuration knob, but a custom data
    /// layer needs one Swift file (plan §9.3).
    public var conversationsStore: ConversationsStore

    private var entries: [ChatConversation] = []
    private var hasMorePages = false
    private var selected: Set<String> = []
    private var observationTask: Task<Void, Never>?
    /// The last token acted on, so re-arming the observation does not re-scroll.
    private var lastScrollToTopToken = 0

    // MARK: - Configuration (v5 names — master §5.6)

    @objc public weak var delegate: CometChatConversationsDelegate?
    @objc public var style = ConversationsStyle()
    @objc public var hideReceipts = false
    @objc public var hideUserStatus = false
    @objc public var hideGroupType = false
    @objc public var hideDeleteConversationOption = false
    /// v5's `hidePinConversationOption`, and v5's `enablePinConversation` — which v5 ships
    /// **off** and v6 ships **on**, because Android has no integrator opt-in at all, only the
    /// server flag (android-bugs C2, awaiting Ashfaq). Both are consulted with the SDK's
    /// `isPinConversationEnabled()` and the row's own `isSystemPinned`.
    @objc public var hidePinConversationOption = false
    @objc public var enablePinConversation = true
    /// Swift enum — see the note on `conversationsStore`.
    public var selectionMode: SelectionMode = .disabled

    private var onItemClick: ((CometChatSDK.Conversation, IndexPath) -> Void)?
    private var onItemLongClick: ((CometChatSDK.Conversation, IndexPath) -> Void)?
    private var onSelectionHandler: (([CometChatSDK.Conversation]) -> Void)?
    private var onErrorHandler: ((CometChatSDK.CometChatException) -> Void)?
    private var listItemView: ((CometChatSDK.Conversation) -> UIView)?
    private var datePattern: ((ChatConversation) -> String)?
    private var onSearchClickHandler: (() -> Void)?
    private var requestBuilder: ConversationRequest.ConversationRequestBuilder?
    private var overflowMenuItem: UIBarButtonItem?
    private var onBackHandler: (() -> Void)?
    private var dateFormat: DateFormatter?

    // v5's four region slots. Each replaces ONE part of the row; `listItemView`
    // replaces the whole thing. A v5 app that overrode only the subtitle needs
    // these — without them its only option is to rebuild the entire row.
    /// `options` REPLACES the defaults; `addOptions` APPENDS to them. Two
    /// parameters because the distinction is the whole point — Android parity.
    /// v5 has only `options`, so `addOptions` is additive for migrating apps.
    private var optionsProvider: ((CometChatSDK.Conversation, IndexPath) -> [CometChatConversationOption])?
    private var addOptionsProvider: ((CometChatSDK.Conversation, IndexPath) -> [CometChatConversationOption])?

    private var leadingViewProvider: ((CometChatSDK.Conversation) -> UIView)?
    private var titleViewProvider: ((CometChatSDK.Conversation) -> UIView)?
    private var subtitleViewProvider: ((CometChatSDK.Conversation) -> UIView)?
    private var trailViewProvider: ((CometChatSDK.Conversation) -> UIView)?

    /// Android parity, in UIKit's currency: plain properties rather than
    /// initialiser parameters, because that is how a view controller is
    /// configured. Forwarded to the shared store.
    @objc public var disableSoundForMessages = false {
        didSet { conversationsStore.disableSoundForMessages = disableSoundForMessages }
    }
    @objc public var customSoundForMessages: URL? {
        didSet { conversationsStore.customSoundForMessages = customSoundForMessages }
    }

    /// The cell class used for rows. Assign a subclass to replace the row wholesale
    /// — the UIKit equivalent of the SwiftUI `itemView` slot.
    @objc public var listItemCellClass: AnyClass = CometChatConversationListItem.self {
        didSet { registerCell() }
    }

    // MARK: - Init

    public init(conversationsStore: ConversationsStore? = nil) {
        self.conversationsStore = conversationsStore ?? ConversationsStore()
        super.init(nibName: nil, bundle: nil)
    }

    /// Objective-C entry point — the common case, with the Kit's own store.
    @objc public convenience override init(nibName: String?, bundle: Bundle?) {
        self.init(conversationsStore: nil)
    }

    /// Storyboard support.
    public required init?(coder: NSCoder) {
        self.conversationsStore = ConversationsStore()
        super.init(coder: coder)
    }

    deinit { observationTask?.cancel() }

    // MARK: - Lifecycle

    open override func defaultSetup() {
        // Plan D1: v5's chrome. Set before `super`, which is what lays the table out against
        // it (`CometChatListBase.setupSearchBar`).
        chrome = .navigationBar
        // ALSO before `super`: the base copies this delegate onto the navigation item's search
        // controller during `setupNavigationBarChrome`, once. Set afterwards — as it first was —
        // the field in the bar had no delegate, a tap opened live typing, and `onSearchClick`
        // never fired, so the Search screen could not be reached from here (2026-10-09).
        searchBar.delegate = self
        super.defaultSetup()
        title = title ?? CometChatStrings.chats
        // Plan D11: hidden by default — the Kotlin View toolkit's `setSeparatorVisibility(GONE)`
        // (K:217), which is also v5's look (`hideSeparator = true`, V5:130). `hideSeparator`
        // shows it, and `tableViewSeparator` / `separatorHeight` style it.
        applySeparator()
        registerCell()
        updateNavigationBarTitleWithCount(0)
        tableView.dataSource = self
        tableView.delegate = self
        // Pull to refresh: page one again, the rows staying until it lands — v5's
        // `withRefreshControl: true` (V5:122), as Users and Groups do here.
        let refresh = UIRefreshControl()
        refresh.addTarget(self, action: #selector(refreshControlTriggered), for: .valueChanged)
        tableView.refreshControl = refresh
        showLoadingView()
        observeStore()
        conversationsStore.start()
    }

    /// The control ends when the reload's first page lands or fails (v5 ends it on both).
    @objc private func refreshControlTriggered() {
        let store = conversationsStore
        Task { @MainActor [weak self] in
            await store.refreshKeepingRows()
            self?.tableView.refreshControl?.endRefreshing()
        }
    }

    /// v5's `hideSeparator`, with the Kotlin View toolkit's default (plan D11).
    @objc open var hideSeparator = true { didSet { applySeparator() } }

    private func applySeparator() {
        tableView.separatorStyle = hideSeparator ? .none : .singleLine
        tableView.separatorColor = style.tableViewSeparator
        // Android insets the line 72 dp from the leading edge (CLC:160–170); the SwiftUI row
        // uses the same number.
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 72, bottom: 0, right: 0)
    }

    /// The Kotlin View toolkit's own setter names, for an app written against it
    /// (surface.md §3.2). Each forwards to the v5-named property this toolkit ships.
    @discardableResult
    @objc public func setSeparatorVisibility(_ visible: Bool) -> Self {
        hideSeparator = !visible; return self
    }
    @discardableResult
    @objc public func setReceiptsVisibility(_ visible: Bool) -> Self {
        hideReceipts = !visible; return self
    }
    @discardableResult
    @objc public func setUserStatusVisibility(_ visible: Bool) -> Self {
        hideUserStatus = !visible; reloadData(); return self
    }
    @discardableResult
    @objc public func setGroupTypeVisibility(_ visible: Bool) -> Self {
        hideGroupType = !visible; reloadData(); return self
    }
    @discardableResult
    @objc public func setDeleteConversationOptionVisibility(_ visible: Bool) -> Self {
        hideDeleteConversationOption = !visible; return self
    }
    @discardableResult
    @objc public func setPinConversationOptionVisibility(_ visible: Bool) -> Self {
        hidePinConversationOption = !visible; return self
    }
    @discardableResult
    @objc public func setSearchBoxVisibility(_ visible: Bool) -> Self {
        hideSearch = !visible; return self
    }
    @discardableResult
    @objc public func setBackIconVisibility(_ visible: Bool) -> Self {
        navigationItem.hidesBackButton = !visible; return self
    }
    @discardableResult
    @objc public func setLoadingStateVisibility(_ visible: Bool) -> Self {
        hideLoadingState = !visible; return self
    }
    @discardableResult
    @objc public func setEmptyStateVisibility(_ visible: Bool) -> Self {
        disableEmptyState = !visible; return self
    }
    @discardableResult
    @objc public func setErrorStateVisibility(_ visible: Bool) -> Self {
        hideErrorView = !visible; return self
    }
    @objc open func getLoadingStateVisibility() -> Bool { !hideLoadingState }
    @objc open func getEmptyStateVisibility() -> Bool { !disableEmptyState }
    @objc open func getErrorStateVisibility() -> Bool { !hideErrorView }

    /// The Kotlin View toolkit spells these three `setHide*` as well as `set*Visibility`; both
    /// spellings exist there, so both exist here — in the fluent form, because
    /// `setHideLoadingState(_:)` would collide with `hideLoadingState`'s own ObjC setter.
    @discardableResult
    @objc public func set(hideLoadingState: Bool) -> Self {
        self.hideLoadingState = hideLoadingState; return self
    }
    @discardableResult
    @objc public func set(hideEmptyState: Bool) -> Self {
        disableEmptyState = hideEmptyState; return self
    }
    @discardableResult
    @objc public func set(hideErrorState: Bool) -> Self {
        hideErrorView = hideErrorState; return self
    }

    /// The bar's title and the search field's placeholder — the Kotlin View toolkit's
    /// `setTitle` and `setSearchPlaceholderText`.
    ///
    /// `set(title:)` rather than `setTitle(_:)`: the latter's Objective-C selector is
    /// `UIViewController.title`'s own setter, which cannot be overloaded. A UIKit host sets
    /// the title through `title` anyway; this is the fluent form for a chain.
    @discardableResult
    public func set(title: String) -> Self { self.title = title; return self }
    @discardableResult
    @objc public func setSearchPlaceholderText(_ text: String) -> Self {
        searchController.searchBar.placeholder = text
        searchBar.placeholder = text
        return self
    }
    /// The Kotlin View toolkit's `setSearchInputText`. Under plan D3 the field is a button, so
    /// this is the text it *shows*, not a filter.
    @discardableResult
    @objc public func setSearchInputText(_ text: String) -> Self {
        searchController.searchBar.text = text
        searchBar.text = text
        return self
    }

    /// The Kotlin View toolkit's `setOverflowMenu`: a bar item on the trailing edge.
    @discardableResult
    @objc public func setOverflowMenu(_ item: UIBarButtonItem) -> Self {
        overflowMenuItem = item
        if selected.isEmpty { navigationItem.rightBarButtonItems = [item] }
        return self
    }

    /// The Kotlin View toolkit's `setOnBackPress`.
    @discardableResult
    @objc public func set(onBack: @escaping () -> Void) -> Self {
        onBackHandler = onBack; return self
    }

    /// The Kotlin View toolkit's two sound setters, in the fluent form.
    ///
    /// Spelled `set(disableSoundForMessages:)`, not `setDisableSoundForMessages(_:)`: the
    /// latter's selector is the property's own ObjC setter. The properties remain the way an
    /// ObjC host sets them.
    @discardableResult
    @objc public func set(disableSoundForMessages: Bool) -> Self {
        self.disableSoundForMessages = disableSoundForMessages; return self
    }
    @discardableResult
    @objc public func set(customSoundForMessages: URL) -> Self {
        self.customSoundForMessages = customSoundForMessages; return self
    }

    /// v5's `disableTyping`: stop the row drawing the typing line.
    @objc public var disableTyping = false { didSet { reloadData() } }

    /// The Kotlin View toolkit's `setCheckBox*` names, which style v5's selection images —
    /// one surface, two vocabularies (surface.md §3.2).
    @discardableResult
    @objc public func setCheckBoxSelectIcon(_ image: UIImage) -> Self {
        style.listItemSelectedImage = image; reloadData(); return self
    }
    @discardableResult
    @objc public func setCheckBoxSelectIconTint(_ color: UIColor) -> Self {
        style.listItemSelectionImageTint = color; reloadData(); return self
    }
    @discardableResult
    @objc public func setCheckBoxBackgroundColor(_ color: UIColor) -> Self {
        style.listItemDeSelectedImageTint = color; reloadData(); return self
    }
    @discardableResult
    @objc public func setCheckBoxCheckedBackgroundColor(_ color: UIColor) -> Self {
        style.listItemSelectionTint = color; reloadData(); return self
    }
    @discardableResult
    @objc public func setCheckBoxStrokeColor(_ color: UIColor) -> Self {
        style.listItemBorderColor = color; reloadData(); return self
    }
    @discardableResult
    @objc public func setCheckBoxStrokeWidth(_ width: CGFloat) -> Self {
        style.listItemBorderWidth = width; reloadData(); return self
    }
    @discardableResult
    @objc public func setCheckBoxCornerRadius(_ radius: CGFloat) -> Self {
        style.listItemCornerRadius = radius; reloadData(); return self
    }

    /// The Kotlin View toolkit's `setSearchInput*` names, which style the same
    /// `UISearchController` v5 styles — one surface, two vocabularies (surface.md §3.2).
    @discardableResult
    @objc public func setSearchInputBackgroundColor(_ color: UIColor) -> Self {
        style.searchBarBackgroundColor = color; applySearchStyle(); return self
    }
    @discardableResult
    @objc public func setSearchInputTextColor(_ color: UIColor) -> Self {
        style.searchBarTextColor = color; applySearchStyle(); return self
    }
    @discardableResult
    @objc public func setSearchInputTextAppearance(_ font: UIFont) -> Self {
        style.searchBarTextFont = font; applySearchStyle(); return self
    }
    @discardableResult
    @objc public func setSearchInputPlaceHolderTextColor(_ color: UIColor) -> Self {
        style.searchBarPlaceholderTextColor = color; applySearchStyle(); return self
    }
    @discardableResult
    @objc public func setSearchInputPlaceHolderTextAppearance(_ font: UIFont) -> Self {
        style.searchBarPlaceholderTextFont = font; applySearchStyle(); return self
    }
    @discardableResult
    @objc public func setSearchInputCornerRadius(_ radius: CGFloat) -> Self {
        style.searchBarCornerRadius = radius; applySearchStyle(); return self
    }
    @discardableResult
    @objc public func setSearchInputStrokeColor(_ color: UIColor) -> Self {
        style.searchBarStrokeColor = color; applySearchStyle(); return self
    }
    @discardableResult
    @objc public func setSearchInputStrokeWidth(_ width: CGFloat) -> Self {
        style.searchBarStrokeWidth = width; applySearchStyle(); return self
    }
    @discardableResult
    @objc public func setSearchInputStartIcon(_ image: UIImage) -> Self {
        searchController.searchBar.setImage(image, for: .search, state: .normal)
        searchBar.setImage(image, for: .search, state: .normal)
        return self
    }
    @discardableResult
    @objc public func setSearchInputStartIconTint(_ color: UIColor) -> Self {
        style.searchIconTintColor = color; applySearchStyle(); return self
    }
    @discardableResult
    @objc public func setSearchInputEndIcon(_ image: UIImage) -> Self {
        searchController.searchBar.setImage(image, for: .clear, state: .normal)
        searchBar.setImage(image, for: .clear, state: .normal)
        return self
    }
    @discardableResult
    @objc public func setSearchInputEndIconTint(_ color: UIColor) -> Self {
        style.searchBarCrossIconTintColor = color; applySearchStyle(); return self
    }
    /// The clear button is the system's; hiding it is `showsBookmarkButton`'s neighbour, and
    /// `UISearchBar` exposes it as the "clear while editing" behaviour of its text field.
    @discardableResult
    @objc public func setSearchInputEndIconVisibility(_ visible: Bool) -> Self {
        searchController.searchBar.searchTextField.clearButtonMode = visible ? .whileEditing : .never
        searchBar.searchTextField.clearButtonMode = visible ? .whileEditing : .never
        return self
    }

    @objc open func getSearchInputBackgroundColor() -> UIColor? { style.searchBarBackgroundColor }
    @objc open func getSearchInputTextColor() -> UIColor? { style.searchBarTextColor }
    @objc open func getSearchInputTextAppearance() -> UIFont? { style.searchBarTextFont }
    @objc open func getSearchInputPlaceHolderTextColor() -> UIColor? { style.searchBarPlaceholderTextColor }
    @objc open func getSearchInputPlaceHolderTextAppearance() -> UIFont? { style.searchBarPlaceholderTextFont }
    @objc open func getSearchInputCornerRadius() -> CGFloat { style.searchBarCornerRadius }
    @objc open func getSearchInputStrokeColor() -> UIColor? { style.searchBarStrokeColor }
    @objc open func getSearchInputStrokeWidth() -> CGFloat { style.searchBarStrokeWidth }
    @objc open func getSearchInputStartIcon() -> UIImage? {
        searchController.searchBar.image(for: .search, state: .normal)
    }
    @objc open func getSearchInputStartIconTint() -> UIColor? { style.searchIconTintColor }
    @objc open func getSearchInputEndIcon() -> UIImage? {
        searchController.searchBar.image(for: .clear, state: .normal)
    }
    @objc open func getSearchInputEndIconTint() -> UIColor? { style.searchBarCrossIconTintColor }

    /// v5's `setupSearchBar` styling (`CometChatListBase.swift:297–361`), applied to whichever
    /// field this screen shows.
    @objc open func applySearchStyle() {
        for bar in [searchController.searchBar, searchBar] {
            bar.tintColor = style.searchTintColor
            bar.barTintColor = style.searchBarTintColor
            let field = bar.searchTextField
            if let background = style.searchBarBackgroundColor { field.backgroundColor = background }
            if let colour = style.searchBarTextColor { field.textColor = colour }
            if let font = style.searchBarTextFont { field.font = font }
            if style.searchBarCornerRadius > 0 {
                field.layer.cornerRadius = style.searchBarCornerRadius
                field.clipsToBounds = true
            }
            if let stroke = style.searchBarStrokeColor {
                field.layer.borderColor = stroke.cgColor
                field.layer.borderWidth = style.searchBarStrokeWidth
            }
            if let placeholder = field.placeholder,
               let colour = style.searchBarPlaceholderTextColor {
                var attributes: [NSAttributedString.Key: Any] = [.foregroundColor: colour]
                if let font = style.searchBarPlaceholderTextFont { attributes[.font] = font }
                field.attributedPlaceholder = NSAttributedString(string: placeholder,
                                                                 attributes: attributes)
            }
            if let tint = style.searchIconTintColor,
               let icon = field.leftView as? UIImageView {
                icon.tintColor = tint
            }
        }
    }

    /// The bar's own colours — v5's `styleNavigationBar()` (`CometChatListBase.swift:402–440`).
    /// Leaving them unset is what keeps the bar the system's, and therefore glass on iOS 26
    /// (chrome.md §2).
    @objc open func applyNavigationBarStyle() {
        guard let bar = navigationController?.navigationBar else { return }
        if let tint = style.navigationBarTintColor { bar.barTintColor = tint }
        if let items = style.navigationBarItemsTintColor { bar.tintColor = items }
        var title: [NSAttributedString.Key: Any] = [:]
        if let colour = style.titleColor { title[.foregroundColor] = colour }
        if let font = style.titleFont { title[.font] = font }
        if !title.isEmpty { bar.titleTextAttributes = title }
        var large: [NSAttributedString.Key: Any] = [:]
        if let colour = style.largeTitleColor { large[.foregroundColor] = colour }
        if let font = style.largeTitleFont { large[.font] = font }
        if !large.isEmpty { bar.largeTitleTextAttributes = large }
    }

    /// The Kotlin View toolkit's toolbar setters, on the bar v5 uses.
    @discardableResult
    @objc public func setToolbarVisibility(_ visible: Bool) -> Self {
        navigationController?.setNavigationBarHidden(!visible, animated: false)
        hideNavigationBar = !visible
        return self
    }
    @discardableResult
    @objc public func setToolbarStyle(_ tint: UIColor) -> Self {
        style.navigationBarTintColor = tint; applyNavigationBarStyle(); return self
    }
    @discardableResult
    @objc public func setTitleTextColor(_ color: UIColor) -> Self {
        style.titleColor = color; applyNavigationBarStyle(); return self
    }
    @discardableResult
    @objc public func setTitleTextAppearance(_ font: UIFont) -> Self {
        style.titleFont = font; applyNavigationBarStyle(); return self
    }
    @objc open func getTitleTextColor() -> UIColor? { style.titleColor }
    @objc open func getTitleTextAppearance() -> UIFont? { style.titleFont }

    /// The selection toolbar's icons, Compose's names.
    @discardableResult
    @objc public func setDiscardSelectionIcon(_ image: UIImage) -> Self {
        style.discardSelectionIcon = image; updateSelectionChrome(); return self
    }
    @discardableResult
    @objc public func setDiscardSelectionIconTint(_ color: UIColor) -> Self {
        style.discardSelectionIconTint = color; updateSelectionChrome(); return self
    }
    @discardableResult
    @objc public func setSubmitSelectionIcon(_ image: UIImage) -> Self {
        style.submitSelectionIcon = image; updateSelectionChrome(); return self
    }
    @discardableResult
    @objc public func setSubmitSelectionIconTint(_ color: UIColor) -> Self {
        style.submitSelectionIconTint = color; updateSelectionChrome(); return self
    }
    @objc open func getDiscardSelectionIcon() -> UIImage? { style.discardSelectionIcon }
    @objc open func getDiscardSelectionIconTint() -> UIColor? { style.discardSelectionIconTint }
    @objc open func getSubmitSelectionIcon() -> UIImage? { style.submitSelectionIcon }
    @objc open func getSubmitSelectionIconTint() -> UIColor? { style.submitSelectionIconTint }

    /// The mentions in a preview line, and the swipe actions' own surfaces — the Kotlin View
    /// toolkit's `setMentionsStyle` and `setOptionListStyle`.
    @discardableResult
    @objc public func setMentionsStyle(textColor: UIColor, backgroundColor: UIColor) -> Self {
        style.mentionTextColor = textColor
        style.mentionBackgroundColor = backgroundColor
        reloadData()
        return self
    }
    @discardableResult
    @objc public func setOptionListStyle(pinBackgroundColor: UIColor, pinIconTint: UIColor,
                                         deleteBackgroundColor: UIColor,
                                         deleteIconTint: UIColor) -> Self {
        style.pinActionBackgroundColor = pinBackgroundColor
        style.pinActionIconTint = pinIconTint
        style.deleteActionBackgroundColor = deleteBackgroundColor
        style.deleteActionIconTint = deleteIconTint
        return self
    }

    /// Android's `dateFormat`, beside v5's `datePattern` — a formatter wins over the closure,
    /// as it does on both Android toolkits (G16).
    @discardableResult
    @objc public func set(dateFormat: DateFormatter) -> Self {
        self.dateFormat = dateFormat; reloadData(); return self
    }

    /// v5's group-badge art, as properties beside the style's (V5:39–40).
    @objc public var privateGroupIcon: UIImage? {
        get { style.privateGroupIcon }
        set { style.privateGroupIcon = newValue; reloadData() }
    }
    @objc public var protectedGroupIcon: UIImage? {
        get { style.protectedGroupIcon }
        set { style.protectedGroupIcon = newValue; reloadData() }
    }

    private func registerCell() {
        tableView.register(listItemCellClass, forCellReuseIdentifier: CometChatConversationListItem.reuseIdentifier)
    }

    /// Bridges `@Observable` into UIKit.
    ///
    /// `withObservationTracking` fires **once** per change, so it re-arms itself.
    /// Without the re-arm the list updates exactly once and then goes silent — a
    /// failure that looks like a broken listener rather than a missing callback.
    private func observeStore() {
        renderState()
        withObservationTracking {
            _ = conversationsStore.state
            _ = conversationsStore.connectionNotice
            _ = conversationsStore.scrollToTopToken
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.renderState()
                self?.scrollToTopIfNearTop()
                self?.observeStore()
            }
        }
    }

    /// The Kotlin View toolkit's `scrollToTop` (K:892–900): the list returns to the top only
    /// when the first visible row is within the first three, so a reader further down keeps
    /// their place when a conversation they are not looking at receives a message (G3).
    /// Un-animated, as `scrollToPosition(0)` is — Compose animates, and on a disagreement the
    /// XML toolkit wins on both iOS toolkits (plan rule 0).
    private func scrollToTopIfNearTop() {
        let token = conversationsStore.scrollToTopToken
        guard token != lastScrollToTopToken else { return }
        lastScrollToTopToken = token
        guard !entries.isEmpty else { return }
        guard ScrollRules.returnsToTop(firstVisibleRow: tableView.indexPathsForVisibleRows?.first?.row)
        else { return }
        tableView.scrollToRow(at: IndexPath(row: 0, section: 0), at: .top, animated: false)
    }

    // MARK: - States (WS-07 CNV-1/2/3/6)

    /// The empty state is a search's: "No results", not the empty list's copy.
    private var showingSearchEmpty = false

    /// v5's empty state (`empty-icon`, `CometChatConversations.swift`:177) with Android's copy (C:322-323).
    /// Android's subtitle forces a break after "join the"; v5's StateView, two-thirds of the screen
    /// wide, then strands "join the" on a line of its own. v5's string has no break and wraps, so the
    /// break becomes a space here.
    override var emptyStateContent: ListStateContent {
        showingSearchEmpty
            ? ListStateContent(image: CometChatAsset.emptyState.uiImage, tint: nil,
                               title: CometChatStrings.noResultsTitle, subtitle: "")
            : ListStateContent(image: CometChatAsset.emptyState.uiImage, tint: nil,
                               title: CometChatStrings.emptyConversationsTitle,
                               subtitle: CometChatStrings.emptyConversationsSubtitle
                                   .replacingOccurrences(of: "\n", with: " "))
    }

    /// v5's error state (`error-icon` and Retry) with Android's copy (C:333-334).
    override var errorStateContent: ListStateContent {
        ListStateContent(image: CometChatAsset.errorState.uiImage, tint: nil,
                         title: CometChatStrings.errorConversationsTitle,
                         subtitle: CometChatStrings.somethingWentWrongPleaseTryAgain)
    }

    /// v5's state style properties, which `ConversationsStyle` carries.
    override func stateViewStyle(error: Bool) -> ListStateStyle {
        ListStateStyle(titleFont: error ? style.errorTitleTextFont : style.emptyTitleTextFont,
                       titleColor: error ? style.errorTitleTextColor : style.emptyTitleTextColor,
                       subtitleFont: error ? style.errorSubTitleFont : style.emptySubTitleFont,
                       subtitleColor: error ? style.errorSubTitleTextColor : style.emptySubTitleTextColor,
                       retryTextColor: style.retryButtonTextColor, retryFont: style.retryButtonTextFont,
                       retryBackground: style.retryButtonBackgroundColor,
                       retryBorderColor: style.retryButtonBorderColor,
                       retryBorderWidth: style.retryButtonBorderWidth,
                       retryCornerRadius: style.retryButtonCornerRadius > 0 ? style.retryButtonCornerRadius : -1)
    }

    /// Retry reloads the first page, as SwiftUI's does.
    override func retryFromErrorState() { Task { await conversationsStore.refresh() } }

    /// v5's shimmer rows (`CometChatConversationSimmer.swift`:39-83): 48-pt discs, its own bars.
    override var loadingShimmerAvatarSize: CGFloat? { 48 }
    override var loadingShimmerIsConversationRow: Bool { true }
    override var loadingShimmerColor: UIColor { style.shimmerColor1 ?? theme.background3 }
    override var loadingShimmerLabel: String { CometChatStrings.loadingConversations }

    /// The page and the table take the style's background — the spec's `background1` unset — as the
    /// other lists do; the table otherwise kept UIKit's own, pure black in dark (WS-07 CNV-6).
    open override func setupStyle() {
        super.setupStyle()
        let background = style.backgroundColor ?? theme.background1
        view.backgroundColor = background
        tableView.backgroundColor = background
    }

    // MARK: - Rendering

    /// **Override point.** v5's `TransferOwnership` overrides `reloadData`.
    @objc open func reloadData() {
        tableView.reloadData()
    }

    @objc open override func renderCurrentState() { renderState() }

    private func renderState() {
        switch conversationsStore.state {
        case .loading:
            showLoadingView()
        case .populated(let list, let more):
            hasMorePages = more
            hideStateViews()
            applyRows(list.compactMap(\.conversation))
            delegate?.onLoad?(conversations: entries.compactMap(sdkConversation))

        case .paginating(let list):
            hasMorePages = true
            hideStateViews()
            applyRows(list.compactMap(\.conversation))
        case .empty:
            showingSearchEmpty = false; applyStateViews()
            entries = []; reloadData(); showEmptyView()
            delegate?.onEmpty?()
        case .searchEmpty:
            showingSearchEmpty = true; applyStateViews()
            entries = []; reloadData(); showEmptyView()
        case .error:
            entries = []; reloadData(); showErrorView()
        }
    }

    /// A new list, applied without reloading the table: only the rows that changed change, so a tap
    /// in flight survives (``TableRowUpdates``). The first fill, and anything it declines, reloads.
    private func applyRows(_ rows: [ChatConversation]) {
        if !TableRowUpdates.apply(from: entries, to: rows, in: tableView,
                                  reconfiguresInPlace: listItemView == nil,
                                  commit: { entries = rows }) {
            entries = rows
            reloadData()
        }
    }

    /// Android's precedence, in UIKit's currency: `dateFormat` wins, then v5's `datePattern`
    /// closure, then the Kit's relative default (`ConversationDateText`).
    private func rowDateText(for conversation: ChatConversation) -> ((Date) -> String)? {
        if let dateFormat { return { [dateFormat] in dateFormat.string(from: $0) } }
        if let datePattern { return { _ in datePattern(conversation) } }
        return nil
    }

    private func sdkConversation(_ c: ChatConversation) -> CometChatSDK.Conversation? {
        conversationsStore.sdkConversation(for: c.id)
    }

    // MARK: - Menus

    /// The row's actions — **one list, two affordances** (plan D7). `options` replaces the
    /// built-ins; `addOptions` appends to them. Checked in that order so a caller supplying
    /// both gets the replacement rather than a merge of two contradictory intents.
    ///
    /// **Override point.** v5's `TransferOwnership` overrides `configureOptions`.
    @objc open func configureOptions(for conversation: CometChatSDK.Conversation,
                                     indexPath: IndexPath) -> [CometChatConversationOption] {
        if let optionsProvider { return optionsProvider(conversation, indexPath) }
        return defaultOptions(at: indexPath) + (addOptionsProvider?(conversation, indexPath) ?? [])
    }

    /// Delete, then Pin or Unpin — v5's order (V5:585–650).
    private func defaultOptions(at indexPath: IndexPath) -> [CometChatConversationOption] {
        guard indexPath.row < entries.count else { return [] }
        let conversation = entries[indexPath.row]
        var options: [CometChatConversationOption] = []
        if isDeleteOptionShown(for: conversation) {
            options.append(CometChatConversationOption(
                id: CometChatConversationOption.deleteID,
                title: CometChatStrings.delete,
                icon: style.deleteOptionIcon ?? UIImage(systemName: "trash"),
                iconTint: style.deleteOptionIconTint,
                isDestructive: true) { [weak self] _, path in
                    self?.confirmDelete(at: path)
                })
        }
        if isPinOptionShown(for: conversation) {
            let pinned = conversation.isPinned
            options.append(CometChatConversationOption(
                id: pinned ? CometChatConversationOption.unpinID
                           : CometChatConversationOption.pinID,
                title: pinned ? CometChatStrings.unpinConversation
                              : CometChatStrings.pinConversation,
                icon: UIImage(systemName: pinned ? "pin.slash" : "pin")) { [weak self] _, path in
                    self?.togglePin(at: path)
                })
        }
        return options
    }

    /// Android's three conditions, plus v5's own opt-in (CLC:329–333, K:704–708; V5:79–80).
    ///
    /// Not `@objc`: `ChatConversation` is a Swift value type, which is the documented boundary
    /// — an ObjC host gets every knob, and a custom data layer needs one Swift file (plan §9.3).
    open func isPinOptionShown(for conversation: ChatConversation) -> Bool {
        !hidePinConversationOption && enablePinConversation
            && conversationsStore.isPinConversationEnabled && !conversation.isSystemPinned
    }

    /// Delete, unless hidden or the row is an administrator's pin. That pin is the server's, not
    /// the user's: deleting a pinned row with no messages is refused, and with messages only their
    /// history goes — the row comes back, still pinned, on the next fetch. Android and v5 both
    /// offer it (CLC:355–368) — android-bugs C25.
    ///
    /// Not `@objc`, for the reason ``isPinOptionShown(for:)`` gives.
    open func isDeleteOptionShown(for conversation: ChatConversation) -> Bool {
        !hideDeleteConversationOption && !conversation.isSystemPinned
    }

    /// **Override point.** v5's `TransferOwnership` overrides `configureMenu`.
    @objc open func configureMenu(for conversation: CometChatSDK.Conversation,
                                  indexPath: IndexPath) -> UIMenu? {
        let options = configureOptions(for: conversation, indexPath: indexPath)
        guard !options.isEmpty else { return nil }
        return UIMenu(children: options.map { option in
            UIAction(title: option.title ?? "", image: option.icon,
                     attributes: option.isDestructive ? .destructive : []) { _ in
                option.onClick?(conversation, indexPath)
            }
        })
    }

    /// Android confirms a delete with `CometChatDialog` (C:400–420) and so does v5. v6 deleted
    /// outright, from a full swipe (G5).
    func confirmDelete(at indexPath: IndexPath) {
        let alert = CometChatAlert.controller(title: CometChatStrings.deleteConversationTitle,
                                              message: CometChatStrings.deleteConversationMessage,
                                              style: .alert, theme: theme)
        alert.addAction(UIAlertAction(title: CometChatStrings.cancel, style: .cancel))
        alert.addAction(UIAlertAction(title: CometChatStrings.delete, style: .destructive) {
            [weak self] _ in self?.deleteConversation(at: indexPath)
        })
        present(alert, animated: true)
    }

    /// Pinning is immediate; unpinning confirms — Android's asymmetry, and v5's
    /// `PinSaveConfirmation` (C:424–450).
    func togglePin(at indexPath: IndexPath) {
        guard indexPath.row < entries.count else { return }
        let conversation = entries[indexPath.row]
        guard conversation.isPinned else { return pin(conversation) }
        let alert = CometChatAlert.controller(title: CometChatStrings.unpinConversationConfirmTitle,
                                              message: CometChatStrings.unpinConversationConfirmBody,
                                              style: .alert, theme: theme)
        alert.addAction(UIAlertAction(title: CometChatStrings.cancel, style: .cancel))
        alert.addAction(UIAlertAction(title: CometChatStrings.unpin, style: .default) {
            [weak self] _ in self?.pin(conversation)
        })
        present(alert, animated: true)
    }

    private func pin(_ conversation: ChatConversation) {
        Task { @MainActor in
            do {
                if conversation.isPinned {
                    try await conversationsStore.unpin(conversation)
                } else {
                    try await conversationsStore.pin(conversation)
                }
            } catch let error as CometChatError {
                showPinError(error)
                report(error)
            } catch {}
        }
    }

    /// The pin limit comes back with the cap the server sent; anything else gets Android's
    /// generic message (C:459–468, android-bugs C14).
    func showPinError(_ error: CometChatError) {
        let message: String
        if let limit = error.number("limit") {
            message = CometChatStrings.pinConversationLimitReached(limit)
        } else {
            message = CometChatStrings.somethingWentWrong
        }
        // Opaque on purpose: a notice carrying status colour is never glass (glass.md CG11).
        let alert = CometChatAlert.controller(title: nil, message: message, style: .alert, theme: theme)
        alert.addAction(UIAlertAction(title: CometChatStrings.cancel, style: .cancel))
        present(alert, animated: true)
    }

    private func deleteConversation(at indexPath: IndexPath) {
        guard indexPath.row < entries.count else { return }
        let conversation = entries[indexPath.row]
        Task { @MainActor in
            do { try await conversationsStore.delete(conversation) }
            catch let error as CometChatError { report(error) }
            catch {}
        }
    }

    private func report(_ error: CometChatError) {
        onErrorHandler?(CometChatException(errorCode: error.code, errorDescription: error.message))
        delegate?.onError?(error: NSError(domain: error.code, code: 0,
                                          userInfo: [NSLocalizedDescriptionKey: error.message]))
    }
}

// MARK: - Fluent configuration (v5's shape)

extension CometChatConversations {

    @discardableResult
    @objc public func set(onItemClick: @escaping (CometChatSDK.Conversation, IndexPath) -> Void) -> Self {
        self.onItemClick = onItemClick; return self
    }

    @discardableResult
    @objc public func set(onItemLongClick: @escaping (CometChatSDK.Conversation, IndexPath) -> Void) -> Self {
        self.onItemLongClick = onItemLongClick; return self
    }

    @discardableResult
    @objc public func set(onSelection: @escaping ([CometChatSDK.Conversation]) -> Void) -> Self {
        self.onSelectionHandler = onSelection; return self
    }

    /// Replaces the built-in options entirely — **both** the swipe actions and the long-press
    /// menu, which draw from one list (plan D7). v5's signature, so a v5 app's `options`
    /// compile unchanged; v6 took `[UIAction]` and put them in a menu only (G14).
    @discardableResult
    @objc public func set(options: @escaping (CometChatSDK.Conversation, IndexPath)
                            -> [CometChatConversationOption]) -> Self {
        optionsProvider = options; reloadData(); return self
    }

    /// Appends to the built-ins, keeping Delete and Pin.
    @discardableResult
    @objc public func set(addOptions: @escaping (CometChatSDK.Conversation, IndexPath)
                            -> [CometChatConversationOption]) -> Self {
        addOptionsProvider = addOptions; reloadData(); return self
    }

    @discardableResult
    @objc public func set(leadingView: @escaping (CometChatSDK.Conversation) -> UIView) -> Self {
        leadingViewProvider = leadingView; reloadData(); return self
    }

    @discardableResult
    @objc public func set(titleView: @escaping (CometChatSDK.Conversation) -> UIView) -> Self {
        titleViewProvider = titleView; reloadData(); return self
    }

    @discardableResult
    @objc public func set(subtitleView: @escaping (CometChatSDK.Conversation) -> UIView) -> Self {
        subtitleViewProvider = subtitleView; reloadData(); return self
    }

    /// Named `trailView` for v5 parity — the SwiftUI toolkit calls the same slot
    /// `trailingView` (§5.6: each audience gets its own vocabulary).
    @discardableResult
    @objc public func set(trailView: @escaping (CometChatSDK.Conversation) -> UIView) -> Self {
        trailViewProvider = trailView; reloadData(); return self
    }

    @discardableResult
    @objc public func set(onSearchClick: @escaping () -> Void) -> Self {
        self.onSearchClickHandler = onSearchClick; return self
    }

    @discardableResult
    @objc public func set(onError: @escaping (CometChatSDK.CometChatException) -> Void) -> Self {
        self.onErrorHandler = onError; return self
    }

    /// v5's `listItemView` — a `UIView`-returning closure, so an existing v5
    /// implementation compiles here unchanged.
    @discardableResult
    @objc public func set(listItemView: @escaping (CometChatSDK.Conversation) -> UIView) -> Self {
        self.listItemView = listItemView; tableView.reloadData(); return self
    }

    @discardableResult
    public func set(datePattern: @escaping (ChatConversation) -> String) -> Self {
        self.datePattern = datePattern; return self
    }

    @discardableResult
    @objc public func set(style: ConversationsStyle) -> Self {
        self.style = style; tableView.reloadData(); return self
    }

    // MARK: - v5's list methods (G19)
    //
    // v5's conversation controller answered questions about its list and let an app mutate it
    // directly. v6 had none of them, so a migrating app's call sites did not compile.

    /// The rows currently selected, as SDK objects — v5's `getSelectedConversations()`, and
    /// what the toolbar's submit hands `onSelection` (plan D8).
    @objc open func getSelectedConversations() -> [CometChatSDK.Conversation] {
        entries.filter { selected.contains($0.id) }.compactMap(sdkConversation)
    }

    /// Every row, as SDK objects — v5's `getConversationList()`.
    @objc open func getConversationList() -> [CometChatSDK.Conversation] {
        entries.compactMap(sdkConversation)
    }

    /// How many rows there are — v5's `size()`.
    @objc open func size() -> Int { entries.count }

    /// Select a row by id, without a tap — v5's and the Kotlin View toolkit's
    /// `selectConversation`.
    @objc open func selectConversation(id: String) {
        guard selectionMode != .disabled,
              let index = entries.firstIndex(where: { $0.id == id }) else { return }
        selected = SelectionLogic.toggled(selected, id: id, mode: selectionMode)
        tableView.reloadRows(at: [IndexPath(row: index, section: 0)], with: .none)
        updateSelectionChrome()
    }

    /// Drop the whole selection — v5's and the Kotlin View toolkit's `clearSelection()`.
    @objc open func clearSelection() {
        guard !selected.isEmpty else { return }
        selected = []
        reloadData()
        updateSelectionChrome()
    }

    /// Re-fetch from the first page, keeping the rows on screen until it lands — the Kotlin
    /// View toolkit's `refreshConversations()`, which is the view model's `refreshList`.
    @objc open func refreshConversations() {
        conversationsStore.refreshList()
    }

    /// Re-read the style and redraw — the Kotlin View toolkit's `refreshStyle()`.
    @objc open func refreshStyle() { reloadData() }

    /// v5's direct mutations. They go through the store, so the SwiftUI toolkit sharing it sees
    /// the same list — which is the point of one store for both toolkits.
    @objc open func insert(conversation: CometChatSDK.Conversation) {
        conversationsStore.insert(conversation)
    }
    @objc open func update(conversation: CometChatSDK.Conversation) {
        conversationsStore.update(conversation)
    }
    @objc open func remove(conversation: CometChatSDK.Conversation) {
        conversationsStore.remove(conversation)
    }
    /// v5's `clearList()`. The rows go **now**, as v5's did: the store's own publish arrives
    /// a turn later through `withObservationTracking`, and a list that empties on the next
    /// turn is a list that looked broken for a frame.
    @objc open func clearList() {
        selected = []
        entries = []
        reloadData()
        conversationsStore.clearList()
    }

    /// The SDK's own request surface — tags, conversation type, the rest. v5's
    /// `set(conversationRequestBuilder:)`; it takes effect on the next fetch.
    @discardableResult
    @objc public func set(conversationsRequestBuilder: ConversationRequest.ConversationRequestBuilder) -> Self {
        requestBuilder = conversationsRequestBuilder
        refreshConversations()
        return self
    }

    /// The formatter chain the preview line runs — v5's `set(textFormatters:)`. The default is
    /// a `CometChatMentionsFormatter`, as both Android toolkits install (K:240); `[]` runs none,
    /// so mention tokens stay raw. It **replaces** the chain, and the rows already loaded are
    /// re-mapped through it — the store maps every row, fetched or realtime (ENG-40716).
    @discardableResult
    public func set(textFormatters: [any CometChatTextFormatter]) -> Self {
        conversationsStore.textFormatters = textFormatters; return self
    }

    /// v5's `setMentionAllLabel` — the words an app calls "@all". It configures the default
    /// mentions formatter, so it has no effect once `set(textFormatters:)` has replaced it.
    @discardableResult
    @objc public func setMentionAllLabel(_ labelId: String, _ label: String) -> Self {
        conversationsStore.setMentionAllLabel(id: labelId, label: label); return self
    }

    /// v5's two lifecycle hooks, which fire once a page has landed or come back empty.
    @discardableResult
    @objc public func set(onLoad: @escaping ([CometChatSDK.Conversation]) -> Void) -> Self {
        conversationsStore.onLoad = onLoad; return self
    }
    @discardableResult
    @objc public func set(onEmpty: @escaping () -> Void) -> Self {
        conversationsStore.onEmpty = onEmpty; return self
    }

    /// v5's `connect()` / `disconnect()`. The store owns the listeners, so these are the
    /// controller's way of saying when.
    @objc open func connect() { conversationsStore.start() }
    @objc open func disconnect() { }
}

// MARK: - Table view

extension CometChatConversations: UITableViewDataSource, UITableViewDelegate {

    open func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        entries.count
    }

    open func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let conversation = entries[indexPath.row]

        // A v5-style custom row wins outright, exactly as `itemView` does on the
        // SwiftUI side.
        if let listItemView, let raw = sdkConversation(conversation) {
            let cell = UITableViewCell()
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
            withIdentifier: CometChatConversationListItem.reuseIdentifier,
            for: indexPath) as! CometChatConversationListItem
        cell.configure(with: conversation, style: style, theme: theme,
                       hideReceipts: hideReceipts,
                       hideUserStatus: hideUserStatus, hideGroupType: hideGroupType,
                       selectionMode: selectionMode,
                       isSelected: selected.contains(conversation.id),
                       dateTimeFormatter: rowDateText(for: conversation))

        // Region slots go on AFTER configure, which fills the defaults they hide.
        // Like `listItemView`, they receive an SDK `Conversation` (v5's signature),
        // so they are skipped when the store holds no SDK objects — a seeded store.
        if let raw = sdkConversation(conversation) {
            cell.applySlots(leading: leadingViewProvider?(raw),
                            title: titleViewProvider?(raw),
                            subtitle: subtitleViewProvider?(raw),
                            trailing: trailViewProvider?(raw))
        }

        // The selection image inside the cell is the affordance now — v5's
        // `listItemSelectedImage` / `listItemDeSelectedImage` rather than the system
        // checkmark, which could not be restyled (G18).
        return cell
    }

    open func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard indexPath.row < entries.count else { return }
        let conversation = entries[indexPath.row]

        // In selection mode a tap **only** toggles: the Kotlin View toolkit does not call
        // `onItemClick` there (K:430–445, as Compose does not at C:358–364), and
        // `onSelection` waits for the toolbar's submit (plan D8; android-bugs C9, C10). v6
        // fired both on every tap, so an integrator's handler pushed a chat screen while the
        // row was being selected.
        if selectionMode != .disabled {
            selected = SelectionLogic.toggled(selected, id: conversation.id, mode: selectionMode)
            tableView.reloadRows(at: [indexPath], with: .none)
            updateSelectionChrome()
            return
        }

        guard let raw = sdkConversation(conversation) else { return }
        onItemClick?(raw, indexPath)
        delegate?.onItemClick?(conversation: raw, indexPath: indexPath)
    }

    /// The selection toolbar — the navigation bar's own items, so the system draws them
    /// (glass.md CG5). Android shows the count, a discard icon that clears the selection and a
    /// submit icon that fires `onSelection` once (C:490–520, K:446–462).
    private func updateSelectionChrome() {
        updateNavigationBarTitleWithCount(selected.count)
        guard selectionMode != .disabled, !selected.isEmpty else {
            navigationItem.rightBarButtonItems = nil
            navigationItem.leftBarButtonItems = nil
            return
        }
        // The count beside the discard, as on the other lists — the style's count tokens were
        // read by nothing before.
        let discard = selectionDiscardItem(
            count: selected.count, icon: style.discardSelectionIcon, iconTint: style.discardSelectionIconTint,
            countColor: style.selectionCountTextColor, countFont: style.selectionCountTextFont,
            accessibilityLabel: CometChatStrings.cancel, action: #selector(discardSelection))

        let submit = UIBarButtonItem(
            image: style.submitSelectionIcon ?? UIImage(systemName: "checkmark"),
            style: .done, target: self, action: #selector(submitSelection))
        submit.tintColor = style.submitSelectionIconTint
        submit.accessibilityLabel =
            CometChatStrings.a11ySubmitSelectionOfConversations(selected.count)
        submit.accessibilityIdentifier = "cometchat.selection.submit"

        navigationItem.leftBarButtonItems = [discard]
        navigationItem.rightBarButtonItems = [submit]
    }

    /// Android's submit: `onSelection` fires once, with everything picked (plan D8).
    @objc open func submitSelection() {
        let picked = getSelectedConversations()
        onSelectionHandler?(picked)
        delegate?.onSelection?(conversations: picked)
    }

    /// Android's discard icon: clear the selection, stay in selection mode (C:265–271).
    @objc open func discardSelection() {
        clearSelection()
    }

    open func tableView(_ tableView: UITableView,
                        contextMenuConfigurationForRowAt indexPath: IndexPath,
                        point: CGPoint) -> UIContextMenuConfiguration? {
        guard indexPath.row < entries.count else { return nil }
        let conversation = entries[indexPath.row]
        if let raw = sdkConversation(conversation) {
            onItemLongClick?(raw, indexPath)
            delegate?.onItemLongClick?(conversation: raw, indexPath: indexPath)
        }
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
            guard let self, let raw = self.sdkConversation(conversation) else { return nil }
            return self.configureMenu(for: raw, indexPath: indexPath)
        }
    }

    /// The trailing swipe, in v5's shape (G14, plan D7): the same options the long-press menu
    /// shows, rendered as `UIContextualAction`s, with
    /// `performsFirstActionWithFullSwipe = false` as v5 sets it — a full swipe used to delete
    /// a conversation outright with no confirmation anywhere (G5).
    open func tableView(_ tableView: UITableView,
                        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath)
    -> UISwipeActionsConfiguration? {
        guard indexPath.row < entries.count,
              let raw = sdkConversation(entries[indexPath.row]) else { return nil }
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

    /// Pagination, the UIKit way.
    open func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell,
                        forRowAt indexPath: IndexPath) {
        // `hasMore` matters: the SwiftUI side only renders its load-more sentinel
        // when there is more to fetch, and this must match or the two toolkits
        // page differently against the same store.
        guard indexPath.row == entries.count - 1, hasMorePages else { return }
        Task { @MainActor in await conversationsStore.loadMore() }
    }
}

// MARK: - Search

extension CometChatConversations: UISearchBarDelegate {
    /// v5's search behaviour, verbatim (`CometChatConversations.swift:98–103`): the field is a
    /// **button**. Touching it gives the focus straight back and calls `onSearchClick`, which
    /// is where `CometChatSearch` opens — the screen Android v6 and v5 both open from here
    /// (plan D3). Live in-list filtering is gone; `textDidChange` no longer exists.
    open func searchBarTextDidBeginEditing(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
        onSearchClickHandler?()
    }

    open func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }
}
