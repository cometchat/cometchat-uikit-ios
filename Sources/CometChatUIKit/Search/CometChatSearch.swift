import UIKit
import CometChatSDK
import CometChatCore

/// **The native UIKit search screen.**
///
/// A real `UIViewController` driving a `UISearchController`, a chip `UICollectionView` and a
/// grouped `UITableView` over the **shared** `SearchStore` — the same store, value types, mapper,
/// markdown presentation and policy the SwiftUI toolkit uses, so the two cannot disagree about
/// what to show.
///
/// Deliberately **not** shaped like the SwiftUI API: its audience migrates from v5, so it keeps
/// v5's names, v5's fluent `set(…)`, a delegate, `NSError` and `@objc` throughout. Symmetry
/// between the toolkits is the failure mode, not the goal.
///
/// The toolkits never import each other. This file imports `CometChatCore` and the SDK and
/// nothing else from the Kit; if it ever imports `CometChatSwiftUI` or `CometChatUI`, the
/// "native toolkit" claim is dead.
@objc(CometChatSearch)
open class CometChatSearch: CometChatListBase {

    // MARK: - Public surface, v5's names

    @objc public var style = SearchStyle.default { didSet { reloadData() } }
    @objc public var listItemCellClass: AnyClass = CometChatSearchListItem.self {
        didSet { registerCells() }
    }
    @objc public weak var searchDelegate: CometChatSearchDelegate?

    /// v5's callback properties, which happen to **be** Android's alias names.
    @objc public var onConversationClicked: ((CometChatSDK.Conversation, IndexPath) -> Void)?
    @objc public var onMessageClicked: ((BaseMessage) -> Void)?

    /// The shared store. Public so a host can seed it, inject a repository, or read the results.
    public private(set) var store: SearchStore

    var hideFilterChipsValue = false
    var hideUserStatusValue = false
    var hideGroupTypeValue = false
    var hideSearchBarValue = false
    var hideInitialStateValue = false
    var hintTextValue: String?
    var errorStateImageValue: UIImage?
    var errorStateTitleTextValue: String?
    var errorStateSubTitleTextValue: String?
    var userValue: CometChatSDK.User?
    var groupValue: CometChatSDK.Group?
    var dateTimeFormatterValue: (any CometChatDateTimeFormatter)?
    var privateGroupIconValue: UIImage?
    var protectedGroupIconValue: UIImage?

    /// The §5.6 handlers. `onConversationClicked` and `onMessageClicked` are public properties
    /// above because v5 ships them as properties — and v5's names happen to be Android's alias
    /// names, so one member serves both.
    var onBackPressed: (() -> Void)?
    var onErrorHandler: ((NSError) -> Void)?
    var onLoadConversationsHandler: (([CometChatSDK.Conversation]) -> Void)?
    var onLoadMessagesHandler: (([BaseMessage]) -> Void)?
    var onEmptyHandler: (() -> Void)?

    // The retry button lives on the default state view rather than here — `+States` styles it
    // from the six `retryButton*` properties.

    /// The eleven row slots (surface.md §5.5). A reference box so each slot's setter can write
    /// one field without the screen carrying eleven stored properties.
    let slots = SearchSlots()

    // MARK: - Views

    /// Internal, not private: `+States` pins the state container under it and raises it above
    /// a custom state view, so nothing ever draws over the chip rail.
    let strip = UIView()
    private let glassHost = UIView()
    /// The chips' glass container on the material path — the SwiftUI rail's
    /// `GlassEffectContainer(spacing: 8)`, so neighbouring chips sample and blend as one. A plain
    /// container on every other path.
    private let chipContainer = UIVisualEffectView()
    /// `true` on the glass path, where the strip draws nothing and the system edge effect is its
    /// material; `false` on the fallback, where `glassHost` is v5's opaque fill.
    private var stripRidesEdgeEffect = false
    private var stripTop: NSLayoutConstraint!
    private var collection: UICollectionView!
    private var stripHeight: NSLayoutConstraint!

