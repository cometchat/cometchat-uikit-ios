import UIKit
import CometChatSDK
import CometChatCore

/// **The sticker keyboard, natively in UIKit.**
///
/// A panel of sticker sets: a pager with one 4-column grid per set, over a 1 pt
/// separator and a tab bar of set icons. Tapping a sticker reports it; the host
/// sends it. It fetches its own sets.
///
/// Behaviour is the Android View toolkit's `CometChatStickerKeyboard`
/// (`chatuikit-kotlin/…/stickerkeyboard/ui/CometChatStickerKeyboard.kt`, `SKK`)
/// over the shared ``CometChatStickerKeyboardStore``; the look, the type (a
/// `UIView`) and the names are v5's (`Components/Extensions/Sticker/`):
///
/// ```swift
/// let keyboard = CometChatStickerKeyboard()
///     .setOnStickerTap { sticker in send(sticker) }
///     .set(onError: { error in log(error) })
/// ```
///
/// ## Lifecycle
///
/// The keyboard creates its store the first time it moves to a window, and the
/// store fetches then (SKK:155-184) — never in `init`. Moving it to another
/// window keeps the store.
///
/// ## Not carried from v5
///
/// `disableLoadingState`, `setOnStickerSetSelected` and `fetchStickers()` —
/// the View toolkit has none of them; fetching is the store's
/// (stickerkeyboard.md §4.1).
@objc(CometChatStickerKeyboard)
@MainActor
open class CometChatStickerKeyboard: UIView {

    // MARK: - Style (v5: V5K:164-167)

    /// The default style for every keyboard created afterwards — v5's static.
    @objc public static var style = StickerKeyboardStyle()

    /// This keyboard's style. Applied on assignment, as the View toolkit's
    /// `setStyle` (SKK:422-424).
    @objc public var style: StickerKeyboardStyle = CometChatStickerKeyboard.style.copyStyle() {
        didSet { setupStyle() }
    }

    // MARK: - Views (v5's names)

    /// The tab bar — one icon per set (V5K:22-37).
    public let stickerSetCollectionView: UICollectionView
    /// The pager — one grid per set.
    public let stickersCollectionView: UICollectionView
    /// The 1 pt line above the tab bar (V5K:54-57).
    public let separatorLineView = UIView()
    /// Pager, separator and tab bar: shown only with content (`stickers_view`).
    public let contentView = UIView()

    /// The empty state: ``emptyStackView`` centred inside it.
    public let emptyView = UIView()
    /// The empty state's column: icon, title, subtitle.
    public let emptyStackView = UIStackView()
    /// The empty state's icon — v5's `sticker-image-filled`, 60 pt, tinted
    /// `iconTintTertiary` (V5K:88-94; spec 18.8).
    public let emptyImageView = UIImageView()
    /// The empty state's title — `cometchat_no_stickers_available` unless replaced.
    public let emptyTitleLabel = UILabel()
    /// The empty state's subtitle — `cometchat_you_don_t_have_any_stickers_yet`
    /// unless replaced.
    public let emptySubTitleLabel = UILabel()

    /// The error state: ``errorStackView`` centred inside it.
    public let errorView = UIView()
    /// The error state's column: ``errorLabel``, then ``errorRetryButton``.
    public let errorStackView = UIStackView()
    /// The error state's text —
    /// `cometchat_looks_like_something_went_wrong_n_please_try_again` unless replaced.
    public let errorLabel = UILabel()
    /// Android's labelled Retry button (`cometchat_sticker_keyboard.xml:64-74`).
    public let errorRetryButton = UIButton(type: .system)

    /// The built-in loading grid.
    public var loadingView: UIView { shimmerView }
    let shimmerView = StickerShimmerView()
    /// Holds a custom loading, empty or error view (`sticker_custom_layout`).
    let customContainerView = UIView()

    // MARK: - Configuration (the View toolkit's getters, SKK:543-558)

