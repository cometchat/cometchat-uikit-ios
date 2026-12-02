import SwiftUI

// A horizontal pager both viewers share. Android: `HorizontalPager` (CIS:64, CVS:72).
//
// Hand-rolled rather than a paging `ScrollView`, because the image viewer's gestures
// decide who owns a drag — Compose's rule is that paging competes only with
// one-finger drags at minimum scale (CIS:28-29, CIP:143-147), and a zoomed image
// pans instead. One gesture handler routing the drag says that directly; a scroll
// view arguing with a drag gesture does not. Pages sit 16 pt apart, as v5's
// `UIPageViewController` (V5M:26).

/// Where a released page drag settles.
package enum PagerSnap {
    /// Pages sit this far apart (v5, V5M:26).
    package static let spacing: CGFloat = 16
    /// A release faster than this, points/s, turns the page (Compose's pager snaps on
    /// 400 dp/s — `PagerDefaults` `SnapVelocityThreshold`).
    package static let flingVelocity: CGFloat = 400

    /// The page a drag of `dragX` released at `velocityX` settles on.
    /// Under right-to-left the next page is on the left, so a drag to the right advances.
    package static func target(current: Int, count: Int, dragX: CGFloat,
                               velocityX: CGFloat, pageWidth: CGFloat, rightToLeft: Bool = false) -> Int {
        guard count > 0 else { return 0 }
        let dragX = rightToLeft ? -dragX : dragX, velocityX = rightToLeft ? -velocityX : velocityX
        var next = current
        if dragX < -pageWidth / 2 || velocityX < -flingVelocity { next += 1 }
        else if dragX > pageWidth / 2 || velocityX > flingVelocity { next -= 1 }
        return min(max(next, 0), count - 1)
    }

    /// A drag past the first or last page does not move it — the pager does not overscroll.
    package static func clampedDrag(_ dragX: CGFloat, current: Int, count: Int, rightToLeft: Bool = false) -> CGFloat {
        let forward = rightToLeft ? -dragX : dragX
        if current == 0 && forward > 0 { return 0 }
        if current >= count - 1 && forward < 0 { return 0 }
        return dragX
    }
}

/// Lays out the current page and its neighbours side by side.
///
/// Geometry here is absolute — the viewers pin the pager to left-to-right so the drag and
/// the offset share one coordinate space — and right-to-left is applied explicitly:
/// page *i + 1* sits to the left, as a mirrored `HorizontalPager`'s does.
struct PagerLayout<Page: View>: View {
    let count: Int
    let current: Int
    let dragX: CGFloat
    var rightToLeft = false
    let page: (Int) -> Page

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            ZStack {
                ForEach(visiblePages, id: \.self) { index in
                    page(index)
                        .frame(width: width, height: geo.size.height)
                        .offset(x: (rightToLeft ? -1 : 1) * CGFloat(index - current) * (width + PagerSnap.spacing) + dragX) // RTL-pinned: mirrored explicitly
                        .accessibilityHidden(index != current)
                }
            }
            .frame(width: width, height: geo.size.height)
            .clipped()
        }
    }

    /// The pager keeps the neighbours composed, so a swipe reveals a loaded page.
    private var visiblePages: [Int] {
        guard count > 0 else { return [] }
        return Array(max(0, current - 1)...min(count - 1, current + 1))
    }
}
