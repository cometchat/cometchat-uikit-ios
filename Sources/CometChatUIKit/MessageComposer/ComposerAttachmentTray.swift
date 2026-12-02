import UIKit
import AVFoundation
import CometChatCore

/// The attachment tray — v5's `CometChatAttachmentTray` / `CometChatAttachmentTileCell`
/// look (72 pt media thumbnails, 200 × 72 file and audio cards) with the View toolkit's
/// `CometChatAttachmentTileAdapter` behaviour (`CometChatAttachmentTileAdapter.kt`, "TILE"):
///
/// - a tap retries a failed tile, shows a rejected tile's reason, and opens an uploaded
///   image or video; an uploading tile ignores it (TILE:545-557);
/// - the ✕ cancels an uploading tile and removes any other — both remove it (TILE:559-567);
/// - an uploaded audio card plays in place, one at a time (TILE:366-420).
final class ComposerAttachmentTray: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {

    let collectionView: UICollectionView
    var theme = CometChatUIKitTheme.shared { didSet { collectionView.reloadData() } }
    private(set) var tiles: [AttachmentUploadTile] = []

    var onCancel: ((AttachmentUploadTile) -> Void)?
    var onRemove: ((AttachmentUploadTile) -> Void)?
    var onRetry: ((AttachmentUploadTile) -> Void)?
    var onClick: ((AttachmentUploadTile) -> Void)?
    var onRejected: ((AttachmentUploadTile) -> Void)?

    // One player for the whole tray (TILE:15-27).
    private(set) var playingFileId: String?
    private var player: AVAudioPlayer?
    private var ticker: Timer?

    static let mediaSize = CGSize(width: 72, height: 72)
    static let chipSize = CGSize(width: 200, height: 72)
    /// The tiles' row: 10 above, the 72-pt tiles, 6 below.
    static let rowHeight: CGFloat = mediaSize.height + 16

    /// The `.singleLine` card behind the tiles (ENG-57383 §3, §4; Ashfaq, 2026-11-18) — clear
    /// and edge to edge in `.multiLine`.
    let card = UIView()
    /// The card's Liquid Glass, behind the tiles.
    let cardGlass = UIVisualEffectView(effect: nil)
    /// The card's surface; `nil` draws none (`.multiLine`).
    private(set) var cardSurface: ComposerShapeSurface?
    private var cardEdges: [NSLayoutConstraint] = []
    private var heightConstraint: NSLayoutConstraint!