    /// Called with the tapped sticker — `setStickerClickListener` (SKK:341-352).
    public private(set) var onStickerTap: ((Sticker) -> Void)?
    /// Shown instead of the loading grid.
    @objc public private(set) var customLoadingView: UIView?
    /// Shown instead of the empty state.
    @objc public private(set) var customEmptyView: UIView?
    /// Shown instead of the error state. It is given no retry hook (SKK:262-265; android-bugs.md #55).
    @objc public private(set) var customErrorView: UIView?

    private var onErrorHandler: ((CometChatSDK.CometChatException) -> Void)?

    // MARK: - Store

    /// Builds the store when the keyboard first moves to a window. Tests swap it.
    var makeStore: () -> CometChatStickerKeyboardStore = { CometChatStickerKeyboardStore() }
    /// `nil` until the keyboard has been in a window.
    private(set) var store: CometChatStickerKeyboardStore?
    /// Whether the pager slides to a newly selected set — ViewPager2's smooth
    /// scroll (SKK:205). Tests turn it off: a window with no scene never animates.
    var animatesPaging = true
    /// Loads sticker and tab images. Tests swap it.
    var imageLoader: StickerImageLoad = { await StickerImageLoader.image(for: $0) }

    // The last values handled, so each is handled once per change — the View
    // toolkit's three `StateFlow` collectors (SKK:186-210), which see distinct values.
    private var renderedState: StickerKeyboardUIState?
    private var renderedSets: [StickerSet]?
    private var renderedIndex: Int?
    private var stickerSets: [StickerSet] = []
    private var selectedIndex = 0
    private var gridHeightConstraint: NSLayoutConstraint?

    private var theme: CometChatUIKitTheme { .shared }

    // MARK: - Init

    /// Builds the tab bar, the pager and the state views and applies the style.
    /// Nothing is fetched until the keyboard moves to a window.
    public override init(frame: CGRect) {
        let tabLayout = UICollectionViewFlowLayout()
        tabLayout.scrollDirection = .horizontal
        tabLayout.minimumLineSpacing = StickerKeyboardMetrics.tabSpacing
        tabLayout.minimumInteritemSpacing = StickerKeyboardMetrics.tabSpacing
        tabLayout.itemSize = CGSize(width: StickerKeyboardMetrics.tabIconSize,
                                    height: StickerKeyboardMetrics.tabBarHeight)
        stickerSetCollectionView = UICollectionView(frame: .zero, collectionViewLayout: tabLayout)

        let pagerLayout = UICollectionViewFlowLayout()
        pagerLayout.scrollDirection = .horizontal
        pagerLayout.minimumLineSpacing = 0
        pagerLayout.minimumInteritemSpacing = 0
        stickersCollectionView = UICollectionView(frame: .zero, collectionViewLayout: pagerLayout)

        super.init(frame: frame)
        buildUI()
        setupStyle()
    }

    /// Objective-C and the common Swift case.
    @objc public convenience init() {
        self.init(frame: .zero)
    }

    /// Not supported: the keyboard is built in code. Traps.
    public required init?(coder: NSCoder) {
        fatalError("CometChatStickerKeyboard is built in code; init(coder:) is not supported")
    }

    // MARK: - Override points (v5: V5K:194, 277)

