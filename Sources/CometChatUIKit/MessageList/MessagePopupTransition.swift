import UIKit

/// The long-press menu's motion, as Apple Messages on iOS 26 moves its own (ENG-57989 R1, ENG-57992):
/// the page dims, the bubble springs from its row to its place in the menu and lifts slightly, the
/// quick-reactions bar grows out of the bubble's side with its emojis popping in one after another
/// from that corner outward, and the option card rises in under the bubble a little after the bar.
/// Dismissing plays it back: the emojis fade in reverse order while the bar shrinks into its corner,
/// the card drops away, the bubble settles back into its row and the dim fades.
///
/// Every part is a spring of 0.35 s at a damping ratio of 0.8, each with its own delay — the numbers
/// the SwiftUI menu uses (R5). Under Reduce Motion the whole menu only fades in and out.
///
/// The parts are moved by `transform` and `alpha` only, never by frame, so a layout pass in the
/// middle of the motion (a page change, a rotation) cannot fight it.
@MainActor
final class MessagePopupTransition: NSObject, UIViewControllerAnimatedTransitioning {

    enum Direction: Sendable { case present, dismiss }

    /// When the parts move.
    enum Timing {
        /// Each part's spring.
        static let duration: TimeInterval = 0.35
        static let dampingRatio: CGFloat = 0.8
        /// The bar follows the bubble by 40 ms.
        static let barDelay: TimeInterval = 0.04
        /// Each emoji follows the one nearer the bubble's corner by 25 ms.
        static let emojiStagger: TimeInterval = 0.025
        /// The card follows the bubble by 80 ms.
        static let cardDelay: TimeInterval = 0.08
        /// The fade that replaces the motion under Reduce Motion.
        static let reducedMotionDuration: TimeInterval = 0.25
    }

    /// How far the parts move.
    enum Motion {
        /// The bubble's lift while the menu is up.
        static let lift: CGFloat = 1.03
        /// The bar's scale before it grows and after it shrinks.
        static let barScale: CGFloat = 0.2
        /// Each emoji's scale before it pops in and after it fades.
        static let emojiScale: CGFloat = 0.5
        /// How far below its place the card starts, and drops back to.
        static let cardRise: CGFloat = 30
    }

    /// One part of the menu. An emoji is counted from the bubble's corner outward.
    enum Part: Hashable, Sendable { case dim, bubble, bar, emoji(Int), card }

    /// A part and when it starts moving.
    struct Step: Equatable, Sendable {
        let part: Part
        let delay: TimeInterval
    }

    let direction: Direction
    let reduceMotion: Bool
    /// The animators of the running transition, one per step.
    private(set) var animators: [UIViewPropertyAnimator] = []

    init(_ direction: Direction, reduceMotion: Bool = UIAccessibility.isReduceMotionEnabled) {
        self.direction = direction
        self.reduceMotion = reduceMotion
    }

    /// The steps for a menu with `emojiCount` emojis in its bar (0 with no bar).
    ///
    /// Presenting: the dim and the bubble at once, the bar 40 ms later with its emojis 25 ms apart,
    /// the card 80 ms after the bubble. Dismissing: the dim, the bubble and the card at once, the
    /// emojis in reverse order 25 ms apart, the bar 40 ms in.
    static func steps(_ direction: Direction, emojiCount: Int, hasBar: Bool) -> [Step] {
        var steps = [Step(part: .dim, delay: 0), Step(part: .bubble, delay: 0)]
        if hasBar {
            steps.append(Step(part: .bar, delay: Timing.barDelay))
            for index in 0..<emojiCount {
                let order = direction == .present ? index : emojiCount - 1 - index
                let start = direction == .present ? Timing.barDelay : 0
                steps.append(Step(part: .emoji(index), delay: start + Double(order) * Timing.emojiStagger))
            }
        }
        steps.append(Step(part: .card, delay: direction == .present ? Timing.cardDelay : 0))
        return steps
    }

    /// How long the steps take from the first start to the last spring's end.
    static func totalDuration(of steps: [Step]) -> TimeInterval {
        (steps.map(\.delay).max() ?? 0) + Timing.duration
    }

