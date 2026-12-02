import UIKit

/// v5's layout for the reason chips — one item per line, left-aligned (`CometChatFlagMessage.swift:483-503`
/// on master-v5), under v5's name. Internal, as v5's was. Right to left, the flow layout's own
/// `flipsHorizontallyInOppositeLayoutDirection` mirrors it. The attributes are copied before
/// they are moved, so the layout's cache is never edited in place.
class LeftAlignedFlowLayout: UICollectionViewFlowLayout {
    override func layoutAttributesForElements(in rect: CGRect) -> [UICollectionViewLayoutAttributes]? {
        guard let attributes = super.layoutAttributesForElements(in: rect)?
            .map({ $0.copy() as! UICollectionViewLayoutAttributes }) else { return nil }

        var y: CGFloat = sectionInset.top
        var prevMaxY: CGFloat = -1

        for attribute in attributes {
            // Each item goes to a new line.
            if attribute.frame.origin.y >= prevMaxY {
                y = attribute.frame.origin.y
            }
            attribute.frame.origin.x = sectionInset.left
            attribute.frame.origin.y = y
            prevMaxY = attribute.frame.maxY + minimumLineSpacing
            y = prevMaxY
        }
        return attributes
    }
}