    /// **Override point.** Builds the view hierarchy and its constraints —
    /// v5's layout (stickerkeyboard.md §5). Call `super`.
    @objc open func buildUI() {
        let m = StickerKeyboardMetrics.self

        // Tab bar
        let tabs = stickerSetCollectionView
        tabs.translatesAutoresizingMaskIntoConstraints = false
        tabs.backgroundColor = .clear
        tabs.showsHorizontalScrollIndicator = false
        tabs.showsVerticalScrollIndicator = false
        tabs.contentInset = UIEdgeInsets(top: 0, left: m.tabLeadingInset, bottom: 0, right: 0)
        tabs.register(StickerTabCell.self, forCellWithReuseIdentifier: StickerTabCell.reuseIdentifier)
        tabs.dataSource = self
        tabs.delegate = self

        // Pager
        let pager = stickersCollectionView
        pager.translatesAutoresizingMaskIntoConstraints = false
        pager.backgroundColor = .clear
        pager.isPagingEnabled = true
        pager.showsHorizontalScrollIndicator = false
        pager.showsVerticalScrollIndicator = false
        pager.contentInsetAdjustmentBehavior = .never
        pager.register(StickerPageCell.self, forCellWithReuseIdentifier: StickerPageCell.reuseIdentifier)
        pager.dataSource = self
        pager.delegate = self

        separatorLineView.translatesAutoresizingMaskIntoConstraints = false
        contentView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(pager)
        contentView.addSubview(separatorLineView)
        contentView.addSubview(tabs)

        // Empty: icon, title, subtitle (`cometchat_sticker_keyboard.xml:10-44`)
        emptyImageView.translatesAutoresizingMaskIntoConstraints = false
        emptyImageView.image = CometChatAsset.stickerFilled.uiImage
        emptyImageView.contentMode = .scaleAspectFit
        emptyImageView.isAccessibilityElement = false
        configureStack(emptyStackView, in: emptyView)
        emptyStackView.addArrangedSubview(emptyImageView)
        emptyStackView.addArrangedSubview(emptyTitleLabel)
        emptyStackView.addArrangedSubview(emptySubTitleLabel)

        // Error: text, then Retry (xml:47-76)
        configureStack(errorStackView, in: errorView)
        errorStackView.addArrangedSubview(errorLabel)
        errorStackView.addArrangedSubview(errorRetryButton)
        errorStackView.setCustomSpacing(20, after: errorLabel)
        errorRetryButton.translatesAutoresizingMaskIntoConstraints = false
        errorRetryButton.setTitle(CometChatStrings.retry, for: .normal)
        errorRetryButton.layer.cornerRadius = StickerKeyboardMetrics.cellCornerRadius
        errorRetryButton.clipsToBounds = true
        errorRetryButton.addTarget(self, action: #selector(retry), for: .touchUpInside)

        for label in [emptyTitleLabel, emptySubTitleLabel, errorLabel] {
            label.textAlignment = .center
            label.numberOfLines = 0
            label.adjustsFontForContentSizeCategory = true
        }
        emptyTitleLabel.text = CometChatStrings.noStickersAvailable
        emptySubTitleLabel.text = CometChatStrings.youDontHaveAnyStickersYet
        errorLabel.text = CometChatStrings.looksLikeSomethingWentWrongPleaseTryAgain

        shimmerView.translatesAutoresizingMaskIntoConstraints = false
        customContainerView.translatesAutoresizingMaskIntoConstraints = false

        for state in [shimmerView, customContainerView, emptyView, errorView, contentView] as [UIView] {
            addSubview(state)
            state.isHidden = true
        }

        let grid = pager.heightAnchor.constraint(equalToConstant: m.gridHeight(screenHeight: 844))
        // Below required, so a host that fixes the keyboard's height (the
        // composer's 296 pt, KT:6319) wins over v5's grid height.
        grid.priority = .defaultHigh
        gridHeightConstraint = grid

        NSLayoutConstraint.activate([
            contentView.topAnchor.constraint(equalTo: topAnchor),
            contentView.leadingAnchor.constraint(equalTo: leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: bottomAnchor),

            tabs.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            tabs.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            tabs.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            tabs.heightAnchor.constraint(equalToConstant: m.tabBarHeight),

            separatorLineView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            separatorLineView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            separatorLineView.heightAnchor.constraint(equalToConstant: m.separatorHeight),
            separatorLineView.bottomAnchor.constraint(equalTo: tabs.topAnchor, constant: -m.separatorGap),

            pager.topAnchor.constraint(equalTo: contentView.topAnchor),
            pager.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            pager.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            pager.bottomAnchor.constraint(equalTo: separatorLineView.topAnchor),
            grid,

            shimmerView.topAnchor.constraint(equalTo: topAnchor),
            shimmerView.leadingAnchor.constraint(equalTo: leadingAnchor),
            shimmerView.trailingAnchor.constraint(equalTo: trailingAnchor),
            shimmerView.bottomAnchor.constraint(equalTo: bottomAnchor),

            customContainerView.topAnchor.constraint(equalTo: topAnchor),
            customContainerView.leadingAnchor.constraint(equalTo: leadingAnchor),
            customContainerView.trailingAnchor.constraint(equalTo: trailingAnchor),
            customContainerView.bottomAnchor.constraint(equalTo: bottomAnchor),

            emptyImageView.widthAnchor.constraint(equalToConstant: m.emptyIconSize),
            emptyImageView.heightAnchor.constraint(equalToConstant: m.emptyIconSize),
            errorRetryButton.widthAnchor.constraint(equalToConstant: m.retryButtonWidth),
            errorRetryButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 40),
        ])
        pinStateView(emptyView)
        pinStateView(errorView)
    }

