import UIKit
import CometChatSDK
import CometChatCore

// The table, the chips and the search field — the three data sources, plus the fluent surface.
//
// Sections are fixed **Chats → Messages**: `searchScopes` gates which halves are *requested* and
// is no longer section order. Android's sections are fixed in XML and v5's default array is the
// same order anyway, so nothing about the appearance changes.

extension CometChatSearch: UITableViewDataSource, UITableViewDelegate {

    public func numberOfSections(in tableView: UITableView) -> Int { table.sections.count }

    public func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        let scope = table.sections[section]
        return resultCount(scope) + (footer(scope) == nil ? 0 : 1)
    }

    public func tableView(_ tableView: UITableView,
                          cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let scope = table.sections[indexPath.section]
        if indexPath.row == resultCount(scope), let footer = footer(scope) {
            return footerCell(footer, scope: scope, at: indexPath)
        }
        let cell = tableView.dequeueReusableCell(withIdentifier: CometChatSearchListItem.reuseID,
                                                 for: indexPath)
        guard let row = cell as? CometChatSearchListItem else { return cell }
        let keyword = searchController.searchBar.text ?? ""
        switch scope {
        case .conversations:
            let conversation = table.results.conversations[indexPath.row]
            row.configure(with: conversation, keyword: keyword,
                          // `dateTimeFormatter` reaches conversation rows and the sticky header
                          // and NOTHING else — a message row's date is the mapper's fixed pattern
                          // (register S8, copied from Android).
                          dateText: conversationDateText(conversation.updatedAt),
                          hideUserStatus: hideUserStatusValue,
                          hideGroupType: hideGroupTypeValue,
                          privateGroupIcon: privateGroupIconValue,
                          protectedGroupIcon: protectedGroupIconValue,
                          style: style, theme: theme)
            // The slots are read HERE, at configure time — not at registration time. That is what
            // makes a slot set after the first results take effect, which is Android's own
            // set-after-populate defect (register S13) sidestepped rather than copied.
            applyConversationSlots(to: row, row: conversation)
        case .messages:
            let entry = table.results.messages[indexPath.row]
            let text = entry.text
            // The mapper's marked body — formatter chain and markdown already applied (ENG-40701
            // / ENG-40702) — with the sender prefix composed in front, as the SwiftUI row does.
            let subtitle = text.senderPrefix.map {
                AttributedString(CometChatStrings.senderPrefix($0)) + text.subtitle
            } ?? text.subtitle
            switch entry {
            case .image, .video:
                row.configureMedia(title: text.title, formattedSubtitle: subtitle, date: text.date,
                                   extraCount: max(0, entry.message.attachments.count - 1),
                                   keyword: keyword,
                                   thumbnailURL: entry.message.attachments.first?.url,
                                   isVideo: { if case .video = entry { true } else { false } }(),
                                   style: style, theme: theme)
            case .audio, .document:
                let attachment = entry.message.attachments.first
                row.configureAttachment(title: text.title, formattedSubtitle: subtitle,
                                        date: text.date,
                                        keyword: keyword,
                                        isAudio: { if case .audio = entry { true } else { false } }(),
                                        mimeType: attachment?.mimeType,
                                        fileName: attachment?.fileName,
                                        style: style, theme: theme)
            default:
                row.configureMessage(title: text.title, formattedSubtitle: subtitle,
                                     date: text.date,
                                     keyword: keyword, isLink: entry.isLinkRow,
                                     style: style, theme: theme)
            }
            applyMessageSlot(to: row, entry: entry)
        }
        return row
    }

    // MARK: - Section header and footer

    /// Pinned under the rail while its section scrolls, on the page colour — the SwiftUI
    /// toolkit's `pinnedViews: .sectionHeaders`. The table is `.plain` for exactly this.
    public func tableView(_ tableView: UITableView,
                          viewForHeaderInSection section: Int) -> UIView? {
        guard !hidesSectionHeaders else { return nil }
        let scope = table.sections[section]
        let label = UILabel()
        label.text = scope == .conversations ? CometChatStrings.chats
                                             : CometChatStrings.searchMessages
        label.font = style.sectionHeaderFont ?? theme.caption1Medium
        label.textColor = style.sectionHeaderTextColor ?? theme.textSecondary
        label.adjustsFontForContentSizeCategory = true
        label.accessibilityIdentifier = "cometchat.search.header.\(scope.rawValue)"
        let container = UIView()
        container.backgroundColor = style.sectionHeaderBackgroundColor
            ?? style.backgroundColor ?? theme.background1
        label.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            label.centerYAnchor.constraint(equalTo: container.centerYAnchor),
        ])
        return container
    }

    /// **30 pt at any count.** v5's Messages header collapsed to zero with three or fewer hits
    /// while the Chats header did not — the most visible of D9's five corrections (register S25).
    public func tableView(_ tableView: UITableView,
                          heightForHeaderInSection section: Int) -> CGFloat {
        hidesSectionHeaders ? 0 : SearchUIKitMetrics.sectionHeaderHeight
    }

    /// No section footers: a `.plain` table pins them to the bottom edge, and the SwiftUI
    /// toolkit's "Show More" scrolls with its section. It is the section's last row instead.
    public func tableView(_ tableView: UITableView,
                          heightForFooterInSection section: Int) -> CGFloat { 0 }

    public func tableView(_ tableView: UITableView,
                          heightForRowAt indexPath: IndexPath) -> CGFloat {
        let scope = table.sections[indexPath.section]
        return indexPath.row == resultCount(scope) && footer(scope) != nil
            ? SearchUIKitMetrics.seeMoreHeight : UITableView.automaticDimension
    }

    /// What ends a section: a spinner while its next page is in flight (plan §7a D22), "Show
    /// More" while it has more and no chip is selected, otherwise nothing — the SwiftUI
    /// toolkit's `footer(_:)`.
    enum SectionFooter { case paginating, seeMore }

    func footer(_ scope: SearchScope) -> SectionFooter? {
        if table.isPaginating.contains(scope) { return .paginating }
        return showsSeeMore(scope) ? .seeMore : nil
    }

    func resultCount(_ scope: SearchScope) -> Int { table.results.count(in: scope) }

    private func footerCell(_ footer: SectionFooter, scope: SearchScope,
                            at indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: SearchFooterCell.reuseID,
                                                 for: indexPath)
        guard let footerCell = cell as? SearchFooterCell else { return cell }
        switch footer {
        case .paginating:
            footerCell.showSpinner(scope: scope)
        case .seeMore:
            footerCell.showSeeMore(scope: scope,
                                   font: style.seeMoreFont ?? theme.caption1Medium,
                                   color: style.seeMoreTextColor ?? theme.textHighlight) {
                [weak self] in self?.loadMore(scope)
            }
        }
        return footerCell
    }

    // MARK: - Selection

    public func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let scope = table.sections[indexPath.section]
        guard indexPath.row < resultCount(scope) else { return }   // the footer row
        switch scope {
        case .conversations:
            let row = table.results.conversations[indexPath.row]
            // Callbacks speak SDK types. A miss means the row left between render and tap, and
            // doing nothing is correct.
            guard let raw = store.sdkConversation(for: row.id) else { return }
            onConversationClicked?(raw, indexPath)
            searchDelegate?.onConversationClick?(conversation: raw, indexPath: indexPath)
        case .messages:
            let entry = table.results.messages[indexPath.row]
            // Register S27 — v5 indexed a second, unfiltered array here and could open a
            // DIFFERENT message. The lookup is by the row's own id, so there is no index to get
            // wrong.
            guard let raw = store.sdkMessage(for: entry.id) else { return }
            onMessageClicked?(raw)
            searchDelegate?.onMessageClick?(message: raw)
        }
    }

    /// The View toolkit's near-bottom threshold, **suppressed while "Show More" applies** (android.md
    /// §"See More"): with no chip selected the sections are three-row previews that grow only by
    /// the link, and scrolling never pages them. Only in chips-only mode, where there is no link,
    /// does nearing the bottom fetch. This first shipped with the guard inverted — paging the
    /// previews from a scroll and never paging the chip lists.
    public func scrollViewDidScroll(_ scrollView: UIScrollView) {
        // User-driven only, as Android's scroll listener is. The system's own inset adjustments
        // (a safe-area change, the first layout) also report a scroll, and a short chips-only list
        // paged itself on the first layout with nobody scrolling.
        if scrollView === tableView { updateStickyDate() }
        guard scrollView === tableView,
              scrollView.isTracking || scrollView.isDragging || scrollView.isDecelerating else { return }
        pageIfNearBottom()
    }

    /// The near-bottom threshold itself, apart from what drove the scroll — the tests call this.
    func pageIfNearBottom() {
        guard store.chips.isFiltered else { return }
        let distance = tableView.contentSize.height - tableView.contentOffset.y
            - tableView.bounds.height
        guard distance < 200 else { return }
        for scope in table.sections { loadMore(scope) }
    }

    private func loadMore(_ scope: SearchScope) {
        Task { @MainActor in
            switch scope {
            case .conversations: await store.fetchMoreConversations()
            case .messages: await store.fetchMoreMessages()
            }
            reloadData()
        }
    }
}

