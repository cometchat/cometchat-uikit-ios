import UIKit
import ImageIO
import CometChatCore

/// Loads one sticker image. Injected so tests can answer without the network.
typealias StickerImageLoad = @MainActor (String) async -> UIImage?

// MARK: - Layout (v5, stickerkeyboard.md §5)

enum StickerKeyboardMetrics {
    /// Tab bar height (V5K:223).
    static let tabBarHeight: CGFloat = 49
    /// Tab icon — v5's 32 × 32 (V5K:549).
    static let tabIconSize: CGFloat = 32
    /// Between tab icons (V5K:562).
    static let tabSpacing: CGFloat = 20
    /// The tab bar's leading inset (V5K:28).
    static let tabLeadingInset: CGFloat = 20
    /// Separator: 1 pt, 8 pt above the tab bar (V5K:227-228).
    static let separatorHeight: CGFloat = 1
    static let separatorGap: CGFloat = 8
    /// Grid: 4 columns, 16 between, 20 between rows, 16 at the sides, 20 on top
    /// (V5K:40-51, 231-232, 541-557).
    static let columns: CGFloat = 4
    static let columnSpacing: CGFloat = 16
    static let rowSpacing: CGFloat = 20
    static let sideInset: CGFloat = 16
    static let topInset: CGFloat = 20
    /// The grid's height: 210 on phones up to 667 pt tall, 250 otherwise (V5K:236-240).
    static func gridHeight(screenHeight: CGFloat) -> CGFloat { screenHeight <= 667 ? 210 : 250 }
    /// A cell's side: `(width − 3 × 16) / 4` (V5K:542-547), exact as v5 and the SwiftUI grid
    /// take it — floored only to a device pixel, so four cells never wrap (the P3 render test
    /// found whole-point flooring shrinking each row by up to a point).
    static func cellSide(gridWidth: CGFloat, scale: CGFloat) -> CGFloat {
        let exact = (gridWidth - (columns - 1) * columnSpacing) / columns
        let pixels = max(scale, 1)
        return max(0, (exact * pixels).rounded(.down) / pixels)
    }
    /// A cell's corner (v5 `CometChatStickerKeyboardItem.swift:59-60`).
    static let cellCornerRadius: CGFloat = 8
    /// The empty icon (V5K:90) and the Retry button's width (`cometchat_sticker_keyboard.xml:66`).
    static let emptyIconSize: CGFloat = 60
    static let retryButtonWidth: CGFloat = 120
    /// The loading grid: 16 cells, 4 × 4 (`CometChatStickerKeyboard.kt:282-285`).
    static let shimmerCellCount = 16
    /// One pass of the loading shimmer, in seconds — v5's (`CometChatShimmer.swift:26-30`).
    static let shimmerDuration: CFTimeInterval = 0.9
}

// MARK: - Image loading

/// Fetches sticker images. Static images go through the Kit's shared cache; a
/// GIF is decoded into an animated `UIImage`, as Glide animates it on Android
/// (`CometChatStickerKeyboard.kt:48`).
enum StickerImageLoader {

    static func image(for urlString: String) async -> UIImage? {
        guard !urlString.isEmpty, let url = URL(string: urlString) else { return nil }
        if urlString.lowercased().hasSuffix(".gif") { return await animatedGIF(url) }
        return await CometChatImageLoader.shared.image(for: url)
    }

    private static func animatedGIF(_ url: URL) async -> UIImage? {
        guard let (data, response) = try? await URLSession.shared.data(from: url),
              let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode)
        else { return nil }
        return decodeGIF(data)
    }

    /// Every frame with its delay; a single frame is a still image.
    static func decodeGIF(_ data: Data) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let count = CGImageSourceGetCount(source)
        guard count > 1 else { return UIImage(data: data) }
        var frames: [UIImage] = []
        var duration: Double = 0
        for i in 0..<count {
            guard let cg = CGImageSourceCreateImageAtIndex(source, i, nil) else { continue }
            frames.append(UIImage(cgImage: cg))
            let props = CGImageSourceCopyPropertiesAtIndex(source, i, nil) as? [CFString: Any]
            let gif = props?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
            let delay = (gif?[kCGImagePropertyGIFUnclampedDelayTime] as? Double)
                ?? (gif?[kCGImagePropertyGIFDelayTime] as? Double) ?? 0.1
            duration += delay < 0.02 ? 0.1 : delay
        }
        guard !frames.isEmpty else { return nil }
        return UIImage.animatedImage(with: frames, duration: duration)
    }
}

