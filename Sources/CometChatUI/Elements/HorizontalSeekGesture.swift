import SwiftUI
import UIKit

/// A seek strip's drag — the voice note's waveform and the audio card's seek bar — as a UIKit pan
/// that begins only when there is something to seek and the drag starts horizontally.
///
/// A SwiftUI `DragGesture` cannot refuse to begin: installed on a strip inside the message list, it
/// claimed every touch that moved from the strip, so a vertical drag starting there never reached
/// the list's scroll (ENG-57998), the same reason the row's swipe to reply is a UIKit recogniser
/// (`MessageRowGestures.swift`). This pan refuses to begin on a vertical drag, or with nothing to
/// seek, and every other pan in the touch — the list's scroll, the row's swipe to reply — waits for
/// it to fail, so a drag is the strip's only when it can seek and is horizontal, and theirs
/// otherwise. UIKit's strip does the same with `BubbleSeekGestures`, which refuse to begin with
/// nothing to seek (`AudioBubbleView.swift`).
struct HorizontalSeekGesture: UIGestureRecognizerRepresentable {
    /// Whether a drag may seek now; `false`: the pan never begins.
    let seekable: Bool
    /// The touch's x in the strip's own space, as the drag begins and moves.
    let onChanged: (CGFloat) -> Void
    /// The drag ended: `true` when the finger lifted, `false` when the system cancelled it.
    var onEnded: (Bool) -> Void = { _ in }

    /// A drag seeks only on a strip that can seek, and only when it starts more across than up or
    /// down (|dx| > |dy|) — a vertical drag is the list's scroll.
    static func shouldBegin(seekable: Bool, translation: CGPoint) -> Bool {
        seekable && abs(translation.x) > abs(translation.y)
    }

    /// What the pan's action reports, at the touch's x: a pan sends began, changed, ended and
    /// cancelled only.
    func report(_ state: UIGestureRecognizer.State, x: CGFloat) {
        if state == .began || state == .changed {
            onChanged(x)
        } else {
            onEnded(state == .ended)
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var seekable = false

        /// The strip's pan, with this coordinator its delegate.
        func makePan(seekable: Bool) -> UIPanGestureRecognizer {
            self.seekable = seekable
            let pan = UIPanGestureRecognizer()
            pan.delegate = self
            return pan
        }

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            let translation = (recognizer as? UIPanGestureRecognizer)?.translation(in: recognizer.view) ?? .zero
            return HorizontalSeekGesture.shouldBegin(seekable: seekable, translation: translation)
        }

        /// Every other pan in the touch waits for this one to fail: when the strip can seek a
        /// horizontal drag, it is the strip's; otherwise the list scrolls or the row swipes as
        /// anywhere else in the bubble.
        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            other is UIPanGestureRecognizer
        }
    }

    // SwiftUI calls these only when a real touch reaches the strip; each forwards to the members above.

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        context.coordinator.makePan(seekable: seekable)
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
        context.coordinator.seekable = seekable
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        report(recognizer.state, x: context.converter.localLocation.x)
    }
}
