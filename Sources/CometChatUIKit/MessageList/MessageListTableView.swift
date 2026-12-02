import UIKit

/// The message list's table, anchored to the bottom as a chat is.
///
/// v5 inverted its table (`CometChatMessageList.swift:39`, a `-1` y-scale), which kept the newest
/// row at the bottom for free; v6 dropped the inversion (`CometChatMessageList.swift`), and Android
/// anchors with layout gravity (`cometchat_message_list.xml:152-176`, a `wrap_content`
/// `RecyclerView` in a `gravity="bottom"` layout) and keeps the list above the composer. Here the
/// rows scroll under the header and the composer, whose heights reach the table as safe area, so
/// the table keeps two rules itself, on every layout pass:
///
/// * **A short list rests at the bottom.** Rows fewer than a screen get a top content inset that
///   fills the gap, so they sit on the composer, not under the header (QA bug bash 1, bug 12).
/// * **A reader at the bottom stays there.** When the visible height or the insets change — the
///   composer grows by a reply preview or its toolbar, the keyboard comes up, a short list's
///   padding shrinks as it fills — a table that was resting at the bottom is put back there (bug 7).
///   A reader scrolled up, or one dragging, is never moved.
/// * **…and when the rows grow under them.** The newest row grows in place — an image replacing its
///   placeholder, a reaction chip arriving under the bubble — and a table resting at the bottom keeps
///   the grown row's bottom on the composer, as v5's inverted table did for free (ENG-40643,
///   ENG-40649). Measured afterwards, the grown row would read as "scrolled up", and the next
///   composer or keyboard change would leave the newest row behind it. Where a new row or a jump
///   lands is still the list's own rules' (`afterMessagesUpdate`): a jump or an older page moves the
///   offset, which measures the table off the bottom.
///
/// * **…and when the rows above it shrink.** Rows above the viewport measured shorter than their
///   estimates shrink the content; UIKit pulls the offset in with an animation, which a table
///   resting at the bottom takes without one (`setContentOffset(_:animated:)`, ENG-58515).
///
/// `isPinnedToBottom` follows the offset only while the viewport and the content it was measured
/// against hold; a layout that changes either decides with the previous answer, then measures again.
final class MessageListTableView: UITableView {

    /// What a reader's view of the rows is bounded by — and the rows' height, which a row growing in
    /// place changes.
    private struct Viewport: Equatable {
        var height: CGFloat
        var insetTop: CGFloat
        var insetBottom: CGFloat
        var contentHeight: CGFloat
    }

    /// Whether the newest row rests at the bottom of what a reader sees.
    private(set) var isPinnedToBottom = true
    private var laidOut: Viewport?
    /// Told when the width changes, before the rows are laid out at it: a bubble's cap is a fraction
    /// of the width, fixed when its row is configured (WS-13 K13 — a rotation, a window resized in
    /// Split View or Slide Over, a split view collapsing).
    var onWidthChange: (() -> Void)?
    private var laidOutWidth: CGFloat?
    private var isAnchoring = false

    override init(frame: CGRect, style: UITableView.Style) {
        super.init(frame: frame, style: style)
        staysPutOnStatusBarTap()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        staysPutOnStatusBarTap()
    }

    /// A chat does not return to its top. The system scrolls a screen's scroll view to its top on a
    /// tap on the status bar, right for a list a reader starts at the top of; a chat starts at its
    /// newest row, and the chat screens host the header full-bleed under the status bar, so a tap
    /// above it took the list towards its oldest rows (ENG-58002). The SwiftUI toolkit's list opts
    /// out the same way (`ScrollsToTopDisabled`).
    private func staysPutOnStatusBarTap() {
        scrollsToTop = false
    }

    private var viewport: Viewport {
        Viewport(height: bounds.height, insetTop: adjustedContentInset.top, insetBottom: adjustedContentInset.bottom,
                 contentHeight: contentSize.height)
    }