// MARK: - The selected-set tab

/// One tab: the set's icon (its first sticker), centred as v5's (`StickerTabAdapter.kt:66-96`).
/// No bar marks the selected tab — v5 has none (appearance spec 18.4).
final class StickerTabCell: UICollectionViewCell {
    static let reuseIdentifier = "CometChatStickerTabCell"

    let iconView = UIImageView()
    let spinner = UIActivityIndicatorView(style: .medium)
    private(set) var loadTask: Task<Void, Never>?

    override init(frame: CGRect) {
        super.init(frame: frame)
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .scaleAspectFit
        iconView.clipsToBounds = true
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true
        contentView.addSubview(iconView)
        contentView.addSubview(spinner)
        let m = StickerKeyboardMetrics.self
        NSLayoutConstraint.activate([
            iconView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: m.tabIconSize),
            iconView.heightAnchor.constraint(equalToConstant: m.tabIconSize),
            spinner.centerXAnchor.constraint(equalTo: iconView.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: iconView.centerYAnchor),
        ])
        isAccessibilityElement = true
        // The SwiftUI keyboard's identifier, so a UI test drives either toolkit by it.
        accessibilityIdentifier = StickerKeyboardAccessibilityID.tab
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(with set: StickerSet, isSelected: Bool, loader: @escaping StickerImageLoad) {
        // "Sticker set: <name>" (`StickerTabAdapter.kt:93-95`).
        accessibilityLabel = CometChatStrings.stickerSet + ": " + set.name
        // `.selected` on the selected set is a deviation (android-bugs.md D-18).
        accessibilityTraits = isSelected ? [.button, .selected] : .button

        loadTask?.cancel()
        iconView.image = nil
        spinner.startAnimating()
        let url = set.iconURL
        loadTask = Task { [weak self] in
            let image = await loader(url)
            guard !Task.isCancelled, let self else { return }
            self.spinner.stopAnimating()
            self.iconView.image = image
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        loadTask?.cancel()
        loadTask = nil
        iconView.image = nil
        spinner.stopAnimating()
    }
}

// MARK: - A sticker

/// One sticker: aspect-fit, corner 8, a medium spinner while loading (v5
/// `CometChatStickerKeyboardItem.swift:54-98`). A failed load retries the same
/// URL once (`StickerGridAdapter.kt:51-59`) and then shows v5's
/// `default-sticker-image` (`CometChatStickerKeyboardItem.swift:84-97`; spec 18.7).
final class StickerGridCell: UICollectionViewCell {
    static let reuseIdentifier = "CometChatStickerGridCell"

    let imageView = UIImageView()
    let spinner = UIActivityIndicatorView(style: .medium)
    private(set) var sticker: Sticker?
    private(set) var loadTask: Task<Void, Never>?

