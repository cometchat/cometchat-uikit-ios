import SwiftUI

/// Scope buttons for a list's search field: titles shown under the field, in the navigation bar, and
/// the index of the selected one.
///
/// SwiftUI's own `searchScopes` applies only to `.searchable`, and the Kit's lists put a
/// `UISearchController` of their own on the screen's navigation item instead (ENG-57716). These are
/// that controller's scope bar (`UISearchBar.scopeButtonTitles`), so the buttons are bar chrome: the
/// rows scroll under the field and the buttons with the bar's soft edge, and the large title stays
/// sharp. A view laid out under the bar (`safeAreaBar`) would blur that title.
///
/// The buttons show while the field is idle and while it is searched: they are part of the screen,
/// not a filter of an active search. The Kit only shows them and reports the selection; what a
/// selection means is the integrator's (a New Chat screen shows Users or Groups).
public struct CometChatSearchScopes {
    /// The buttons' titles, in order. Empty shows no scope bar.
    public var titles: [String]
    /// The selected button's index into `titles`. A tap writes it; setting it moves the highlight.
    public var selection: Binding<Int>

    public init(titles: [String], selection: Binding<Int>) {
        self.titles = titles
        self.selection = selection
    }

    /// The index the bar shows: `selection` clamped to `titles`, or `nil` when there are no titles.
    var shownIndex: Int? {
        titles.isEmpty ? nil : min(max(selection.wrappedValue, 0), titles.count - 1)
    }
}

extension EnvironmentValues {
    /// The scope buttons of the list search fields in this subtree; `nil` shows none.
    @Entry public var cometChatSearchScopes: CometChatSearchScopes? = nil
}

extension View {
    /// Gives the search field of the lists in this subtree (Users, Groups, Group Members) scope
    /// buttons in the navigation bar, under the field.
    ///
    /// ```swift
    /// @State private var page = 0
    ///
    /// var body: some View {
    ///     NavigationStack {
    ///         CometChatUsers()
    ///             .cometChatSearchScopes(["Users", "Groups"], selection: $page)
    ///     }
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - titles: the buttons' titles, in order (the system reverses them right to left). Empty shows
    ///     no scope bar.
    ///   - selection: the selected button's index. A tap writes it; setting it moves the highlight.
    ///     An index outside `titles` shows the nearest button.
    public func cometChatSearchScopes(_ titles: [String], selection: Binding<Int>) -> some View {
        environment(\.cometChatSearchScopes, CometChatSearchScopes(titles: titles, selection: selection))
    }
}
