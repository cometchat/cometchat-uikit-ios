//
//  NotificationFeedFilterChipsView.swift
//  CometChatUIKitSwift
//
//  Created by CometChat on 14/05/26.
//

import UIKit
import CometChatSDK

public struct FilterChipData {
    public let id: String
    public let label: String
    public var isActive: Bool
    public var unreadCount: Int
}

/// A scroll view's content always begins at the left and opens at contentOffset 0, which is the
/// row's end in RTL. Without this, a short row sits at the left with a gap on the right, and an
/// overflowing row opens with "All" scrolled out past the right (start) edge. This subclass
/// keeps the content anchored to the start edge in RTL, and re-anchors it whenever the content
/// or the view resizes (for example when the unread badge widens "All", or the categories load
/// after the first render), keeping the user's scroll distance from the start. (A subclass
/// avoids a public `layoutSubviews` override on the public chips view, which would change the
/// API.) The system's safe-area insets are left in place and included in the math.
private final class ChipScrollView: UIScrollView {
    private struct Placement: Equatable {
        var isRTL: Bool
        var contentWidth: CGFloat
        var boundsWidth: CGFloat
        var safeAreaLeft: CGFloat
        var safeAreaRight: CGFloat
    }
    
    private var placement: Placement?
    /// The content offset that put the start edge in view at the last placement.
    private var placedStartOffset: CGFloat = 0
    
    override var contentSize: CGSize {
        didSet {
            if contentSize.width != oldValue.width { setNeedsLayout() }
        }
    }
    
    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, contentSize.width > 0 else { return }
        let isRTL = effectiveUserInterfaceLayoutDirection == .rightToLeft
        // The part of the adjusted inset that comes from the safe area (not from contentInset).
        let safeLeft = adjustedContentInset.left - contentInset.left
        let safeRight = adjustedContentInset.right - contentInset.right
        let current = Placement(isRTL: isRTL, contentWidth: contentSize.width, boundsWidth: bounds.width,
                                safeAreaLeft: safeLeft, safeAreaRight: safeRight)
        guard current != placement else { return }
        // Don't fight the user's finger; the next layout re-places the row.
        guard !isDragging, !isDecelerating else { return }
        
        let previous = placement
        placement = current
        
        guard isRTL else {
            // LTR: nothing to anchor; undo what an earlier RTL placement did.
            if previous?.isRTL == true {
                contentInset.left = 0
                contentOffset.x = -adjustedContentInset.left
            }
            return
        }
        
        let visibleWidth = bounds.width - safeLeft - safeRight
        // Short row: the free width goes on the left so the row's start (right) edge meets the view's.
        let extra = max(0, visibleWidth - contentSize.width)
        if contentInset.left != extra { contentInset.left = extra }
        
        let minOffset = -(safeLeft + extra)
        let startOffset = contentSize.width + safeRight + contentInset.right - bounds.width
        // Distance the user has scrolled away from the start edge (0 on first placement).
        let distance = previous?.isRTL == true ? max(0, placedStartOffset - contentOffset.x) : 0
        placedStartOffset = startOffset
        contentOffset.x = max(minOffset, startOffset - distance)
    }
}

public class NotificationFeedFilterChipsView: UIView {
    
    // MARK: - Properties
    private var chips: [FilterChipData] = []
    var onChipSelected: ((String?) -> Void)?
    var style: NotificationFeedStyle = NotificationFeedStyle()
    
    private lazy var scrollView: UIScrollView = {
        let sv = ChipScrollView()
        sv.translatesAutoresizingMaskIntoConstraints = false
        sv.showsHorizontalScrollIndicator = false
        sv.alwaysBounceHorizontal = true
        return sv
    }()
    
    private lazy var stackView: UIStackView = {
        let sv = UIStackView()
        sv.translatesAutoresizingMaskIntoConstraints = false
        sv.axis = .horizontal
        sv.spacing = 8
        sv.alignment = .center
        sv.distribution = .fill
        return sv
    }()
    