    override init(frame: CGRect) {
        super.init(frame: frame)
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFit
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = StickerKeyboardMetrics.cellCornerRadius
        contentView.layer.cornerRadius = StickerKeyboardMetrics.cellCornerRadius
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true
        contentView.addSubview(imageView)
        contentView.addSubview(spinner)
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            imageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            spinner.centerXAnchor.constraint(equalTo: imageView.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: imageView.centerYAnchor),
        ])
        isAccessibilityElement = true
        accessibilityTraits = [.button, .image]
        accessibilityIdentifier = StickerKeyboardAccessibilityID.sticker
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(with sticker: Sticker, loader: @escaping StickerImageLoad) {
        self.sticker = sticker
        // The sticker's name, or "Sticker" when it has none (`StickerGridAdapter.kt:90-92`).
        accessibilityLabel = sticker.name.isEmpty ? CometChatStrings.sticker : sticker.name

        loadTask?.cancel()
        imageView.image = nil
        spinner.startAnimating()
        let url = sticker.url
        loadTask = Task { [weak self] in
            var image = await loader(url)
            // Glide's `.error(fallbackRequest)`: the same URL, once more.
            if image == nil, !Task.isCancelled { image = await loader(url) }
            guard !Task.isCancelled, let self else { return }
            self.spinner.stopAnimating()
            self.imageView.image = image ?? CometChatAsset.stickerPlaceholder.uiImage
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        loadTask?.cancel()
        loadTask = nil
        sticker = nil
        imageView.image = nil
        spinner.stopAnimating()
    }
}

// MARK: - A page: one set's grid

/// One page of the pager — a set's stickers in a 4-column grid
/// (`StickerPagerAdapter.kt:42-75`), laid out as v5's.
final class StickerPageCell: UICollectionViewCell, UICollectionViewDataSource,
                             UICollectionViewDelegateFlowLayout {
    static let reuseIdentifier = "CometChatStickerPageCell"

    let gridView: UICollectionView
    private(set) var stickers: [Sticker] = []
    private var loader: StickerImageLoad = { _ in nil }
    private var onTap: ((Sticker) -> Void)?

    override init(frame: CGRect) {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .vertical
        layout.minimumLineSpacing = StickerKeyboardMetrics.rowSpacing
        layout.minimumInteritemSpacing = StickerKeyboardMetrics.columnSpacing
        gridView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(frame: frame)
        gridView.translatesAutoresizingMaskIntoConstraints = false
        gridView.backgroundColor = .clear
        gridView.showsVerticalScrollIndicator = false
        gridView.showsHorizontalScrollIndicator = false
        gridView.contentInset = UIEdgeInsets(top: StickerKeyboardMetrics.topInset, left: 0, bottom: 0, right: 0)
        gridView.register(StickerGridCell.self, forCellWithReuseIdentifier: StickerGridCell.reuseIdentifier)
        gridView.dataSource = self
        gridView.delegate = self
        contentView.addSubview(gridView)
        let side = StickerKeyboardMetrics.sideInset
        NSLayoutConstraint.activate([
            gridView.topAnchor.constraint(equalTo: contentView.topAnchor),
            gridView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            gridView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: side),
            gridView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -side),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(with stickers: [Sticker], loader: @escaping StickerImageLoad,
                   onTap: @escaping (Sticker) -> Void) {
        self.stickers = stickers
        self.loader = loader
        self.onTap = onTap
        gridView.reloadData()
        gridView.setContentOffset(CGPoint(x: 0, y: -gridView.contentInset.top), animated: false)
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        stickers.count
    }

    func collectionView(_ collectionView: UICollectionView,
                        cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: StickerGridCell.reuseIdentifier,
                                                      for: indexPath) as! StickerGridCell
        cell.configure(with: stickers[indexPath.item], loader: loader)
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard stickers.indices.contains(indexPath.item) else { return }
        onTap?(stickers[indexPath.item])
    }

    func collectionView(_ collectionView: UICollectionView, layout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize {
        let side = StickerKeyboardMetrics.cellSide(gridWidth: collectionView.bounds.width,
                                                   scale: collectionView.traitCollection.displayScale)
        return CGSize(width: side, height: side)
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        stickers = []
        onTap = nil
        gridView.reloadData()
    }
}

// MARK: - Loading

/// The loading grid: 16 placeholder cells, 4 columns, v5's cell size and
/// spacing — and no tab placeholders (`CometChatStickerKeyboard.kt:280-288`).
/// Each cell is v5's shimmer (`CometChatShimmer.swift:13-30`; `UIView+Extensions.swift`
/// `addGradientLayer`): ``placeholderColor`` with a band of ``highlightColor``
/// sweeping left to right every 0.9 s (spec 18.5). Still, in the base colour, under
/// Reduce Motion (as the composer's suggestion shimmer, android-bugs D-80).
final class StickerShimmerView: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    let gridView: UICollectionView
    /// The base — v5's `backgroundColor04`.
    var placeholderColor: UIColor = CometChatUIKitTheme.shared.background4 {
        didSet { gridView.reloadData() }
    }
    /// The sweeping band — v5's `backgroundColor03`.
    var highlightColor: UIColor = CometChatUIKitTheme.shared.background3 {
        didSet { gridView.reloadData() }
    }
    /// Whether the system asks for reduced motion. Tests swap it.
    var reduceMotion: () -> Bool = { UIAccessibility.isReduceMotionEnabled }
    /// Between ``startShimmer()`` and ``stopShimmer()``.
    private(set) var isShimmering = false

    override init(frame: CGRect) {
        let layout = UICollectionViewFlowLayout()
        layout.minimumLineSpacing = StickerKeyboardMetrics.rowSpacing
        layout.minimumInteritemSpacing = StickerKeyboardMetrics.columnSpacing
        gridView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(frame: frame)
        gridView.translatesAutoresizingMaskIntoConstraints = false
        gridView.backgroundColor = .clear
        gridView.isScrollEnabled = false
        gridView.contentInset = UIEdgeInsets(top: StickerKeyboardMetrics.topInset, left: 0, bottom: 0, right: 0)
        gridView.register(StickerShimmerCell.self, forCellWithReuseIdentifier: StickerShimmerCell.reuseIdentifier)
        gridView.dataSource = self
        gridView.delegate = self
        addSubview(gridView)
        let side = StickerKeyboardMetrics.sideInset
        NSLayoutConstraint.activate([
            gridView.topAnchor.constraint(equalTo: topAnchor),
            gridView.bottomAnchor.constraint(equalTo: bottomAnchor),
            gridView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: side),
            gridView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -side),
        ])
        isAccessibilityElement = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func startShimmer() {
        guard !isShimmering else { return }
        isShimmering = true
        gridView.reloadData()
    }

