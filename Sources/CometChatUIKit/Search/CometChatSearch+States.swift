import UIKit
import CometChatCore

// The visibility surface (surface.md §5.3), the state-view surface (§5.4), and the one place
// `SearchState` becomes chrome.

// MARK: - §5.3 Visibility

extension CometChatSearch {

    /// Hides the field immediately, as Android does.
    ///
    /// Not the base's `hideSearch`: that hides `CometChatListBase`'s in-list `searchBar`, and
    /// Search's field is the navigation item's `UISearchController` — v5's chrome.
    @objc public var hideSearchBar: Bool {
        get { hideSearchBarValue }
        set {
            hideSearchBarValue = newValue
            guard isViewLoaded else { return }
            navigationItem.searchController = newValue ? nil : searchController
        }
    }

    /// Hides the rail immediately, as Android does. The table's content inset goes with it —
    /// there is no gap left behind, because the rail's height was never a gap (glass.md §2).
    @objc public var hideFilterChips: Bool {
        get { hideFilterChipsValue }
        set { hideFilterChipsValue = newValue; reloadData() }
    }

    /// Takes effect on the next state change, as Android does — the three below included.
    ///
    /// `hideEmptyState` and `hideErrorState` are Android's names for storage the base already
    /// owns (`disableEmptyState`, `hideErrorView`). They read and write it rather than shadowing
    /// it: two sources of truth for one flag is how a hidden state comes back.
    @objc public var hideEmptyState: Bool {
        get { disableEmptyState }
        set { disableEmptyState = newValue }
    }

    @objc public var hideErrorState: Bool {
        get { hideErrorView }
        set { hideErrorView = newValue }
    }

    /// The initial state is its own flag in Android, and its own slot in §5.4 — an integrator
    /// hides "Search for messages" without touching the no-results chrome.
    @objc public var hideInitialState: Bool {
        get { hideInitialStateValue }
        set { hideInitialStateValue = newValue }
    }

    /// The online dot.
    @objc public var hideUserStatus: Bool {
        get { hideUserStatusValue }
        set { hideUserStatusValue = newValue; reloadData() }
    }

    /// The private / password group badge.
    @objc public var hideGroupType: Bool {
        get { hideGroupTypeValue }
        set { hideGroupTypeValue = newValue; reloadData() }
    }

    /// Android's `setEmptyStateVisibility(Int)`, in `Bool` — `View.VISIBLE` has no meaning here.
    @objc @discardableResult public func setEmptyStateVisibility(_ visible: Bool) -> Self {
        hideEmptyState = !visible
        return self
    }

    @objc @discardableResult public func setErrorStateVisibility(_ visible: Bool) -> Self {
        hideErrorState = !visible
        return self
    }
}

// MARK: - §5.4 State views

extension CometChatSearch {

    /// Replaces the initial chrome. The base ships three slots; this is Android's fourth, and
    /// the reason the initial state is not folded into the empty one.
    @objc @discardableResult public func set(initialView: UIView) -> Self {
        customInitialView = initialView
        initialView.isHidden = true
        view.addSubview(initialView)
        initialView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            initialView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            initialView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ])
        // The base's own comment applies verbatim: touching `self.view` above has already forced
        // `viewDidLoad`, so the state is rendered and this view would sit hidden forever.
        renderCurrentState()
        return self
    }

    /// v5's readable loading slot. Reads back whatever is actually on screen, writes through the
    /// base's setter so there is one install path.
    @objc public var loadingView: UIView {
        get { customLoadingView ?? defaultShimmerView }
        set { set(loadingView: newValue) }
    }

    /// v5's readable error slot, same contract.
    @objc public var errorStateView: UIView {
        get { customErrorView ?? defaultStateView }
        set { set(errorView: newValue) }
    }

    /// v5's three error-copy overrides. They work here, unlike the Message List's v5 equivalents.
    @objc public var errorStateImage: UIImage? {
        get { errorStateImageValue }
        set { errorStateImageValue = newValue; reloadData() }
    }

    @objc public var errorStateTitleText: String? {
        get { errorStateTitleTextValue }
        set { errorStateTitleTextValue = newValue; reloadData() }
    }

    @objc public var errorStateSubTitleText: String? {
        get { errorStateSubTitleTextValue }
        set { errorStateSubTitleTextValue = newValue; reloadData() }
    }
}

