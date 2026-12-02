import UIKit
import CometChatSDK
import CometChatCore

// The composer's smaller views, in v5's look: the edit / reply preview, the mention-limit
// panel, the formatting toolbar, the suggestion list and the link dialogs.

// MARK: - Preview

/// The edit or reply preview inside the compose box, in v5's look (appearance spec §4.12):
/// the edit preview is v5's `MessagePreviewView` (`MessgaePreviewView.swift`, MCS:23-73) —
/// title, two lines of text, a 20-pt close; the reply preview is v5's `CometChatMessagePreview`
/// (CMP:31-200, MPS:12-29) — a flush 4-pt bar, the title, one line of text after a 12-pt
/// type glyph, a 15-pt close. Both sit 8 below the box's top and 4 in from its sides.
final class ComposerMessagePreviewView: UIView {
    enum Kind { case edit, reply }

    let kind: Kind
    let bar = UIView()
    let titleLabel = UILabel()
    let messageLabel = UILabel()
    /// The reply's message-type glyph (CMP:40-46, 117-192); hidden when the type has none.
    let typeIconView = UIImageView()
    /// v5's plain `UIButton()` (MPV:73-77; CMP:105-107): the symbol at its natural size in the
    /// 20-pt edit box, squeezed into the 15-pt reply box — as v5 draws them.
    let closeButton = UIButton(type: .custom)
    var onClose: (() -> Void)?
    private(set) var messageFont = CometChatUIKitTheme.shared.caption1Regular
    private var messageColor: UIColor = CometChatUIKitTheme.shared.textSecondary

    var title: String {
        get { titleLabel.text ?? "" }
        set { titleLabel.text = newValue; updateAccessibility() }
    }

    /// The text, drawn in the preview's colour and font where it sets none of its own.
    var message = NSAttributedString() {
        didSet { applyMessage() }
    }

    /// The reply's type glyph; `nil` hides it.
    var typeIcon: UIImage? {
        didSet {
            typeIconView.image = typeIcon?.withRenderingMode(.alwaysTemplate)
            typeIconView.isHidden = typeIcon == nil
        }
    }

    init(kind: Kind) {
        self.kind = kind
        super.init(frame: .zero)
        accessibilityIdentifier = kind == .edit ? "cometchat.composer.editPreview" : "cometchat.composer.replyPreview"
        // v5: 8 above, 4 at the sides, none below (CCMC:100-111; spec 12.1).
        layoutMargins = UIEdgeInsets(top: 8, left: 4, bottom: 0, right: 4)
        let card = UIView()
        card.translatesAutoresizingMaskIntoConstraints = false
        card.clipsToBounds = true
        addSubview(card)
        bar.translatesAutoresizingMaskIntoConstraints = false
        bar.isHidden = kind == .edit
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.adjustsFontForContentSizeCategory = true
        messageLabel.numberOfLines = kind == .edit ? 2 : 1
        messageLabel.lineBreakMode = .byTruncatingTail
        messageLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        messageLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        typeIconView.contentMode = .scaleAspectFit
        typeIconView.isHidden = true
        typeIconView.isAccessibilityElement = false
        typeIconView.translatesAutoresizingMaskIntoConstraints = false
        let subtitle = UIStackView(arrangedSubviews: [typeIconView, messageLabel])
        subtitle.axis = .horizontal
        subtitle.alignment = .center
        subtitle.spacing = 4
        subtitle.translatesAutoresizingMaskIntoConstraints = false
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.accessibilityLabel = kind == .edit
            ? CometChatStrings.composerCloseEditPreview : CometChatStrings.composerCloseReplyPreview
        closeButton.accessibilityIdentifier = kind == .edit
            ? "cometchat.composer.editPreview.close" : "cometchat.composer.replyPreview.close"
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        cardGlass.translatesAutoresizingMaskIntoConstraints = false
        cardGlass.isUserInteractionEnabled = false
        cardGlass.isHidden = true
        card.addSubview(cardGlass)
        for v in [bar, titleLabel, subtitle, closeButton] { card.addSubview(v) }
        let textLeading = kind == .edit ? card.leadingAnchor : bar.trailingAnchor
        let closeSize: CGFloat = kind == .edit ? 20 : 15
        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: layoutMarginsGuide.topAnchor),
            card.leadingAnchor.constraint(equalTo: layoutMarginsGuide.leadingAnchor),
            card.trailingAnchor.constraint(equalTo: layoutMarginsGuide.trailingAnchor),
            card.bottomAnchor.constraint(equalTo: layoutMarginsGuide.bottomAnchor),
            cardGlass.topAnchor.constraint(equalTo: card.topAnchor),
            cardGlass.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            cardGlass.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            cardGlass.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            // The reply bar: 4 wide, the card's full height, flush and square (MPS:25-29; spec 12.12).
            bar.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            bar.topAnchor.constraint(equalTo: card.topAnchor),
            bar.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            bar.widthAnchor.constraint(equalToConstant: 4),
            titleLabel.topAnchor.constraint(equalTo: card.topAnchor, constant: 8),
            titleLabel.leadingAnchor.constraint(equalTo: textLeading, constant: 8),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: closeButton.leadingAnchor, constant: -4),
            closeButton.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -8),
            closeButton.topAnchor.constraint(equalTo: card.topAnchor, constant: 8),
            closeButton.widthAnchor.constraint(equalToConstant: closeSize),
            closeButton.heightAnchor.constraint(equalToConstant: closeSize),
            typeIconView.widthAnchor.constraint(equalToConstant: 12),
            typeIconView.heightAnchor.constraint(equalToConstant: 12),
            subtitle.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            subtitle.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subtitle.trailingAnchor.constraint(equalTo: closeButton.leadingAnchor, constant: -4),
            subtitle.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -8),
        ])
        self.card = card
        isAccessibilityElement = false
        titleLabel.isAccessibilityElement = true
        messageLabel.isAccessibilityElement = true
    }

    private(set) var card: UIView!
    /// The `.singleLine` card's Liquid Glass, behind its content (ENG-57383).
    let cardGlass = UIVisualEffectView(effect: nil)

    required init?(coder: NSCoder) { fatalError("built in code") }

    @objc private func closeTapped() { onClose?() }

    /// The `.singleLine` card (ENG-57383 §3): 12 from the sides and 8 above the next region, its
    /// surface's fill or glass, outline and corner — or, `nil`, the `.multiLine` preview, 4 from
    /// the sides, as `applyStyle` drew it.
    func applyCard(_ surface: ComposerShapeSurface?) {
        layoutMargins = UIEdgeInsets(top: 8, left: surface == nil ? 4 : ComposerShapeMetrics.sideMargin,
                                     bottom: 0, right: surface == nil ? 4 : ComposerShapeMetrics.sideMargin)
        isCard = surface != nil
        guard let surface else {
            cardGlass.effect = nil
            cardGlass.isHidden = true
            return
        }
        if surface.isGlass, #available(iOS 26.0, *) {
            cardGlass.effect = UIGlassEffect(style: .regular)
            cardGlass.isHidden = false
            card.backgroundColor = .clear
        } else {
            cardGlass.effect = nil
            cardGlass.isHidden = true
            card.backgroundColor = surface.fill ?? .clear
        }
        card.layer.borderWidth = surface.strokeWidth
        card.layer.borderColor = surface.strokeColor.resolvedColor(with: traitCollection).cgColor
        cardCornerRadius = surface.cornerRadius
        setNeedsLayout()
    }

    /// The `.singleLine` card's corner; `nil` fully round.
    private var cardCornerRadius: CGFloat?
    /// Drawn as the `.singleLine` card.
    private(set) var isCard = false

    override func layoutSubviews() {
        super.layoutSubviews()
        guard isCard else { return }
        let height = card.bounds.height
        let radius = cardCornerRadius.map { min($0, height / 2) } ?? height / 2
        card.layer.cornerRadius = radius
        card.layer.cornerCurve = cardCornerRadius == nil ? .circular : .continuous
    }

    func applyStyle(background: UIColor, borderColor: UIColor, borderWidth: CGFloat, cornerRadius: CGFloat,
                    barColor: UIColor?, titleColor: UIColor, titleFont: UIFont, messageColor: UIColor,
                    messageFont: UIFont, closeIcon: UIImage?, closeTint: UIColor, typeIconTint: UIColor) {
        card.backgroundColor = background
        card.layer.borderColor = borderColor.resolvedColor(with: traitCollection).cgColor
        card.layer.borderWidth = borderWidth
        card.layer.cornerRadius = cornerRadius
        bar.backgroundColor = barColor
        titleLabel.textColor = titleColor
        titleLabel.font = titleFont
        self.messageColor = messageColor
        self.messageFont = messageFont
        closeButton.setImage((closeIcon ?? UIImage(systemName: "xmark"))?.withRenderingMode(.alwaysTemplate), for: .normal)
        closeButton.tintColor = closeTint
        typeIconView.tintColor = typeIconTint
        applyMessage()
    }

    private func applyMessage() {
        let styled = NSMutableAttributedString(attributedString: message)
        let full = NSRange(location: 0, length: styled.length)
        styled.enumerateAttribute(.foregroundColor, in: full) { value, range, _ in
            if value == nil { styled.addAttribute(.foregroundColor, value: messageColor, range: range) }
        }
        styled.enumerateAttribute(.font, in: full) { value, range, _ in
            if value == nil { styled.addAttribute(.font, value: messageFont, range: range) }
        }
        messageLabel.attributedText = styled
        updateAccessibility()
    }

    private func updateAccessibility() {
        titleLabel.accessibilityLabel = titleLabel.text
        messageLabel.accessibilityLabel = message.string
    }
}