// MARK: - The chip strip

extension CometChatSearch: UICollectionViewDataSource, UICollectionViewDelegate,
                           UICollectionViewDelegateFlowLayout {

    public func collectionView(_ collectionView: UICollectionView,
                               numberOfItemsInSection section: Int) -> Int {
        store.chips.visible.count
    }

    public func collectionView(_ collectionView: UICollectionView,
                               cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: SearchChipCell.reuseID,
                                                      for: indexPath)
        guard let chip = cell as? SearchChipCell else { return cell }
        let filter = store.chips.visible[indexPath.item]
        chip.configure(filter: filter, isSelected: store.chips.selected.contains(filter),
                       style: style, theme: theme,
                       isMaterial: GlassRendering.isMaterial(
                           renderPath: theme.renderPath,
                           reduceTransparency: UIAccessibility.isReduceTransparencyEnabled))
        return chip
    }

    /// Measured, not self-sized — see `SearchChipCell.width(for:traits:)` for why.
    public func collectionView(_ collectionView: UICollectionView,
                               layout collectionViewLayout: UICollectionViewLayout,
                               sizeForItemAt indexPath: IndexPath) -> CGSize {
        CGSize(width: SearchChipCell.width(for: store.chips.visible[indexPath.item],
                                           traits: traitCollection),
               height: SearchChipCell.height(traits: traitCollection))
    }

    /// Tapping intercepts selection rather than letting the collection own it, as v5 does — the
    /// family rules and the rail's collapse are the store's.
    public func collectionView(_ collectionView: UICollectionView,
                               shouldSelectItemAt indexPath: IndexPath) -> Bool {
        toggle(at: indexPath)
        return false
    }

    /// And the other half: `syncChipSelection` really selects the cell, so a second tap on it is
    /// a DESELECT and never reaches `shouldSelectItemAt`. Without this a chip could be chosen and
    /// never un-chosen, and D5's "deselecting the last chip restores all seven" — the one Android
    /// defect this component refuses — would be unreachable in this toolkit.
    public func collectionView(_ collectionView: UICollectionView,
                               shouldDeselectItemAt indexPath: IndexPath) -> Bool {
        toggle(at: indexPath)
        return false
    }

    private func toggle(at indexPath: IndexPath) {
        guard indexPath.item < store.chips.visible.count else { return }
        store.toggleFilter(store.chips.visible[indexPath.item])
        reloadData()
    }
}