// MARK: - The three chromes
//
// The bodies of `showEmptyView()`, `showErrorView()` and `showLoadingView()`. Swift cannot
// `override` from an extension unless the base member is `@objc dynamic`, and
// `CometChatListBase`'s is not — so the overrides are one-liners in the class body and the work
// lives here.

extension CometChatSearch {

    /// The initial and no-results states share this chrome and differ only in their copy and
    /// their slot, exactly as Android has them.
    ///
    /// **`CometChatListBase`'s `emptyLabel` is deliberately left hidden.** Search's chrome is an
    /// icon over a title over a subtitle — the base's single centred label cannot be that, and
    /// showing both would draw the copy twice. The routes in are the four state slots and, for
    /// the error state, v5's three `errorState…` properties; `surface.md` §5.8 does not list
    /// `showEmptyView` among the `open` hooks a v5 app may already override, so nothing is lost.
    func renderEmptyChrome() {
        let isInitial = store.state == .initial
        if isInitial ? hideInitialState : hideEmptyState { return }

        if let custom = isInitial ? (customInitialView ?? customEmptyView) : customEmptyView {
            present(custom, fill: false)
            return
        }
        let glyph = SearchStateView.icon("magnifyingglass")
        defaultStateView.configure(
            icon: isInitial ? (style.initialStateIcon ?? glyph) : (style.emptyStateIcon ?? glyph),
            title: isInitial ? CometChatStrings.searchInitialTitle
                             : CometChatStrings.searchEmptyTitle,
            subtitle: isInitial ? CometChatStrings.searchInitialSubtitle
                                : CometChatStrings.searchEmptySubtitle(getSearchText()),
            titleColor: (isInitial ? style.initialStateTextColor : style.emptyTitleTextColor)
                ?? theme.textPrimary,
            titleFont: (isInitial ? style.initialStateTextFont : style.emptyTitleFont)
                ?? theme.heading3Bold,
            subtitleColor: (isInitial ? style.initialStateSubtitleTextColor
                                      : style.emptySubTitleTextColor) ?? theme.textSecondary,
            subtitleFont: (isInitial ? style.initialStateSubtitleTextFont
                                     : style.emptySubTitleFont) ?? theme.bodyRegular,
            iconTint: (isInitial ? style.initialStateIconTint : style.emptyStateIconTint)
                ?? theme.iconTintTertiary,
            // No retry on the empty state in either source.
            retry: nil)
        defaultStateView.accessibilityIdentifier =
            isInitial ? "cometchat.search.initial" : "cometchat.search.empty"
        present(defaultStateView, fill: false)
    }

    /// **Plan §7a D14** — the built-in error view keeps its retry button.
    ///
    /// Android's View toolkit ships a real retry `MaterialButton` and behaviour follows Android,
    /// which is what turns v5's six `retryButton*` style properties **live**: they style this
    /// button, and they are no longer the inert-surface precedent §6 described.
    ///
    /// This is **not** D6 reopening. D6 refuses Compose's `onRetry` lambda on the *custom* error
    /// slot, because the Kotlin View toolkit's `setErrorView(View)` has none — and a host that
    /// installs its own error view below still owns its own retry.
    func renderErrorChrome() {
        guard !hideErrorState else { return }
        if let customErrorView {
            present(customErrorView, fill: false)
            return
        }
        defaultStateView.configure(
            // v5's VC property first, then Android's style icon, then the default glyph.
            icon: errorStateImage ?? style.errorStateIcon
                ?? SearchStateView.icon("exclamationmark.triangle"),
            title: errorStateTitleText ?? CometChatStrings.searchErrorTitle,
            subtitle: errorStateSubTitleText ?? CometChatStrings.searchErrorSubtitle,
            titleColor: style.errorTitleTextColor ?? theme.textPrimary,
            titleFont: style.errorTitleFont ?? theme.heading3Bold,
            subtitleColor: style.errorSubTitleTextColor ?? theme.textSecondary,
            subtitleFont: style.errorSubTitleFont ?? theme.bodyRegular,
            iconTint: style.errorStateIconTint ?? theme.iconTintTertiary,
            retry: { [weak self] in self?.retry() })
        styleRetryButton()
        defaultStateView.accessibilityIdentifier = "cometchat.search.error"
        present(defaultStateView, fill: false)
    }

    /// The shimmer, **20 rows** — v5's count, because loading is appearance. Not the base's
    /// spinner, and not the Kotlin View toolkit's 10.
    func renderLoadingChrome() {
        guard !hideLoadingState else { return }
        let loading = customLoadingView ?? defaultShimmerView
        present(loading, fill: true)
        defaultShimmerView.startShimmer()
    }

