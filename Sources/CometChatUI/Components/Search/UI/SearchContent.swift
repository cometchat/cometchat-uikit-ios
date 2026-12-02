import SwiftUI
import CometChatCore

// The two sections — CometChatUI.md §1.3.
//
// Section order is FIXED Chats → Messages. `searchScopes` gates which halves are *requested* and
// is not section order: Android's sections are fixed in XML, and v5's default array is the same
// order anyway, so no appearance changes.
//
// A section is ABSENT when its list is empty, which is also how plan §3 state 6 renders — one half
// of the search failed, the other half's rows show, and that is `.content`, not `.error`.

extension CometChatSearch {

    /// The page the results sit on: `backgroundColor`, or the theme's. The style's property was
    /// declared and never read — every surface took `background1` straight from the theme — until
    /// the style matrix painted it green and found nothing green on screen.
    var pageBackground: Color { style.backgroundColor ?? theme.colors(for: colorScheme).background1 }

    /// The search field, under the back button's row and over the chips — where the system's
    /// field stood on iPhone, which demoted `.toolbarPrincipal` to a row of its own when pushed.
    /// On the fallback path it sits on the rail's opaque strip, so the two stay one surface.
    @ViewBuilder var searchBar: some View {
        if !hidesSearchBar {
            let resolved = ResolvedSearchChipStyle(style: style, theme: theme,
                                                   colorScheme: colorScheme, renderPath: renderPath,
                                                   reduceTransparency: reduceTransparency)
            SearchTextField(placeholder: searchPlaceholderText ?? CometChatStrings.searchPlaceholder,
                            text: searchText, onTextChange: onSearchTextChange)
                .modifier(SearchChipRailBackground(isMaterial: resolved.isMaterial,
                                                   opaque: resolved.railBackgroundColor))
        }
    }

    /// The rail, when there is one to draw. Applied to the **whole screen** by `body`, not to the
    /// results: Android's chip strip and v5's filter collection sit outside the state switch, so
    /// the chips are there in the initial, loading, empty and error states too. The first version
    /// of this file hung the rail off the results below, and the chips vanished in every state but
    /// `.content` — which is what Ashfaq saw first when he ran the screen.
    @ViewBuilder var rail: some View {
        if !hidesChips && !chips.visible.isEmpty {
            SearchChipRail(state: chips, style: style, onFilterTap: { onFilterTap?($0) })
        }
    }

    /// The results surface: the two sections, travelling beneath the rail.
    ///
    /// The rail's height reaches the list as **content inset, never a layout gap** — that is the
    /// whole underlap contract (glass.md §2), and `SearchRailInset` is where it is applied. With
    /// the rail as a gap the list would stop short of it, nothing would travel behind the
    /// material, and the glass would render as a plain fill. `search/spike-chiprail` measured the
    /// inset tracking the rail exactly through a collapse, a restore, a rotation and a Dynamic
    /// Type change.
    @ViewBuilder func results(scrolling: Bool) -> some View {
        ScrollView {
            LazyVStack(spacing: 0, pinnedViews: hidesHeaders ? [] : [.sectionHeaders]) {
                section(.conversations)
                section(.messages)
            }
        }
        .background(pageBackground)
        // SG10 — the day header FLOATS over the rows rather than pushing them, which is what
        // makes it chrome and therefore glass. It sits below the rail's inset, so the rail never
        // covers it, and it is drawn only once a message row has travelled up under it: Android's
        // headers live inside the messages list, so nothing floats over the Chats section.
        .overlay(alignment: .top) {
            if !hidesStickyDate, !results.messages.isEmpty {
                ZStack(alignment: .top) {
                    // Where the chrome ends, in the results' own space — the line a row must
                    // reach before its day is shown. Measured, not assumed: the `.scrollView`
                    // space starts in a different place on 18.2 than on 26.5.
                    Color.clear.frame(height: 1)
                        .onGeometryChange(for: CGFloat.self) {
                            $0.frame(in: .named(SearchStickyDate.space)).minY
                        } action: { stickyDateModel.reportChromeBottom($0) }
                    SearchStickyDateHeader(
                        day: SearchStickyDate.day(of: results.messages,
                                                  topID: stickyDateModel.topID),
                        style: ResolvedDateSeparatorStyle(DateSeparatorStyle(), theme: theme,
                                                          colorScheme: colorScheme),
                        material: GlassRendering.isMaterial(renderPath: renderPath,
                                                            reduceTransparency: reduceTransparency))
                }
            }
        }
        .coordinateSpace(name: SearchStickyDate.space)
    }

