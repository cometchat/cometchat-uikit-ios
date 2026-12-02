import SwiftUI
import UIKit
import CometChatCore

// The row's two gestures (plan §7 `message-list/menu`; bubbles.md §3):
//
// - Long press on the bubble column. Behaviour is Android's — the list builds the menu from its
//   current copy of the message (Compose `CometChatMessageList.kt:888-930`); the feel is v5's two
//   recognisers: at 0.2 s the bubble shrinks to 0.95, at 0.3 s a light haptic and the menu
//   (`CometChatMessageBubble.swift:158-199`).
// - Swipe to reply on the whole row — Compose's `SwipeToReplyWrapper` (`SwipeToReplyModifier.kt:108-243`):
//   the row follows the finger toward the trailing edge up to 72 pt, a reply glyph grows behind
//   it, reaching 72 pt replies once, and letting go snaps back in 200 ms.
//
// Both are UIKit recognisers (`UIGestureRecognizerRepresentable`): a SwiftUI parent gesture
// swallows the bubble's own buttons (traps.md), and a SwiftUI drag cannot refuse to begin on a
// vertical pan, which would steal the list's scrolling. No `.contextMenu`: the menu is the list's
// own overlay, so the long press raises `onMessageLongClick` **and** opens the menu, as on
// Android — the exclusivity `.contextMenu` forces (traps.md) does not arise.

// MARK: - Long press

/// v5's timings (`CometChatMessageBubble.swift:192-199`).
enum MessageLongPressMetrics {
    /// The first recogniser: the bubble shrinks.
    static let pressDuration: TimeInterval = 0.2
    /// The second: the menu. Measured from touch-down.
    static let menuDuration: TimeInterval = 0.3
    static let pressedScale: CGFloat = 0.95
    /// v5 animates the shrink and the release in 0.1 s (`:160-166`).
    static let scaleAnimation: TimeInterval = 0.1
    /// A reaction chip's long press — sooner than the bubble's, so a press on a chip is the chip's
    /// (the reaction list) and never the menu's.
    static let chipPressDuration: TimeInterval = 0.15
}

/// Where the long-pressed bubble is, for the menu to anchor to — its column and its whole row,
/// in global coordinates.
struct MessagePressAnchor: Equatable {
    var column: CGRect
    var row: CGRect

    /// The same anchor where its row is now. The press records where the row was; a keyboard that
    /// goes while the menu comes up moves the row afterwards, and the lifted bubble must leave from —
    /// and return to — where the row is, not where it was pressed (ENG-57991). The column keeps its
    /// place inside the row. `nil` — the row has reported nothing since — leaves the anchor alone.
    func following(row current: CGRect?) -> MessagePressAnchor {
        guard let current, current != row else { return self }
        return MessagePressAnchor(column: column.offsetBy(dx: current.minX - row.minX, dy: current.minY - row.minY),
                                  row: current)
    }
}

/// Frames recorded outside SwiftUI state, so tracking them never re-renders a row.
@MainActor
final class MessagePressFrames {
    var column: CGRect = .zero
    var row: CGRect = .zero
    /// The bubble column inside its row (``MessageRowSpace``): the same wherever the list has scrolled to.
    var columnInRow: CGRect?

    /// The row's frame on screen, placed around a column measured just now. A row's global frame is
    /// reported when its layout changes, not when the list scrolls, so `row` can be where the row *was*;
    /// the pressed column is measured at the press. The row's size and the column's place inside it do
    /// not change with scrolling, so the row is put back around the column (ENG-57991: the lifted bubble
    /// flew to a slot the menu had laid out around the column, from a row a scroll behind it).
    func row(around column: CGRect) -> CGRect {
        guard let columnInRow else { return row }
        return CGRect(x: column.minX - columnInRow.minX, y: column.minY - columnInRow.minY,
                      width: row.width, height: row.height)
    }
}

/// The row's own coordinate space, for the bubble column to say where it sits in its row.
enum MessageRowSpace {
    static let name = "cometchat.messageList.row"
}

private struct MessagePressFramesKey: EnvironmentKey {
    static let defaultValue: MessagePressFrames? = nil
}

