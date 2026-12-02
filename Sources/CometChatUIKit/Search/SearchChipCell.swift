import UIKit
import CometChatCore

/// One filter chip — v5's `FilterCell`, now public so the strip is testable.
///
/// **It scales with the text-size setting, and so does its glyph** (Ashfaq, 2026-10-07: "yes they
/// should and both toolkits must have the same behaviour").
///
/// That is a deliberate departure from v5, which sets a raw `UIFont.systemFont(ofSize: 14)` and
/// then `adjustsFontForContentSizeCategory = true` — a line that does nothing to an unscaled font.
/// The chips were the one control on the screen that ignored Dynamic Type. Two things are needed
/// in UIKit and neither is automatic: `UIFontMetrics` for the label, and an explicit
/// `UIImage.SymbolConfiguration(textStyle:)` for the glyph, because `UIImage(systemName:)` at its
/// natural size does not scale while SwiftUI's `Image(systemName:)` does. Without the second one
/// the two toolkits render the rail at different heights — 183 pt against 142 at AX3, measured.
@objc(CometChatSearchChipCell)
open class SearchChipCell: UICollectionViewCell {

    @objc public static let reuseID = "CometChatSearchChipCell"

    private let icon = UIImageView()
    private let label = UILabel()
    private let stack = UIStackView()
    private var glassView: UIVisualEffectView?

    public override init(frame: CGRect) {
        super.init(frame: frame)
        stack.axis = .horizontal
        stack.spacing = SearchUIKitMetrics.chipStackSpacing
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        icon.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        icon.contentMode = .scaleAspectFit
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 1
        stack.addArrangedSubview(icon)
        stack.addArrangedSubview(label)
        contentView.addSubview(stack)
        contentView.layer.cornerRadius = SearchUIKitMetrics.chipRadius
        contentView.layer.masksToBounds = true
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor,
                                           constant: SearchUIKitMetrics.chipHorizontalInset),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor,
                                            constant: -SearchUIKitMetrics.chipHorizontalInset),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            // A MINIMUM, not a fixed height: pinned to 33 with a scaling font the label would
            // truncate to "…" at the accessibility sizes instead of the chip growing. The
            // collection's `sizeForItemAt` supplies the real height, from `height(traits:)`.
            contentView.heightAnchor.constraint(greaterThanOrEqualToConstant:
                                                    SearchUIKitMetrics.chipHeight),
        ])
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("not used") }

    /// **A cell keeps its subviews.** This one renders three visually different treatments
    /// through one identifier, so the material is torn down rather than layered — the wrong face
    /// next to the wrong name on fast scroll is the trap.
    open override func prepareForReuse() {
        super.prepareForReuse()
        glassView?.removeFromSuperview()
        glassView = nil
        contentView.backgroundColor = .clear
        contentView.layer.borderWidth = 0
        contentView.layer.borderColor = nil
    }

    // MARK: - Fonts, scaled

    /// v5's 14 pt, scaled. The toolkits must reach the same size from the same setting.
    @objc public static func scaledFont(_ traits: UITraitCollection) -> UIFont {
        UIFontMetrics(forTextStyle: .subheadline)
            .scaledFont(for: .systemFont(ofSize: SearchUIKitMetrics.chipFontSize),
                        compatibleWith: traits)
    }

    /// The glyph, at the SwiftUI chip's size. Its `Image(systemName:)` carries no font of its
    /// own — the 14 pt goes on the `Text` only — so it takes the screen's environment font,
    /// `.body`, and scales with it. A glyph sized from the 14 pt label drew a smaller icon and a
    /// narrower chip than SwiftUI's, side by side on the same phone.
    @objc public static func scaledSymbolConfiguration(
        _ traits: UITraitCollection
    ) -> UIImage.SymbolConfiguration {
        UIImage.SymbolConfiguration(font: .preferredFont(forTextStyle: .body,
                                                         compatibleWith: traits))
    }

    // MARK: - Configure

    public func configure(filter: SearchFilter, isSelected: Bool,
                                style: SearchStyle, theme: CometChatUIKitTheme,
                                isMaterial: Bool) {
        let traits = traitCollection
        label.text = CometChatStrings.searchFilterTitle(filter)
        label.font = Self.scaledFont(traits)
        icon.image = UIImage(systemName: CometChatStrings.searchFilterIcon(filter),
                             withConfiguration: Self.scaledSymbolConfiguration(traits))

        let textColor = isSelected
            ? (style.filterChipSelectedTextColor ?? theme.textHighlight)
            : (style.filterChipTextColor ?? theme.textSecondary)
        label.textColor = textColor
        icon.tintColor = isSelected
            ? (style.filterChipSelectedIconTint ?? theme.iconTintHighlight)
            : (style.filterChipIconTint ?? theme.iconTintSecondary)

        isAccessibilityElement = true
        accessibilityIdentifier = "cometchat.search.chip.\(filter.rawValue)"
        accessibilityLabel = CometChatStrings.searchFilterTitle(filter)
        accessibilityTraits = isSelected ? [.button, .selected] : .button

        contentView.layer.cornerRadius = style.filterChipCornerRadius
        applyBackground(isSelected: isSelected, style: style, theme: theme,
                        isMaterial: isMaterial)
    }

    private func applyBackground(isSelected: Bool, style: SearchStyle,
                                 theme: CometChatUIKitTheme, isMaterial: Bool) {
        glassView?.removeFromSuperview()
        glassView = nil
        contentView.backgroundColor = .clear
        contentView.layer.borderWidth = 0

        let selectedFill = style.filterChipSelectedBackgroundColor ?? theme.extendedPrimary100
        let selectedBorder = style.filterChipSelectedBorderColor ?? theme.extendedPrimary200

        func border() {
            contentView.layer.borderWidth = 1
            contentView.layer.borderColor = selectedBorder.cgColor
        }

        guard isMaterial, #available(iOS 26.0, *) else {
            contentView.layer.masksToBounds = true
            contentView.backgroundColor = isSelected
                ? selectedFill
                : (style.filterChipBackgroundColor ?? theme.background3)
            if isSelected { border() }
            return
        }

        // SG3/SG4 — each chip its own glass capsule, tinted with v5's fill when selected: a tint,
        // never a restyle.
        let effect = UIGlassEffect()
        effect.isInteractive = true
        if isSelected { effect.tintColor = selectedFill }
        let glass = UIVisualEffectView(effect: effect)
        glass.translatesAutoresizingMaskIntoConstraints = false
        // The capsule is the GLASS's shape, not a clip on the cell: glass draws its own rim and
        // shadow just outside its bounds, and `masksToBounds` on the content view cut them off —
        // which left the chips invisible over a plain page once the strip stopped carrying a
        // material of its own. SwiftUI's `.glassEffect(in:)` shapes the material the same way.
        glass.cornerConfiguration = .corners(radius: .fixed(style.filterChipCornerRadius))
        contentView.layer.masksToBounds = false
        // A `UIVisualEffectView` carrying an INTERACTIVE glass effect handles its own touches and
        // would swallow every tap on the chip. SwiftUI's `.glassEffect(.regular.interactive())`
        // is a modifier and blocks nothing, which is why only this toolkit needs the line
        // (spike-report.md §5.2).
        glass.isUserInteractionEnabled = false
        contentView.insertSubview(glass, at: 0)
        NSLayoutConstraint.activate([
            glass.topAnchor.constraint(equalTo: contentView.topAnchor),
            glass.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            glass.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            glass.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
        ])
        glassView = glass
        if isSelected { border() }
    }

    /// The chip's width, measured rather than self-sized.
    ///
    /// `estimatedItemSize = .automaticSize` under a flow-layout subclass that re-origins every
    /// attribute is a cycle that pegs the main thread, and the only symptom is that every XCUI
    /// query on the screen times out after three minutes (spike-report.md §5.4). The width is
    /// knowable: 12 + glyph + 4 + label + 12.
    public static func width(for filter: SearchFilter,
                             traits: UITraitCollection) -> CGFloat {
        let font = scaledFont(traits)
        let label = (CometChatStrings.searchFilterTitle(filter) as NSString)
            .size(withAttributes: [.font: font]).width
        let glyph = UIImage(systemName: CometChatStrings.searchFilterIcon(filter),
                            withConfiguration: scaledSymbolConfiguration(traits))?.size.width ?? 17
        return SearchUIKitMetrics.chipHorizontalInset * 2 + glyph
            + SearchUIKitMetrics.chipStackSpacing + ceil(label)
    }

    /// The chip's height at this text size: **v5's 33 pt scaled by the shared metric.**
    ///
    /// Not an intrinsic measurement. Letting each toolkit derive its own height from its own
    /// stack put them 5–6 pt apart at the accessibility sizes — a `UIStackView` and an `HStack`
    /// round their contents differently, and no amount of matching the font and the glyph closes
    /// that. Scaling one agreed number by one agreed metric makes them equal by construction,
    /// which is the same discipline that puts the chip rules in the store rather than in two
    /// rails. The SwiftUI chip uses `@ScaledMetric(relativeTo: .subheadline)` over the same 33.
    @objc public static func height(traits: UITraitCollection) -> CGFloat {
        UIFontMetrics(forTextStyle: .subheadline)
            .scaledValue(for: SearchUIKitMetrics.chipHeight, compatibleWith: traits)
    }
}

