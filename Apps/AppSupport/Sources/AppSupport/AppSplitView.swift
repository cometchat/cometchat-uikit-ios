import SwiftUI

// The SwiftUI apps' iPad layout — the UIKit apps' `AppSplitViewController` in `NavigationSplitView`,
// which collapses by itself: the home in the sidebar, what it opens in the detail column beside it,
// the welcome screen there until then (v5's master app, `SplitScreenViewController.swift`, 0ae93423b).
// On a compact width the detail is shown over the home, and leaving it clears the selection.

extension EnvironmentValues {
    /// Whether a detail screen shows its back button: inside an ``AppSplitView``, only once the
    /// split has collapsed (v5 hides the chat header's back beside the sidebar, `:24-36`). Outside
    /// one — every iPhone screen — it does.
    @Entry public var appSplitShowsBack: Bool = true
}

/// The split. Make it a root: inside a `NavigationStack` a collapsed `NavigationSplitView` shows
/// nothing.
public struct AppSplitView<Item: Hashable, Sidebar: View, Detail: View>: View {
    @Binding private var selection: Item?
    private let sidebar: Sidebar
    private let detail: (Item) -> Detail
    @Environment(\.horizontalSizeClass) private var sizeClass

    /// - Parameters:
    ///   - selection: what the detail column shows; `nil` shows the welcome screen.
    ///   - detail: the screen for a selection, in its own `NavigationStack` — a new one per selection.
    public init(selection: Binding<Item?>,
                @ViewBuilder sidebar: () -> Sidebar,
                @ViewBuilder detail: @escaping (Item) -> Detail) {
        _selection = selection
        self.sidebar = sidebar()
        self.detail = detail
    }

    public var body: some View {
        NavigationSplitView(preferredCompactColumn: Binding(
            get: { Self.compactColumn(for: selection) },
            set: { if Self.leavesDetail($0, sizeClass: sizeClass) { selection = nil } })) {
            sidebar
        } detail: {
            if let selection {
                NavigationStack { detail(selection) }
                    .id(selection)
            } else {
                ConversationsWelcomeView()
            }
        }
        // v5's `.oneBesideSecondary`: the sidebar beside the detail, never over it.
        .navigationSplitViewStyle(.balanced)
        .environment(\.appSplitShowsBack, sizeClass == .compact)
    }

    /// The column a collapsed split shows: the detail while something is selected, else the home.
    static func compactColumn(for selection: Item?) -> NavigationSplitViewColumn {
        selection == nil ? .sidebar : .detail
    }

    /// Whether the split moving its compact column to `column` means the detail was left — back
    /// from the detail's root while collapsed. Only then: beside the sidebar the split writes
    /// `.sidebar` too, whenever the detail column's own stack pops (a thread, details pushed over
    /// the chat), and emptying the column there dropped the screen underneath (ENG-57546).
    static func leavesDetail(_ column: NavigationSplitViewColumn, sizeClass: UserInterfaceSizeClass?) -> Bool {
        column == .sidebar && sizeClass == .compact
    }
}