    /// One section: its header, its rows, its footer or its spinner.
    @ViewBuilder private func section(_ scope: SearchScope) -> some View {
        let rows = rows(in: scope)
        if !rows.isEmpty {
            Section {
                ForEach(rows) { row in
                    Button { tap(row) } label: {
                        // The slots are consulted HERE, per row, at render time. A slot set after
                        // the first results therefore takes effect — Android's own
                        // set-after-populate defect (register S13) sidestepped rather than
                        // copied, and free in a value-rendered view.
                        slotted(row)
                    }
                    .buttonStyle(.plain)
                    .modifier(SearchStickyDateProbe(messageID: rowMessageID(row),
                                                    model: stickyDateModel))
                    .onAppear {
                        // The View toolkit's near-bottom threshold, taken by BOTH toolkits —
                        // the View toolkit is the authority for behaviour as well as API, so
                        // this is not a Compose/Kotlin split like the Message List's.
                        //
                        // **Suppressed while "Show More" applies** (android.md §"See More"): a
                        // three-row preview's last row appears at once, and paging it from
                        // here fetched the next page before the link was ever tapped — which
                        // emptied `hasMore` on short result sets and the link vanished.
                        if row.id == rows.last?.id, !showsSeeMore(scope) { onLoadMore?(scope) }
                    }
                }
                footer(scope)
            } header: {
                if !hidesHeaders {
                    SearchSectionHeader(scope: scope, style: style)
                        .background(pageBackground)
                }
            }
        }
    }

    /// A row, or the integrator's replacement for it.
    ///
    /// A whole-row slot replaces the row outright; the four conversation **section** slots reach
    /// `SearchConversationRow`, which substitutes each piece it was given. The whole-row slot
    /// shadows all four, as Android has it (`KV` `ConvVH:233`).
    @ViewBuilder private func slotted(_ row: SearchResultRow.Content) -> some View {
        switch row {
        case let .conversation(conversation):
            if let whole = rowSlots.conversationItem {
                whole(conversation)
            } else {
                SearchResultRow(content: row, keyword: searchText, style: style,
                                hideUserStatus: hidesUserStatus,
                                hideGroupType: hidesGroupType,
                                dateText: dateText,
                                conversationLeadingView: rowSlots.conversationLeading,
                                conversationTitleView: rowSlots.conversationTitle,
                                conversationSubtitleView: rowSlots.conversationSubtitle,
                                conversationTrailingView: rowSlots.conversationTrailing)
            }
        case let .message(entry):
            if let whole = rowSlots.message(for: entry) {
                whole
            } else {
                SearchResultRow(content: row, keyword: searchText, style: style,
                                hideUserStatus: hidesUserStatus,
                                hideGroupType: hidesGroupType,
                                dateText: dateText)
            }
        }
    }

    /// "Show More" while the section has more and no chip is selected, a spinner while a page is
    /// in flight, nothing otherwise.
    @ViewBuilder private func footer(_ scope: SearchScope) -> some View {
        if isPaginating.contains(scope) {
            // Plan §7a D22 — a spinner Android does not have. The one place this component ADDS
            // to Android rather than copying it, authorised explicitly, because Android renders
            // nothing at all while a page is fetching.
            ProgressView()
                .frame(maxWidth: .infinity)
                .frame(height: SearchMetrics.seeMoreHeight)
                .accessibilityIdentifier("cometchat.search.paginating.\(scope.rawValue)")
        } else if showsSeeMore(scope) {
            SearchSeeMoreFooter(scope: scope, style: style) { onSeeMore?(scope) }
        }
    }

    /// Any active filter lifts the caps and suppresses the footer (plan §4 rule 5) — and the
    /// mechanism is the store's page size, not a display cap, so all this view does is stop
    /// drawing the link.
    func showsSeeMore(_ scope: SearchScope) -> Bool {
        guard !hidesSeeMore, !chips.isFiltered else { return false }
        return scope == .conversations ? results.hasMoreConversations : results.hasMoreMessages
    }

    private func rows(in scope: SearchScope) -> [SearchResultRow.Content] {
        switch scope {
        case .conversations: results.conversations.map { .conversation($0) }
        case .messages: results.messages.map { .message($0) }
        }
    }

    private func rowMessageID(_ row: SearchResultRow.Content) -> MessageID? {
        if case let .message(entry) = row { return entry.id }
        return nil
    }

    private func tap(_ row: SearchResultRow.Content) {
        switch row {
        case let .conversation(conversation): onConversationTap?(conversation)
        case let .message(entry): onMessageTap?(entry)
        }
    }
}