    override init(frame: CGRect) {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        // v5's tray (TRAY:23-65; spec 14.1): 10 above, 6 below, 12 at the sides, 8 apart.
        layout.minimumLineSpacing = 8
        // Items of different widths sit in one row, so the flow layout spaces them by the
        // inter-item spacing too (default 10; the P3 render test found the tiles 10 apart).
        layout.minimumInteritemSpacing = 8
        layout.sectionInset = UIEdgeInsets(top: 10, left: 12, bottom: 6, right: 12)
        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(frame: frame)
        accessibilityIdentifier = "cometchat.composer.tray"
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.backgroundColor = .clear
        collectionView.showsHorizontalScrollIndicator = false
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(ComposerAttachmentTileCell.self, forCellWithReuseIdentifier: ComposerAttachmentTileCell.reuseId)
        card.translatesAutoresizingMaskIntoConstraints = false
        card.accessibilityIdentifier = "cometchat.composer.trayCard"
        cardGlass.translatesAutoresizingMaskIntoConstraints = false
        cardGlass.isUserInteractionEnabled = false
        cardGlass.isHidden = true
        addSubview(card)
        card.addSubview(cardGlass)
        card.addSubview(collectionView)
        cardEdges = [
            card.topAnchor.constraint(equalTo: topAnchor),
            card.leadingAnchor.constraint(equalTo: leadingAnchor),
            trailingAnchor.constraint(equalTo: card.trailingAnchor),
            bottomAnchor.constraint(equalTo: card.bottomAnchor),
        ]
        heightConstraint = heightAnchor.constraint(equalToConstant: Self.rowHeight)
        NSLayoutConstraint.activate(cardEdges + [
            cardGlass.topAnchor.constraint(equalTo: card.topAnchor),
            cardGlass.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            cardGlass.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            cardGlass.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            collectionView.topAnchor.constraint(equalTo: card.topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            heightConstraint,
        ])
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _: UITraitCollection) in
            self.applyCardBorderColor()
        }
    }

    /// The `.singleLine` card, as the preview cards (`ComposerMessagePreviewView.applyCard`): 12
    /// from the sides and 8 above the input row, the surface's glass or fill, outline and corner.
    /// `nil` is `.multiLine`'s tray, edge to edge with nothing behind it, as before.
    func applyCard(_ surface: ComposerShapeSurface?) {
        cardSurface = surface
        let inset: CGFloat = surface == nil ? 0 : ComposerShapeMetrics.sideMargin
        let top: CGFloat = surface == nil ? 0 : ComposerShapeMetrics.cardBottomSpacing
        cardEdges[0].constant = top
        cardEdges[1].constant = inset
        cardEdges[2].constant = inset
        heightConstraint.constant = Self.rowHeight + top
        card.clipsToBounds = surface != nil
        guard let surface else {
            cardGlass.effect = nil
            cardGlass.isHidden = true
            card.backgroundColor = .clear
            card.layer.borderWidth = 0
            card.layer.cornerRadius = 0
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
        applyCardBorderColor()
        setNeedsLayout()
    }

    private func applyCardBorderColor() {
        guard let surface = cardSurface else { return }
        card.layer.borderColor = surface.strokeColor.resolvedColor(with: traitCollection).cgColor
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let surface = cardSurface else { return }
        let radius = surface.radius(height: card.bounds.height)
        card.layer.cornerRadius = radius
        card.layer.cornerCurve = radius >= card.bounds.height / 2 ? .circular : .continuous
    }

    required init?(coder: NSCoder) { fatalError("built in code") }

    /// `submitList` (TILE:47-64): the playing tile gone stops the audio.
    func submit(_ newTiles: [AttachmentUploadTile]) {
        if let playing = playingFileId, !newTiles.contains(where: { $0.fileId == playing }) { stopAudioPlayback() }
        tiles = newTiles
        collectionView.reloadData()
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { tiles.count }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: ComposerAttachmentTileCell.reuseId,
                                                      for: indexPath) as! ComposerAttachmentTileCell
        let tile = tiles[indexPath.item]
        cell.configure(tile, theme: theme, playing: playingFileId == tile.fileId && (player?.isPlaying ?? false),
                       position: playingFileId == tile.fileId ? (player?.currentTime ?? 0) : 0,
                       duration: playingFileId == tile.fileId ? (player?.duration ?? 0) : 0)
        cell.onBadge = { [weak self] in
            guard let self else { return }
            if tile.status == .uploading { self.onCancel?(tile) } else { self.onRemove?(tile) }
        }
        cell.onTap = { [weak self] in self?.tapped(tile) }
        cell.onPlay = { [weak self] in self?.toggleAudioPlayback(tile) }
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, layout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize {
        let category = tiles[indexPath.item].category
        return category == "image" || category == "video" ? Self.mediaSize : Self.chipSize
    }

    /// `bindTileClick` (TILE:545-557) and the audio card's own (TILE:317-323).
    func tapped(_ tile: AttachmentUploadTile) {
        switch tile.status {
        case .failed: onRetry?(tile)
        case .rejected: onRejected?(tile)
        case .done where tile.category != "audio": onClick?(tile)
        default: break
        }
    }

    // MARK: - Audio (TILE:366-420)

    func toggleAudioPlayback(_ tile: AttachmentUploadTile) {
        guard tile.status == .done else { return }
        if tile.fileId == playingFileId, let player {
            if player.isPlaying { player.pause(); ticker?.invalidate() } else { player.play(); startTicker() }
            collectionView.reloadData()
            return
        }
        stopAudioPlayback()
        guard let source = tile.localUri ?? tile.attachment?.fileUrl else { return }
        let url = source.hasPrefix("/") ? URL(fileURLWithPath: source) : URL(string: source)
        guard let url, url.isFileURL, let next = try? AVAudioPlayer(contentsOf: url) else { return }
        player = next
        playingFileId = tile.fileId
        next.play()
        startTicker()
        collectionView.reloadData()
    }

    private func startTicker() {
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if let player = self.player, !player.isPlaying, player.currentTime == 0 { self.stopAudioPlayback() }
                self.collectionView.reloadData()
            }
        }
    }

    /// `stopAudioPlayback` (TILE:29-37).
    func stopAudioPlayback() {
        ticker?.invalidate()
        ticker = nil
        player?.stop()
        player = nil
        playingFileId = nil
        collectionView.reloadData()
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil { stopAudioPlayback() }
    }
}

