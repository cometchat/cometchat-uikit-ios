//
//  CometChatSearchFilterCollectionCell.swift
//  CometChatUIKitSwift
//
//  Created by Dawinder on 06/08/25.
//

import Foundation
import UIKit

class FilterCell: UICollectionViewCell {
    /// Layout direction state (ENG-41328); the cell takes the direction of the list it sits in.
    let kitDirection = CometChatLayoutDirectionState()

    static let reuseIdentifier = "FilterCell"
    
    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let stack = UIStackView()

    override var isSelected: Bool {
        didSet {
            updateSelectionAppearance()
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        
        contentView.layer.cornerRadius = 16.5
        contentView.layer.masksToBounds = true

        iconView.tintColor = CometChatTheme.iconColorSecondary
        iconView.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        iconView.translatesAutoresizingMaskIntoConstraints = false
        
        titleLabel.textColor = CometChatTheme.textColorSecondary
        titleLabel.font = UIFont.systemFont(ofSize: 14)
        titleLabel.adjustsFontForContentSizeCategory = true
        
        stack.axis = .horizontal
        stack.spacing = 4
        stack.alignment = .center
        stack.addArrangedSubview(iconView)
        stack.addArrangedSubview(titleLabel)
        stack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: CometChatSpacing.Padding.p3),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -(CometChatSpacing.Padding.p3)),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            contentView.heightAnchor.constraint(equalToConstant: 33)
        ])
        
        updateSelectionAppearance()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Rows are created on dequeue and scrolled in without a parent layout pass.
        kitApplyLayoutDirection()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(with item: FilterItem, isSelected: Bool) {
        iconView.image = UIImage(systemName: item.iconName)
        titleLabel.text = Self.displayTitle(for: item.title)
        self.isSelected = isSelected
        updateSelectionAppearance()
    }

    /// `FilterItem.title` doubles as the filter's identity (the search compares it with "Links",
    /// "Photos", …), so it stays English and only the label shown is localized. A title the app
    /// supplied itself isn't one of the kit's, so it is shown as given.
    static func displayTitle(for title: String) -> String {
        switch title {
        case "Unread": return "SEARCH_FILTER_UNREAD".localize()
        case "Groups": return "GROUPS".localize()
        case "Photos": return "SEARCH_FILTER_PHOTOS".localize()
        case "Videos": return "SEARCH_FILTER_VIDEOS".localize()
        case "Links": return "SEARCH_FILTER_LINKS".localize()
        case "Documents": return "SEARCH_FILTER_DOCUMENTS".localize()
        case "Audio": return "MESSAGE_AUDIO".localize()
        case "Conversations": return "SEARCH_FILTER_CONVERSATIONS".localize()
        case "Messages": return "SEARCH_FILTER_MESSAGES".localize()
        default: return title
        }
    }

    private func updateSelectionAppearance() {
        if isSelected {
            contentView.backgroundColor = CometChatTheme.extendedPrimaryColor100
            titleLabel.textColor = CometChatTheme.textColorHighlight
            iconView.tintColor = CometChatTheme.iconColorHighlight
            contentView.borderWith(width: 1)
            contentView.borderColor(color: CometChatTheme.extendedPrimaryColor200)
        } else {
            contentView.backgroundColor = CometChatTheme.backgroundColor03
            titleLabel.textColor = CometChatTheme.textColorSecondary
            iconView.tintColor = CometChatTheme.iconColorSecondary
            contentView.borderWith(width: 0)
            contentView.borderColor(color: .clear)
        }
    }
}


class LeftAlignedCollectionViewFlowLayout: UICollectionViewFlowLayout {
    override func layoutAttributesForElements(in rect: CGRect) -> [UICollectionViewLayoutAttributes]? {
        let attributes = super.layoutAttributesForElements(in: rect)
        // In RTL the chips start from the trailing (right) edge. Pinning them to
        // sectionInset.left made the rail flow from the left edge, with the free space on the right.
        let isRTL = collectionView?.effectiveUserInterfaceLayoutDirection == .rightToLeft
        let containerWidth = collectionView?.bounds.width ?? 0
        var leftMargin = sectionInset.left
        var rightMargin = containerWidth - sectionInset.right
        var maxY: CGFloat = -1.0

        attributes?.forEach { layoutAttribute in
            if layoutAttribute.representedElementCategory == .cell {
                if layoutAttribute.frame.origin.y >= maxY {
                    leftMargin = sectionInset.left
                    rightMargin = containerWidth - sectionInset.right
                }
                if isRTL {
                    layoutAttribute.frame.origin.x = rightMargin - layoutAttribute.frame.width
                    rightMargin -= layoutAttribute.frame.width + minimumInteritemSpacing
                } else {
                    layoutAttribute.frame.origin.x = leftMargin
                    leftMargin += layoutAttribute.frame.width + minimumInteritemSpacing
                }
                maxY = max(layoutAttribute.frame.maxY, maxY)
            }
        }
        return attributes
    }
}
