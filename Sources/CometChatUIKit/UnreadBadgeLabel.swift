import UIKit

/// The unread count, padded 7 × 3 inside a capsule — the SwiftUI toolkit's `CometChatBadgeCount`.
///
/// A bare label with a fixed 9 pt radius is shorter than its radius allows at Caption 2, so the
/// corners cut into the digits: "12" read as a clipped blob in the conversation list.
final class UnreadBadgeLabel: UILabel {
    private let insets = UIEdgeInsets(top: 3, left: 7, bottom: 3, right: 7)

    override func drawText(in rect: CGRect) { super.drawText(in: rect.inset(by: insets)) }

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(width: size.width + insets.left + insets.right,
                      height: size.height + insets.top + insets.bottom)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = bounds.height / 2
    }
}