/// One tile — v5's `CometChatAttachmentTileCell` (TILE; spec §4.14) with the View toolkit's
/// states: a 72-pt media thumbnail on `background4`, or a 200 × 72 chip on `background2` with a
/// `strokeDefault` border; a 1.5-pt `error` border on failure; a 20-pt `neutral900` ✕ centred 4
/// in from the top-trailing corner; while uploading, a dim over the media (or the chip's icon)
/// and a white 26-pt ring filled to the percent (D-58); on failure a 24-pt `error` badge.
final class ComposerAttachmentTileCell: UICollectionViewCell {
    static let reuseId = "ComposerAttachmentTileCell"

    let container = UIView()
    let imageView = UIImageView()
    /// The dim over a media tile while it uploads or has failed (`overlayMediaDim`).
    let dimView = UIView()
    /// The dim over a chip's icon while it uploads or has failed (`overlayChipDim`).
    let iconDimView = UIView()
    let progressRing = ComposerProgressRing()
    let errorBadge = UIImageView()
    /// v5's video badge (TILE:62-95): a 28-pt circle holding `play.fill` in a 12-pt aspect-fit
    /// image view, which takes the badge's tint.
    let playBadge = UIImageView()
    let playGlyph = UIImageView(image: UIImage(systemName: "play.fill"))
    let closeGlyph = UIImageView(image: UIImage(systemName: "xmark",
                                                withConfiguration: UIImage.SymbolConfiguration(weight: .bold)))
    let durationLabel = ComposerPaddedLabel(insets: UIEdgeInsets(top: 1, left: 5, bottom: 1, right: 5))
    let iconView = ComposerFileTypeIconView()
    let nameLabel = UILabel()
    let metaLabel = UILabel()
    let playButton = UIButton(type: .custom)
    /// The audio chip's progress — v5's slider, shown and not dragged: the View toolkit's
    /// tile has no seek bar (`cometchat_attachment_tile.xml`), so seeking is not added.
    let audioProgress = UISlider()
    let closeBadge = UIButton(type: .custom)
    var onBadge: (() -> Void)?
    var onTap: (() -> Void)?
    var onPlay: (() -> Void)?
    private var imageTask: Task<Void, Never>?
    private var textStack = UIStackView()
    private var overlayMediaX: NSLayoutConstraint!
    private var overlayIconX: NSLayoutConstraint!
    private var overlayPlayX: NSLayoutConstraint!
    private var iconDimWidth: NSLayoutConstraint!
    private var iconDimHeight: NSLayoutConstraint!
    private var iconDimIconX: NSLayoutConstraint!
    private var iconDimPlayX: NSLayoutConstraint!
    private var textLeadingIcon: NSLayoutConstraint!
    private var textLeadingPlay: NSLayoutConstraint!