    /// v5's name for taking it down again — an `open` hook a v5 subclass may already override.
    func tearDownStateChrome() {
        defaultShimmerView.stopShimmer()
        customInitialView?.isHidden = true
        stateContainer.isHidden = true
        for subview in stateContainer.subviews { subview.isHidden = true }
    }

    /// The six `retryButton*` properties, all live, all applied in one place.
    ///
    /// The defaults resolve to the pure layer's retry appearance — `textHighlight` on no
    /// background — so the two toolkits agree until a customer styles one.
    func styleRetryButton() {
        let button = defaultStateView.retryButton
        button.setTitle(CometChatStrings.tryAgain, for: .normal)
        button.setTitleColor(style.retryButtonTextColor ?? theme.textHighlight, for: .normal)
        button.titleLabel?.font = style.retryButtonFont ?? theme.bodyRegular
        button.backgroundColor = style.retryButtonBackgroundColor
        button.layer.borderWidth = style.retryButtonBorderWidth
        button.layer.borderColor = style.retryButtonBorderColor?
            .resolvedColor(with: traitCollection).cgColor
        button.layer.cornerRadius = style.retryButtonCornerRadius
    }

    /// What the retry button does: the same search again, with the same chips.
    func retry() {
        store.search(getSearchText(), filters: store.chips.selected)
        reloadData()
    }

    /// Puts one state view on screen and takes the others off.
    ///
    /// `fill: true` is the shimmer, which stands in for the whole list; everything else is
    /// centred, as the base centres its own. Both sit **below** the strip, so the rail's glass
    /// still has something to refract and a custom view never draws over the chips.
    private func present(_ stateView: UIView, fill: Bool) {
        installStateContainerIfNeeded()
        if stateView.superview !== stateContainer {
            stateView.removeFromSuperview()
            stateView.translatesAutoresizingMaskIntoConstraints = false
            stateContainer.addSubview(stateView)
            if fill {
                NSLayoutConstraint.activate([
                    stateView.topAnchor.constraint(equalTo: stateContainer.topAnchor),
                    stateView.leadingAnchor.constraint(equalTo: stateContainer.leadingAnchor),
                    stateView.trailingAnchor.constraint(equalTo: stateContainer.trailingAnchor),
                    stateView.bottomAnchor.constraint(equalTo: stateContainer.bottomAnchor),
                ])
            } else {
                NSLayoutConstraint.activate([
                    stateView.centerXAnchor.constraint(equalTo: stateContainer.centerXAnchor),
                    stateView.centerYAnchor.constraint(equalTo: stateContainer.centerYAnchor),
                    stateView.leadingAnchor.constraint(greaterThanOrEqualTo:
                        stateContainer.leadingAnchor),
                    stateView.trailingAnchor.constraint(lessThanOrEqualTo:
                        stateContainer.trailingAnchor),
                ])
            }
        }
        for subview in stateContainer.subviews { subview.isHidden = subview !== stateView }
        // OPAQUE. The shimmer's own table and cells are clear, so a transparent container would
        // show the results table straight through the bars.
        stateContainer.backgroundColor = style.loadingStateBackgroundColor
            ?? style.backgroundColor ?? theme.background1
        stateContainer.isHidden = false
        view.bringSubviewToFront(strip)
    }

    private func installStateContainerIfNeeded() {
        guard stateContainer.superview == nil else { return }
        stateContainer.translatesAutoresizingMaskIntoConstraints = false
        stateContainer.isHidden = true
        view.addSubview(stateContainer)
        NSLayoutConstraint.activate([
            // Under the rail, not under the navigation bar — the states are list content.
            stateContainer.topAnchor.constraint(equalTo: strip.bottomAnchor),
            stateContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stateContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            // The keyboard's top, or the safe area's bottom while no keyboard shows: the SwiftUI
            // toolkit centres its state in the keyboard-avoiding safe area, and centring down to
            // the view's bottom put UIKit's lower — under the keyboard while typing. ListBase's
            // guide ignores the bottom safe area (the rows run under the tab bar), so both bounds
            // are stated: the higher one wins.
            stateContainer.bottomAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.bottomAnchor),
            stateContainer.bottomAnchor.constraint(lessThanOrEqualTo: view.keyboardLayoutGuide.topAnchor),
            stateContainer.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor)
                .withPriority(.defaultHigh),
        ])
    }
}