    /// The offset at which the last row's bottom meets the bottom inset.
    var bottomOffset: CGFloat {
        max(-adjustedContentInset.top, contentSize.height + adjustedContentInset.bottom - bounds.height)
    }

    /// How far the last row's bottom is below the bottom inset's edge.
    private var distanceFromBottom: CGFloat {
        contentSize.height + adjustedContentInset.bottom - (contentOffset.y + bounds.height)
    }

    override var contentOffset: CGPoint {
        didSet {
            guard !isAnchoring, viewport == laidOut else { return }
            isPinnedToBottom = distanceFromBottom <= 2
        }
    }

    /// A table resting at the bottom goes to the bottom without an animation. When rows above the
    /// viewport are measured shorter than their estimates, UIKit applies the smaller content size
    /// in `layoutSubviews` and pulls the offset in to the new bottom with an animation (`UIScrollView`
    /// `_adjustContentOffsetIfNecessary`, under its automatic content-offset adjustments). This table
    /// has already put itself there (`anchorToBottom`), so the animation carried it the same distance
    /// again, off the bottom, and the newest rows ended under the composer, measured as "scrolled up"
    /// (ENG-58515: the 156–170 pt shrink and the animated scroll in ENG-58003's run). Scrolls
    /// anywhere else, and every scroll of a reader who is not resting at the bottom, animate.
    override func setContentOffset(_ contentOffset: CGPoint, animated: Bool) {
        let restsThere = animated && isPinnedToBottom && !isDragging && !isDecelerating
            && abs(contentOffset.y - bottomOffset) <= 0.5
        super.setContentOffset(contentOffset, animated: animated && !restsThere)
    }

    override func layoutSubviews() {
        if let previous = laidOutWidth, previous != bounds.width { onWidthChange?() }
        laidOutWidth = bounds.width
        super.layoutSubviews()
        anchorToBottom()
    }

    /// The composer's height reaches the table as safe area, and a safe-area change moves the
    /// adjusted inset without laying the table out again — so the rules would wait for some later
    /// pass while the newest row sat under a taller composer.
    override func adjustedContentInsetDidChange() {
        super.adjustedContentInsetDidChange()
        setNeedsLayout()
    }

    /// Puts a table that rests at the bottom back there after its rows changed under it
    /// (ENG-58515). The rows a layout builds replace their estimated heights with measured ones,
    /// which moves the bottom; so the offset is measured again after each layout until it holds, up
    /// to four times (as the list's top-row hold, `restore(_:)`).
    func settleAtBottom() {
        for _ in 0..<4 {
            layoutIfNeeded()
            guard abs(contentOffset.y - bottomOffset) > 0.5 else { break }
            isAnchoring = true
            contentOffset.y = bottomOffset
            isAnchoring = false
        }
        layoutIfNeeded()
        isPinnedToBottom = distanceFromBottom <= 2
    }

    private func anchorToBottom() {
        isAnchoring = true
        defer { isAnchoring = false }
        // A short list: the gap above its rows becomes top inset. `safeAreaInsets` are the bars;
        // `.always` adds them to `contentInset` for the adjusted inset.
        let visible = bounds.height - safeAreaInsets.top - adjustedContentInset.bottom
        let pad = max(0, (visible - contentSize.height).rounded(.down))
        if abs(contentInset.top - pad) > 0.5 { contentInset.top = pad }

        let now = viewport
        // Scrolling, not touching: a swipe to reply holds a finger on the table (`isTracking`)
        // while its reply preview grows the composer, and that reader is at rest.
        let isUserScrolling = isDragging || isDecelerating
        if let previous = laidOut, previous != now, isPinnedToBottom, !isUserScrolling,
           abs(contentOffset.y - bottomOffset) > 0.5 {
            contentOffset.y = bottomOffset
        }
        laidOut = now
        if !isUserScrolling { isPinnedToBottom = distanceFromBottom <= 2 }
    }
}