/// `UICollectionViewFlowLayout` justifies a row's items across the width; v5's strip is
/// left-aligned, so each row's items are re-origined from the section inset.
@objc(CometChatSearchChipLayout)
final class SearchChipFlowLayout: UICollectionViewFlowLayout {

    public override func layoutAttributesForElements(
        in rect: CGRect
    ) -> [UICollectionViewLayoutAttributes]? {
        guard let original = super.layoutAttributesForElements(in: rect) else { return nil }
        let attributes = original.compactMap { $0.copy() as? UICollectionViewLayoutAttributes }
        var x = sectionInset.left
        var rowBottom: CGFloat = -.greatestFiniteMagnitude
        for attribute in attributes where attribute.representedElementCategory == .cell {
            if attribute.frame.minY >= rowBottom { x = sectionInset.left }
            attribute.frame.origin.x = x
            x += attribute.frame.width + minimumInteritemSpacing
            rowBottom = attribute.frame.maxY
        }
        return attributes
    }

    /// Only a WIDTH change re-wraps. Returning `true` unconditionally — the shape most recipes
    /// show — is a cycle that pegs the main thread with no crash and no log (spike-report.md §5.4).
    public override func shouldInvalidateLayout(forBoundsChange newBounds: CGRect) -> Bool {
        newBounds.width != collectionView?.bounds.width
    }
}
