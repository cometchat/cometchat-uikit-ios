import SwiftUI
import UIKit

// iPad: what the home opens goes to the split's detail column — v5's master app's
// `splitScreenCallBack` (`HomeScreenViewController.swift`, its ~10 call sites, 0ae93423b). Each
// app's sidebar destinations ask the split first and push on their own stack only when there is
// none — every iPhone, and pushes made inside the detail column itself (a chat's thread, details).
// The screens a route names are the app's own, so the route type is the app's too.

// MARK: - UIKit

extension UINavigationController {
    /// Shows `detail` beside the home on an iPad split (``AppSplitViewController/show(detail:)``),
    /// or pushes it on this stack.
    public func showDetail(_ detail: UIViewController) {
        if let split = splitViewController as? AppSplitViewController {
            split.show(detail: detail)
        } else {
            pushViewController(detail, animated: true)
        }
    }
}

// MARK: - SwiftUI

extension View {
    /// Inside an ``AppSplitView``: the routes this view's ``splitDestination(item:route:destination:)``
    /// choose go to `open` — the home sets the split's selection with it.
    public func splitDetail<Route: Hashable>(open: @escaping @MainActor (Route) -> Void) -> some View {
        environment(\.splitDetailOpener, SplitDetailOpener(open))
    }

    /// A sidebar destination: in the split's detail column on iPad (`route`), pushed on this stack
    /// elsewhere (`destination`).
    public func splitDestination<Item: Hashable, Route: Hashable, Destination: View>(
        item: Binding<Item?>,
        route: @escaping (Item) -> Route,
        @ViewBuilder destination: @escaping (Item) -> Destination
    ) -> some View {
        modifier(SplitDestination(item: item, route: route, destination: destination))
    }
}

extension EnvironmentValues {
    /// What ``View/splitDetail(open:)`` set; `nil` outside a split.
    @Entry var splitDetailOpener: SplitDetailOpener?
}

/// The split's `open`, for the one route type it was given.
struct SplitDetailOpener {
    private let route: ObjectIdentifier
    private let open: @MainActor (AnyHashable) -> Void

    init<Route: Hashable>(_ open: @escaping @MainActor (Route) -> Void) {
        route = ObjectIdentifier(Route.self)
        self.open = { if let chosen = $0.base as? Route { open(chosen) } }
    }

    /// Whether it opens `Route` — a destination of another route type pushes instead.
    func opens<Route: Hashable>(_: Route.Type) -> Bool { route == ObjectIdentifier(Route.self) }

    @MainActor func callAsFunction<Route: Hashable>(_ chosen: Route) { open(AnyHashable(chosen)) }
}

struct SplitDestination<Item: Hashable, Route: Hashable, Destination: View>: ViewModifier {
    @Binding var item: Item?
    let route: (Item) -> Route
    let destination: (Item) -> Destination
    @Environment(\.splitDetailOpener) private var opener

    func body(content: Content) -> some View {
        if let open = Self.split(opener) {
            // The choice goes to the detail column; the sidebar's own stack stays where it is.
            content.onChange(of: item) { _, chosen in
                guard let chosen else { return }
                open(route(chosen))
                item = nil
            }
        } else {
            // A screen per item, as the split's detail column has per selection (`AppSplitView`). A
            // new item while one is pushed — the Kit's `openChat` from an open chat — otherwise
            // updates the pushed screen in place, and its state stays the old item's: the chat's
            // list kept the old chat's messages under the new header (ENG-57548).
            content.navigationDestination(item: $item) { destination($0).id($0) }
        }
    }

    /// The split's opener when it opens this destination's routes; `nil` pushes.
    static func split(_ opener: SplitDetailOpener?) -> SplitDetailOpener? {
        opener.flatMap { $0.opens(Route.self) ? $0 : nil }
    }
}