    /// A v5 literal font — "14 semibold", "11" — scaled on the §2 curve, uncapped (spec §2).
    static func literalFont(_ size: CGFloat, _ weight: UIFont.Weight) -> UIFont {
        UIFontMetrics.default.scaledFont(for: .systemFont(ofSize: size, weight: weight))
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        container.translatesAutoresizingMaskIntoConstraints = false
        container.layer.cornerRadius = 8
        container.clipsToBounds = true
        contentView.addSubview(container)
        textStack = UIStackView(arrangedSubviews: [nameLabel, audioProgress, metaLabel])
        textStack.axis = .vertical
        textStack.spacing = 2
        textStack.alignment = .fill
        for v in [imageView, playBadge, durationLabel, iconView, playButton, textStack, dimView, iconDimView,
                  progressRing, errorBadge] {
            v.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(v)
        }
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        dimView.isUserInteractionEnabled = false
        iconDimView.isUserInteractionEnabled = false
        iconDimView.clipsToBounds = true
        progressRing.isUserInteractionEnabled = false
        errorBadge.contentMode = .center
        errorBadge.layer.cornerRadius = 12
        errorBadge.clipsToBounds = true
        playBadge.layer.cornerRadius = 14
        playBadge.clipsToBounds = true
        playGlyph.contentMode = .scaleAspectFit
        playGlyph.translatesAutoresizingMaskIntoConstraints = false
        playBadge.addSubview(playGlyph)
        NSLayoutConstraint.activate([
            playGlyph.centerXAnchor.constraint(equalTo: playBadge.centerXAnchor),
            playGlyph.centerYAnchor.constraint(equalTo: playBadge.centerYAnchor),
            playGlyph.widthAnchor.constraint(equalToConstant: 12),
            playGlyph.heightAnchor.constraint(equalToConstant: 12),
        ])
        // v5's 10 pt semibold, scaled with Dynamic Type (TILE:62-95; spec 14.8).
        durationLabel.font = Self.literalFont(10, .semibold)
        durationLabel.adjustsFontForContentSizeCategory = true
        durationLabel.layer.cornerRadius = 4
        durationLabel.clipsToBounds = true
        durationLabel.textAlignment = .center
        nameLabel.font = Self.literalFont(14, .semibold)
        nameLabel.adjustsFontForContentSizeCategory = true
        nameLabel.lineBreakMode = .byTruncatingMiddle
        metaLabel.adjustsFontForContentSizeCategory = true
        playButton.layer.cornerRadius = 22
        playButton.imageView?.contentMode = .center
        playButton.addTarget(self, action: #selector(playTapped), for: .touchUpInside)
        audioProgress.isUserInteractionEnabled = false
        audioProgress.isAccessibilityElement = false
        audioProgress.setThumbImage(Self.sliderThumb(), for: .normal)
        closeBadge.translatesAutoresizingMaskIntoConstraints = false
        // v5's ✕ (TILE:268-276, 367-371): a bold `xmark` in an 11-pt aspect-fit image view, which
        // takes the badge's tint.
        closeGlyph.contentMode = .scaleAspectFit
        closeGlyph.isUserInteractionEnabled = false
        closeGlyph.translatesAutoresizingMaskIntoConstraints = false
        closeBadge.addSubview(closeGlyph)
        NSLayoutConstraint.activate([
            closeGlyph.centerXAnchor.constraint(equalTo: closeBadge.centerXAnchor),
            closeGlyph.centerYAnchor.constraint(equalTo: closeBadge.centerYAnchor),
            closeGlyph.widthAnchor.constraint(equalToConstant: 11),
            closeGlyph.heightAnchor.constraint(equalToConstant: 11),
        ])
        closeBadge.layer.cornerRadius = 10
        closeBadge.layer.borderWidth = 0
        closeBadge.addTarget(self, action: #selector(badgeTapped), for: .touchUpInside)
        contentView.addSubview(closeBadge)
        contentView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tileTapped)))

