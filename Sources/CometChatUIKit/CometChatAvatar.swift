import UIKit
import CometChatCore

/// **The avatar, on its own** — v5's `CometChatAvatar` (`Shared/Views/Avatar/CometChatAvatar.swift`),
/// for screens an integrator builds around the Kit: a profile page, a details screen, a custom row.
///
/// An image when its URL loads, the name's initials on a disc until then or when there is none.
/// It looks like every other avatar in this toolkit: white initials on `extendedPrimary500`, a
/// circle unless ``AvatarStyle/cornerRadius`` says otherwise, and the image through
/// Core's shared cache, so a face loaded by the conversations list is not fetched again.
///
/// ```swift
/// let avatar = CometChatAvatar()
/// avatar.style.textFont = CometChatUIKitTheme.shared.titleBold
/// avatar.setAvatar(avatarUrl: user.avatar, with: user.name)
/// ```
///
/// v5 subclassed `UIImageView`. This is a `UIView` holding an initials label under an image view,
/// as the toolkit's rows draw theirs. `set(image:)`, `setAvatar(avatarUrl:with:)`, `cancel()` and
/// `reset()` keep v5's names. Size it with constraints, or give ``AvatarStyle/size`` for
/// an intrinsic size.
@objc(CometChatAvatar)
@MainActor
open class CometChatAvatar: UIView {

    /// The default every new avatar copies. Change it before creating avatars.
    @objc public static var style = AvatarStyle()

    /// This avatar's look. Unset values follow ``theme``.
    @objc public var style: AvatarStyle = CometChatAvatar.style.makeCopy() {
        didSet { setupStyle() }
    }

    @objc public var theme = CometChatUIKitTheme.shared { didSet { setupStyle() } }

    /// The initials, shown until (or unless) an image is on screen.
    @objc public let initialsLabel = UILabel()
    /// The image, layered over the initials and hidden while there is none.
    @objc public let imageView = UIImageView()

    /// The name the initials came from.
    @objc public private(set) var name: String?
    /// The URL last asked for.
    @objc public private(set) var avatarURL: String?

    private var imageTask: Task<Void, Never>?

    public override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        clipsToBounds = true
        isAccessibilityElement = false
        for view in [initialsLabel, imageView] as [UIView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
            NSLayoutConstraint.activate([
                view.leadingAnchor.constraint(equalTo: leadingAnchor),
                view.trailingAnchor.constraint(equalTo: trailingAnchor),
                view.topAnchor.constraint(equalTo: topAnchor),
                view.bottomAnchor.constraint(equalTo: bottomAnchor),
            ])
        }
        // The avatar's size is its own — its constraints, or `style.size` — never its content's: an
        // image view pinned to the edges would otherwise grow the avatar to the photo's pixel size.
        for view in [initialsLabel, imageView] as [UIView] {
            for axis in [NSLayoutConstraint.Axis.horizontal, .vertical] {
                view.setContentHuggingPriority(.init(1), for: axis)
                view.setContentCompressionResistancePriority(.init(1), for: axis)
            }
        }
        initialsLabel.textAlignment = .center
        initialsLabel.adjustsFontSizeToFitWidth = true
        initialsLabel.minimumScaleFactor = 0.3
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.isHidden = true
        // A CGColor border does not follow the appearance by itself.
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: CometChatAvatar, _: UITraitCollection) in
            self.setupStyle()
        }
        setupStyle()
    }

    /// Applies ``style`` over ``theme``. **Override point**; call `super`.
    @objc open func setupStyle() {
        let s = style
        initialsLabel.backgroundColor = s.backgroundColor ?? theme.avatarFallbackBackground
        initialsLabel.textColor = s.textColor ?? theme.avatarFallbackText
        initialsLabel.font = s.textFont ?? theme.heading2Bold
        layer.borderWidth = s.borderWidth
        layer.borderColor = (s.borderColor ?? .clear).resolvedColor(with: traitCollection).cgColor
        invalidateIntrinsicContentSize()
        setNeedsLayout()
    }

    open override var intrinsicContentSize: CGSize {
        style.size > 0 ? CGSize(width: style.size, height: style.size)
                       : CGSize(width: UIView.noIntrinsicMetric, height: UIView.noIntrinsicMetric)
    }

    open override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = style.cornerRadius >= 0 ? style.cornerRadius : min(bounds.width, bounds.height) / 2
    }

    /// The image at `avatarUrl` when it loads, `name`'s initials until then and when it does not.
    /// v5's call.
    @discardableResult
    @objc open func setAvatar(avatarUrl: String? = nil, with name: String? = nil) -> Self {
        self.name = name
        avatarURL = avatarUrl
        initialsLabel.text = Self.initials(for: name ?? "")
        loadAvatar(avatarUrl.flatMap { $0.isEmpty ? nil : URL(string: $0) })
        return self
    }

    /// An image of your own in place of a URL. The initials stay underneath.
    @discardableResult
    @objc open func set(image: UIImage) -> Self {
        imageTask?.cancel()
        avatarURL = nil
        imageView.image = image
        imageView.isHidden = false
        return self
    }

    /// Stops the image load in flight.
    @objc open func cancel() {
        imageTask?.cancel()
        imageTask = nil
    }

    /// Back to empty: no image, no initials. For reuse in a cell's `prepareForReuse`.
    @objc open func reset() {
        cancel()
        name = nil
        avatarURL = nil
        initialsLabel.text = nil
        imageView.image = nil
        imageView.isHidden = true
    }

    /// Loads through Core's shared cache. **Override point** for Kingfisher/Nuke.
    @objc open func loadAvatar(_ url: URL?) {
        imageTask?.cancel()
        imageView.isHidden = true
        imageView.image = nil
        guard let url else { return }
        imageTask = Task { [weak self] in
            let image = await CometChatImageLoader.shared.image(for: url)
            guard !Task.isCancelled, let self, let image else { return }
            self.imageView.image = image
            self.imageView.isHidden = false
        }
    }

    /// Same rule as the SwiftUI avatar and the toolkit's rows, so a name renders identically
    /// everywhere: the first letter of up to two words, `#` when there are none.
    static func initials(for title: String) -> String {
        let letters = title.split(separator: " ").prefix(2).compactMap { word in
            word.first(where: \.isLetter)
        }
        return letters.isEmpty ? "#" : String(letters).uppercased()
    }
}