    /// The day of the message rows passing under the rail — the SwiftUI toolkit's
    /// `SearchStickyDateHeader` (glass.md SG10), the Message List's own pill. It floats over the
    /// rows, never takes a tap, and shows only once a message row has reached the rail.
    let stickyDate = DateSeparatorPill()

    /// Where the state chrome lives — below the rail, above nothing.
    let stateContainer = UIView()
    /// The default empty / initial / error chrome, one view reconfigured per state.
    let defaultStateView = SearchStateView()
    /// v5's 20-row shimmer.
    let defaultShimmerView = SearchShimmerView()
    /// Android's fourth state slot, which the base does not have.
    var customInitialView: UIView?
    /// What the table last loaded — **the only thing its data source and delegate read.** See
    /// ``SearchTableSnapshot``. Written in `renderCurrentState()`, in the same step as
    /// `tableView.reloadData()`, and nowhere else.
    var table = SearchTableSnapshot()
    private var needsChipRelayout = true
    private var lastWidth: CGFloat = 0
    /// The field text the last `updateSearchResults` acted on — `UISearchController` repeats the
    /// same text on activation, and only a real change may search (see `+Table`).
    var lastFieldText = ""
    /// Whether the list's starting scroll position has been put under the rail yet.
    private var hasSeededContentOffset = false

    // MARK: - Init

    public init(store: SearchStore = SearchStore()) {
        self.store = store
        super.init(nibName: nil, bundle: nil)
    }

    @objc public convenience override init(nibName: String?, bundle: Bundle?) {
        self.init(store: SearchStore())
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("not used") }

    // MARK: - Lifecycle

    open override func viewDidLoad() {
        chrome = .navigationBar
        // v5's Search **never sets a title** — `prefersLargeTitles = false`,
        // `largeTitleDisplayMode = .never` — which is why the base's
        // `updateNavigationBarTitleWithCount` is overridden to do nothing below.
        prefersLargeTitles = false
        super.viewDidLoad()
        registerCells()
        installStrip()
        installStickyDate()
        registerForTraits()
        wireStoreCallbacks()
        observeStore()
    }