        iconDimWidth = iconDimView.widthAnchor.constraint(equalToConstant: 40)
        iconDimHeight = iconDimView.heightAnchor.constraint(equalToConstant: 40)
        NSLayoutConstraint.activate([
            container.topAnchor.constraint(equalTo: contentView.topAnchor),
            container.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            container.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            imageView.topAnchor.constraint(equalTo: container.topAnchor),
            imageView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            dimView.topAnchor.constraint(equalTo: container.topAnchor),
            dimView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            dimView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            dimView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            // Chips: 12 at the sides, 10 between the icon and the text (TILE:100-200).
            iconView.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 12),
            iconView.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 40),
            iconView.heightAnchor.constraint(equalToConstant: 40),
            playButton.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 12),
            playButton.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            playButton.widthAnchor.constraint(equalToConstant: 44),
            playButton.heightAnchor.constraint(equalToConstant: 44),
            textStack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -12),
            textStack.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            iconDimView.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            iconDimWidth, iconDimHeight,
            progressRing.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            progressRing.widthAnchor.constraint(equalToConstant: 26),
            progressRing.heightAnchor.constraint(equalToConstant: 26),
            errorBadge.centerXAnchor.constraint(equalTo: progressRing.centerXAnchor),
            errorBadge.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            errorBadge.widthAnchor.constraint(equalToConstant: 24),
            errorBadge.heightAnchor.constraint(equalToConstant: 24),
            playBadge.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            playBadge.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            playBadge.widthAnchor.constraint(equalToConstant: 28),
            playBadge.heightAnchor.constraint(equalToConstant: 28),
            durationLabel.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 6),
            durationLabel.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -6),
            // The ✕'s centre 4 in from the top-trailing corner (TILE:362-370; spec 14.5).
            closeBadge.centerXAnchor.constraint(equalTo: container.trailingAnchor, constant: -4),
            closeBadge.centerYAnchor.constraint(equalTo: container.topAnchor, constant: 4),
            closeBadge.widthAnchor.constraint(equalToConstant: 20),
            closeBadge.heightAnchor.constraint(equalToConstant: 20),
        ])
        overlayMediaX = progressRing.centerXAnchor.constraint(equalTo: container.centerXAnchor)
        overlayIconX = progressRing.centerXAnchor.constraint(equalTo: iconView.centerXAnchor)
        overlayPlayX = progressRing.centerXAnchor.constraint(equalTo: playButton.centerXAnchor)
        iconDimIconX = iconDimView.centerXAnchor.constraint(equalTo: iconView.centerXAnchor)
        iconDimPlayX = iconDimView.centerXAnchor.constraint(equalTo: playButton.centerXAnchor)
        textLeadingIcon = textStack.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 10)
        textLeadingPlay = textStack.leadingAnchor.constraint(equalTo: playButton.trailingAnchor, constant: 10)
        overlayMediaX.isActive = true
        iconDimIconX.isActive = true
        textLeadingIcon.isActive = true
        contentView.clipsToBounds = false
        clipsToBounds = false
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) { fatalError("built in code") }

    override func prepareForReuse() {
        super.prepareForReuse()
        imageTask?.cancel()
        imageTask = nil
        imageView.image = nil
    }

    @objc private func badgeTapped() { onBadge?() }
    @objc private func tileTapped() { onTap?() }
    @objc private func playTapped() { onPlay?() }

    func configure(_ tile: AttachmentUploadTile, theme t: CometChatUIKitTheme, playing: Bool,
                   position: TimeInterval, duration: TimeInterval) {
        let isMedia = tile.category == "image" || tile.category == "video"
        let isAudio = tile.category == "audio"
        let uploading = tile.status == .uploading
        let failed = tile.status == .failed
        let rejected = tile.status == .rejected
        let isError = failed || rejected
        let done = tile.status == .done
        let dimmed = uploading || isError

        container.backgroundColor = isMedia ? t.background4 : t.background2
        container.layer.borderWidth = isError ? 1.5 : (isMedia ? 0 : 1)
        container.layer.borderColor = (isError ? t.error : t.strokeDefault).resolvedColor(with: traitCollection).cgColor
        closeBadge.backgroundColor = t.neutral900
        closeBadge.tintColor = t.neutral50

        // Overlays sit over the media's centre, or exactly over the chip's icon (TILE:340-420).
        for c in [overlayMediaX, overlayIconX, overlayPlayX, iconDimIconX, iconDimPlayX, textLeadingIcon, textLeadingPlay] {
            c?.isActive = false
        }
        overlayMediaX.isActive = isMedia
        overlayIconX.isActive = !isMedia && !isAudio
        overlayPlayX.isActive = isAudio
        iconDimPlayX.isActive = isAudio
        iconDimIconX.isActive = !isAudio
        textLeadingPlay.isActive = isAudio
        textLeadingIcon.isActive = !isAudio
        iconDimWidth.constant = isAudio ? 44 : 40
        iconDimHeight.constant = isAudio ? 44 : 40
        iconDimView.layer.cornerRadius = isAudio ? 22 : ComposerFileTypeIconView.cornerRadius

        imageView.isHidden = !isMedia
        dimView.backgroundColor = t.composerConstant(.overlayMediaDim)
        dimView.isHidden = !(isMedia && dimmed)
        iconDimView.backgroundColor = t.composerConstant(.overlayChipDim)
        iconDimView.isHidden = !(!isMedia && dimmed)
        playBadge.backgroundColor = t.composerConstant(.overlayVideoBadge)
        playBadge.tintColor = t.white
        playBadge.isHidden = !(isMedia && done && tile.category == "video")
        durationLabel.backgroundColor = t.composerConstant(.overlayDurationChip)
        durationLabel.textColor = t.white
        durationLabel.isHidden = !(isMedia && done && tile.category == "video" && tile.durationMillis != nil)
        if let ms = tile.durationMillis {
            let s = max(ms / 1000, 0)
            durationLabel.text = String(format: "%lld:%02lld", s / 60, s % 60)
        }
        iconView.isHidden = isMedia || isAudio
        playButton.isHidden = !isAudio
        textStack.isHidden = isMedia
        audioProgress.isHidden = !(isAudio && !isError)

        progressRing.isHidden = !uploading
        progressRing.progress = CGFloat(max(0, min(100, tile.percent))) / 100
        errorBadge.isHidden = !isError
        errorBadge.backgroundColor = t.error
        errorBadge.tintColor = t.white
        // No alignment insets: the image view is the 24-pt circle, and a symbol's insets would move
        // it off its pinned centre (the P3 render test found it 0.67 pt low).
        errorBadge.image = UIImage(systemName: failed ? "arrow.clockwise" : "exclamationmark",
                                   withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .bold))?
            .withAlignmentRectInsets(.zero)

        nameLabel.text = tile.name
        nameLabel.textColor = t.textPrimary
        if isAudio {
            playButton.backgroundColor = t.primary
            playButton.tintColor = t.white
            playButton.setImage(UIImage(systemName: playing ? "pause.fill" : "play.fill"), for: .normal)
            playButton.isEnabled = done
            playButton.accessibilityLabel = playing ? CometChatStrings.attachmentPause : CometChatStrings.attachmentPlay
            let total = duration > 0 ? duration * 1000 : Double(tile.durationMillis ?? 0)
            metaLabel.text = failed ? CometChatStrings.attachmentTapToRetry
                : rejected ? CometChatStrings.attachmentUploadFailed
                : Self.formatDuration(Int64(position * 1000)) + "/" + Self.formatDuration(Int64(total))
            metaLabel.font = Self.literalFont(isError ? 12 : 11, .regular)
            metaLabel.textColor = isError ? t.error : t.textSecondary
            audioProgress.minimumTrackTintColor = t.primary
            audioProgress.maximumTrackTintColor = t.neutral300
            audioProgress.value = total > 0 ? Float(min(max(position * 1000 / total, 0), 1)) : 0
        } else if !isMedia {
            iconView.backgroundColor = t.white
            iconView.image = ComposerFileType(mimeType: tile.mimeType, name: tile.name).asset
                .uiImage.withRenderingMode(.alwaysOriginal)
            metaLabel.text = failed ? CometChatStrings.attachmentTapToRetry
                : rejected ? CometChatStrings.attachmentUploadFailed : Self.fileMetaLabel(tile)
            metaLabel.font = Self.literalFont(12, .regular)
            metaLabel.textColor = isError ? t.error : t.textSecondary
        }

        if isMedia, let source = tile.localUri ?? tile.attachment?.fileUrl {
            let url = source.hasPrefix("/") ? URL(fileURLWithPath: source) : URL(string: source)
            if let url {
                imageTask = Task { [weak self] in
                    let image = await CometChatImageLoader.shared.image(for: url)
                    guard !Task.isCancelled else { return }
                    self?.imageView.image = image
                }
            }
        }

        let status: String = uploading ? CometChatStrings.attachmentUploading
            : failed ? CometChatStrings.attachmentTapToRetry
            : rejected ? CometChatStrings.attachmentUploadFailed : ""
        accessibilityLabel = CometChatStrings.attachmentTileDescription(tile.name, status)
        accessibilityIdentifier = "cometchat.composer.tile.\(tile.fileId)"
        closeBadge.accessibilityLabel = uploading ? CometChatStrings.attachmentCancel : CometChatStrings.attachmentRemove
        accessibilityCustomActions = [UIAccessibilityCustomAction(name: closeBadge.accessibilityLabel ?? "") { [weak self] _ in
            self?.onBadge?(); return true
        }]
    }

    /// v5's 12-pt white thumb with a hairline (TILE:640-650).
    static func sliderThumb() -> UIImage {
        let size = CGSize(width: 12, height: 12)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            ctx.cgContext.setFillColor(UIColor.white.cgColor)
            ctx.cgContext.fillEllipse(in: CGRect(origin: .zero, size: size))
            ctx.cgContext.setStrokeColor(UIColor.black.withAlphaComponent(0.12).cgColor)
            ctx.cgContext.setLineWidth(0.5)
            ctx.cgContext.strokeEllipse(in: CGRect(x: 0.25, y: 0.25, width: 11.5, height: 11.5))
        }
    }

    /// `fileMetaLabel` (TILE:569-574): "EXT · size".
    static func fileMetaLabel(_ tile: AttachmentUploadTile) -> String {
        let name = tile.name as NSString
        let dot = name.range(of: ".", options: .backwards).location
        let ext = dot != NSNotFound && dot < name.length - 1 ? name.substring(from: dot + 1) : ""
        let size = formatSize(tile.size)
        return ext.isEmpty ? size : "\(ext.uppercased()) · \(size)"
    }

    /// `formatDuration` (TILE:576-579).
    static func formatDuration(_ ms: Int64) -> String {
        let s = max(ms / 1000, 0)
        return String(format: "%02lld:%02lld", s / 60, s % 60)
    }

    /// `formatSize` (TILE:581-589).
    static func formatSize(_ bytes: Int64) -> String {
        if bytes <= 0 { return "0 B" }
        let units = ["B", "KB", "MB", "GB"]
        var size = Double(bytes)
        var i = 0
        while size >= 1024 && i < units.count - 1 { size /= 1024; i += 1 }
        if size == Double(Int64(size)) { return "\(Int64(size)) \(units[i])" }
        return String(format: "%.1f %@", size, units[i])
    }
}

