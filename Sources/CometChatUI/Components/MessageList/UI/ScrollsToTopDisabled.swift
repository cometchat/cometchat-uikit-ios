import SwiftUI
import UIKit

// A chat does not return to its top (ENG-58002).
//
// A tap on the status bar scrolls the screen's scroll view to its top: every `UIScrollView` is
// born with `scrollsToTop` on. That is right for Conversations, Users and Groups, whose top is
// where a reader starts. A chat starts at its newest row, at the bottom: a tap above the header,
// which the chat screens host full-bleed under the status bar, took the list towards its oldest
// rows, and the bottom pin (`MessageListBottomPin`) then put it back. The UIKit toolkit's table
// opts out the same way (`MessageListTableView`).
//
// SwiftUI has no modifier for it, so this reaches the `UIScrollView` behind the list's
// `ScrollView` — the system's own property, no third-party introspection. It reaches it from
// inside: SwiftUI hosts a scroll view's content in the `UIScrollView`, so a view in the content
// has the scroll view above it, and no other scroll view is ever looked at.

/// Turns off the system's scroll-to-top on the `ScrollView` whose content it is in — applied as a
/// background of that content. Anywhere else it does nothing.
struct ScrollsToTopDisabled: UIViewRepresentable {
    func makeUIView(context: Context) -> Probe { Probe() }
    func updateUIView(_ probe: Probe, context: Context) { probe.setNeedsLayout() }

    /// An invisible view in a scroll view's content. It looks up its superviews only, and waits
    /// while none of them is a scroll view.
    final class Probe: UIView {
        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            isAccessibilityElement = false
        }

        required init?(coder: NSCoder) {
            super.init(coder: coder)
            isUserInteractionEnabled = false
            isAccessibilityElement = false
        }

        /// The nearest scroll view above this view.
        var enclosingScrollView: UIScrollView? {
            var ancestor = superview
            while let view = ancestor {
                if let scroll = view as? UIScrollView { return scroll }
                ancestor = view.superview
            }
            return nil
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            optOut()
        }

        /// …and on every layout after: the content may join its scroll view after this view joined
        /// the content, and SwiftUI may replace the scroll view.
        override func layoutSubviews() {
            super.layoutSubviews()
            optOut()
        }

        private func optOut() {
            guard window != nil else { return }
            enclosingScrollView?.scrollsToTop = false
        }
    }
}
