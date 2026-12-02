import UIKit
import CometChatCore

/// The reaction list's loading shimmer — v5's `CometChatReactionListShimmer`
/// (`Shimmer Views/ReactionListShimmer.swift:11-66` @ 0ae93423b): ``cellCount`` rows of a 40 pt
/// disc, a 20 pt name bar (radius 8) and a 24 pt trailing disc, `background4` with a
/// `background3` band sweeping every 0.9 s. v6 UIKit has no `CometChatShimmerView` base, so it is
/// a plain `UIView`; still under Reduce Motion.
@objc(CometChatReactionListShimmer)
@MainActor
open class CometChatReactionListShimmer: UIView {

    /// The number of rows. v5's default, 10.
    @objc public var cellCount: Int = 10 {
        didSet { rebuild() }
    }

    /// The base — `background4`.
    var baseColor: UIColor = CometChatUIKitTheme.shared.background4 { didSet { applyColors() } }
    /// The sweeping band — `background3`.
    var highlightColor: UIColor = CometChatUIKitTheme.shared.background3 { didSet { applyColors() } }
    /// Whether the system asks for reduced motion. Tests swap it.
    var reduceMotion: () -> Bool = { UIAccessibility.isReduceMotionEnabled }
    /// Between ``startShimmer()`` and ``stopShimmer()``.
    private(set) var isShimmering = false

    private let stack = UIStackView()
    private(set) var gradients: [CAGradientLayer] = []
    private var shapes: [UIView] = []

    public override init(frame: CGRect) {
        super.init(frame: frame)
        stack.axis = .vertical
        stack.spacing = 0
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: ReactionListUIKitMetrics.tableInset),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -ReactionListUIKitMetrics.tableInset),
        ])
        clipsToBounds = true
        isAccessibilityElement = true
        accessibilityLabel = ReactionListText.shimmerLabel
        accessibilityIdentifier = "cometchat.reactionList.shimmer"
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (shimmer: CometChatReactionListShimmer, _) in
            shimmer.applyColors()
        }
        rebuild()
    }

    @objc public convenience init() { self.init(frame: .zero) }

    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Starts the sweep.
    @objc open func startShimmer() {
        isShimmering = true
        applyColors()
    }

    /// Stops the sweep; the shapes stay in the base colour.
    @objc open func stopShimmer() {
        isShimmering = false
        applyColors()
    }

    private func rebuild() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        shapes = []
        gradients = []
        for _ in 0..<max(0, cellCount) {
            let row = UIView()
            row.translatesAutoresizingMaskIntoConstraints = false
            let avatar = shape(radius: 20), name = shape(radius: 8), tail = shape(radius: 12)
            [avatar, name, tail].forEach(row.addSubview)
            NSLayoutConstraint.activate([
                avatar.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
                avatar.topAnchor.constraint(equalTo: row.topAnchor, constant: 12),
                avatar.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -12),
                avatar.widthAnchor.constraint(equalToConstant: 40),
                avatar.heightAnchor.constraint(equalToConstant: 40),
                name.leadingAnchor.constraint(equalTo: avatar.trailingAnchor, constant: 12),
                name.centerYAnchor.constraint(equalTo: avatar.centerYAnchor),
                name.heightAnchor.constraint(equalToConstant: 20),
                tail.leadingAnchor.constraint(equalTo: name.trailingAnchor, constant: 12),
                tail.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),
                tail.centerYAnchor.constraint(equalTo: avatar.centerYAnchor),
                tail.widthAnchor.constraint(equalToConstant: 24),
                tail.heightAnchor.constraint(equalToConstant: 24),
            ])
            stack.addArrangedSubview(row)
        }
        applyColors()
    }

    private func shape(radius: CGFloat) -> UIView {
        let v = UIView()
        v.translatesAutoresizingMaskIntoConstraints = false
        v.layer.cornerRadius = radius
        v.layer.masksToBounds = true
        let g = CAGradientLayer()
        g.startPoint = CGPoint(x: 0, y: 0.5)
        g.endPoint = CGPoint(x: 1, y: 0.5)
        v.layer.addSublayer(g)
        shapes.append(v)
        gradients.append(g)
        return v
    }

    open override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (shape, gradient) in zip(shapes, gradients) { gradient.frame = shape.bounds }
        CATransaction.commit()
    }

    open override func didMoveToWindow() {
        super.didMoveToWindow()
        // Core Animation drops a layer's animations when it leaves the window.
        if window != nil { applyColors() }
    }

    private func applyColors() {
        let b = baseColor.resolvedColor(with: traitCollection).cgColor
        let h = highlightColor.resolvedColor(with: traitCollection).cgColor
        let animated = isShimmering && !reduceMotion()
        for gradient in gradients {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            gradient.colors = [b, h, b]
            gradient.locations = Self.stops(at: 0)
            CATransaction.commit()
            gradient.removeAnimation(forKey: "shimmer")
            guard animated else { continue }
            let sweep = CABasicAnimation(keyPath: "locations")
            sweep.fromValue = Self.stops(at: 0)
            sweep.toValue = Self.stops(at: 1)
            sweep.duration = 0.9
            sweep.repeatCount = .infinity
            gradient.add(sweep, forKey: "shimmer")
        }
    }

    /// v5's three stops at `progress` through the sweep: `[-1, -0.5, 0]` → `[1, 1.5, 2]`.
    static func stops(at progress: Double) -> [NSNumber] {
        [-1, -0.5, 0].map { NSNumber(value: $0 + 2 * progress) }
    }
}

/// v5's reaction-list geometry for the UIKit toolkit (`CometChatReactionList.swift` @ 0ae93423b).
enum ReactionListUIKitMetrics {
    static let stripTopInset: CGFloat = 20
    static let stripHeight: CGFloat = 48
    static let tabsPerWidth: CGFloat = 6
    static let tabLabelInset: CGFloat = 8
    static let indicatorHeight: CGFloat = 3
    static let tableInset: CGFloat = 4
    static let rowVerticalMargin: CGFloat = 12
    static let rowHorizontalMargin: CGFloat = 16
    static let rowSpacing: CGFloat = 12
    static let titleSpacing: CGFloat = 2
    static let avatarSize: CGFloat = 32
    static let itemSeparatorInset: CGFloat = 16
    static let errorInset: CGFloat = 16
}