/// v5's `FileTypeIconView` in the tray (MAB:900-945; spec 14.10): a 40-pt white box, radius 12,
/// no border, the type's glyph at 55 % × 68 % in its own colours.
final class ComposerFileTypeIconView: UIView {
    static let cornerRadius: CGFloat = 12
    let glyph = UIImageView()
    /// The glyph shown.
    var image: UIImage? {
        didSet { glyph.image = image }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = Self.cornerRadius
        layer.borderWidth = 0
        clipsToBounds = true
        glyph.contentMode = .scaleAspectFit
        glyph.translatesAutoresizingMaskIntoConstraints = false
        addSubview(glyph)
        NSLayoutConstraint.activate([
            glyph.centerXAnchor.constraint(equalTo: centerXAnchor),
            glyph.centerYAnchor.constraint(equalTo: centerYAnchor),
            glyph.widthAnchor.constraint(equalTo: widthAnchor, multiplier: 0.55),
            glyph.heightAnchor.constraint(equalTo: heightAnchor, multiplier: 0.68),
        ])
    }

    required init?(coder: NSCoder) { fatalError("built in code") }
}

/// Android's `FileType` and `getFileType(mimeType, fileUrl)` (`FileTypeUtils.kt:31-73`) with
/// its matchers — the tile passes the file NAME as the URL, as the SwiftUI tile does.
enum ComposerFileType: Equatable {
    case pdf, doc, xls, ppt, zip, audio, video, image, text, link, unknown