// MARK: - Mention-limit panel

/// The View toolkit's `infoPanelCard` (`cometchat_message_composer.xml:41-77`) in v5's look —
/// `LimitedFormatterView` (LFV:28-62; CMCS:117-121; spec §4.17): a 0.2-pt divider on top, a
/// 20-pt `info.circle` in `error`, 10 before the formatter's message in `caption1Regular`
/// `error`, 15 at the sides, 40 high, on `background2` with no radius. The style's eight
/// `info…` fields apply (spec §5).
final class ComposerInfoPanel: UIView {
    let iconView = UIImageView(image: UIImage(systemName: "info.circle"))
    let label = UILabel()
    let divider = UIView()
    /// Tells the composer, which holds the row in a container with v5's outer margins.
    var onVisibilityChange: ((Bool) -> Void)?

    var text: String {
        get { label.text ?? "" }
        set { label.text = newValue; accessibilityLabel = newValue }
    }

    override var isHidden: Bool {
        didSet { if isHidden != oldValue { onVisibilityChange?(isHidden) } }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        accessibilityIdentifier = "cometchat.composer.info"
        isAccessibilityElement = true
        clipsToBounds = true
        divider.translatesAutoresizingMaskIntoConstraints = false
        divider.isAccessibilityElement = false
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .scaleAspectFit
        label.translatesAutoresizingMaskIntoConstraints = false
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        addSubview(divider)
        addSubview(iconView)
        addSubview(label)
        NSLayoutConstraint.activate([
            divider.topAnchor.constraint(equalTo: topAnchor),
            divider.leadingAnchor.constraint(equalTo: leadingAnchor),
            divider.trailingAnchor.constraint(equalTo: trailingAnchor),
            divider.heightAnchor.constraint(equalToConstant: 0.2),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 40),
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 15),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 20),
            iconView.heightAnchor.constraint(equalToConstant: 20),
            label.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 10),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -15),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            label.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 8),
            label.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -8),
        ])
    }

    required init?(coder: NSCoder) { fatalError("built in code") }

    /// `chromeIsMaterial` is the composer container's own answer (`applyStyle`'s `material`):
    /// on the glass path the row drops its fill so that one material shows through it
    /// (spec §4.25). Its 0.2-pt `neutral900` top divider stays — it is what separates the row
    /// from the box.
    func applyStyle(_ s: MessageComposerStyle, theme t: CometChatUIKitTheme,
                    chromeIsMaterial: Bool = false) {
        backgroundColor = chromeIsMaterial ? .clear : (s.infoBackgroundColor ?? t.background2)
        layer.cornerRadius = s.infoCornerRadius
        layer.borderWidth = s.infoBorderWidth
        layer.borderColor = (s.infoBorderColor ?? .clear).resolvedColor(with: traitCollection).cgColor
        divider.backgroundColor = t.composerConstant(.infoDivider)
        // The symbol's own alignment insets would shrink its frame below v5's 20 × 20.
        iconView.image = (s.infoIcon ?? UIImage(systemName: "info.circle"))?.withRenderingMode(.alwaysTemplate)
            .withAlignmentRectInsets(.zero)
        iconView.tintColor = s.infoIconTint ?? t.error
        label.textColor = s.infoTextColor ?? t.error
        label.font = s.infoTextFont ?? t.caption1Regular
    }
}

