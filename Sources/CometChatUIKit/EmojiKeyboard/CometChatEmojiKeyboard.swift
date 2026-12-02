import UIKit
import CometChatSDK
import CometChatCore

/// **The emoji keyboard, natively in UIKit.**
///
/// A categorised emoji picker: a strip of eight category icons at the top whose selection
/// follows the scroll, over one vertical grid of sections. Tapping an emoji reports it; the
/// host adds the reaction and dismisses the keyboard.
///
/// Behaviour is the Android View toolkit's `EmojiKeyBoardView`
/// (`chatuikit-kotlin/…/emojikeyboard/ui/EmojiKeyBoardView.kt`) over the shared
/// ``CometChatEmojiKeyboardStore``; the look, the type (a `UIViewController`) and the names are
/// v5's (`Shared/Views/Emoji Keyboard/`):
///
/// ```swift
/// let keyboard = CometChatEmojiKeyboard()
///     .setOnClick { emoji in react(with: emoji.emoji) }
/// keyboard.modalPresentationStyle = .pageSheet
/// keyboard.sheetPresentationController?.detents = [.custom { _ in 400 }]
/// present(keyboard, animated: true)
/// ```
///
/// ## Lifecycle
///
/// `viewDidLoad` builds the views (``setupUI()``), wires the collection views
/// (``setupCollectionView()``), applies the style (``setupStyle()``), then creates the store and
/// starts it — v5's order. A keyboard that is configured and never shown parses nothing.
///
/// ## Android's behaviour, copied
///
/// - Scrolling selects the tab of the **last** visible category (android-bugs.md EK13).
/// - A tab tap while the grid is dragging or decelerating only recolours the tab (EK14).
/// - A failed parse leaves the keyboard blank (EK16).
///
/// ## Not carried from v5
///
/// `set(onCancel:)` and `hide(headerView:)` — the title / Cancel header they belonged to never
/// laid out in v5 (EK-V2); `PanModalPresentable` — present it with `UISheetPresentationController`.
@objc(CometChatEmojiKeyboard)
@MainActor
open class CometChatEmojiKeyboard: UIViewController {

    // MARK: - Style (v5: V5K:27-28)

    /// The default style for every keyboard created afterwards — v5's static.
    @objc public static var style = EmojiKeyboardStyle()

    /// This keyboard's style. Re-applied on assignment once the view is loaded, as the View
    /// toolkit's `setStyle` (KV:313-321).
    @objc public var style: EmojiKeyboardStyle = CometChatEmojiKeyboard.style.copyStyle() {
        didSet { if isViewLoaded { setupStyle() } }
    }

    // MARK: - Views (v5's names)

    /// The grid — one section per category (V5K:22).
    public let emojiCollectionView: UICollectionView
    /// The category strip at the top (V5K:23).
    public let emojiSetCollectionView: UICollectionView

    // MARK: - State

    /// The categories, in order — the View toolkit's `getEmojiCategories()` (KV:409).
    public private(set) var emojiCategories: [CometChatEmojiCategory] = []
    /// The selected tab — v5's name.
    @objc public private(set) var selectedEmojiSetCategoryIndex: Int = 0

    /// The pick — v5's `onClick`. Read at tap time.
    public private(set) var onClick: ((CometChatEmoji) -> Void)?
    /// The long press — Kotlin's `OnClick.onLongClick` (EK-D6).
    public private(set) var onLongClick: ((CometChatEmoji) -> Void)?

    // MARK: - Store

    /// Builds the store in `viewDidLoad`. Tests swap it.
    var makeStore: () -> CometChatEmojiKeyboardStore = { CometChatEmojiKeyboardStore() }
    /// `nil` until the view has loaded.
    private(set) var store: CometChatEmojiKeyboardStore?

    /// The Core values the collection views draw.
    private(set) var categories: [ChatEmojiCategory] = []
    private var renderedState: EmojiKeyboardUIState?
    private var renderedCategories: [ChatEmojiCategory]?
    private var renderedIndex: Int?
    /// Whether the strip slides to the selected tab. Tests turn it off.
    var animatesStrip = true

    private var theme: CometChatUIKitTheme { .shared }

    // MARK: - Init