    /// **Override point.** Applies ``style`` over the theme — v5's `setupStyle`
    /// (V5K:277-298). Call `super`.
    @objc open func setupStyle() {
        let s = style, t = theme
        backgroundColor = s.backgroundColor ?? t.background1
        separatorLineView.backgroundColor = s.separatorColor ?? t.strokeDefault
        emptyImageView.tintColor = t.iconTintTertiary
        emptyTitleLabel.textColor = s.emptyStateTitleTextColor ?? t.textPrimary
        emptyTitleLabel.font = s.emptyStateTitleTextFont ?? t.heading4Medium
        emptySubTitleLabel.textColor = s.emptyStateSubtitleTextColor ?? t.textSecondary
        emptySubTitleLabel.font = s.emptyStateSubtitleTextFont ?? t.bodyRegular
        errorLabel.textColor = s.errorStateTextColor ?? t.textSecondary
        errorLabel.font = s.errorStateTextFont ?? t.bodyRegular
        errorRetryButton.backgroundColor = t.primary
        errorRetryButton.setTitleColor(t.primaryButtonText, for: .normal)
        errorRetryButton.titleLabel?.font = t.bodyRegular
        shimmerView.placeholderColor = t.background4
        shimmerView.highlightColor = t.background3
        // The View toolkit re-binds the tabs when the style changes (SKK:315).
        stickerSetCollectionView.reloadData()
    }

    // MARK: - Window

    /// Sizes the grid for the window's screen and, the first time, creates the
    /// store and starts its fetch.
    open override func didMoveToWindow() {
        super.didMoveToWindow()
        guard let window else { return }
        gridHeightConstraint?.constant = StickerKeyboardMetrics.gridHeight(
            screenHeight: window.windowScene?.screen.bounds.height ?? window.bounds.height)
        initializeStore()
    }