// MARK: - Formatting toolbar

/// The formatting toolbar — v5's `CometChatRichTextToolbar` look (RTT:94-340, RTTS:14-36; spec
/// §4.10): 46 high, a 1-pt border all round, a 30-pt highlight radius 4 inside each 44-pt
/// target, glyphs at their own size (v5's assets and SF Symbols), 1 × 24 `neutral400`
/// dividers with 8 either side — with the View toolkit's buttons in its order: Bold, Italic,
/// Underline, Strikethrough | Link, Ordered list, Bullet list | Blockquote, Inline code, Code
/// block (`cometchat_message_composer.xml:379-590`; KT:5173-5186). The multi-line one leads
/// with its 40-pt close and fills the row's 48 (spec 9.5, 9.6). Three states per button:
/// active, normal, disabled — the normal tint at 0.3 (KT:1837-1874; RTT:269-340).
final class ComposerFormatToolbar: UIView {

    struct Colors {
        var background: UIColor
        var icon: UIColor
        var activeIcon: UIColor
        var activeBackground: UIColor
        var disabledIcon: UIColor
    }

    static let order: [RichTextFormat?] = [.bold, .italic, .underline, .strikethrough, nil,
                                           .link, .orderedList, .bulletList, nil,
                                           .blockquote, .inlineCode, .codeBlock]
    /// v5's 30-pt button and 8 above and below (RTT:94-102).
    static let height: CGFloat = 46
    /// The multi-line row's height (spec 9.6).
    static let multilineHeight: CGFloat = 48
    static let hitSize: CGFloat = 44
    static let highlightSize: CGFloat = 30
    /// A disabled format's alpha (RTT:269-340).
    static let disabledAlpha: CGFloat = 0.3
    /// Either side of a divider (RTT:118-150).
    static let dividerInset: CGFloat = 8

    let showsClose: Bool
    let scrollView = UIScrollView()
    let stack = UIStackView()
    let closeButton = ComposerFittedGlyphButton(glyphSide: 24)
    private(set) var buttons: [RichTextFormat: UIButton] = [:]
    private var separators: [UIView] = []
    private var trailingViews: [UIView] = []
    var onFormat: ((RichTextFormat) -> Void)?
    var onClose: (() -> Void)?
    // Theme tokens until `applyStyle` sets the style's — no iOS system colour, even for a frame.
    var colors = Colors(background: CometChatUIKitTheme.shared.background2,
                        icon: CometChatUIKitTheme.shared.iconTintSecondary,
                        activeIcon: CometChatUIKitTheme.shared.neutral900,
                        activeBackground: CometChatUIKitTheme.shared.neutral300,
                        disabledIcon: CometChatUIKitTheme.shared.iconTintSecondary) {
        didSet { applyColors() }
    }
    var separatorColor: UIColor = CometChatUIKitTheme.shared.neutral400 {
        didSet { separators.forEach { $0.backgroundColor = separatorColor } }
    }
    /// The border round the toolbar (RTTS:15-16) — in the multi-line row, round its buttons.
    var borderColor: UIColor = CometChatUIKitTheme.shared.strokeLight {
        didSet { applyColors() }
    }
    /// The close button's tint (`formattingToolbarCloseIconTint`).
    var closeTint: UIColor = CometChatUIKitTheme.shared.iconTintSecondary {
        didSet { closeButton.tintColor = closeTint }
    }
    private var active: Set<RichTextFormat> = []
    private var disabled: Set<RichTextFormat> = []
    private var heightConstraint: NSLayoutConstraint!
    private var buttonHeights: [NSLayoutConstraint] = []

    /// Inside the `.singleLine` capsule (ENG-57383): 40 high, its buttons 40 tall and 44 wide,
    /// 8 in from the capsule's ends, and no fill or border of its own — the capsule draws them.
    var isInCapsule = false {
        didSet {
            guard isInCapsule != oldValue else { return }
            heightConstraint.constant = isInCapsule ? Self.capsuleHeight : (showsClose ? Self.multilineHeight : Self.height)
            for c in buttonHeights { c.constant = isInCapsule ? Self.capsuleHeight : Self.hitSize }
            let side: CGFloat = isInCapsule ? 8 : 5
            stack.directionalLayoutMargins = .init(top: 0, leading: side, bottom: 0, trailing: side)
            applyColors()
        }
    }
    /// The `.singleLine` capsule's height (ENG-57383 §3).
    static let capsuleHeight: CGFloat = 40