// MARK: - The search field

extension CometChatSearch: UISearchResultsUpdating {
    public func updateSearchResults(for searchController: UISearchController) {
        // `UISearchController` calls this on ACTIVATION as well as on every text change, with the
        // same text as before. Android's `doAfterTextChanged` and v5's `textDidChange` fire only
        // when the text actually changes, so a repeat is dropped here: passed through, tapping
        // into the field ran a search for "" that cleared the lists and fired
        // `onLoadConversations([])` / `onLoadMessages([])` once more than Android does — the
        // callback matrix is what counted it.
        let text = searchController.searchBar.text ?? ""
        guard text != lastFieldText else { return }
        lastFieldText = text
        // The 450 ms debounce and the cancel-on-change are the store's.
        store.search(text)
        reloadData()
    }
}

// MARK: - The fluent surface, v5's names

extension CometChatSearch {

    /// Which halves may be searched — v5's name, and also Android's alias, so one member serves
    /// both. **Not section order**: sections are fixed Chats → Messages.
    ///
    /// > Not `@objc`, which [surface.md](../../../plans/ios-uikit-v6-search/surface.md) §5.1 asks
    /// > for: `SearchScope` is a `String`-backed Swift enum and cannot be exposed to the
    /// > Objective-C runtime at all. The signature in the surface is unachievable, and taking
    /// > `[NSNumber]` here instead — as this first shipped — makes v5's own
    /// > `set(searchIn: [.messages])` fail to compile for every Swift caller, which is worse than
    /// > an ObjC host using the raw-value door below. `Apps/Harness/Harness/Search/PickMessageVC.swift` is
    /// > what caught it.
    @discardableResult public func set(searchIn scopes: [SearchScope]) -> Self {
        store.searchScopes = scopes
        reloadData()
        return self
    }

