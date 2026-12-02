import SwiftUI
#if canImport(CometChatUI)
import CometChatUI
#endif

// Where the share sheet comes up (WS-13 K1s, K3). Compact width: the sheet it always was, presented
// here. Regular width — iPad, beside a sidebar or full screen: a popover on the source view that asked
// (`cometChatShareSource(_:)`, the pure layer), as the UIKit toolkit's popover points at the bubble
// or the button. Before, every SwiftUI share was a `.sheet`, which on iPad is a form sheet holding
// the activity view.

extension View {
    /// The share sheet for `item`: a popover on the source `source(item)` names on a regular width,
    /// a sheet otherwise — and a sheet whenever the item names no source.
    func cometChatShare<Item: Identifiable, Sheet: View>(
        item: Binding<Item?>,
        source: @escaping (Item) -> String?,
        @ViewBuilder content: @escaping (Item) -> Sheet
    ) -> some View {
        modifier(ShareSheetPresentation(item: item, source: source, sheet: content))
    }
}

struct ShareSheetPresentation<Item: Identifiable, Sheet: View>: ViewModifier {
    @Binding var item: Item?
    let source: (Item) -> String?
    let sheet: (Item) -> Sheet
    @Environment(\.horizontalSizeClass) private var sizeClass

    func body(content: Content) -> some View {
        let regular = sizeClass == .regular
        let item = $item
        let source = source, sheet = sheet
        content
            .environment(\.cometChatSharePresenter, regular ? CometChatSharePresenter(
                presenting: Binding(get: { item.wrappedValue.flatMap(source) },
                                    set: { if $0 == nil { item.wrappedValue = nil } }),
                content: { AnyView(item.wrappedValue.map(sheet)) }) : nil)
            .sheet(item: Binding(get: { Self.sheetItem(item.wrappedValue, regular: regular, source: source) },
                                 set: { item.wrappedValue = $0 })) { sheet($0) }
    }

    /// What the sheet shows: everything on a compact width; on a regular one only an item with no
    /// source to hang a popover on.
    static func sheetItem(_ item: Item?, regular: Bool, source: (Item) -> String?) -> Item? {
        guard let item else { return nil }
        return regular && source(item) != nil ? nil : item
    }
}
