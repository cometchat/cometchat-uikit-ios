import SwiftUI

/// A hit area at least `minimum` points on each side, centred on the view, which
/// keeps its own size and position (plan D10: "no glyph moves"). The shape can
/// reach past the view's bounds because hit-testing uses the content shape, not
/// the frame.
struct MinimumHitShape: Shape {
    var minimum: CGFloat = 44
    func path(in rect: CGRect) -> Path {
        Path(rect.insetBy(dx: min(0, (rect.width - minimum) / 2),
                          dy: min(0, (rect.height - minimum) / 2)))
    }
}

extension View {
    /// Grows the tap target to 44 × 44 without moving or resizing what is drawn.
    func cometChatMinimumHitArea(_ minimum: CGFloat = 44) -> some View {
        contentShape(MinimumHitShape(minimum: minimum))
    }
}