    /// Android's primary name, the alias's twin.
    @discardableResult public func set(searchScopes: [SearchScope]) -> Self {
        store.searchScopes = searchScopes
        reloadData()
        return self
    }

    /// The Objective-C door onto the same thing: the scopes by raw value, `"conversations"` and
    /// `"messages"`. An unrecognised name is ignored rather than trapping — an ObjC host has no
    /// compiler to stop it typing one.
    @objc(setSearchInScopeNames:) @discardableResult
    public func set(searchInScopeNames names: [String]) -> Self {
        store.searchScopes = names.compactMap { SearchScope(rawValue: $0) }
        reloadData()
        return self
    }

    @objc @discardableResult public func set(user: CometChatSDK.User) -> Self {
        store.uid = user.uid
        store.guid = nil
        reloadData()
        return self
    }

    @objc @discardableResult public func set(group: CometChatSDK.Group) -> Self {
        store.guid = group.guid
        store.uid = nil
        reloadData()
        return self
    }

    @objc @discardableResult public func set(hintText: String) -> Self {
        hintTextValue = hintText
        searchController.searchBar.placeholder = hintText
        return self
    }

    @discardableResult public func set(searchFilters: [SearchFilter],
                                       initialFilter: SearchFilter? = nil) -> Self {
        store.searchFilters = searchFilters
        store.initialSearchFilter = initialFilter
        reloadData()
        return self
    }

    @objc @discardableResult public func set(hideFilterChips: Bool) -> Self {
        hideFilterChipsValue = hideFilterChips
        reloadData()
        return self
    }

    @objc @discardableResult public func set(hideUserStatus: Bool) -> Self {
        hideUserStatusValue = hideUserStatus
        reloadData()
        return self
    }

    @objc @discardableResult public func set(hideGroupType: Bool) -> Self {
        hideGroupTypeValue = hideGroupType
        reloadData()
        return self
    }

    @objc @discardableResult public func set(searchStyle: SearchStyle) -> Self {
        style = searchStyle
        return self
    }

    /// Android's `search(String)`, `clear()` and `getSearchText()` — the three a value parameter
    /// could not carry, and the reason the SwiftUI toolkit takes a binding instead.
    @objc @discardableResult public func search(_ text: String) -> Self {
        searchController.searchBar.text = text
        store.search(text)
        reloadData()
        return self
    }