    /// SKK:161-184, less the lifecycle-owner lookup (stickerkeyboard.md §6).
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
            _ = store.stickerSets
            _ = store.selectedSetIndex
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeStore() }
        }
    }

    /// The three collectors of SKK:186-210, each acting only on a new value.
    /// A page to show once the pager is laid out.
    private var pendingPage: Int?

    /// Pages to `pendingPage` once the pager has a width.
    private func applyPendingPage() {
        guard let page = pendingPage, stickerSets.indices.contains(page) else { return }
        stickersCollectionView.layoutIfNeeded()
        let width = stickersCollectionView.bounds.width
        guard width > 0, stickersCollectionView.contentSize.width >= width * CGFloat(page + 1) else { return }
        pendingPage = nil
        stickersCollectionView.setContentOffset(CGPoint(x: width * CGFloat(page), y: 0), animated: false)
    }

    private func render() {
        guard let store else { return }
        if renderedState != store.uiState {
            renderedState = store.uiState
            handleUIState(store.uiState)
        }
        if renderedSets != store.stickerSets {
            renderedSets = store.stickerSets
            stickerSets = store.stickerSets
            stickersCollectionView.reloadData()
            stickerSetCollectionView.reloadData()
        }
        if renderedIndex != store.selectedSetIndex {
            // The first selection is where the keyboard opens, not a change: no paging animation
            // (the P3 render test found a keyboard opening on set 1 still showing set 0).
            let isFirst = renderedIndex == nil
            renderedIndex = store.selectedSetIndex
            let index = store.selectedSetIndex
            if currentPage != index, stickerSets.indices.contains(index) {
                stickersCollectionView.layoutIfNeeded()
                let width = stickersCollectionView.bounds.width
                if width > 0, stickersCollectionView.contentSize.width >= width * CGFloat(index + 1) {
                    stickersCollectionView.scrollToItem(at: IndexPath(item: index, section: 0),
                                                        at: .left, animated: animatesPaging && !isFirst)
                } else {
                    // Not laid out yet — a keyboard opening on a later set (S3): page there once
                    // the pager has its pages (found by the P3 render test, which showed set 0).
                    pendingPage = index
                    setNeedsLayout()
                }
            }
            // The tab bar re-draws the selection and does NOT scroll it into view.
            selectedIndex = index
            stickerSetCollectionView.reloadData()
        }
    }

    // MARK: - States (SKK:212-278)

    private func handleUIState(_ state: StickerKeyboardUIState) {
        switch state {
        case .loading: showLoadingState()
        case .content: showContentState()
        case .empty: showEmptyState()
        case .error(let error):
            showErrorState()
            onErrorHandler?(CometChatSDK.CometChatException(errorCode: error.code,
                                                            errorDescription: error.message))
        }
    }

    private func showLoadingState() {
        hideAllStates()
        if let customLoadingView {
            showCustom(customLoadingView)
        } else {
            shimmerView.isHidden = false
            shimmerView.startShimmer()
        }
    }

    private func showContentState() {
        hideAllStates()
        contentView.isHidden = false
    }

    private func showEmptyState() {
        hideAllStates()
        if let customEmptyView { showCustom(customEmptyView) } else { emptyView.isHidden = false }
    }

    private func showErrorState() {
        hideAllStates()
        if let customErrorView { showCustom(customErrorView) } else { errorView.isHidden = false }
    }

    private func hideAllStates() {
        shimmerView.stopShimmer()
        for view in [shimmerView, emptyView, errorView, customContainerView, contentView] as [UIView] {
            view.isHidden = true
        }
    }

    private func showCustom(_ view: UIView) {
        customContainerView.subviews.forEach { $0.removeFromSuperview() }
        view.translatesAutoresizingMaskIntoConstraints = false
        customContainerView.addSubview(view)
        NSLayoutConstraint.activate([
            view.centerXAnchor.constraint(equalTo: customContainerView.centerXAnchor),
            view.centerYAnchor.constraint(equalTo: customContainerView.centerYAnchor),
            view.leadingAnchor.constraint(greaterThanOrEqualTo: customContainerView.leadingAnchor),
            view.topAnchor.constraint(greaterThanOrEqualTo: customContainerView.topAnchor),
        ])
        customContainerView.isHidden = false
    }

    // MARK: - Actions

    /// The built-in Retry button (SKK:144-146).
    @objc func retry() {
        store?.retry()
    }

    /// A tapped sticker: the listener, then the store (SKK:123-126).
    func stickerTapped(_ sticker: Sticker) {
        onStickerTap?(sticker)
        store?.onStickerClicked(sticker)
    }

    /// The page the pager shows.
    var currentPage: Int {
        let width = stickersCollectionView.bounds.width
        guard width > 0 else { return 0 }
        return Int((stickersCollectionView.contentOffset.x / width).rounded())
    }

    /// The selected tab as drawn.
    var selectedTabIndex: Int { selectedIndex }

    // MARK: - Helpers

    private func configureStack(_ stack: UIStackView, in container: UIView) {
        container.translatesAutoresizingMaskIntoConstraints = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 4
        container.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: container.leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: container.trailingAnchor, constant: -8),
        ])
    }

    /// v5's state-view insets: 12 at the top and sides, 8 at the bottom (V5K:244-253).
    private func pinStateView(_ view: UIView) {
        NSLayoutConstraint.activate([
            view.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            view.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            view.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            view.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
        ])
    }

    /// Re-lays out the pager's pages when its size changes.
    open override func layoutSubviews() {
        let size = stickersCollectionView.bounds.size
        super.layoutSubviews()
        // Each page is the pager's size; a new size needs new pages.
        if stickersCollectionView.bounds.size != size {
            stickersCollectionView.collectionViewLayout.invalidateLayout()
            // New pages start at the first; keep the selected set's (a keyboard opening on a
            // later set, S3 — the P3 render test found it on set 0).
            if stickersCollectionView.bounds.width > 0, !stickersCollectionView.isDragging,
               !stickersCollectionView.isDecelerating {
                pendingPage = selectedIndex
            }
        }
        if pendingPage != nil {
            contentView.layoutIfNeeded()          // the pager's own frame, set by its superview
            applyPendingPage()
        }
    }
}

