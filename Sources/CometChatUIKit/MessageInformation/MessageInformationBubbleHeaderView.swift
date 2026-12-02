import UIKit
import CometChatSDK
import CometChatCore

/// The inspected bubble at the top of the table — v5's container (`CometChatMessageInformation.swift:180-199`
/// on master-v5): `background2`, 20 pt on every side, the bubble on the trailing edge. The bubble is
/// the list's own cell content, filled by ``MessageBubbleConfigurator`` (batch plan §2.1) and
/// touch-blocked — Kotlin's empty-click overlay (`CometChatMessageInformation.kt:156-166`).
@MainActor
final class MessageInformationBubbleHeaderView: UIView {

    /// The list's bubble, standing on its own.
    let bubbleCell = CometChatMessageBubble(style: .default, reuseIdentifier: nil)

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        bubbleCell.backgroundColor = .clear
        bubbleCell.contentView.backgroundColor = .clear
        bubbleCell.translatesAutoresizingMaskIntoConstraints = false
        addSubview(bubbleCell)
        // The cell brings the list's p4 sides and p1 top and bottom; the container makes up v5's 20.
        let h = MessageInformationMetrics.bubbleInset - MessageListMetrics.p4
        let v = MessageInformationMetrics.bubbleInset - MessageListMetrics.p1
        NSLayoutConstraint.activate([
            bubbleCell.leadingAnchor.constraint(equalTo: leadingAnchor, constant: h),
            bubbleCell.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -h),
            bubbleCell.topAnchor.constraint(equalTo: topAnchor, constant: v),
            bubbleCell.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -v),
        ])
        accessibilityIdentifier = "cometchat.messageInformation.bubble"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// Fills the bubble for `message` through the configurator.
    func configure(_ message: ChatMessage, context: BubbleContext) {
        MessageBubbleConfigurator(context).configure(bubbleCell, with: message)
        // The table flattens its header: only the cell reaches the accessibility tree, under the id
        // the configurator gave it (the list row's). It carries the sheet's own instead, as the
        // SwiftUI sheet's bubble does (ENG-40948).
        bubbleCell.accessibilityIdentifier = "cometchat.messageInformation.bubble"
    }

    /// Applies v5's container style.
    func apply(_ style: MessageInformationStyle, theme: CometChatUIKitTheme) {
        backgroundColor = style.bubbleContainerBackgroundColor ?? theme.background2
        layer.borderWidth = style.bubbleContainerBorderWidth
        layer.borderColor = style.bubbleContainerBorderColor?.cgColor
        layer.cornerRadius = style.bubbleContainerCornerRadius
        clipsToBounds = style.bubbleContainerCornerRadius > 0
    }

    /// The height at `width` — `tableHeaderView` sizes once, so the controller re-measures.
    func fittingHeight(width: CGFloat) -> CGFloat {
        bubbleCell.frame.size.width = width - 2 * (MessageInformationMetrics.bubbleInset - MessageListMetrics.p4)
        bubbleCell.layoutIfNeeded()
        let cell = bubbleCell.contentView.systemLayoutSizeFitting(
            CGSize(width: bubbleCell.frame.width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel).height
        return cell + 2 * (MessageInformationMetrics.bubbleInset - MessageListMetrics.p1)
    }
}

/// The loading rows — the Kotlin toolkit's thirty (`CometChatMessageInformation.kt:147`) in v5's
/// list-shimmer row (batch plan §6.1 C5): a 40 pt disc, a 160 × 22 and an 80 × 12 bar at 12 / 16.
@MainActor
final class MessageInformationShimmerUIView: UIView {
    static let rowCount = MessageInformationMetrics.shimmerRows
    static let rowHeight: CGFloat = MessageInformationMetrics.avatarSize + 2 * MessageInformationMetrics.rowVertical
    private var blocks: [UIView] = []

    var surface: UIColor = .systemGray5 { didSet { blocks.forEach { $0.backgroundColor = surface } } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isAccessibilityElement = false
        accessibilityElementsHidden = true
        accessibilityIdentifier = "cometchat.messageInformation.shimmer"
        let rows = UIStackView()
        rows.axis = .vertical
        rows.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rows)
        for _ in 0..<Self.rowCount { rows.addArrangedSubview(makeRow()) }
        NSLayoutConstraint.activate([
            rows.topAnchor.constraint(equalTo: topAnchor),
            rows.leadingAnchor.constraint(equalTo: leadingAnchor),
            rows.trailingAnchor.constraint(equalTo: trailingAnchor),
            rows.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    var rowViews: [UIView] { (subviews.first as? UIStackView)?.arrangedSubviews ?? [] }

    private func block(_ width: CGFloat, _ height: CGFloat, radius: CGFloat) -> UIView {
        let v = UIView()
        v.backgroundColor = surface
        v.layer.cornerRadius = radius
        v.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([v.widthAnchor.constraint(equalToConstant: width),
                                     v.heightAnchor.constraint(equalToConstant: height)])
        blocks.append(v)
        return v
    }

    private func makeRow() -> UIView {
        let bars = UIStackView(arrangedSubviews: [block(160, 22, radius: 11), block(80, 12, radius: 6)])
        bars.axis = .vertical; bars.spacing = MessageInformationMetrics.titleGap; bars.alignment = .leading
        let size = MessageInformationMetrics.avatarSize
        let row = UIStackView(arrangedSubviews: [block(size, size, radius: size / 2), bars, UIView()])
        row.axis = .horizontal; row.spacing = MessageInformationMetrics.avatarGap; row.alignment = .center
        row.isLayoutMarginsRelativeArrangement = true
        row.directionalLayoutMargins = .init(top: MessageInformationMetrics.rowVertical,
                                             leading: MessageInformationMetrics.rowHorizontal,
                                             bottom: MessageInformationMetrics.rowVertical,
                                             trailing: MessageInformationMetrics.rowHorizontal)
        return row
    }
}