    // MARK: - Init
    override init(frame: CGRect) {
        super.init(frame: frame)
        buildUI()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        buildUI()
    }
    
    // MARK: - Build UI
    private func buildUI() {
        addSubview(scrollView)
        scrollView.addSubview(stackView)
        
        let trailingConstraint = stackView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor, constant: -16)
        trailingConstraint.priority = .defaultLow // Don't stretch chips to fill
        
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
            scrollView.heightAnchor.constraint(equalToConstant: 50),
            
            stackView.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 8),
            stackView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor, constant: 16),
            trailingConstraint,
            stackView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -8),
            stackView.heightAnchor.constraint(equalToConstant: 34),
            
            // Key: stack view height matches scroll view content height
            stackView.heightAnchor.constraint(equalTo: scrollView.heightAnchor, constant: -16)
        ])
    }
    
    // MARK: - Update Chips
    func updateChips(categories: [NotificationCategory], activeCategory: String?, unreadCounts: [String: Int], totalUnreadCount: Int) {
        var chipData: [FilterChipData] = []
        
        // "All" chip is always first
        chipData.append(FilterChipData(
            id: "all",
            label: "ALL".localize(),
            isActive: activeCategory == nil,
            unreadCount: totalUnreadCount
        ))
        
        // Category chips
        for category in categories {
            chipData.append(FilterChipData(
                id: category.label,  // Use label/name for filtering
                label: category.label,
                isActive: activeCategory == category.label,
                unreadCount: unreadCounts[category.label] ?? 0
            ))
        }
        
        self.chips = chipData
        renderChips()
    }
    
    private func renderChips() {
        stackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
        
        for (index, chip) in chips.enumerated() {
            let chipView = createChipView(for: chip, index: index)
            stackView.addArrangedSubview(chipView)
        }
    }
    
    private func createChipView(for chip: FilterChipData, index: Int) -> UIView {
        // Use a simple approach: UIView with explicit width calculated from text
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        
        // Calculate the exact width needed
        let font = chip.isActive ? style.chipActiveTextFont : style.chipInactiveTextFont
        let labelText = chip.label
        let textSize = (labelText as NSString).size(withAttributes: [.font: font])
        let padding: CGFloat = 24 // 12 left + 12 right
        
        // Badge width calculation
        var badgeWidth: CGFloat = 0
        if chip.unreadCount > 0 {
            let badgeText = CometChatLocalize.localizedNumber(chip.unreadCount)
            let badgeFont = style.badgeTextFont
            let badgeTextSize = (badgeText as NSString).size(withAttributes: [.font: badgeFont])
            badgeWidth = max(ceil(badgeTextSize.width) + 12, 20) + 8 // badge + spacing
        }
        
        let totalWidth = ceil(textSize.width) + padding + badgeWidth
        
        // Styling
        if chip.isActive {
            container.backgroundColor = style.chipActiveBackgroundColor
            container.layer.borderWidth = 0
        } else {
            container.backgroundColor = style.chipInactiveBackgroundColor
            container.layer.borderWidth = style.chipBorderWidth
            container.layer.borderColor = style.chipBorderColor.cgColor
        }
        container.layer.cornerRadius = style.chipCornerRadius
        container.clipsToBounds = true
        
        // Explicit size
        NSLayoutConstraint.activate([
            container.heightAnchor.constraint(equalToConstant: 34),
            container.widthAnchor.constraint(equalToConstant: totalWidth)
        ])
        
        // Inner stack
        let innerStack = UIStackView()
        innerStack.translatesAutoresizingMaskIntoConstraints = false
        innerStack.axis = .horizontal
        innerStack.spacing = 6
        innerStack.alignment = .center
        container.addSubview(innerStack)
        
        NSLayoutConstraint.activate([
            innerStack.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            innerStack.centerYAnchor.constraint(equalTo: container.centerYAnchor)
        ])
        
        // Label
        let label = UILabel()
        label.text = labelText
        label.font = font
        label.adjustsFontForContentSizeCategory = true
        label.textColor = chip.isActive ? style.chipActiveTextColor : style.chipInactiveTextColor
        innerStack.addArrangedSubview(label)
        
        // Badge (unread count)
        if chip.unreadCount > 0 {
            let badge: UIView
            if chip.isActive {
                badge = createActiveBadge(count: chip.unreadCount)
            } else {
                badge = createInactiveBadge(count: chip.unreadCount)
            }
            innerStack.addArrangedSubview(badge)
        }
        
        // Tap
        let tap = UITapGestureRecognizer(target: self, action: #selector(chipTapped(_:)))
        container.addGestureRecognizer(tap)
        container.tag = index
        container.isUserInteractionEnabled = true
        
        return container
    }
    
    /// Active chip badge: style.badgeActive* (defaults: light purple bg, purple border, purple text)
    private func createActiveBadge(count: Int) -> UIView {
        let badgeContainer = UIView()
        badgeContainer.translatesAutoresizingMaskIntoConstraints = false
        badgeContainer.backgroundColor = style.badgeActiveBackgroundColor
        badgeContainer.layer.borderWidth = 1
        badgeContainer.layer.borderColor = style.badgeActiveBorderColor.cgColor
        badgeContainer.layer.cornerRadius = 10
        badgeContainer.clipsToBounds = true
        
        let badgeLabel = UILabel()
        badgeLabel.translatesAutoresizingMaskIntoConstraints = false
        badgeLabel.text = CometChatLocalize.localizedNumber(count)
        badgeLabel.font = style.badgeTextFont
        badgeLabel.adjustsFontForContentSizeCategory = true
        badgeLabel.textColor = style.badgeActiveTextColor
        badgeLabel.textAlignment = .center
        
        badgeContainer.addSubview(badgeLabel)
        NSLayoutConstraint.activate([
            badgeLabel.topAnchor.constraint(equalTo: badgeContainer.topAnchor, constant: 2),
            badgeLabel.bottomAnchor.constraint(equalTo: badgeContainer.bottomAnchor, constant: -2),
            badgeLabel.leadingAnchor.constraint(equalTo: badgeContainer.leadingAnchor, constant: 6),
            badgeLabel.trailingAnchor.constraint(equalTo: badgeContainer.trailingAnchor, constant: -6)
        ])
        
        return badgeContainer
    }
    
    /// Inactive chip badge: style.badgeInactive* (defaults: dark gray bg, white text)
    private func createInactiveBadge(count: Int) -> UIView {
        let badgeContainer = UIView()
        badgeContainer.translatesAutoresizingMaskIntoConstraints = false
        badgeContainer.backgroundColor = style.badgeInactiveBackgroundColor
        badgeContainer.layer.cornerRadius = 10
        badgeContainer.clipsToBounds = true
        
        let badgeLabel = UILabel()
        badgeLabel.translatesAutoresizingMaskIntoConstraints = false
        badgeLabel.text = CometChatLocalize.localizedNumber(count)
        badgeLabel.font = style.badgeTextFont
        badgeLabel.adjustsFontForContentSizeCategory = true
        badgeLabel.textColor = style.badgeInactiveTextColor
        badgeLabel.textAlignment = .center
        
        badgeContainer.addSubview(badgeLabel)
        NSLayoutConstraint.activate([
            badgeLabel.topAnchor.constraint(equalTo: badgeContainer.topAnchor, constant: 2),
            badgeLabel.bottomAnchor.constraint(equalTo: badgeContainer.bottomAnchor, constant: -2),
            badgeLabel.leadingAnchor.constraint(equalTo: badgeContainer.leadingAnchor, constant: 6),
            badgeLabel.trailingAnchor.constraint(equalTo: badgeContainer.trailingAnchor, constant: -6)
        ])
        
        return badgeContainer
    }
    
    @objc private func chipTapped(_ gesture: UITapGestureRecognizer) {
        guard let view = gesture.view else { return }
        let index = view.tag
        guard index < chips.count else { return }
        let chip = chips[index]
        
        if chip.id == "all" {
            onChipSelected?(nil)
        } else {
            onChipSelected?(chip.id)
        }
    }
}
