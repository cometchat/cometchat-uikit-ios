import UIKit
import CometChatCore

// The call log's three non-list screens in UIKit, with iOS v5's metrics — copied from
// `GroupsStateViews.swift` and renamed, as gaps.md CX11 asks, rather than lifted into
// `CometChatListBase` on this branch. The UIKit twins of `CometChatUI`'s call-log states
// (gaps.md CX10).

/// v5's `StateView`: a 120-pt image, the title, the subtitle on up to two lines and, for the
/// error state, a 120 × 40 Retry; 20 between the blocks, two-thirds of the screen wide
/// (v5 `StateView.swift`:16–45, 109–112).
final class CallLogsStateUIView: UIView {
    let imageView = UIImageView()
    let titleLabel = UILabel()
    let subtitleLabel = UILabel()
    let retryButton = UIButton(type: .system)
    var onRetry: (() -> Void)?

    init(showsRetry: Bool) {
        super.init(frame: .zero)
        imageView.contentMode = .scaleAspectFit
        imageView.isAccessibilityElement = false
        titleLabel.numberOfLines = 2
        subtitleLabel.numberOfLines = 2
        for label in [titleLabel, subtitleLabel] {
            label.textAlignment = .center
            label.adjustsFontForContentSizeCategory = true
        }
        retryButton.setTitle(CometChatStrings.retry, for: .normal)
        retryButton.accessibilityIdentifier = "cometchat.state.retry"
        retryButton.addTarget(self, action: #selector(retryTapped), for: .touchUpInside)
        retryButton.isHidden = !showsRetry
        retryButton.clipsToBounds = true

        let text = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        text.axis = .vertical; text.spacing = 4; text.alignment = .fill
        let stack = UIStackView(arrangedSubviews: [imageView, text, retryButton])
        stack.axis = .vertical; stack.spacing = 20; stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            imageView.widthAnchor.constraint(equalToConstant: 120),
            imageView.heightAnchor.constraint(equalToConstant: 120),
            retryButton.widthAnchor.constraint(equalToConstant: 120),
            retryButton.heightAnchor.constraint(equalToConstant: 40),
            text.widthAnchor.constraint(equalTo: stack.widthAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func retryTapped() { onRetry?() }
}

/// v5's `CometChatCallLogShimmer` (V5SH): thirty rows, each a 48-pt disc, a 160 × 22 bar and an
/// 80 × 12 bar, and a 32 × 32 tail (gaps.md CX10), with v5's sweep: a `highlight` band crosses each
/// block every 0.9 s (`CometChatShimmer.swift`:24-30). The model colours stay `surface`, so a
/// snapshot is stable; the sweep runs a bounded number of beats and stops when the view is hidden
/// or leaves the window — a looping animation keeps XCUITest from going idle (traps.md). Still
/// under Reduce Motion.
final class CallLogsShimmerUIView: UIView {
    static let rowCount = 30
    static let animationKey = "cometchat.shimmer"
    /// v5's period, and about 36 s of beats in all.
    static let duration: CFTimeInterval = 0.9
    static let beats: Float = 40
    private(set) var blocks: [ShimmerBlock] = []

    var surface: UIColor = .systemGray5 { didSet { restyle() } }
    var highlight: UIColor = .systemGray4 { didSet { restyle() } }
    var reduceMotion: () -> Bool = { UIAccessibility.isReduceMotionEnabled }

    init() {
        super.init(frame: .zero)
        clipsToBounds = true
        isAccessibilityElement = true
        accessibilityLabel = CometChatStrings.a11yLoadingCallLogs
        accessibilityIdentifier = CallLogsAccessibilityID.shimmer

        let rows = UIStackView()
        rows.axis = .vertical
        rows.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rows)
        for _ in 0..<Self.rowCount { rows.addArrangedSubview(makeRow()) }
        NSLayoutConstraint.activate([
            rows.topAnchor.constraint(equalTo: topAnchor),
            rows.leadingAnchor.constraint(equalTo: leadingAnchor),
            rows.trailingAnchor.constraint(equalTo: trailingAnchor),
            // No bottom constraint: thirty rows are taller than any phone, and the view clips.
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // Core Animation drops a layer's animations when it leaves the window.
        if window != nil { startSweep() } else { stopSweep() }
    }

    override var isHidden: Bool {
        didSet { if isHidden { stopSweep() } else if window != nil { startSweep() } }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        restyle()
    }

    private func restyle() {
        let base = surface.resolvedColor(with: traitCollection).cgColor
        let band = highlight.resolvedColor(with: traitCollection).cgColor
        blocks.forEach { $0.apply(base: base, band: band) }
        if window != nil { startSweep() }
    }

    private func stopSweep() { blocks.forEach { $0.gradient.removeAnimation(forKey: Self.animationKey) } }

    private func startSweep() {
        stopSweep()
        guard !isHidden, !reduceMotion() else { return }
        for block in blocks {
            let sweep = CABasicAnimation(keyPath: "locations")
            sweep.fromValue = [-1.0, -0.5, 0.0]                                    // V5 :25-26
            sweep.toValue = [1.0, 1.5, 2.0]
            sweep.duration = Self.duration
            sweep.repeatCount = Self.beats
            block.gradient.add(sweep, forKey: Self.animationKey)
        }
    }

    private func block(_ width: CGFloat, _ height: CGFloat, radius: CGFloat) -> UIView {
        let v = ShimmerBlock()
        v.layer.cornerRadius = radius
        v.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([v.widthAnchor.constraint(equalToConstant: width),
                                     v.heightAnchor.constraint(equalToConstant: height)])
        let base = surface.resolvedColor(with: traitCollection).cgColor
        v.apply(base: base, band: highlight.resolvedColor(with: traitCollection).cgColor)
        blocks.append(v)
        return v
    }

    private func makeRow() -> UIView {
        let bars = UIStackView(arrangedSubviews: [block(160, 22, radius: 11), block(80, 12, radius: 6)])
        bars.axis = .vertical; bars.spacing = 8; bars.alignment = .leading   // V5SH:39
        let row = UIStackView(arrangedSubviews: [block(48, 48, radius: 24), bars, UIView(), block(32, 32, radius: 8)])
        row.axis = .horizontal; row.spacing = 12; row.alignment = .center
        row.isLayoutMarginsRelativeArrangement = true
        row.directionalLayoutMargins = .init(top: 12, leading: 16, bottom: 12, trailing: 16)
        return row
    }

    /// One placeholder: the base fill, with a horizontal gradient whose band the sweep moves.
    final class ShimmerBlock: UIView {
        let gradient = CAGradientLayer()

        override init(frame: CGRect) {
            super.init(frame: frame)
            clipsToBounds = true
            gradient.startPoint = CGPoint(x: 0, y: 0.5)
            gradient.endPoint = CGPoint(x: 1, y: 0.5)
            gradient.locations = [-1.0, -0.5, 0.0]
            layer.addSublayer(gradient)
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        func apply(base: CGColor, band: CGColor) {
            backgroundColor = UIColor(cgColor: base)
            gradient.colors = [base, band, base]
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            gradient.frame = bounds
        }
    }
}
