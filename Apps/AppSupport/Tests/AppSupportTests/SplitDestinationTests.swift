import Testing
import UIKit
import SwiftUI
@testable import AppSupport

// A sidebar destination pushed on its own stack — every iPhone (ENG-57548). A new item while one is
// pushed — the Kit's `openChat` from an open chat — gets a screen of its own, as the split's detail
// column gets one per selection: the pushed screen's state is never the previous item's.

/// What the pushed screen drew last: the item its state was made with.
@MainActor
private final class Drawn {
    var item: String?
}

/// The item a stack pushes, set from the test.
@MainActor @Observable
private final class Pushed {
    var item: String?
}

/// A pushed screen whose state is made once, from the item it was created for — as the chat screen
/// makes its list's store from its chat.
private struct ItemScreen: View {
    @State private var made: String
    let drawn: Drawn

    init(item: String, drawn: Drawn) {
        _made = State(initialValue: item)
        self.drawn = drawn
    }

    var body: some View {
        let _ = drawn.item = made
        Text(made)
    }
}

private struct Stack: View {
    @Bindable var pushed: Pushed
    let drawn: Drawn

    var body: some View {
        NavigationStack {
            Color.clear
                .splitDestination(item: $pushed.item, route: { $0 }) { ItemScreen(item: $0, drawn: drawn) }
        }
    }
}

@MainActor
@Suite("Split destination — pushed")
struct SplitDestinationTests {
    /// Lets SwiftUI push and redraw, up to two seconds.
    private func waitFor(_ condition: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(2)
        while !condition(), Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
        return condition()
    }

    @Test("outside a split, a new item while one is pushed gets a new screen, not the pushed one's state")
    func aNewItemWhileOneIsPushedGetsANewScreen() {
        let pushed = Pushed()
        let drawn = Drawn()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = UIHostingController(rootView: Stack(pushed: pushed, drawn: drawn))
        window.isHidden = false
        defer { window.isHidden = true }

        pushed.item = "A"
        #expect(waitFor { drawn.item == "A" }, "the first item was not pushed")
        pushed.item = "B"
        #expect(waitFor { drawn.item == "B" }, "the pushed screen kept the first item's state")
    }
}