    /// A keyboard over the bundled emoji set. Nothing is built or parsed until its view loads.
    @objc public init() {
        let gridLayout = UICollectionViewFlowLayout()
        gridLayout.scrollDirection = .vertical
        gridLayout.minimumLineSpacing = EmojiKeyboardLayout.cellSpacing
        gridLayout.minimumInteritemSpacing = EmojiKeyboardLayout.cellSpacing
        emojiCollectionView = UICollectionView(frame: .zero, collectionViewLayout: gridLayout)

        let stripLayout = UICollectionViewFlowLayout()
        stripLayout.scrollDirection = .horizontal
        stripLayout.minimumLineSpacing = EmojiKeyboardLayout.cellSpacing
        stripLayout.minimumInteritemSpacing = EmojiKeyboardLayout.cellSpacing
        emojiSetCollectionView = UICollectionView(frame: .zero, collectionViewLayout: stripLayout)

        super.init(nibName: nil, bundle: nil)
    }

    /// Not supported: the keyboard is built in code. Traps.
    public required init?(coder: NSCoder) {
        fatalError("CometChatEmojiKeyboard is built in code; init(coder:) is not supported")
    }

    // MARK: - Lifecycle (v5: V5K:39-44)

    /// Builds the views, wires them, applies the style, then creates and starts the store.
    open override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupCollectionView()
        setupStyle()
        initializeStore()
    }

    // MARK: - Override points

    /// **Override point.** Builds the strip and the grid and their constraints — v5's
    /// `setupUI` (V5K:46-104) less the header that never laid out: the strip 50 pt at the top,
    /// the grid from its bottom to the bottom safe area. Call `super`.
    @objc open func setupUI() {
        for collection in [emojiSetCollectionView, emojiCollectionView] {
            collection.translatesAutoresizingMaskIntoConstraints = false
            collection.contentInsetAdjustmentBehavior = .never
            view.addSubview(collection)
        }
        emojiSetCollectionView.showsHorizontalScrollIndicator = false
        emojiSetCollectionView.showsVerticalScrollIndicator = false
        NSLayoutConstraint.activate([
            emojiSetCollectionView.topAnchor.constraint(equalTo: view.topAnchor),
            emojiSetCollectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            emojiSetCollectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            emojiSetCollectionView.heightAnchor.constraint(equalToConstant: EmojiKeyboardLayout.stripHeight),

            emojiCollectionView.topAnchor.constraint(equalTo: emojiSetCollectionView.bottomAnchor),
            emojiCollectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            emojiCollectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            emojiCollectionView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
        ])
    }

    /// **Override point.** Registers the cells and the header and assigns the data source and
    /// delegate — v5's `setupCollectionView` (V5K:106-119). Call `super`, then register any
    /// replacement under the same reuse identifier.
    @objc open func setupCollectionView() {
        emojiCollectionView.register(EmojiKeyboardItemCell.self,
                                     forCellWithReuseIdentifier: EmojiKeyboardItemCell.reuseIdentifier)
        emojiCollectionView.register(EmojiKeyboardHeaderView.self,
                                     forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader,
                                     withReuseIdentifier: EmojiKeyboardHeaderView.reuseIdentifier)
        emojiSetCollectionView.register(EmojiCategoryTabCell.self,
                                        forCellWithReuseIdentifier: EmojiCategoryTabCell.reuseIdentifier)
        for collection in [emojiCollectionView, emojiSetCollectionView] {
            collection.dataSource = self
            collection.delegate = self
        }
    }

    /// **Override point.** Applies ``style`` over the theme: the background on the view and
    /// both collection views (v5 set all of them), the corner and border on the view's layer,
    /// and the header and tab colours on the next reload. Call `super`.
    @objc open func setupStyle() {
        let s = style
        let background = s.background ?? theme.background1
        view.backgroundColor = background
        emojiCollectionView.backgroundColor = background
        emojiSetCollectionView.backgroundColor = background
        view.layer.cornerRadius = s.cornerRadius
        view.layer.masksToBounds = s.cornerRadius > 0
        view.layer.borderWidth = s.borderWidth
        view.layer.borderColor = (s.borderColor ?? theme.strokeLight).resolvedColor(with: traitCollection).cgColor
        emojiCollectionView.reloadData()
        emojiSetCollectionView.reloadData()
    }

    // MARK: - Store

    private func initializeStore() {
        guard store == nil else { return }
        let store = makeStore()
        self.store = store
        observeStore()
        store.start()
    }

    /// Bridges `@Observable` into UIKit, re-armed after every change.
    private func observeStore() {
        guard let store else { return }
        render()
        withObservationTracking {
            _ = store.uiState
            _ = store.categories
            _ = store.selectedCategoryIndex
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeStore() }
        }
    }

    /// Handles each of the three values once per change.
    private func render() {
        guard let store else { return }
        renderedState = store.uiState
        if renderedCategories != store.categories {
            renderedCategories = store.categories
            categories = store.categories
            emojiCategories = categories.map(CometChatEmojiCategory.init)
            emojiCollectionView.reloadData()
            emojiSetCollectionView.reloadData()
        }
        if renderedIndex != store.selectedCategoryIndex {
            let isFirst = renderedIndex == nil
            renderedIndex = store.selectedCategoryIndex
            selectedEmojiSetCategoryIndex = store.selectedCategoryIndex
            refreshTabs()
            // The strip brings the selected tab into view — the effect of v5's
            // `didEndDisplaying` (V5K:240-244), once per change rather than per scroll tick.
            if categories.indices.contains(selectedEmojiSetCategoryIndex) {
                emojiSetCollectionView.layoutIfNeeded()
                emojiSetCollectionView.scrollToItem(at: IndexPath(item: selectedEmojiSetCategoryIndex, section: 0),
                                                    at: .centeredHorizontally,
                                                    animated: animatesStrip && !isFirst)
            }
        }
    }

    /// Re-tints the visible tabs; the rest tint on dequeue.
    private func refreshTabs() {
        for case let cell as EmojiCategoryTabCell in emojiSetCollectionView.visibleCells {
            guard let path = emojiSetCollectionView.indexPath(for: cell),
                  categories.indices.contains(path.item) else { continue }
            configure(cell, at: path.item)
        }
    }

    private func configure(_ cell: EmojiCategoryTabCell, at index: Int) {
        cell.configure(with: categories[index], isSelected: index == selectedEmojiSetCategoryIndex,
                       tint: style.categoryIconTint ?? theme.iconTintSecondary,
                       selectedTint: style.selectedCategoryIconTint ?? theme.iconTintHighlight)
    }

    // MARK: - Actions

    /// A tapped emoji: the listener, then the store — the sticker keyboard's order.
    func emojiTapped(_ emoji: ChatEmoji) {
        onClick?(CometChatEmoji(emoji))
        store?.onEmojiClicked(emoji)
    }

    /// A long-pressed emoji (EK-D6).
    func emojiLongPressed(_ emoji: ChatEmoji) {
        onLongClick?(CometChatEmoji(emoji))
        store?.onEmojiLongClicked(emoji)
    }

    /// A tapped tab — Kotlin's `onTabSelected` (KV:121-124): selects it and, unless the grid is
    /// dragging or decelerating (EK14) or the tab is already selected, scrolls the category's
    /// header to the top.
    func tabTapped(_ index: Int) {
        guard categories.indices.contains(index) else { return }
        let scrolls = !isGridScrolling && index != selectedEmojiSetCategoryIndex
        store?.selectCategory(index)
        if scrolls { scrollGrid(toSection: index) }
    }

    /// Whether the grid is moving — Kotlin's `isScrolling`. Tests pin it: a unit test has no touches.
    var isGridScrolling: Bool {
        gridScrollingOverride ?? (emojiCollectionView.isDragging || emojiCollectionView.isDecelerating)
    }
    var gridScrollingOverride: Bool?

    /// Puts section `section`'s header at the top of the grid, as far as the content allows —
    /// Kotlin's `scrollToPosition`, a jump.
    func scrollGrid(toSection section: Int) {
        let grid = emojiCollectionView
        grid.layoutIfNeeded()
        guard let header = grid.collectionViewLayout.layoutAttributesForSupplementaryView(
            ofKind: UICollectionView.elementKindSectionHeader, at: IndexPath(item: 0, section: section))
        else { return }
        let maxY = max(0, grid.contentSize.height + grid.adjustedContentInset.bottom - grid.bounds.height)
        grid.setContentOffset(CGPoint(x: 0, y: min(header.frame.minY, maxY)), animated: false)
    }

    /// The last category with any part on screen — Kotlin's `findLastVisibleItemPosition`. Read
    /// from the layout, not the visible cells, which lag a programmatic scroll by one pass.
    var lastVisibleSection: Int? {
        let grid = emojiCollectionView
        let visible = CGRect(origin: grid.contentOffset, size: grid.bounds.size)
        guard visible.height > 0, !categories.isEmpty else { return nil }
        let attributes = grid.collectionViewLayout.layoutAttributesForElements(in: visible) ?? []
        return attributes.filter { $0.frame.intersects(visible) && $0.frame.height > 0 }.map(\.indexPath.section).max()
    }

    // MARK: - UICollectionViewDataSource (v5's public conformance, V5K:156-244)

    /// One grid section per category; the strip is one flat section.
    open func numberOfSections(in collectionView: UICollectionView) -> Int {
        collectionView === emojiCollectionView ? categories.count : 1
    }

    /// A category's emojis in the grid; one tab per category in the strip.
    open func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        collectionView === emojiCollectionView ? categories[section].emojis.count : categories.count
    }

    /// An emoji cell, or a category tab.
    open func collectionView(_ collectionView: UICollectionView,
                             cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        if collectionView === emojiCollectionView {
            let cell = collectionView.dequeueReusableCell(withReuseIdentifier: EmojiKeyboardItemCell.reuseIdentifier,
                                                          for: indexPath)
            let emoji = categories[indexPath.section].emojis[indexPath.item]
            (cell as? EmojiKeyboardItemCell)?.configure(with: emoji) { [weak self] in
                self?.emojiLongPressed(emoji)
            }
            return cell
        }
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: EmojiCategoryTabCell.reuseIdentifier,
                                                      for: indexPath)
        if let tab = cell as? EmojiCategoryTabCell { configure(tab, at: indexPath.item) }
        return cell
    }

    /// A category's header.
    open func collectionView(_ collectionView: UICollectionView, viewForSupplementaryElementOfKind kind: String,
                             at indexPath: IndexPath) -> UICollectionReusableView {
        let view = collectionView.dequeueReusableSupplementaryView(
            ofKind: kind, withReuseIdentifier: EmojiKeyboardHeaderView.reuseIdentifier, for: indexPath)
        (view as? EmojiKeyboardHeaderView)?.configure(
            with: categories[indexPath.section],
            font: style.sectionHeaderFont ?? theme.bodyRegular,
            color: style.sectionHeaderColor ?? theme.textSecondary)
        return view
    }

    // MARK: - UICollectionViewDelegateFlowLayout

    /// An emoji tap reports it; a tab tap selects its category.
    open func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        if collectionView === emojiCollectionView {
            emojiTapped(categories[indexPath.section].emojis[indexPath.item])
        } else {
            tabTapped(indexPath.item)
        }
    }

    /// v5's sizes: an emoji 30 × 30; a tab `screen / 8 × 0.75` × 24 (V5K:203-208).
    open func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
                             sizeForItemAt indexPath: IndexPath) -> CGSize {
        if collectionView === emojiCollectionView {
            return CGSize(width: EmojiKeyboardLayout.cellSize, height: EmojiKeyboardLayout.cellSize)
        }
        let screen = view.window?.windowScene?.screen.bounds.width ?? view.bounds.width
        return CGSize(width: EmojiKeyboardLayout.tabWidth(screenWidth: screen), height: EmojiKeyboardLayout.tabHeight)
    }

    /// v5's insets: (5, 15, 5, 15) around a section; (0, 15, 0, 15) around the strip (V5K:210-215).
    open func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
                             insetForSectionAt section: Int) -> UIEdgeInsets {
        collectionView === emojiCollectionView ? EmojiKeyboardLayout.gridInsets : EmojiKeyboardLayout.stripInsets
    }

    /// A 30 pt header across the grid; none in the strip (V5K:233-238).
    open func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
                             referenceSizeForHeaderInSection section: Int) -> CGSize {
        collectionView === emojiCollectionView
            ? CGSize(width: collectionView.bounds.width, height: EmojiKeyboardLayout.headerHeight) : .zero
    }

    /// v5's hook; the strip is brought into view on selection instead (``render()``).
    open func collectionView(_ collectionView: UICollectionView, didEndDisplaying cell: UICollectionViewCell,
                             forItemAt indexPath: IndexPath) {}

    // MARK: - UIScrollViewDelegate

    /// Scroll → tab (KV:112-117; EK13): the last visible category's tab is selected.
    open func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard scrollView === emojiCollectionView, let section = lastVisibleSection else { return }
        store?.categoryScrolledIntoView(lastVisible: section)
    }

    /// v5's hook, kept public. The fling state is read from `isDragging` / `isDecelerating`.
    open func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {}

    /// v5's hook, kept public.
    open func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {}
}

// MARK: - Conformances

extension CometChatEmojiKeyboard: UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {}

// MARK: - Fluent configuration (v5's shape)

extension CometChatEmojiKeyboard {

    /// The pick — v5's `setOnClick(onClick:)` (V5K:143-147), the View toolkit's
    /// `OnClick.onClick`. The keyboard neither closes nor reacts; the host does.
    @discardableResult
    public func setOnClick(onClick: @escaping (CometChatEmoji) -> Void) -> Self {
        self.onClick = onClick
        return self
    }

    /// The long press — Kotlin's `OnClick.onLongClick` (KV:46) in v5's fluent spelling
    /// (EK-D6). The message list passes none (EK12).
    @discardableResult
    public func set(onLongClick: ((CometChatEmoji) -> Void)?) -> Self {
        self.onLongClick = onLongClick
        return self
    }
}