// MARK: - Fluent configuration (v5's shape; the View toolkit's setters)

extension CometChatStickerKeyboard {

    /// The sticker tap — v5's `setOnStickerTap` (V5K:460), the View toolkit's
    /// `setStickerClickListener` (SKK:341-352). The keyboard does not close itself.
    @discardableResult
    public func setOnStickerTap(onStickerTap: ((Sticker) -> Void)?) -> Self {
        self.onStickerTap = onStickerTap
        return self
    }

    /// Called every time the state becomes an error (SKK:218-221).
    @discardableResult
    @objc public func set(onError: ((CometChatSDK.CometChatException) -> Void)?) -> Self {
        self.onErrorHandler = onError
        return self
    }

    /// Shown instead of the loading grid, from the next loading state on (SKK:368-370).
    @discardableResult
    @objc public func set(loadingStateView: UIView?) -> Self {
        self.customLoadingView = loadingStateView
        return self
    }

    /// Shown instead of the empty state, from the next empty state on (SKK:386-388).
    @discardableResult
    @objc public func set(emptyStateView: UIView?) -> Self {
        self.customEmptyView = emptyStateView
        return self
    }

    /// Shown instead of the error state, from the next error state on. It gets no
    /// retry hook (SKK:404-406, 262-265).
    @discardableResult
    @objc public func set(errorStateView: UIView?) -> Self {
        self.customErrorView = errorStateView
        return self
    }

    /// Replaces "No Stickers Available" (SKK:510-512).
    @discardableResult
    @objc public func set(emptyStateTitleText: String) -> Self {
        emptyTitleLabel.text = emptyStateTitleText
        return self
    }

    /// Replaces "You don't have any stickers yet." (SKK:517-519).
    @discardableResult
    @objc public func set(emptyStateSubtitleText: String) -> Self {
        emptySubTitleLabel.text = emptyStateSubtitleText
        return self
    }

    /// Replaces the error text (SKK:524-526).
    @discardableResult
    @objc public func set(errorStateText: String) -> Self {
        errorLabel.text = errorStateText
        return self
    }
}

// MARK: - Collection views

extension CometChatStickerKeyboard: UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {

    /// One item per set, in both the tab bar and the pager.
    public func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        stickerSets.count
    }

    /// A set's tab, or its page of stickers.
    public func collectionView(_ collectionView: UICollectionView,
                               cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let set = stickerSets[indexPath.item]
        if collectionView === stickerSetCollectionView {
            let cell = collectionView.dequeueReusableCell(withReuseIdentifier: StickerTabCell.reuseIdentifier,
                                                          for: indexPath) as! StickerTabCell
            cell.configure(with: set, isSelected: indexPath.item == selectedIndex, loader: imageLoader)
            return cell
        }
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: StickerPageCell.reuseIdentifier,
                                                      for: indexPath) as! StickerPageCell
        cell.configure(with: set.stickers, loader: imageLoader) { [weak self] sticker in
            self?.stickerTapped(sticker)
        }
        return cell
    }

    /// A tab tap selects its set (SKK:127-129).
    public func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard collectionView === stickerSetCollectionView else { return }
        store?.selectStickerSet(indexPath.item)
    }

    /// A page fills the pager; a tab is 32 pt wide and as tall as the tab bar.
    public func collectionView(_ collectionView: UICollectionView, layout: UICollectionViewLayout,
                               sizeForItemAt indexPath: IndexPath) -> CGSize {
        if collectionView === stickersCollectionView { return collectionView.bounds.size }
        return CGSize(width: StickerKeyboardMetrics.tabIconSize, height: StickerKeyboardMetrics.tabBarHeight)
    }

    /// A settled swipe selects the page's set — ViewPager2's `onPageSelected` (SKK:133-137).
    public func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        guard scrollView === stickersCollectionView else { return }
        pageSettled()
    }

    func pageSettled() {
        store?.selectStickerSet(currentPage)
    }
}