    init(showsClose: Bool) {
        self.showsClose = showsClose
        super.init(frame: .zero)
        accessibilityLabel = CometChatStrings.composerRichTextToolbar
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.showsHorizontalScrollIndicator = false
        addSubview(scrollView)
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 0
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.isLayoutMarginsRelativeArrangement = true
        // A visual 12 at the sides: 5 plus the 44-pt target's 7 around the 30-pt highlight
        // (RTTS:39-44).
        stack.directionalLayoutMargins = .init(top: 0, leading: 5, bottom: 0, trailing: 5)
        scrollView.addSubview(stack)
        // The multi-line row (spec 9.5, 9.6): 12 in, the 40-pt close, then the toolbar itself —
        // 4.10's, bordered, 46 high in the 48-pt row — to 12 from the trailing edge, as the
        // SwiftUI toolkit's row (the P3 render test compares them).
        let rowInset: CGFloat = showsClose ? 12 : 0
        let toolbarInset: CGFloat = showsClose ? (Self.multilineHeight - Self.height) / 2 : 0
        let scrollLeading: NSLayoutXAxisAnchor
        if showsClose {
            closeButton.translatesAutoresizingMaskIntoConstraints = false
            addSubview(closeButton)
            NSLayoutConstraint.activate([
                closeButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: rowInset),
                closeButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            ])
            scrollLeading = closeButton.trailingAnchor
        } else {
            scrollLeading = leadingAnchor
        }
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: topAnchor, constant: toolbarInset),
            scrollView.leadingAnchor.constraint(equalTo: scrollLeading),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -rowInset),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -toolbarInset),
            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            stack.heightAnchor.constraint(equalTo: scrollView.frameLayoutGuide.heightAnchor),
        ])
        heightConstraint = heightAnchor.constraint(equalToConstant: showsClose ? Self.multilineHeight : Self.height)
        heightConstraint.isActive = true
        if showsClose {
            // `cc-close` at its 24 in a 40 × 40 button (VLayout:695-701; spec 9.5).
            setCloseIcon(CometChatAsset.close.uiImage)
            closeButton.tintColor = closeTint
            closeButton.accessibilityLabel = CometChatStrings.composerCloseFormattingToolbar
            closeButton.accessibilityIdentifier = "cometchat.composer.toolbar.close"
            closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
            closeButton.translatesAutoresizingMaskIntoConstraints = false
            closeButton.widthAnchor.constraint(equalToConstant: 40).isActive = true
            closeButton.heightAnchor.constraint(equalToConstant: 40).isActive = true
        }
        for format in Self.order {
            guard let format else {
                stack.addArrangedSubview(makeDivider())
                continue
            }
            let button = ComposerFormatButton(highlightSize: Self.highlightSize)
            button.setImage(Self.image(format), for: .normal)
            button.accessibilityLabel = Self.label(format)
            button.accessibilityIdentifier = "cometchat.composer.toolbar.\(format)"
            button.layer.cornerRadius = 4
            button.translatesAutoresizingMaskIntoConstraints = false
            // v5's 30 pt highlight in a 44 pt target (D-28's rule); glyphs unscaled (spec 10.7).
            button.widthAnchor.constraint(equalToConstant: Self.hitSize).isActive = true
            let height = button.heightAnchor.constraint(equalToConstant: Self.hitSize)
            height.isActive = true
            buttonHeights.append(height)
            button.addAction(UIAction { [weak self] _ in self?.onFormat?(format) }, for: .touchUpInside)
            buttons[format] = button
            stack.addArrangedSubview(button)
        }
        applyColors()
    }

    required init?(coder: NSCoder) { fatalError("built in code") }

    /// A 1 × 24 divider with 8 either side (RTT:118-150).
    private func makeDivider() -> UIView {
        let separator = UIView()
        separator.translatesAutoresizingMaskIntoConstraints = false
        separator.backgroundColor = separatorColor
        separator.widthAnchor.constraint(equalToConstant: 1).isActive = true
        separator.heightAnchor.constraint(equalToConstant: 24).isActive = true
        let holder = UIView()
        holder.addSubview(separator)
        holder.translatesAutoresizingMaskIntoConstraints = false
        // v5's 8 is from the neighbouring 30-pt highlights; each 44-pt target already brings 7.
        let side = Self.dividerInset - (Self.hitSize - Self.highlightSize) / 2
        NSLayoutConstraint.activate([
            holder.widthAnchor.constraint(equalToConstant: 1 + 2 * side),
            holder.heightAnchor.constraint(equalToConstant: 24),
            separator.centerXAnchor.constraint(equalTo: holder.centerXAnchor),
            separator.centerYAnchor.constraint(equalTo: holder.centerYAnchor),
        ])
        separators.append(separator)
        return holder
    }

    @objc private func closeTapped() { onClose?() }

    /// The multi-line row's close glyph, drawn aspect-fit in 24 × 24 as the View toolkit draws
    /// its 20-pt `cometchat_ic_close` (VLayout:695-701; spec 9.5) — whatever size the image is.
    func setCloseIcon(_ image: UIImage) {
        closeButton.setImage(image.withRenderingMode(.alwaysTemplate), for: .normal)
    }

    /// `updateButtonState` (KT:1837-1874).
    func update(active: Set<RichTextFormat>, disabled: Set<RichTextFormat>) {
        self.active = active
        self.disabled = disabled
        applyColors()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        applyColors()
    }

    private func applyColors() {
        backgroundColor = isInCapsule ? .clear : colors.background
        // The border goes round the toolbar itself (RTTS:15-16; spec 10.2) — in the multi-line
        // row, round the scrolling buttons, not the close button. In the capsule, the capsule's.
        let bordered: UIView = showsClose ? scrollView : self
        bordered.layer.borderWidth = isInCapsule ? 0 : 1
        bordered.layer.borderColor = borderColor.resolvedColor(with: traitCollection).cgColor
        for (format, button) in buttons {
            let isActive = active.contains(format)
            let isDisabled = disabled.contains(format)
            button.isSelected = isActive
            button.isEnabled = !isDisabled
            let highlight = (button as? ComposerFormatButton)?.highlight
            if isDisabled {
                button.tintColor = colors.disabledIcon
                highlight?.backgroundColor = .clear
                button.alpha = Self.disabledAlpha
            } else if isActive {
                button.tintColor = colors.activeIcon
                highlight?.backgroundColor = colors.activeBackground
                button.alpha = 1
            } else {
                button.tintColor = colors.icon
                highlight?.backgroundColor = .clear
                button.alpha = 1
            }
            button.accessibilityTraits = isActive ? [.button, .selected] : .button
        }
    }

    /// A trailing view after a divider (KT:5696-5724) — replaces any earlier one. The divider
    /// is the groups' own (RTT:126-135; spec 10.12).
    func setTrailingView(_ view: UIView) {
        trailingViews.forEach { $0.removeFromSuperview() }
        let divider = makeDivider()
        stack.addArrangedSubview(divider)
        stack.addArrangedSubview(view)
        trailingViews = [divider, view]
    }

    /// v5's glyph for `format` (FT:12-85; spec 10.6): its assets where it has one, else the SF
    /// Symbol it uses.
    static func image(_ format: RichTextFormat) -> UIImage? {
        let image: UIImage? = switch format {
        case .link: CometChatAsset.formatLink.uiImage
        case .orderedList: CometChatAsset.formatNumberedList.uiImage
        case .blockquote: CometChatAsset.formatBlockquote.uiImage
        case .inlineCode: CometChatAsset.formatCode.uiImage
        case .codeBlock: CometChatAsset.formatCodeBlock.uiImage
        default: UIImage(systemName: symbol(format))
        }
        return image?.withRenderingMode(.alwaysTemplate)
    }

    /// The SF Symbols v5 uses for the formats it draws with one (FT:12-85).
    static func symbol(_ format: RichTextFormat) -> String {
        switch format {
        case .bold: "bold"
        case .italic: "italic"
        case .underline: "underline"
        case .strikethrough: "strikethrough"
        case .bulletList: "list.bullet"
        case .link: "link"
        case .orderedList: "list.number"
        case .blockquote: "text.quote"
        case .inlineCode: "chevron.left.forwardslash.chevron.right"
        case .codeBlock: "curlybraces"
        }
    }

    static func label(_ format: RichTextFormat) -> String {
        switch format {
        case .bold: CometChatStrings.composerA11yBold
        case .italic: CometChatStrings.composerA11yItalic
        case .underline: CometChatStrings.composerA11yUnderline
        case .strikethrough: CometChatStrings.composerA11yStrikethrough
        case .link: CometChatStrings.composerA11yLink
        case .orderedList: CometChatStrings.composerA11yNumberedList
        case .bulletList: CometChatStrings.composerA11yBulletList
        case .blockquote: CometChatStrings.composerA11yBlockquote
        case .inlineCode: CometChatStrings.composerA11yInlineCode
        case .codeBlock: CometChatStrings.composerA11yCodeBlock
        }
    }
}