    func stopShimmer() {
        guard isShimmering else { return }
        isShimmering = false
        gridView.reloadData()
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        StickerKeyboardMetrics.shimmerCellCount
    }

    func collectionView(_ collectionView: UICollectionView,
                        cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: StickerShimmerCell.reuseIdentifier,
                                                      for: indexPath) as! StickerShimmerCell
        cell.configure(base: placeholderColor, highlight: highlightColor,
                       animated: isShimmering && !reduceMotion())
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, layout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize {
        let side = StickerKeyboardMetrics.cellSide(gridWidth: collectionView.bounds.width,
                                                   scale: collectionView.traitCollection.displayScale)
        return CGSize(width: side, height: side)
    }
}

/// One loading placeholder: v5's gradient — base, highlight, base, left to right —
/// its stops moving from `[-1, -0.5, 0]` to `[1, 1.5, 2]` (`CometChatShimmer.swift:24-30`).
final class StickerShimmerCell: UICollectionViewCell {
    static let reuseIdentifier = "CometChatStickerShimmerCell"
    static let animationKey = "shimmer"
    let gradient = CAGradientLayer()
    private var base: UIColor = CometChatUIKitTheme.shared.background4
    private var highlight: UIColor = CometChatUIKitTheme.shared.background3
    private var animated = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.layer.cornerRadius = StickerKeyboardMetrics.cellCornerRadius
        contentView.layer.masksToBounds = true
        gradient.startPoint = CGPoint(x: 0, y: 0.5)
        gradient.endPoint = CGPoint(x: 1, y: 0.5)
        contentView.layer.addSublayer(gradient)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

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
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradient.colors = [b, h, b]
        // The model sits at the sweep's start — the base alone — so a still frame is the base.
        gradient.locations = Self.stops(at: 0)
        CATransaction.commit()
        gradient.removeAnimation(forKey: Self.animationKey)
        guard animated else { return }
        let sweep = CABasicAnimation(keyPath: "locations")
        sweep.fromValue = Self.stops(at: 0)
        sweep.toValue = Self.stops(at: 1)
        sweep.duration = StickerKeyboardMetrics.shimmerDuration
        sweep.repeatCount = .infinity
        gradient.add(sweep, forKey: Self.animationKey)
    }

    /// v5's three stops at `progress` through the sweep: `[-1, -0.5, 0]` → `[1, 1.5, 2]`.
    static func stops(at progress: Double) -> [NSNumber] {
        [-1, -0.5, 0].map { NSNumber(value: $0 + 2 * progress) }
    }
}