    /// Bridges `@Observable` into UIKit — re-armed after every change, because
    /// `withObservationTracking` fires once. Every store property the screen renders is read
    /// here, so a result page, a chip collapse or a state change each re-render.
    ///
    /// **This was missing.** The first version rendered once in `viewDidLoad` and again from each
    /// `set(…)`, and nothing listened to the store: the field took the text, the store searched,
    /// the results arrived, and the screen stayed on "Start Your Search". Every UIKit unit test
    /// passed, because each one called `reloadData()` by hand after seeding the store.
    private func observeStore() {
        renderCurrentState()
        withObservationTracking {
            _ = store.state
            _ = store.results
            _ = store.chips
            _ = store.isPaginating
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self, self.isViewLoaded else { return }
                self.observeStore()
            }
        }
    }

    open override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationItem.hidesSearchBarWhenScrolling = false
        navigationItem.largeTitleDisplayMode = .never
    }

    open override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if abs(view.bounds.width - lastWidth) > 0.5 {
            lastWidth = view.bounds.width
            needsChipRelayout = true
        }
        resizeStrip()
        updateStickyDate()
    }

    // MARK: - State chrome
    //
    // Four one-line overrides, because Swift cannot `override` from an extension unless the base
    // member is `@objc dynamic`. The bodies are in `+States`.

    open override func showEmptyView() { renderEmptyChrome() }

    open override func showErrorView() { renderErrorChrome() }

    open override func showLoadingView() { renderLoadingChrome() }

    open override func hideStateViews() {
        super.hideStateViews()
        tearDownStateChrome()
    }

    /// v5's name for taking the shimmer down — an `open` hook a v5 subclass may already override.
    @objc open func removeLoadingView() {
        defaultShimmerView.stopShimmer()
        hideStateViews()
    }

    /// **Not used, and saying so is cheaper than discovering it.** v5's Search never sets a
    /// title, so the navigation bar shows whatever the host set; overriding this to do nothing is
    /// the honest implementation.
    open override func updateNavigationBarTitleWithCount(_ count: Int) {}

    // MARK: - Setup

    open override func defaultSetup() {
        super.defaultSetup()
        // `.plain`, so a section's header stays pinned under the rail while its rows scroll, as
        // the SwiftUI toolkit's `pinnedViews: .sectionHeaders` does.
        setupTableView(style: .plain)
        tableView.separatorStyle = .none
        // Or the first header floats 22 pt down.
        tableView.sectionHeaderTopPadding = 0
        tableView.dataSource = self
        tableView.delegate = self

        // The field under the back button's row, full width, as the SwiftUI toolkit draws it
        // (Ashfaq, 2026-10-21: "make it exactly like the SwiftUI component").
        //
        // Not obscuring, and **the bar stays while the field is active** (no close button, the
        // back button never hidden): `CometChatListBase.searchController` sets all three for
        // every list. Hiding the bar during presentation is what opened a chat pushed from a
        // result under a second back button with its header pushed down (ENG-40705), and the
        // same on Users and Groups.
        searchController.searchResultsUpdater = self
        applySearchBarPlacement()
        // The flag may have been set before the view loaded, and `defaultSetup` runs first.
        navigationItem.searchController = hideSearchBarValue ? nil : searchController
        definesPresentationContext = true
    }

    /// Stacked, pushed or at a root — the SwiftUI toolkit's `.searchable` field sits under the
    /// back button's row on iOS 26, and a field beside the back button left the two toolkits
    /// drawing different bars. Active, the stacked field takes the row with the system's close
    /// button beside it, which is what SwiftUI shows.
    private func applySearchBarPlacement() {
        if #available(iOS 16.0, *) {
            navigationItem.preferredSearchBarPlacement = .stacked
        }
    }

    private func registerCells() {
        guard isViewLoaded else { return }
        tableView.register(listItemCellClass as! AnyClass,
                           forCellReuseIdentifier: CometChatSearchListItem.reuseID)
        tableView.register(SearchFooterCell.self, forCellReuseIdentifier: SearchFooterCell.reuseID)
    }

    // MARK: - The strip

    private func installStrip() {
        let layout = SearchChipFlowLayout()
        layout.minimumInteritemSpacing = SearchUIKitMetrics.chipGap
        layout.minimumLineSpacing = SearchUIKitMetrics.chipGap
        layout.sectionInset = UIEdgeInsets(top: 0, left: SearchUIKitMetrics.railHorizontalInset,
                                           bottom: 0,
                                           right: SearchUIKitMetrics.railHorizontalInset)
        collection = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collection.translatesAutoresizingMaskIntoConstraints = false
        collection.backgroundColor = .clear
        // v5 disables scrolling and lets the strip grow — which is what makes the rail's height
        // change at runtime, and what `search/spike-chiprail` existed to prove survivable.
        collection.isScrollEnabled = false
        collection.allowsMultipleSelection = true
        collection.dataSource = self
        collection.delegate = self
        collection.register(SearchChipCell.self, forCellWithReuseIdentifier: SearchChipCell.reuseID)

        strip.translatesAutoresizingMaskIntoConstraints = false
        glassHost.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(strip)
        strip.addSubview(glassHost)
        chipContainer.translatesAutoresizingMaskIntoConstraints = false
        strip.addSubview(chipContainer)
        chipContainer.contentView.addSubview(collection)
        stripHeight = strip.heightAnchor.constraint(equalToConstant: SearchUIKitMetrics.railPad)
        // Pinned to the SYSTEM safe area — the bar's bottom — by constant, not to the layout
        // guide: the strip's own height is added to this controller's safe area below, and a
        // guide-pinned strip would chase its own inset downwards.
        stripTop = strip.topAnchor.constraint(equalTo: view.topAnchor, constant: view.safeAreaInsets.top)
        NSLayoutConstraint.activate([
            stripTop,
            strip.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            strip.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stripHeight,
            glassHost.topAnchor.constraint(equalTo: strip.topAnchor),
            glassHost.leadingAnchor.constraint(equalTo: strip.leadingAnchor),
            glassHost.trailingAnchor.constraint(equalTo: strip.trailingAnchor),
            // D18's 27 pt sits INSIDE the material, which is what the spike's sheet settled.
            glassHost.bottomAnchor.constraint(equalTo: strip.bottomAnchor),
            chipContainer.topAnchor.constraint(equalTo: strip.topAnchor),
            chipContainer.leadingAnchor.constraint(equalTo: strip.leadingAnchor),
            chipContainer.trailingAnchor.constraint(equalTo: strip.trailingAnchor),
            chipContainer.heightAnchor.constraint(equalTo: strip.heightAnchor,
                                                  constant: -SearchUIKitMetrics.railPad),
            collection.topAnchor.constraint(equalTo: chipContainer.contentView.topAnchor),
            collection.leadingAnchor.constraint(equalTo: chipContainer.contentView.leadingAnchor),
            collection.trailingAnchor.constraint(equalTo: chipContainer.contentView.trailingAnchor),
            collection.bottomAnchor.constraint(equalTo: chipContainer.contentView.bottomAnchor),
        ])
        installChrome()
    }

    /// v5's mechanism, to the line: the strip is as tall as the collection's content plus 27, and
    /// the table takes that as **content inset** so the results travel beneath the glass.
    private func resizeStrip() {
        guard collection != nil else { return }
        strip.isHidden = hideFilterChipsValue || store.chips.visible.isEmpty
        if needsChipRelayout {
            needsChipRelayout = false
            collection.collectionViewLayout.invalidateLayout()
        }
        collection.layoutIfNeeded()
        let content = strip.isHidden
            ? 0
            : collection.collectionViewLayout.collectionViewContentSize.height
                + SearchUIKitMetrics.railPad
        if abs(stripHeight.constant - content) > 0.5 { stripHeight.constant = content }
        if abs(additionalSafeAreaInsetsForList - content) > 0.5 {
            setListInset(content)
        }
        stripTop.constant = view.safeAreaInsets.top - additionalSafeAreaInsets.top
    }

    private var additionalSafeAreaInsetsForList: CGFloat {
        additionalSafeAreaInsets.top
    }

    /// The rail's height as content inset, never a layout gap — or there is nothing behind the
    /// material to refract (glass.md §2).
    ///
    /// **And the starting offset goes with it.** Assigning `contentInset.top` does not shift
    /// `contentOffset`: UIKit does that only for its own automatic adjustment, once. So the first
    /// results page rendered at offset 0 beneath a 142 pt inset and its first row sat *behind*
    /// the chip strip until the user scrolled — an inset that was right and a row that was still
    /// underneath it, which is the failure a customer actually sees.
    /// `SearchUIKitUnderlapTests` is what caught it.
    ///
    /// **Exactly once**, when the inset is first established — and that limit is load-bearing.
    /// This runs inside `viewDidLayoutSubviews`, and writing `contentOffset` there invalidates
    /// layout, so a write on every inset change is a layout feedback loop: UIKit reports
    /// "Observation tracking feedback loop detected" on the window and the test run hangs rather
    /// than failing. Later changes — a collapse, a rotation, a text-size change — leave the
    /// offset where it is, which is both what UIKit does for an inset change and what a reader
    /// who has scrolled wants.
    private func setListInset(_ top: CGFloat) {
        // The strip's height goes into this controller's SAFE AREA, not into `contentInset`
        // (glass.md §2 names `additionalSafeAreaInsets` for UIKit, and the first version did
        // not do what it said). The table underlaps the whole safe area and takes it as
        // content inset by itself — and the system's top scroll edge effect covers the whole
        // safe area, bar and strip together, which is the continuous surface the SwiftUI
        // toolkit's `safeAreaBar` gives. A `UIScrollEdgeElementContainerInteraction` on the
        // strip, tried first, extended nothing: rows scrolled under the chips on raw content.
        additionalSafeAreaInsets.top = top
        guard !hasSeededContentOffset, top > 0 else { return }
        hasSeededContentOffset = true
        view.layoutIfNeeded()
        tableView.contentOffset.y = -tableView.adjustedContentInset.top
    }

    /// The strip's surface.
    ///
    /// **On the glass path the strip draws nothing of its own.** It is chrome (glass.md SG2), and
    /// on iOS 26 chrome at the top of a list is the system's *scroll edge effect* — the material
    /// the navigation bar and its stacked search bar already wear. The interaction below extends
    /// that effect down over the strip, so the bar and the strip read as one continuous surface
    /// with the results travelling beneath both — which is also what the SwiftUI toolkit's
    /// `safeAreaBar` does, so the two cannot drift. The first version gave the strip a
    /// `UIGlassEffect` of its own, stacking a second material under the bar's: two islands with
    /// a hard edge between them, the "two separate containers" Ashfaq reported (2026-10-08).
    private func installChrome() {
        let material = GlassRendering.isMaterial(
            renderPath: theme.renderPath,
            reduceTransparency: UIAccessibility.isReduceTransparencyEnabled)
        stripRidesEdgeEffect = material
        if material, #available(iOS 26.0, *) {
            // Nothing of its own: the strip is inside the table's safe area (`setListInset`), so
            // the system's top scroll edge effect is its material, continuous with the bar's.
            glassHost.backgroundColor = .clear
            // SOFT, as the SwiftUI toolkit's `safeAreaBar` gets by default. Under a navigation
            // bar with a stacked field UIKit picks the hard style, which drew a grey band behind
            // the chips with a hard bottom edge where SwiftUI fades out.
            tableView.topEdgeEffect.style = .soft
            let container = UIGlassContainerEffect()
            container.spacing = SearchUIKitMetrics.chipGap
            chipContainer.effect = container
        } else {
            glassHost.backgroundColor = style.filterChipRailBackgroundColor
                ?? style.backgroundColor ?? theme.background1
            chipContainer.effect = nil
        }
    }

    private func installStickyDate() {
        stickyDate.translatesAutoresizingMaskIntoConstraints = false
        stickyDate.isUserInteractionEnabled = false
        stickyDate.isHidden = true
        stickyDate.accessibilityIdentifier = "cometchat.search.stickyDate"
        view.insertSubview(stickyDate, belowSubview: strip)
        NSLayoutConstraint.activate([
            // The rail's bottom: the safe area carries the bar and the strip both.
            stickyDate.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            stickyDate.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stickyDate.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
    }

    /// The day of the lowest message row whose top has reached the rail — the SwiftUI
    /// toolkit's `SearchStickyDateModel` rule. Nothing floats over the Chats section, since the
    /// day belongs to the messages.
    func updateStickyDate() {
        guard isViewLoaded, let section = table.sections.firstIndex(of: .messages) else {
            stickyDate.isHidden = true
            return
        }
        let chromeLine = view.safeAreaInsets.top
        var top: (y: CGFloat, row: Int)?
        for indexPath in tableView.indexPathsForVisibleRows ?? []
        where indexPath.section == section && indexPath.row < table.results.messages.count {
            let y = tableView.convert(tableView.rectForRow(at: indexPath), to: view).minY
            guard y <= chromeLine + 0.5, y > (top?.y ?? -.infinity) else { continue }
            top = (y, indexPath.row)
        }
        guard let top else {
            stickyDate.isHidden = true
            return
        }
        let day = Calendar.current.startOfDay(for: table.results.messages[top.row].message.sentAt)
        stickyDate.configure(RelativeDateFormatter.string(for: day),
                             style: CometChatDateSeparatorStyle(), theme: theme)
        stickyDate.isHidden = false
    }

    /// Whether the strip is Liquid Glass right now — that is, whether it rides the system's
    /// scroll edge effect rather than drawing v5's opaque fill. For tests.
    var stripIsMaterial: Bool { stripRidesEdgeEffect }

    /// `traitCollectionDidChange(_:)` is deprecated from iOS 17; the registration API is what the
    /// newer half of this toolkit already uses.
    private func registerForTraits() {
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) {
            (self: Self, _: UITraitCollection) in
            self.needsChipRelayout = true
            self.collection.reloadData()
            self.view.setNeedsLayout()
        }
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) {
            (self: Self, _: UITraitCollection) in
            self.installChrome()
            self.reloadData()
        }
    }

    // MARK: - Rendering

    /// The one place `SearchState` becomes UI.
    ///
    /// It must survive the two states that look like one: `.content` with a page in flight
    /// renders the same rows, and a **one-half failure** is still `.content` with the failed
    /// section simply absent. `.error` means both halves failed.
    open override func renderCurrentState() {
        // `backgroundColor` is the screen's — the base paints `theme.background1` once in
        // `viewDidLoad` and never reads the style, so the property was carried and inert until the
        // style matrix painted it green and found nothing green on screen.
        view.backgroundColor = style.backgroundColor ?? theme.background1
        tableView.backgroundColor = .clear
        // The visible sections are DERIVED from the snapshot (`table.sections`), never kept as a
        // second copy of their own. The snapshot itself is what the table last loaded: taken
        // below, in the same step as `reloadData()`, so the data source can never describe rows
        // the table does not have (ENG-41370).
        switch store.state {
        case .initial, .empty:
            hideStateViews()
            showEmptyView()
        case .loading:
            hideStateViews()
            showLoadingView()
        case .content:
            hideStateViews()
        case .error:
            hideStateViews()
            showErrorView()
        }
        // The snapshot and the reload are one step. Everything the table asks before the next
        // one — a layout pass, a tap — is answered from this, whatever the store does meanwhile.
        table = SearchTableSnapshot(results: store.results, isPaginating: store.isPaginating,
                                    isFiltered: store.chips.isFiltered)
        tableView.reloadData()
        collection.reloadData()
        syncChipSelection()
        updateStickyDate()
        view.setNeedsLayout()
    }

    /// Re-render after a style or slot change. Every `set(…)` writes its field then calls this —
    /// **never the reverse**: a property setter that touches `self.view` forces `viewDidLoad`,
    /// and in another component that rendered state before a custom view was registered, leaving
    /// it hidden forever.
    @objc open func reloadData() {
        guard isViewLoaded else { return }
        renderCurrentState()
    }

    private func syncChipSelection() {
        for (index, chip) in store.chips.visible.enumerated()
        where store.chips.selected.contains(chip) {
            collection.selectItem(at: IndexPath(item: index, section: 0), animated: false,
                                  scrollPosition: [])
        }
    }
}

/// The delegate, v5's names. Errors are `NSError`, never a Swift error — this toolkit's half of
/// the naming rule.
@objc(CometChatSearchDelegate)
@MainActor
public protocol CometChatSearchDelegate: AnyObject {
    @objc optional func onConversationClick(conversation: CometChatSDK.Conversation,
                                            indexPath: IndexPath)
    @objc optional func onMessageClick(message: BaseMessage)
    @objc optional func onBackPress()
    @objc optional func onError(error: NSError)
    @objc optional func onLoadConversations(conversations: [CometChatSDK.Conversation])
    @objc optional func onLoadMessages(messages: [BaseMessage])
    @objc optional func onEmpty()
}