/// A format button: the 44-pt target with v5's 30-pt highlight, radius 4, centred behind the
/// glyph (RTTS:20-22; spec 10.5).
final class ComposerFormatButton: UIButton {
    let highlight = UIView()

    init(highlightSize: CGFloat) {
        super.init(frame: .zero)
        imageView?.contentMode = .center
        highlight.isUserInteractionEnabled = false
        highlight.layer.cornerRadius = 4
        highlight.translatesAutoresizingMaskIntoConstraints = false
        insertSubview(highlight, at: 0)
        NSLayoutConstraint.activate([
            highlight.centerXAnchor.constraint(equalTo: centerXAnchor),
            highlight.centerYAnchor.constraint(equalTo: centerYAnchor),
            highlight.widthAnchor.constraint(equalToConstant: highlightSize),
            highlight.heightAnchor.constraint(equalToConstant: highlightSize),
        ])
    }

    required init?(coder: NSCoder) { fatalError("built in code") }

    override func layoutSubviews() {
        super.layoutSubviews()
        sendSubviewToBack(highlight)
    }
}

// MARK: - Suggestion list

/// The mention suggestion list — v5's `CometChatSuggestionView` look (SUG:24-194, SUGS:13-18;
/// spec §4.15): a `background1` card, radius 16, a `strokeLight` border and a soft shadow;
/// rows × 55 plus 8 above and below, at most 200; each row a 40-pt avatar (the picture, else
/// initials in `heading2Bold` white on `extendedPrimary500`), the name in `heading4Medium`,
/// 16 at the sides, no highlight and no separators — with the View toolkit's
/// `CometChatSuggestionList` behaviour: capped height, a loading row, paging at the bottom
/// (`CometChatSuggestionList.kt`).
final class ComposerSuggestionListView: UIView, UITableViewDataSource, UITableViewDelegate {

    let tableView = UITableView(frame: .zero, style: .plain)
    var style = SuggestionViewStyle()
    var theme = CometChatUIKitTheme.shared
    var maxHeight: CGFloat = 200 { didSet { updateHeight() } }
    var showAvatar = true { didSet { tableView.reloadData() } }
    /// The composer container's own answer (`applyStyle`'s `material`): on the glass path the
    /// card drops its fill so that one material shows through it (spec §4.25). Stored rather
    /// than recomputed, so every `applyStyle()` caller gets the same answer. The border, the
    /// corner and v5's shadow are unaffected, and so is the avatar dot's ring — that reads
    /// `style.backgroundColor` directly (`ComposerSuggestionCell.configure`), not this fill.
    var chromeIsMaterial = false
    var onItemClick: ((SuggestionItem) -> Void)?
    var onScrollToBottom: (() -> Void)?
    /// Whether the loading row stands still — Reduce Motion (android-bugs D-80).
    var reduceMotion: () -> Bool = { UIAccessibility.isReduceMotionEnabled }
    private(set) var items: [SuggestionItem] = []
    private(set) var isShowingShimmer = false
    private var heightConstraint: NSLayoutConstraint!
    /// v5's row (SUG:40): 8 above and below a 40-pt avatar, rounded to its 55.
    static let rowHeight: CGFloat = 55
    /// The list's own inset above and below (SUG:52-58).
    static let listInset: CGFloat = 8

    override init(frame: CGRect) {
        super.init(frame: frame)
        accessibilityIdentifier = "cometchat.composer.suggestions"
        accessibilityLabel = CometChatStrings.a11ySuggestionList
        // The card casts a shadow (SUG:84-89), so the list clips, not the card.
        clipsToBounds = false
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.1
        layer.shadowRadius = 10
        layer.shadowOffset = CGSize(width: 1, height: 1)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = Self.rowHeight
        tableView.separatorStyle = .none
        tableView.backgroundColor = .clear
        tableView.clipsToBounds = true
        tableView.contentInset = UIEdgeInsets(top: Self.listInset, left: 0, bottom: Self.listInset, right: 0)
        tableView.register(ComposerSuggestionCell.self, forCellReuseIdentifier: "cell")
        tableView.register(SuggestionShimmerCell.self, forCellReuseIdentifier: SuggestionShimmerCell.reuseIdentifier)
        addSubview(tableView)
        heightConstraint = heightAnchor.constraint(equalToConstant: 0)
        heightConstraint.priority = .defaultHigh
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: topAnchor),
            tableView.leadingAnchor.constraint(equalTo: leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: bottomAnchor),
            heightConstraint,
        ])
    }

    required init?(coder: NSCoder) { fatalError("built in code") }

    func applyStyle() {
        backgroundColor = chromeIsMaterial ? .clear : (style.backgroundColor ?? theme.background1)
        layer.borderColor = (style.borderColor ?? theme.strokeLight).resolvedColor(with: traitCollection).cgColor
        layer.borderWidth = style.borderWidth
        layer.cornerRadius = style.cornerRadius
        tableView.layer.cornerRadius = style.cornerRadius
        tableView.reloadData()
    }

    /// `setList` (Sugg:312-320) — rows hide the loading row.
    func setList(_ list: [SuggestionItem]) {
        if !list.isEmpty { isShowingShimmer = false }
        items = list
        tableView.reloadData()
        updateHeight()
    }

    /// `showShimmer` (Sugg:325-345) — one loading row.
    func showShimmer(_ show: Bool) {
        isShowingShimmer = show
        tableView.reloadData()
        updateHeight()
    }

    private func updateHeight() {
        let rows = isShowingShimmer ? 1 : items.count
        heightConstraint.constant = min(CGFloat(rows) * Self.rowHeight + 2 * Self.listInset, maxHeight)
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        isShowingShimmer ? 1 : items.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if isShowingShimmer {
            let cell = tableView.dequeueReusableCell(withIdentifier: SuggestionShimmerCell.reuseIdentifier,
                                                     for: indexPath)
            if let shimmer = cell as? SuggestionShimmerCell {
                shimmer.configure(base: theme.background2, highlight: theme.background1, animated: !reduceMotion())
            }
            return cell
        }
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        let item = items[indexPath.row]
        (cell as? ComposerSuggestionCell)?.configure(item, style: style, theme: theme,
                                                     showAvatar: showAvatar && !item.hideLeadingIcon)
        cell.accessibilityLabel = CometChatStrings.a11ySuggestion(item.name)
        cell.accessibilityIdentifier = "cometchat.composer.suggestion.\(item.id)"
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: false)
        guard !isShowingShimmer, indexPath.row < items.count else { return }
        onItemClick?(items[indexPath.row])
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        let bottom = scrollView.contentOffset.y + scrollView.bounds.height
        if !items.isEmpty && bottom >= scrollView.contentSize.height - 1 && scrollView.contentSize.height > scrollView.bounds.height {
            onScrollToBottom?()
        }
    }
}