extension EnvironmentValues {
    /// The enclosing row's frames, for its bubble column to add its own place to.
    var messagePressFrames: MessagePressFrames? {
        get { self[MessagePressFramesKey.self] }
        set { self[MessagePressFramesKey.self] = newValue }
    }
}

/// The bubble column's frames: on screen, and inside its row.
struct MessageColumnFrames: Equatable {
    var global: CGRect
    var inRow: CGRect
}

/// A message row with its gestures: the bubble column's long press (handed down to `MessageRow`,
/// which applies it to the column) and swipe to reply on the whole row. Tracks the row's frame so
/// the menu can redraw the row where it was.
struct MessageRowInteractions<Row: View>: View {
    /// `nil`: the row has no long press.
    let onLongPress: ((MessagePressAnchor) -> Void)?
    let swipeEnabled: Bool
    let onSwipeToReply: () -> Void
    let row: (((CGRect) -> Void)?) -> Row
    @State private var frames = MessagePressFrames()

    var body: some View {
        let press: ((CGRect) -> Void)? = onLongPress.map { handler in
            { [frames] column in handler(MessagePressAnchor(column: column, row: frames.row(around: column))) }
        }
        row(press)
            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { frames.row = $0 }
            .coordinateSpace(.named(MessageRowSpace.name))
            .environment(\.messagePressFrames, frames)
            .modifier(SwipeToReplyModifier(enabled: swipeEnabled, onReply: onSwipeToReply))
            .modifier(MenuAccessibilityAction(open: onLongPress.map { handler in
                // No bubble was pressed: the menu anchors to the row, inset as the row insets its column.
                { [frames] in
                    handler(MessagePressAnchor(
                        column: frames.row.insetBy(dx: MessageRowMetrics.rowHorizontal, dy: MessageRowMetrics.rowVertical),
                        row: frames.row))
                }
            }))
    }
}

/// The menu as a VoiceOver action on the row — the long press's only non-gesture route.
private struct MenuAccessibilityAction: ViewModifier {
    let open: (() -> Void)?
    func body(content: Content) -> some View {
        if let open {
            content.accessibilityAction(named: Text(CometChatStrings.messageOptionsAction), open)
        } else {
            content
        }
    }
}

/// The bubble column's long press. `nil` action: no gesture at all — an action, call or agentic
/// row, or any row in an agent chat (Compose `MessageListItem.kt:424-425`).
struct MessageBubblePress: ViewModifier {
    let action: ((CGRect) -> Void)?
    @State private var pressed = false
    @State private var frames = MessagePressFrames()
    @Environment(\.messagePressFrames) private var rowFrames

    func body(content: Content) -> some View {
        if let action {
            content
                .onGeometryChange(for: MessageColumnFrames.self, of: {
                    MessageColumnFrames(global: $0.frame(in: .global), inRow: $0.frame(in: .named(MessageRowSpace.name)))
                }) { column in
                    frames.column = column.global
                    rowFrames?.columnInRow = column.inRow
                }
                .scaleEffect(pressed ? MessageLongPressMetrics.pressedScale : 1)
                .animation(.easeInOut(duration: MessageLongPressMetrics.scaleAnimation), value: pressed)
                .gesture(BubbleLongPressGesture(onPressChanged: { pressed = $0 },
                                                onLongPress: { action(frames.column) }))
        } else {
            content
        }
    }
}

/// One `UILongPressGestureRecognizer` at 0.2 s standing in for v5's pair: it shrinks the bubble
/// when it begins and opens the menu 0.1 s later if the finger is still down.
struct BubbleLongPressGesture: UIGestureRecognizerRepresentable {
    let onPressChanged: (Bool) -> Void
    let onLongPress: () -> Void