    @objc @discardableResult public func clearSearch() -> Self {
        searchController.searchBar.text = ""
        store.clear()
        reloadData()
        return self
    }

    @objc public func getSearchText() -> String { searchController.searchBar.text ?? "" }
}

// MARK: - Internals the extensions share

extension CometChatSearch {
    /// The sections the table last loaded — derived from ``table``, so they are always the ones
    /// its row counts belong to.
    var visibleSections: [SearchScope] { table.sections }

    /// Headers are hidden in chips-only mode — a chip selected and no text.
    var hidesSectionHeaders: Bool {
        table.isFiltered && getSearchText().isEmpty
    }

    /// Any active filter lifts the caps and suppresses the footer.
    func showsSeeMore(_ scope: SearchScope) -> Bool {
        guard !table.isFiltered else { return false }
        return scope == .conversations ? table.results.hasMoreConversations
                                       : table.results.hasMoreMessages
    }
}

/// **What the table last loaded** — the rows, which halves are paginating, and whether a chip was
/// on — copied from the store at the moment the screen reloads its table, and the only thing the
/// table's data source, its delegate and the sticky day read.
///
/// **Why it is a copy** (ENG-41370). The store changes first and the screen hears about it a turn
/// of the main actor later, through its observation hop: a chip tap empties `results` and starts
/// the next search at once. A `UITableView` that lays out in that gap still holds the old rows,
/// and a data source reading the live store answered for an empty one — `Array` index out of
/// range in `tableView(_:heightForRowAt:)`, which closed the app. Read from here, every question
/// the table asks between two reloads is answered for the rows it is actually showing, and a tap
/// opens the row the user touched rather than whatever the store now holds at that index.
struct SearchTableSnapshot {
    var results = SearchResults()
    var isPaginating: Set<SearchScope> = []
    var isFiltered = false

    /// Chats, then Messages; an empty half is absent.
    var sections: [SearchScope] {
        var result: [SearchScope] = []
        if !results.conversations.isEmpty { result.append(.conversations) }
        if !results.messages.isEmpty { result.append(.messages) }
        return result
    }
}

extension SearchResults {
    fileprivate func count(in scope: SearchScope) -> Int {
        switch scope {
        case .conversations: conversations.count
        case .messages: messages.count
        }
    }
}

extension SearchMessageEntry {
    /// A link hit renders in the text row, with its target as plain untappable text.
    var isLinkRow: Bool { if case .link = self { true } else { false } }
}

/// A section's last row: "Show More", or the spinner while a page is in flight — the SwiftUI
/// toolkit's `SearchSeeMoreFooter` and its `ProgressView`, 30 pt either way.
final class SearchFooterCell: UITableViewCell {
    static let reuseID = "CometChatSearchFooter"

    private let button = UIButton(type: .system)
    private let spinner = UIActivityIndicatorView(style: .medium)
    private var action: (() -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        button.contentHorizontalAlignment = .leading
        button.addAction(UIAction { [weak self] _ in self?.action?() }, for: .touchUpInside)
        for view in [button, spinner] as [UIView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview(view)
        }
        NSLayoutConstraint.activate([
            button.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            button.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor),
            button.topAnchor.constraint(equalTo: contentView.topAnchor),
            button.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            spinner.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    func showSeeMore(scope: SearchScope, font: UIFont, color: UIColor,
                     action: @escaping () -> Void) {
        spinner.stopAnimating()
        button.isHidden = false
        button.setTitle(CometChatStrings.searchShowMore, for: .normal)
        button.titleLabel?.font = font
        button.setTitleColor(color, for: .normal)
        button.accessibilityIdentifier = "cometchat.search.seeMore.\(scope.rawValue)"
        self.action = action
    }

    func showSpinner(scope: SearchScope) {
        button.isHidden = true
        action = nil
        spinner.accessibilityIdentifier = "cometchat.search.paginating.\(scope.rawValue)"
        spinner.startAnimating()
    }
}