    func transitionDuration(using context: (any UIViewControllerContextTransitioning)?) -> TimeInterval {
        guard !reduceMotion else { return Timing.reducedMotionDuration }
        let key: UITransitionContextViewControllerKey = direction == .present ? .to : .from
        let popup = context?.viewController(forKey: key) as? MessagePopupViewController
        return Self.totalDuration(of: Self.steps(direction, emojiCount: popup?.quickReactions?.count ?? 0,
                                                 hasBar: popup?.quickReactions != nil))
    }

    func animateTransition(using context: any UIViewControllerContextTransitioning) {
        let key: UITransitionContextViewControllerKey = direction == .present ? .to : .from
        guard let popup = context.viewController(forKey: key) as? MessagePopupViewController else {
            context.completeTransition(!context.transitionWasCancelled)
            return
        }
        if direction == .present {
            popup.view.frame = context.finalFrame(for: popup)
            context.containerView.addSubview(popup.view)
            popup.view.layoutIfNeeded()
        }
        let dismissing = direction == .dismiss
        let finish = {
            if dismissing {
                // The row comes back in the frame the copy goes in, so the bubble is never on
                // screen twice and never missing.
                popup.restoreSource()
                popup.view.removeFromSuperview()
            }
            context.completeTransition(!context.transitionWasCancelled)
        }
        if !context.isAnimated {
            finish()
        } else if reduceMotion {
            fade(popup, finish)
        } else {
            spring(popup, finish)
        }
    }

    /// Reduce Motion: every part at rest, the whole menu fading in or out.
    private func fade(_ popup: MessagePopupViewController, _ finish: @escaping () -> Void) {
        let showing = direction == .present
        if showing { popup.view.alpha = 0 }
        let animator = UIViewPropertyAnimator(duration: Timing.reducedMotionDuration, curve: .easeInOut) {
            popup.view.alpha = showing ? 1 : 0
        }
        animator.addCompletion { _ in finish() }
        animators = [animator]
        animator.startAnimation()
    }

    /// One spring per part, each started after its step's delay; the transition ends with the last.
    private func spring(_ popup: MessagePopupViewController, _ finish: @escaping () -> Void) {
        let steps = Self.steps(direction, emojiCount: popup.emojiButtonsFromCorner.count,
                               hasBar: popup.quickReactions != nil)
        let showing = direction == .present
        if showing {
            for step in steps { Self.apply(step.part, shown: false, in: popup) }
        }
        let countdown = Countdown(steps.count, then: finish)
        animators = steps.map { step in
            let animator = UIViewPropertyAnimator(
                duration: Timing.duration, timingParameters: UISpringTimingParameters(dampingRatio: Timing.dampingRatio))
            animator.addAnimations { Self.apply(step.part, shown: showing, in: popup) }
            animator.addCompletion { _ in countdown.tick() }
            return animator
        }
        for (animator, step) in zip(animators, steps) {
            animator.startAnimation(afterDelay: step.delay)
        }
    }

    /// One part with the menu up (`shown`) or away.
    static func apply(_ part: Part, shown: Bool, in popup: MessagePopupViewController) {
        switch part {
        case .dim:
            popup.backdrop.alpha = shown ? 1 : 0
        case .bubble:
            popup.snapshot?.transform = shown ? popup.liftTransform : popup.sourceTransform
        case .bar:
            popup.reactionsBar.alpha = shown ? 1 : 0
            popup.reactionsBar.transform = shown ? .identity
                : CGAffineTransform(scaleX: Motion.barScale, y: Motion.barScale)
        case .emoji(let index):
            let emoji = popup.emojiButtonsFromCorner[index]
            emoji.alpha = shown ? 1 : 0
            emoji.transform = shown ? .identity : CGAffineTransform(scaleX: Motion.emojiScale, y: Motion.emojiScale)
        case .card:
            popup.cardContainer.alpha = shown ? 1 : 0
            popup.cardContainer.transform = shown ? .identity : CGAffineTransform(translationX: 0, y: Motion.cardRise)
        }
    }

    /// Test seam: ends every running animator at its end values, so its completions run now — a unit
    /// test host never plays an animation to its end.
    func finishForTesting() {
        for animator in animators where animator.state == .active {
            animator.stopAnimation(false)
            animator.finishAnimation(at: .end)
        }
    }
}

/// Runs its action once `count` ticks have come in.
@MainActor
private final class Countdown {
    private var left: Int
    private let action: () -> Void

    init(_ count: Int, then action: @escaping () -> Void) {
        left = count
        self.action = action
    }

    func tick() {
        left -= 1
        if left == 0 { action() }
    }
}