    final class Coordinator {
        var pending: Task<Void, Never>?
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = MessageLongPressMetrics.pressDuration
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began:
            onPressChanged(true)
            let delay = MessageLongPressMetrics.menuDuration - MessageLongPressMetrics.pressDuration
            let fire = onLongPress
            context.coordinator.pending = Task { @MainActor in
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled else { return }
                // v5: a light impact as the menu opens (`CometChatMessageBubble.swift:172-175`).
                let haptic = UIImpactFeedbackGenerator(style: .light)
                haptic.prepare()
                haptic.impactOccurred()
                fire()
            }
        case .ended, .cancelled, .failed:
            context.coordinator.pending?.cancel()
            context.coordinator.pending = nil
            onPressChanged(false)
        default:
            break
        }
    }
}

// MARK: - Swipe to reply

/// Compose's `SwipeToReplyConfig` defaults (`SwipeToReplyModifier.kt:48-52`).
enum SwipeToReplyMetrics {
    /// The distance that replies — and the furthest the row follows the finger.
    static let threshold: CGFloat = 72
    static let iconSize: CGFloat = 24
    /// The glyph's distance from the row's leading edge.
    static let iconMargin: CGFloat = 16
    /// The circle behind the glyph at full progress: 0.85 × the icon (`:139`).
    static let maxCircleRadius: CGFloat = iconSize * 0.85
    /// The snap back (`:169-172`): 200 ms, Compose's default `FastOutSlowInEasing`.
    static let snapBack = Animation.timingCurve(0.4, 0, 0.2, 1, duration: 0.2)
    /// The strip along the leading screen edge that belongs to the system's back swipe: UIKit's
    /// edge pan starts there (about 20 pt), so a drag that began inside it is not a reply. The row's
    /// own pan began the same drag first and the back swipe never got it, so on a screen that hides
    /// the navigation bar a group chat's incoming rows, which sit under the edge, could not be left
    /// by swiping back (ENG-40950).
    static let systemBackSwipeEdge: CGFloat = 24
}

/// The swipe's arithmetic, apart from the gesture so it is testable: the finger's travel toward the
/// trailing edge, clamped to `0…threshold` (Compose `SwipeToReplyModifier.kt:189-212`).
enum SwipeToReplyTracking {
    /// The row's offset for a screen-space translation: toward the trailing edge only, never past
    /// the threshold.
    static func offset(translation: CGFloat, isRTL: Bool) -> CGFloat {
        min(max(isRTL ? -translation : translation, 0), SwipeToReplyMetrics.threshold)
    }

    /// Whether a drag that began at `startX` (from the container's left edge), in a container
    /// `containerWidth` wide, is the system's back swipe and not a reply. The zone is the leading
    /// edge, so in a right-to-left layout it is the right one.
    static func startsInSystemBackSwipeEdge(startX: CGFloat, containerWidth: CGFloat, isRTL: Bool) -> Bool {
        let fromLeadingEdge = isRTL ? containerWidth - startX : startX
        return fromLeadingEdge < SwipeToReplyMetrics.systemBackSwipeEdge
    }

    /// 0…1 — how far the glyph has grown.
    static func progress(offset: CGFloat) -> CGFloat {
        min(max(offset / SwipeToReplyMetrics.threshold, 0), 1)
    }

    /// Replies once per swipe, when the offset first reaches the threshold (`:207-211`).
    static func shouldReply(offset: CGFloat, alreadyTriggered: Bool) -> Bool {
        offset >= SwipeToReplyMetrics.threshold && !alreadyTriggered
    }
}

