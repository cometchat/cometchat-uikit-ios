import UIKit
import CometChatCore

// The screen's empty, error and loading views — v5's, in UIKit (savedmessages/CometChatUIKit.md
// §5). The list base shows a bare label and a spinner for these; this screen shows these.

/// v5's `StateView` (`Shared/Helpers/StateView.swift`): a 120-pt image, the title on one line,
/// the subtitle on two, centred, 20 between the blocks, two-thirds of the screen wide — and **no
/// retry**: Android ships none (SM-SV8), so the six `retryButton*` style fields are inert.
@MainActor
open class SavedMessagesStateView: UIView {
    @objc public let iconView = UIImageView()
    @objc public let titleLabel = UILabel()
    @objc public let subtitleLabel = UILabel()

    public override init(frame: CGRect) {
        super.init(frame: frame)
        iconView.contentMode = .scaleAspectFit
        iconView.isAccessibilityElement = false
        titleLabel.numberOfLines = 1
        titleLabel.accessibilityTraits = .header
        subtitleLabel.numberOfLines = 2
        for label in [titleLabel, subtitleLabel] {
            label.textAlignment = .center
            label.adjustsFontForContentSizeCategory = true
        }
        let text = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        text.axis = .vertical; text.spacing = 4; text.alignment = .fill
        let stack = UIStackView(arrangedSubviews: [iconView, text])
        stack.axis = .vertical; stack.spacing = 20; stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 120),
            iconView.heightAnchor.constraint(equalToConstant: 120),
            text.widthAnchor.constraint(equalTo: stack.widthAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
        // v5's width — two-thirds of the screen (`StateView.swift:109`) — is the controller's
        // constraint, against its view.
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
}

/// v5's `SavedMessagesShimmerView` (V5SH `:11-62`): ``cellCount`` rows (10), each a 48-pt disc, a
/// 120 × 18 bar (radius 9) over a 210 × 12 bar (radius 6), 8 between them, in
/// `shimmerColor1`, pulsing towards `shimmerColor2` while on screen. Android draws nothing while
/// loading (SM-SV3); the state is Android's, the look v5's (SM-D9, §6.1 C5).
@MainActor
open class SavedMessagesShimmerView: UIView {

    /// v5's count, settable as v5's is.
    @objc public var cellCount: Int = 10 { didSet { rebuild() } }

    private let rows = UIStackView()
    private var blocks: [UIView] = []
    private var color1: UIColor = .systemGray5
    private var color2: UIColor = .systemGray4

    public override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        isAccessibilityElement = true
        accessibilityLabel = CometChatStrings.audioLoadingAccessibility
        accessibilityIdentifier = "cometchat.savedMessages.shimmer"
        rows.axis = .vertical
        rows.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rows)
        NSLayoutConstraint.activate([
            rows.topAnchor.constraint(equalTo: topAnchor),
            rows.leadingAnchor.constraint(equalTo: leadingAnchor),
            rows.trailingAnchor.constraint(equalTo: trailingAnchor),
            // No bottom: ten rows outgrow a small phone, and the view clips.
        ])
        rebuild()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The two shimmer colours — the style's `shimmerColor1` / `shimmerColor2`.
    public func apply(color1: UIColor, color2: UIColor) {
        self.color1 = color1
        self.color2 = color2
        blocks.forEach { $0.backgroundColor = color1 }
        if window != nil { startPulse() }
    }

    open override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { startPulse() } else { stopPulse() }
    }

    /// Hidden — the screen left the loading state — the pulse stops: a repeating animation on a
    /// view nobody sees would keep the app from ever going idle (XCUITest waits for idle).
    open override var isHidden: Bool {
        didSet { if isHidden { stopPulse() } else if window != nil { startPulse() } }
    }

    private func stopPulse() { blocks.forEach { $0.layer.removeAnimation(forKey: "cometchat.shimmer") } }

    /// A presentation-layer pulse: the model colour stays `color1`, so a snapshot is stable. A
    /// bounded number of beats (about 36 s), so even a screen left loading goes idle.
    private func startPulse() {
        guard !isHidden else { return }
        for block in blocks {
            let pulse = CABasicAnimation(keyPath: "backgroundColor")
            pulse.fromValue = color1.resolvedColor(with: traitCollection).cgColor
            pulse.toValue = color2.resolvedColor(with: traitCollection).cgColor
            pulse.duration = 0.9
            pulse.autoreverses = true
            pulse.repeatCount = 20
            block.layer.add(pulse, forKey: "cometchat.shimmer")
        }
    }

    private func rebuild() {
        rows.arrangedSubviews.forEach { $0.removeFromSuperview() }
        blocks = []
        for _ in 0..<max(cellCount, 0) { rows.addArrangedSubview(makeRow()) }
        if window != nil { startPulse() }
    }

    private func block(_ width: CGFloat, _ height: CGFloat, radius: CGFloat) -> UIView {
        let v = UIView()
        v.backgroundColor = color1
        v.layer.cornerRadius = radius
        v.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([v.widthAnchor.constraint(equalToConstant: width),
                                     v.heightAnchor.constraint(equalToConstant: height)])
        blocks.append(v)
        return v
    }

    private func makeRow() -> UIView {
        let bars = UIStackView(arrangedSubviews: [block(120, 18, radius: 9), block(210, 12, radius: 6)])
        bars.axis = .vertical; bars.spacing = 8; bars.alignment = .leading
        let row = UIStackView(arrangedSubviews: [block(48, 48, radius: 24), bars, UIView()])
        row.axis = .horizontal; row.spacing = 12; row.alignment = .center
        row.isLayoutMarginsRelativeArrangement = true
        row.directionalLayoutMargins = .init(top: 12, leading: 16, bottom: 12, trailing: 16)
        return row
    }

    /// The blocks — a test seam.
    var blocksForTesting: [UIView] { blocks }
}