    init(mimeType: String?, name: String?) {
        let mime = mimeType?.lowercased() ?? ""
        let url = name?.lowercased() ?? ""
        func mimeContainsAny(_ k: [String]) -> Bool { k.contains { !mime.isEmpty && mime.contains($0) } }
        func urlEndsWithAny(_ e: [String]) -> Bool { e.contains { url.hasSuffix($0) } }
        if mime.contains("pdf") || urlEndsWithAny([".pdf"]) { self = .pdf }
        else if mimeContainsAny(["msword", "wordprocessingml"]) || urlEndsWithAny([".doc", ".docx"]) { self = .doc }
        else if mimeContainsAny(["spreadsheet", "excel"]) || urlEndsWithAny([".xls", ".xlsx", ".csv"]) { self = .xls }
        else if mimeContainsAny(["presentation", "powerpoint"]) || urlEndsWithAny([".ppt", ".pptx"]) { self = .ppt }
        else if mimeContainsAny(["zip", "compressed", "archive", "rar", "7z", "tar", "gzip"])
                    || urlEndsWithAny([".zip", ".rar", ".7z", ".tar", ".gz"]) { self = .zip }
        else if mime.hasPrefix("audio/") || urlEndsWithAny([".mp3", ".wav", ".aac", ".m4a", ".ogg", ".flac"]) { self = .audio }
        else if mime.hasPrefix("video/") || urlEndsWithAny([".mp4", ".mov", ".avi", ".mkv", ".webm"]) { self = .video }
        else if mime.hasPrefix("image/")
                    || urlEndsWithAny([".jpg", ".jpeg", ".png", ".gif", ".webp", ".bmp", ".svg"]) { self = .image }
        else if mime.hasPrefix("text/")
                    || urlEndsWithAny([".txt", ".rtf", ".md", ".json", ".xml", ".html", ".css", ".js"]) { self = .text }
        else if ["http://", "https://", "www."].contains(where: { url.hasPrefix($0) }) { self = .link }
        else { self = .unknown }
    }

