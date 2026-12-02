import Foundation

// The chip rules — plan §4, CometChatCore.md §2.
//
// PURE AND TOTAL, and in the store rather than in a view, for the same reason `UserSectioner`
// holds Users' first-letter grouping: **both toolkits must render the same families and the same
// collapse**, and neither may compute it. A rail that decided this would let the two toolkits
// collapse differently from the same state, which is the one thing the shared store exists to
// prevent.
//
// The rule is not "validate the selection" but "narrow what can be selected", which is the part
// most likely to be got subtly wrong (tests.md §2).

/// The (scopes, uid, guid) triple the rules need. Internal: the public inputs are `searchScopes`,
/// `uid` and `guid` on the store.
struct SearchContext: Equatable, Sendable {
    var scopes: [SearchScope] = SearchScope.all
    var uid: String?
    var guid: String?

    /// A `uid` or `guid` scopes the search to one conversation, which forces messages and strips
    /// the conversation chips — there are no conversations to search inside a conversation.
    var isContextual: Bool { uid != nil || guid != nil }
}

enum SearchChipRules {

    /// Android's `toggleFilter` plus its `visibleFilters` collapse, as one pure step.
    ///
    /// ```
    /// if any selected chip is from another family:  selection = { tapped }   // wipe, then select
    /// else:                                         selection ^= { tapped }  // plain toggle
    /// ```
    ///
    /// The cross-family branch **discards the whole selection** rather than refusing the tap —
    /// Android's behaviour, copied. It is reachable only programmatically, because the rail has
    /// already collapsed to one family by the time a user could tap another.
    static func toggle(_ filter: SearchFilter,
                       in state: SearchChipState,
                       base: [SearchFilter],
                       scope: SearchContext,
                       restoresOnLastDeselect: Bool = true) -> SearchChipState {
        var selected = state.selected
        if selected.contains(where: { $0.group != filter.group }) {
            selected = [filter]
        } else if selected.contains(filter) {
            selected.remove(filter)
        } else {
            selected.insert(filter)
        }
        return SearchChipState(
            visible: visible(for: selected, base: base, scope: scope,
                             restoresOnLastDeselect: restoresOnLastDeselect,
                             previous: state.visible),
            selected: selected)
    }

    /// The rail's members for a selection: the configured set, or the selected family's.
    ///
    /// **Deselecting the last chip restores the configured set** — plan §7 D5, the one Android
    /// defect this component refuses. Android's View toolkit overwrites its own filter list with
    /// the narrowed one, so after touching Unread once only Unread and Groups ever exist again;
    /// Compose is correct, v5 is correct, and a user who could never reach Photos again without
    /// relaunching is not a behaviour worth copying.
    ///
    /// `restoresOnLastDeselect` is the policy switch that makes Android's version reachable for a
    /// porting team that has to match it exactly — the Users component's precedent, inverted so
    /// the behaviour we want is the default.
    static func visible(for selected: Set<SearchFilter>,
                        base: [SearchFilter],
                        scope: SearchContext,
                        restoresOnLastDeselect: Bool = true,
                        previous: [SearchFilter]? = nil) -> [SearchFilter] {
        let configured = configuredSet(base, scope: scope)
        guard let family = selected.first?.group else {
            // Nothing selected. Restore the configured set — or, with the switch off, keep what
            // the rail already showed, which is Android's permanent narrowing.
            if restoresOnLastDeselect { return configured }
            return previous.map { $0.filter(configured.contains) } ?? configured
        }
        return configured.filter { $0.group == family }
    }

    /// The chips that may exist at all: the configured set, with the conversation chips stripped
    /// when the search is scoped to a user or a group (plan §4 rule 6).
    static func configuredSet(_ base: [SearchFilter], scope: SearchContext) -> [SearchFilter] {
        let base = base.isEmpty ? SearchFilter.defaultOrder : base
        guard scope.isContextual else { return base }
        return base.filter(\.isMessageFilter)
    }

    /// A chip pre-selected at birth — Android's `setInitialSearchFilter`.
    ///
    /// A no-op when the filter is absent from the configured set, and when the set is empty it
    /// first restores the seven defaults, both as Android does.
    static func initial(_ filter: SearchFilter?,
                        base: [SearchFilter],
                        scope: SearchContext) -> SearchChipState {
        let configured = configuredSet(base, scope: scope)
        guard let filter, configured.contains(filter) else {
            return SearchChipState(visible: configured, selected: [])
        }
        return SearchChipState(visible: configured.filter { $0.group == filter.group },
                               selected: [filter])
    }
}