/// A suggestion row in v5's look (SUG:130-194; spec 15.3-15.6): the avatar, the name and, for
/// mention-all, the info line; 8 / 16 margins, no highlight.
final class ComposerSuggestionCell: UITableViewCell {
    /// v5's avatar (AvatarStyle.swift:13-26): 40, a circle; initials in `heading2Bold` white
    /// on `extendedPrimary500` when there is no picture.
    private(set) var avatarSize: CGFloat = 40
    private(set) var avatarBackground: UIColor = CometChatUIKitTheme.shared.extendedPrimary500
    private(set) var avatarTextColor: UIColor = CometChatUIKitTheme.shared.white
    private(set) var avatarFont: UIFont = CometChatUIKitTheme.shared.heading2Bold
    private var itemId: String?
    private var imageTask: Task<Void, Never>?
    /// The row's status dot, when its user is online — read by tests.
    private(set) var onlineDot: StatusDot?

    /// v5's `StatusIndicatorStyle` for the suggestion view: 14 across, a 3-pt border.
    struct StatusDot: Equatable {
        static let size: CGFloat = 14
        static let ringWidth: CGFloat = 3
        /// From the avatar's trailing edge (`CometChatListItem.swift:191`).
        static let trailingInset: CGFloat = 1
        var fill: UIColor
        var ring: UIColor
    }

    /// v5 shows the dot for `.online` and `.available` (`CometChatStatusIndicator.swift:53-58`) — the
    /// strings the mentions formatter stores (`SuggestionUserJSON.statusString`).
    static func isOnline(_ item: SuggestionItem) -> Bool {
        guard let status = item.status?.lowercased() else { return false }
        return status == "online" || status == "available"
    }

    /// `image` with the dot drawn over its bottom-trailing corner — the leading one under
    /// right-to-left, as v5's trailing anchor puts it.
    static func withStatusDot(_ image: UIImage, _ dot: StatusDot?, size: CGFloat, traits: UITraitCollection) -> UIImage {
        guard let dot else { return image }
        let bounds = CGRect(x: 0, y: 0, width: size, height: size)
        let d = StatusDot.size
        let x = traits.layoutDirection == .rightToLeft ? StatusDot.trailingInset : size - StatusDot.trailingInset - d
        let outer = CGRect(x: x, y: size - d, width: d, height: d)
        return UIGraphicsImageRenderer(bounds: bounds).image { _ in
            image.draw(in: bounds)
            traits.performAsCurrent {
                dot.ring.resolvedColor(with: traits).setFill()
                UIBezierPath(ovalIn: outer).fill()
                dot.fill.resolvedColor(with: traits).setFill()
                UIBezierPath(ovalIn: outer.insetBy(dx: StatusDot.ringWidth, dy: StatusDot.ringWidth)).fill()
            }
        }.withRenderingMode(.alwaysOriginal)
    }

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) { fatalError("built in code") }

    override func prepareForReuse() {
        super.prepareForReuse()
        imageTask?.cancel()
        imageTask = nil
        itemId = nil
        onlineDot = nil
    }

    func configure(_ item: SuggestionItem, style: SuggestionViewStyle, theme: CometChatUIKitTheme, showAvatar: Bool) {
        itemId = item.id
        avatarBackground = theme.avatarFallbackBackground
        avatarTextColor = theme.avatarFallbackText
        avatarFont = theme.heading2Bold
        var content = defaultContentConfiguration()
        content.text = item.name
        content.textProperties.font = style.textFont ?? theme.heading4Medium
        content.textProperties.color = style.textColor ?? theme.textPrimary
        if case .string(let info)? = item.data?["infoText"] {
            content.secondaryText = info
            content.secondaryTextProperties.font = style.infoTextFont ?? theme.buttonRegular
            content.secondaryTextProperties.color = style.infoTextColor ?? theme.textSecondary
        }
        content.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16)
        // v5's list item pins its own 16 (SUG:160-165): the cell's system margins (20 on a
        // 390-pt phone) must not widen them — the avatar sat 4 pt right of v5's there.
        content.axesPreservingSuperviewLayoutMargins = []
        // v5's status indicator (SUG:24-30, 209-212; `CometChatListItem.swift:189-192`): a 14-pt dot
        // on an online user's avatar, 1 in from its trailing edge and flush with its bottom —
        // `success` in a 3-pt ring of the list's background.
        let dot = Self.isOnline(item) ? StatusDot(fill: theme.success,
                                                  ring: style.backgroundColor ?? theme.background1) : nil
        onlineDot = dot
        if showAvatar {
            content.image = item.leadingIconName.flatMap { UIImage(systemName: $0) }
                ?? Self.withStatusDot(
                    Self.initialsImage(CometChatUserListItem.initials(for: item.name), size: avatarSize,
                                       background: avatarBackground, textColor: avatarTextColor, font: avatarFont,
                                       traits: traitCollection),
                    dot, size: avatarSize, traits: traitCollection)
            content.imageProperties.tintColor = theme.iconTintSecondary
            content.imageProperties.reservedLayoutSize = CGSize(width: avatarSize, height: avatarSize)
            content.imageProperties.maximumSize = CGSize(width: avatarSize, height: avatarSize)
            content.imageToTextPadding = 12
        }
        contentConfiguration = content
        imageTask?.cancel()
        if showAvatar, item.leadingIconName == nil, let source = item.leadingIconUrl, let url = URL(string: source),
           url.scheme?.hasPrefix("http") == true {
            let id = item.id, size = avatarSize
            imageTask = Task { [weak self] in
                guard let image = await CometChatImageLoader.shared.image(for: url), !Task.isCancelled,
                      let self, self.itemId == id,
                      var content = self.contentConfiguration as? UIListContentConfiguration else { return }
                content.image = Self.withStatusDot(Self.circle(image, size: size), self.onlineDot, size: size,
                                                   traits: self.traitCollection)
                self.contentConfiguration = content
            }
        }
    }

    /// The initials in a filled circle — v5's avatar without a picture. The font shrinks to fit
    /// at the largest text sizes.
    static func initialsImage(_ text: String, size: CGFloat, background: UIColor, textColor: UIColor,
                              font: UIFont, traits: UITraitCollection) -> UIImage {
        let bounds = CGRect(x: 0, y: 0, width: size, height: size)
        return UIGraphicsImageRenderer(bounds: bounds).image { _ in
            traits.performAsCurrent {
                background.resolvedColor(with: traits).setFill()
                UIBezierPath(ovalIn: bounds).fill()
                var f = font
                var attributes: [NSAttributedString.Key: Any] = [.font: f, .foregroundColor: textColor.resolvedColor(with: traits)]
                var measured = (text as NSString).size(withAttributes: attributes)
                let limit = size * 0.8
                if measured.width > limit || measured.height > limit {
                    let scale = min(limit / max(measured.width, 1), limit / max(measured.height, 1))
                    f = f.withSize(f.pointSize * scale)
                    attributes[.font] = f
                    measured = (text as NSString).size(withAttributes: attributes)
                }
                (text as NSString).draw(at: CGPoint(x: (size - measured.width) / 2, y: (size - measured.height) / 2),
                                        withAttributes: attributes)
            }
        }.withRenderingMode(.alwaysOriginal)
    }

    /// A picture cropped to a circle, aspect-filled.
    static func circle(_ image: UIImage, size: CGFloat) -> UIImage {
        let bounds = CGRect(x: 0, y: 0, width: size, height: size)
        return UIGraphicsImageRenderer(bounds: bounds).image { _ in
            UIBezierPath(ovalIn: bounds).addClip()
            let scale = max(size / max(image.size.width, 1), size / max(image.size.height, 1))
            let w = image.size.width * scale, h = image.size.height * scale
            image.draw(in: CGRect(x: (size - w) / 2, y: (size - h) / 2, width: w, height: h))
        }.withRenderingMode(.alwaysOriginal)
    }
}