    /// v5's glyph for the type (MAB:875-895).
    var asset: CometChatAsset {
        switch self {
        case .pdf: .fileTypePdf
        case .doc: .fileTypeWord
        case .xls: .fileTypeXlsx
        case .ppt: .fileTypePpt
        case .zip: .fileTypeZip
        case .audio: .fileTypeAudio
        case .video: .fileTypeVideo
        case .image: .fileTypeImage
        case .text: .fileTypeText
        case .link: .fileTypeLink
        case .unknown: .fileTypeGeneric
        }
    }
}

/// v5's upload ring (TILE:699-750): a white 30 % track and a white arc filled to `progress`,
/// 2.5 wide, from 12 o'clock clockwise.
final class ComposerProgressRing: UIView {
    private let track = CAShapeLayer()
    private let arc = CAShapeLayer()
    var progress: CGFloat = 0 {
        didSet { arc.strokeEnd = max(0, min(1, progress)) }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        for l in [track, arc] {
            l.fillColor = UIColor.clear.cgColor
            l.lineWidth = 2.5
            layer.addSublayer(l)
        }
        track.strokeColor = UIColor.white.withAlphaComponent(0.3).cgColor
        arc.strokeColor = UIColor.white.cgColor
        arc.lineCap = .round
        arc.strokeEnd = 0
    }

    required init?(coder: NSCoder) { fatalError("built in code") }

    override func layoutSubviews() {
        super.layoutSubviews()
        track.frame = bounds
        arc.frame = bounds
        let radius = max(0, min(bounds.width, bounds.height) / 2 - arc.lineWidth / 2)
        let path = UIBezierPath(arcCenter: CGPoint(x: bounds.midX, y: bounds.midY), radius: radius,
                                startAngle: -.pi / 2, endAngle: 1.5 * .pi, clockwise: true)
        track.path = path.cgPath
        arc.path = path.cgPath
    }
}

/// A label with padding round its text — the video tile's duration chip (TILE:76-87).
final class ComposerPaddedLabel: UILabel {
    let insets: UIEdgeInsets
    init(insets: UIEdgeInsets) {
        self.insets = insets
        super.init(frame: .zero)
    }
    required init?(coder: NSCoder) { fatalError("built in code") }
    override func drawText(in rect: CGRect) { super.drawText(in: rect.inset(by: insets)) }
    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(width: size.width + insets.left + insets.right, height: size.height + insets.top + insets.bottom)
    }
}