/// Swipe to reply on a row. Off: the row as it is (`SwipeToReplyModifier.kt:122-128`).
struct SwipeToReplyModifier: ViewModifier {
    let enabled: Bool
    let onReply: () -> Void
    @State private var offset: CGFloat = 0
    @State private var triggered = false
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        if enabled {
            content
                // `offset` is toward the trailing edge; `.offset(x:)` does not mirror, so RTL flips it.
                .offset(x: layoutDirection == .rightToLeft ? -offset : offset)
                .background(alignment: .leading) { indicator }
                .gesture(HorizontalSwipeGesture(
                    isRTL: layoutDirection == .rightToLeft,
                    onChanged: { translation in
                        offset = SwipeToReplyTracking.offset(translation: translation,
                                                             isRTL: layoutDirection == .rightToLeft)
                        if SwipeToReplyTracking.shouldReply(offset: offset, alreadyTriggered: triggered) {
                            triggered = true
                            onReply()
                        }
                    },
                    onEnded: {
                        withAnimation(SwipeToReplyMetrics.snapBack) { offset = 0 }
                        triggered = false
                    }))
        } else {
            content
        }
    }

    /// The growing circle and the reply glyph behind the row (`SwipeToReplyModifier.kt:248-290`):
    /// Compose's `neutralColor300` circle and `iconTintSecondary` glyph; the glyph is v5's reply
    /// symbol (`AssetConstants.reply`), as v5 draws no indicator.
    @ViewBuilder private var indicator: some View {
        let progress = SwipeToReplyTracking.progress(offset: offset)
        if progress > 0 {
            let c = theme.colors(for: colorScheme)
            ZStack {
                Circle()
                    .fill(c.neutral300.opacity(progress))
                    .frame(width: SwipeToReplyMetrics.maxCircleRadius * 2 * progress,
                           height: SwipeToReplyMetrics.maxCircleRadius * 2 * progress)
                Image(systemName: "arrowshape.turn.up.left")
                    .resizable().scaledToFit()
                    .foregroundStyle(c.iconTintSecondary)
                    .frame(width: SwipeToReplyMetrics.iconSize, height: SwipeToReplyMetrics.iconSize)
                    .opacity(progress)
            }
            .frame(width: SwipeToReplyMetrics.iconSize, height: SwipeToReplyMetrics.iconSize)
            .padding(.leading, SwipeToReplyMetrics.iconMargin)
            .accessibilityHidden(true)
        }
    }
}

/// A pan that begins only when it is horizontal and toward the trailing edge, so a vertical drag
/// stays the list's scroll — Compose's `detectHorizontalDragGestures`, which claims only past the
/// horizontal touch slop.
struct HorizontalSwipeGesture: UIGestureRecognizerRepresentable {
    let isRTL: Bool
    /// The translation along x, in screen points.
    let onChanged: (CGFloat) -> Void
    let onEnded: () -> Void

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var isRTL = false
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return false }
            // The leading edge of what the row sits in is the system's back swipe: leave a drag that
            // began there to it. Measured in the row's own view — a full-width row of the list — so a
            // list in the iPad split's detail column has its edge at the column's, not the window's.
            if let view = pan.view {
                let startX = pan.location(in: view).x - pan.translation(in: view).x
                if SwipeToReplyTracking.startsInSystemBackSwipeEdge(startX: startX, containerWidth: view.bounds.width,
                                                                    isRTL: isRTL) { return false }
            }
            let v = pan.velocity(in: pan.view)
            return abs(v.x) > abs(v.y) && (isRTL ? v.x < 0 : v.x > 0)
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        context.coordinator.isRTL = isRTL
        pan.delegate = context.coordinator
        return pan
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
        context.coordinator.isRTL = isRTL
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed:
            onChanged(recognizer.translation(in: recognizer.view).x)
        case .ended, .cancelled, .failed:
            onEnded()
        default:
            break
        }
    }
}

// MARK: - Tap

/// The row's tap — Compose's `combinedClickable(onClick = { onMessageClick?.invoke(message) })` on
/// the whole bubble row (`MessageListItem.kt:343-346`). A parent tap gesture, so the bubble's own
/// buttons (play, download, Join, a poll option, a reaction chip) keep their taps, as Compose's child
/// clickables win. `nil`: no gesture at all.
struct MessageClickModifier: ViewModifier {
    let action: (() -> Void)?

    func body(content: Content) -> some View {
        if let action {
            content.onTapGesture(perform: action)
        } else {
            content
        }
    }
}

// MARK: - The row's fallback description

/// Compose's row description, applied only where the row's own `.combine` produces no label
/// (`MessageListContent.rowView`). `nil` leaves the combined label alone: it names the bubble's
/// text, which says more than Compose's `"<direction> message from <name>"`
/// (`MessageListItem.kt:271-278`, `:351`).
struct MessageRowFallbackLabel: ViewModifier {
    let label: String?

    func body(content: Content) -> some View {
        if let label {
            content.accessibilityLabel(label)
        } else {
            content
        }
    }
}