/// The loading row: the View toolkit's shimmer (`showShimmer`, Sugg:325-345; `CometChatShimmer`
/// — a band of the highlight sweeping left to right over the base) across the row the
/// composer has always drawn in `background2`. Still under Reduce Motion (android-bugs D-80).
final class SuggestionShimmerCell: UITableViewCell {
    static let reuseIdentifier = "shimmer"
    static let animationKey = "shimmer"
    /// Compose's and the View toolkit's default sweep, in seconds.
    static let duration: CFTimeInterval = 1
    let gradient = CAGradientLayer()
    private var base: UIColor = CometChatUIKitTheme.shared.background2
    private var highlight: UIColor = CometChatUIKitTheme.shared.background1
    private var animated = true

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        gradient.startPoint = CGPoint(x: 0, y: 0.5)
        gradient.endPoint = CGPoint(x: 1, y: 0.5)
        contentView.layer.addSublayer(gradient)
        isAccessibilityElement = true
        accessibilityLabel = CometChatStrings.loadingUsers
    }

    required init?(coder: NSCoder) { fatalError("built in code") }

    func configure(base: UIColor, highlight: UIColor, animated: Bool) {
        self.base = base
        self.highlight = highlight
        self.animated = animated
        applyColors()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradient.frame = contentView.bounds
        CATransaction.commit()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        applyColors()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // Core Animation drops a layer's animations when it leaves the window.
        if window != nil { applyColors() }
    }

    private func applyColors() {
        let b = base.resolvedColor(with: traitCollection).cgColor
        let h = highlight.resolvedColor(with: traitCollection).cgColor
        gradient.removeAnimation(forKey: Self.animationKey)
        guard animated else {
            gradient.colors = [b, b]
            gradient.locations = [0, 1]
            return
        }
        gradient.colors = [b, h, h, b]
        gradient.locations = Self.band(at: 0.5)
        let sweep = CABasicAnimation(keyPath: "locations")
        sweep.fromValue = Self.band(at: -0.25)
        sweep.toValue = Self.band(at: 1.25)
        sweep.duration = Self.duration
        sweep.repeatCount = .infinity
        gradient.add(sweep, forKey: Self.animationKey)
    }

    /// The four stops of a band centred at `centre` — the default config's drop-off (0.5).
    static func band(at centre: Double) -> [NSNumber] {
        [centre - 0.25, centre - 0.0005, centre + 0.0005, centre + 0.25].map { NSNumber(value: $0) }
    }
}

// MARK: - Link dialogs

/// The link dialogs, with the View toolkit's behaviour (KT:2410-2532). Add / Edit Link is the
/// Kit's `ComposerLinkDialog`, drawn as v5's system alert (CCMC:2676-2831; appearance spec
/// §4.16, Q4): the text and URL fields, Cancel and Save — Save always enabled, a blank URL
/// changing nothing, as KT:2442-2463. The link popup is still the system alert, as v5
/// (CCMC:2945-2983): the URL — a tap on it opens it, as the View toolkit's `cometchat_link_url`
/// does — then Edit, Remove and Cancel. A tap outside either dismisses it (Android's dialogs;
/// v5's `presentAlertWithDismissGesture`). No Kit styling, except the popup's buttons: they take
/// the Kit's alert tint, `textPrimary`, as every Kit alert does (ENG-57723).
@MainActor
enum ComposerLinkAlerts {

    /// The Add / Edit Link dialog. `onSave` gets the two fields' raw text; `onDismiss` runs once
    /// the dialog has gone, whichever way it went — Cancel, Save or a tap outside.
    static func addLink(title: String, text: String, url: String,
                        onSave: @escaping (_ text: String, _ url: String) -> Void,
                        onDismiss: @escaping () -> Void) -> ComposerLinkDialog {
        let dialog = ComposerLinkDialog(title: title)
        dialog.cardView.accessibilityIdentifier = "cometchat.composer.linkDialog"
        dialog.addTextField { field in
            field.placeholder = CometChatStrings.composerLinkText
            field.text = text
            field.autocapitalizationType = .sentences
            field.clearButtonMode = .whileEditing
            field.accessibilityIdentifier = "cometchat.composer.linkDialog.text"
        }
        dialog.addTextField { field in
            field.placeholder = CometChatStrings.composerLink
            field.text = url
            field.keyboardType = .URL
            field.autocapitalizationType = .none
            field.autocorrectionType = .no
            field.clearButtonMode = .whileEditing
            field.accessibilityIdentifier = "cometchat.composer.linkDialog.url"
        }
        dialog.addAction(ComposerLinkDialogAction(title: CometChatStrings.cancel, style: .cancel) { onDismiss() })
        dialog.addAction(ComposerLinkDialogAction(title: CometChatStrings.composerSave, style: .default) { [weak dialog] in
            onSave(dialog?.textFields?[0].text ?? "", dialog?.textFields?[1].text ?? "")
            onDismiss()
        })
        // A tap outside dismisses it, changing nothing (v5's `presentAlertWithDismissGesture`).
        dialog.onTapOutside = onDismiss
        return dialog
    }

    /// The link alert: titled Link, the URL as its message in v5's 13-pt link colour, Edit and
    /// Cancel in `theme`'s `textPrimary` (the composer's theme is always `.shared`). `onDismiss`
    /// runs once it has gone by Remove or Cancel; Edit hands over to the dialog `onEdit` opens.
    static func linkOptions(url: String, linkColor: UIColor, theme: CometChatUIKitTheme = .shared,
                            onEdit: @escaping () -> Void, onRemove: @escaping () -> Void,
                            onDismiss: @escaping () -> Void) -> UIAlertController {
        let alert = CometChatAlert.controller(title: CometChatStrings.composerLink, message: url, style: .alert,
                                              theme: theme)
        alert.view.accessibilityIdentifier = "cometchat.composer.linkPopup"
        // v5 sets the URL's font and colour through the alert's attributed message (CCMC:2952-2957).
        let key = "attributedMessage"
        if alert.responds(to: NSSelectorFromString(key)) {
            alert.setValue(NSAttributedString(string: url, attributes: [.font: UIFontMetrics.default.scaledFont(for: UIFont.systemFont(ofSize: 13)),
                                                                         .foregroundColor: linkColor]),
                           forKey: key)
        }
        alert.addAction(UIAlertAction(title: CometChatStrings.composerEdit, style: .default) { _ in onEdit() })
        alert.addAction(UIAlertAction(title: CometChatStrings.composerRemove, style: .destructive) { _ in onRemove(); onDismiss() })
        alert.addAction(UIAlertAction(title: CometChatStrings.cancel, style: .cancel) { _ in onDismiss() })
        return alert
    }

    /// Once the link alert is presented: a tap outside it dismisses it; a tap on its `url`
    /// text dismisses it and opens the link. `onDismiss` runs once the alert has gone either way.
    static func installTaps(on alert: UIAlertController, url: String, onDismiss: @escaping () -> Void,
                            openURL: @escaping () -> Void) {
        if let container = alert.view.superview {
            container.isUserInteractionEnabled = true
            container.addGestureRecognizer(ComposerClosureTap { [weak alert] tap in
                if let alert { tappedOutside(alert, at: tap.location(in: alert.view), onDismiss: onDismiss) } })
        }
        alert.view.addGestureRecognizer(ComposerClosureTap { [weak alert] tap in
            if let alert { tappedURL(url, in: alert, at: tap.location(in: alert.view), onDismiss: onDismiss, openURL: openURL) } })
    }

    /// A tap at `point`, in the alert's view: outside the alert, it goes, then `onDismiss` runs.
    /// Returns whether it was outside.
    @discardableResult
    static func tappedOutside(_ alert: UIAlertController, at point: CGPoint, onDismiss: @escaping () -> Void) -> Bool {
        guard !alert.view.bounds.contains(point) else { return false }
        alert.dismiss(animated: true) { onDismiss() }
        return true
    }

    /// A tap at `point`, in the alert's view: on the label showing `url`, the alert goes, then
    /// `onDismiss` and `openURL` run. Returns whether it was on the URL.
    @discardableResult
    static func tappedURL(_ url: String, in alert: UIAlertController, at point: CGPoint,
                          onDismiss: @escaping () -> Void, openURL: @escaping () -> Void) -> Bool {
        guard let label = label(showing: url, in: alert.view),
              label.bounds.contains(alert.view.convert(point, to: label)) else { return false }
        alert.dismiss(animated: true) { onDismiss(); openURL() }
        return true
    }

    static func label(showing text: String, in view: UIView) -> UILabel? {
        if let label = view as? UILabel, label.text == text || label.attributedText?.string == text { return label }
        for sub in view.subviews { if let found = label(showing: text, in: sub) { return found } }
        return nil
    }
}

/// A tap that runs a closure and leaves the touch to the views under it.
final class ComposerClosureTap: UITapGestureRecognizer {
    private let action: (UITapGestureRecognizer) -> Void

    init(_ action: @escaping (UITapGestureRecognizer) -> Void) {
        self.action = action
        super.init(target: nil, action: nil)
        addTarget(self, action: #selector(fire))
        cancelsTouchesInView = false
    }

    /// Runs the closure — the recogniser's action; tests call it to stand in for a tap.
    @objc func fire() { action(self) }
}

/// A button that draws its image aspect-fit in a `glyphSide` square at its centre — the View
/// toolkit's `ImageView` with padding (VLayout:695-701) — keeping the image it was given.
///
/// `nil` draws the image at its own size, centred — v5's plain `UIButton()` — which the
/// `.multiLine` row keeps; the `.singleLine` shapes draw their glyphs into 20 pt (ENG-57383).
final class ComposerFittedGlyphButton: UIButton {
    var glyphSide: CGFloat? {
        didSet {
            guard glyphSide != oldValue else { return }
            imageView?.contentMode = glyphSide == nil ? .center : .scaleAspectFit
            setNeedsLayout()
        }
    }

    init(glyphSide: CGFloat?) {
        self.glyphSide = glyphSide
        super.init(frame: .zero)
        imageView?.contentMode = glyphSide == nil ? .center : .scaleAspectFit
    }

    required init?(coder: NSCoder) { fatalError("built in code") }

    override func imageRect(forContentRect contentRect: CGRect) -> CGRect {
        guard let glyphSide else { return super.imageRect(forContentRect: contentRect) }
        return CGRect(x: contentRect.midX - glyphSide / 2, y: contentRect.midY - glyphSide / 2,
                      width: glyphSide, height: glyphSide)
    }
}
