import UIKit
import AVKit
import CometChatSDK
import CometChatCore

// The image and video bubbles (bubbles.md §4.2, §4.3, B3; plan state 27). Behaviour is the Kotlin
// toolkit's at ff3d94b42 — `imagesbubble/CometChatImagesBubble.kt` / `videosbubble/CometChatVideosBubble.kt`
// with `enableMultipleAttachments` on, the legacy `imagebubble/` / `videobubble/` with it off, routed
// by `InternalContentRenderer.kt:319-395` — through Core's `.uiKit` rules (`MediaBubbleBehavior.uiKit`,
// `MessageMediaRoute.forTap`). The look is v5's gallery (`CometChatMultiAttachmentBubbles.swift`
// `GalleryGridView` `:89-289`, `GalleryMediaTile` `:293-551`) and v5's classic bubbles:
//
//   content      p1 on every side (`:1006-1009`)
//   ├─ grid      62 % of the list's width, clamped 210–300; corner r3, tiles r2, 3 apart (`:59-66`)
//   └─ caption   6 below, drawn by the text renderer (`:986-996`)
//
// A tap: an image tile opens the image viewer over every attachment from that tile ("+N" from the
// first); a playable video tile plays that video alone in the system player, "+N" the first video,
// a broken tile opens the image viewer on itself (KICR `:338-383`). Legacy: the single image opens
// its list, a grid tile opens nothing (L71); a video opens the viewer over the attachments with a
// URL at the tapped index (L72); "+N" opens nothing (L130).

/// v5's measurements (`GalleryBubbleStyle.swift`, `CometChatMultiAttachmentBubbles.swift`).
enum MediaBubbleMetrics {
    static func gridWidth(listWidth: CGFloat) -> CGFloat { min(max(listWidth * 0.62, 210), 300) }
    static let contentInset: CGFloat = 4             // p1
    static let sectionSpacing: CGFloat = 6
    static let gap: CGFloat = 3
    static let singleAspectRatio: CGFloat = 0.75
    static let threeUpLargeRatio: CGFloat = 0.62
    static let unsupportedGlyph: CGFloat = 40
    static let playBadge: CGFloat = 44
    static let playGlyph: CGFloat = 18
    static let durationInset: CGFloat = 6
    static let legacyWidth: CGFloat = 232
    static let legacyImageHeight: CGFloat = 232 - 4
    static let legacyVideoHeight: CGFloat = 140 - 4
    static let legacyPlayButton: CGFloat = 48
    static let legacyPlayGlyph: CGFloat = 24

    static func height(_ layout: MediaGridLayout, width w: CGFloat) -> CGFloat {
        let gap = Self.gap
        switch layout {
        case .single: return (w * singleAspectRatio).rounded()
        case .pair: return ((w - gap) / 2).rounded()
        case .threeWide: return (w * 9 / 16).rounded() + gap + ((w - gap) / 2).rounded()
        case .threeTall: return ((w - gap) * (1 - threeUpLargeRatio) * 2 + gap).rounded()
        case .quad: return w
        }
    }

    static func frames(_ layout: MediaGridLayout, width w: CGFloat) -> [CGRect] {
        let gap = Self.gap, h = height(layout, width: w)
        switch layout {
        case .single:
            return [CGRect(x: 0, y: 0, width: w, height: h)]
        case .pair:
            let tile = (w - gap) / 2
            return [CGRect(x: 0, y: 0, width: tile, height: h), CGRect(x: tile + gap, y: 0, width: tile, height: h)]
        case .threeWide:
            let bw = (w - gap) / 2, bh = bw.rounded(), top = h - gap - bh
            return [CGRect(x: 0, y: 0, width: w, height: top), CGRect(x: 0, y: top + gap, width: bw, height: bh),
                    CGRect(x: bw + gap, y: top + gap, width: bw, height: bh)]
        case .threeTall:
            let left = ((w - gap) * threeUpLargeRatio).rounded(), right = w - gap - left, rh = (h - gap) / 2
            return [CGRect(x: 0, y: 0, width: left, height: h), CGRect(x: left + gap, y: 0, width: right, height: rh),
                    CGRect(x: left + gap, y: rh + gap, width: right, height: rh)]
        case .quad:
            let tw = (w - gap) / 2, th = (h - gap) / 2
            return [CGRect(x: 0, y: 0, width: tw, height: th), CGRect(x: tw + gap, y: 0, width: tw, height: th),
                    CGRect(x: 0, y: th + gap, width: tw, height: th), CGRect(x: tw + gap, y: th + gap, width: tw, height: th)]
        }
    }
}

@MainActor
final class MediaBubbleView: UIView, MessageBubbleContent {
    let grid = UIView()
    let captionStack = UIStackView()
    private let column = UIStackView()
    private var gridWidth: NSLayoutConstraint!
    private var gridHeight: NSLayoutConstraint!
    private(set) var tiles: [MediaTileView] = []
    private var message: ChatMessage?
    private var kind: MediaBubbleKind = .image
    private var legacy = false
    private var shown: [ChatAttachment] = []
    private var leadPortrait: Bool?
    private var context: MessageBubbleContext?
    /// Where a tap goes — the list replaces it in tests; `nil` presents.
    var onRoute: ((MessageMediaRoute) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        column.axis = .vertical
        column.spacing = MediaBubbleMetrics.sectionSpacing
        column.alignment = .leading
        let p = MediaBubbleMetrics.contentInset
        cometChatEmbed(column, insets: UIEdgeInsets(top: p, left: p, bottom: 0, right: p))
        grid.clipsToBounds = true
        grid.layer.cornerRadius = 12                                                     // r3
        column.addArrangedSubview(grid)
        captionStack.axis = .vertical
        captionStack.alignment = .leading
        column.addArrangedSubview(captionStack)
        gridWidth = grid.widthAnchor.constraint(equalToConstant: 210)
        gridHeight = grid.heightAnchor.constraint(equalToConstant: 160)
        NSLayoutConstraint.activate([gridWidth, gridHeight])
        accessibilityIdentifier = "cometchat.message.media"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ message: ChatMessage, _ context: MessageBubbleContext) {
        self.message = message
        self.context = context
        kind = MediaBubbleKind(message.kind) ?? .image
        legacy = !context.enableMultipleAttachments
        let listWidth = context.maxBubbleWidth * MessageListMetrics.bubbleWidthDivisor
        tiles.forEach { $0.removeFromSuperview() }
        tiles = []
        if legacy {
            shown = message.media?.legacyAttachments(.uiKit) ?? message.attachments
            layoutLegacy()
        } else {
            shown = message.attachments
            leadPortrait = nil
            layoutGrid(width: MediaBubbleMetrics.gridWidth(listWidth: listWidth))
        }
        grid.backgroundColor = context.style.backgroundColor
        // The caption, as the text bubble draws it (`:986-996`); literal 15, scaled.
        let caption = message.text.flatMap { $0.isEmpty ? nil : $0 }
        captionStack.isHidden = caption == nil
        if let caption {
            var s = context.style
            s.textFont = UIFontMetrics.default.scaledFont(for: .systemFont(ofSize: 15))
            s.textColor = context.alignment == .right ? context.theme.white : context.theme.textPrimary
            let blocks = BubbleMarkdown.blocks(BubbleMentions.formattedText(
                caption, mentions: message.mentions, alignment: context.alignment.messageAlignment.formatting,
                loggedInUserID: context.currentUserID))
            TextBlocksRenderer.render(blocks, into: captionStack, style: s, alignment: context.alignment,
                                      theme: context.theme, maxWidth: gridWidth.constant)
        } else {
            captionStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        }
    }

    // MARK: Grid

    private func layoutGrid(width: CGFloat) {
        guard let layout = MediaGridLayout.select(count: shown.count, leadIsPortrait: leadPortrait) else {
            gridWidth.constant = width
            gridHeight.constant = MediaBubbleMetrics.height(.single, width: width)
            return
        }
        gridWidth.constant = width
        gridHeight.constant = MediaBubbleMetrics.height(layout, width: width)
        let frames = MediaBubbleMetrics.frames(layout, width: width)
        for (index, frame) in frames.enumerated() where shown.indices.contains(index) {
            let attachment = shown[index]
            let broken = !attachment.matches(kind)
            let overflow = index == frames.count - 1 ? layout.overflowCount : 0
            let tile = MediaTileView(frame: frame)
            tile.accessibilityIdentifier = "cometchat.message.media.tile.\(index)"
            tile.configure(kind: kind, broken: broken, overflow: overflow, theme: context!.theme, legacy: false)
            // The thumbnail stands in for tile 0 only (MABU `:240-256`).
            let sources = MediaTileView.sources(kind: kind, thumbnail: index == 0 ? message?.media?.thumbnailURL : nil,
                                                file: attachment.url, animated: attachment.isGIF)
            tile.load(sources.primary, fallback: sources.fallback,
                      showsDuration: kind == .video && !broken && overflow == 0, durationURL: attachment.url)
            if index == 0, shown.count == 3 {
                tile.onLoaded = { [weak self] size in self?.leadLoaded(size) }
            }
            tile.onTap = { [weak self] in self?.tapped(index, overflow: overflow > 0) }
            grid.addSubview(tile)
            tiles.append(tile)
        }
    }

    /// Three tiles re-lay once the lead's orientation is known (`rememberFirstMediaPortrait`).
    private func leadLoaded(_ size: CGSize) {
        let portrait = MediaGridLayout.isPortrait(width: size.width, height: size.height)
        guard portrait != leadPortrait, !legacy else { return }
        leadPortrait = portrait
        guard portrait == true else { return }
        let layout = MediaGridLayout.threeTall
        let frames = MediaBubbleMetrics.frames(layout, width: gridWidth.constant)
        gridHeight.constant = MediaBubbleMetrics.height(layout, width: gridWidth.constant)
        for (tile, frame) in zip(tiles, frames) { tile.frame = frame }
        invalidateRowHeight()
    }

    // MARK: Legacy

    private func layoutLegacy() {
        let width = MediaBubbleMetrics.legacyWidth - MediaBubbleMetrics.contentInset
        gridWidth.constant = width
        let layout = LegacyMediaLayout.select(count: shown.count)
        switch layout {
        case .empty, .single:
            let height = kind == .video ? MediaBubbleMetrics.legacyVideoHeight : MediaBubbleMetrics.legacyImageHeight
            gridHeight.constant = height
            let tile = MediaTileView(frame: CGRect(x: 0, y: 0, width: width, height: height))
            tile.accessibilityIdentifier = "cometchat.message.media.tile.0"
            tile.configure(kind: kind, broken: false, overflow: 0, theme: context!.theme, legacy: true)
            if let attachment = shown.first {
                // The thumbnail first, then the file — a video's handed to the image loader too
                // (android-bugs.md L22; KB `videobubble/CometChatVideoBubble.kt:503-511`). A GIF
                // the other way round: its thumbnail is a still PNG (ENG-57503).
                let sources = MediaTileView.legacySources(thumbnail: message?.media?.thumbnailURL,
                                                          file: attachment.url, animated: attachment.isGIF)
                tile.load(sources.primary, fallback: sources.fallback, showsDuration: false, durationURL: nil)
                tile.onTap = { [weak self] in self?.tapped(0, overflow: false) }
            }
            grid.addSubview(tile)
            tiles.append(tile)
        case .pair, .twoOverOne, .quad:
            let side = (width - MediaBubbleMetrics.gap) / 2
            let visible = min(shown.count, MediaGridLayout.maxVisible)
            gridHeight.constant = CGFloat((visible + 1) / 2) * side + CGFloat((visible - 1) / 2) * MediaBubbleMetrics.gap
            for index in 0..<visible {
                let frame = CGRect(x: CGFloat(index % 2) * (side + MediaBubbleMetrics.gap),
                                   y: CGFloat(index / 2) * (side + MediaBubbleMetrics.gap), width: side, height: side)
                let overflow = index == visible - 1 ? layout.overflowCount : 0
                let tile = MediaTileView(frame: frame)
                tile.accessibilityIdentifier = "cometchat.message.media.tile.\(index)"
                tile.configure(kind: kind, broken: false, overflow: overflow, theme: context!.theme, legacy: true)
                tile.load(.image(shown[index].url), showsDuration: false, durationURL: nil)
                tile.onTap = { [weak self] in self?.tapped(index, overflow: overflow > 0) }
                grid.addSubview(tile)
                tiles.append(tile)
            }
        }
    }

    // MARK: Taps

    /// What a tap on `index` opens — Core's `.uiKit` route.
    func route(forTile index: Int, overflow: Bool) -> MessageMediaRoute {
        MessageMediaRoute.forTap(kind: kind, attachments: shown, index: index, overflow: overflow, legacy: legacy,
                                 behavior: .uiKit)
    }

    private func tapped(_ index: Int, overflow: Bool) {
        let route = route(forTile: index, overflow: overflow)
        if let onRoute { onRoute(route); return }
        Self.present(route, from: context?.presenter())
    }

    static func present(_ route: MessageMediaRoute, from presenter: UIViewController?) {
        guard let presenter else { return }
        switch route {
        case .imageViewer(let request):
            presenter.present(CometChatMediaViewer(request: request), animated: true)
        case .videoViewer(let request):
            presenter.present(CometChatVideoViewer(request: request), animated: true)
        case .systemPlayer(let url, _):
            // Android's `ACTION_VIEW` hand-off: the platform's own player, that video alone.
            guard let url = URL(string: url) else { return }
            let player = AVPlayerViewController()
            player.player = AVPlayer(url: url)
            presenter.present(player, animated: true) { player.player?.play() }
        case .none:
            break
        }
    }

    private func invalidateRowHeight() {
        var view: UIView? = superview
        while let v = view, !(v is UITableView) { view = v.superview }
        guard let table = view as? UITableView else { return }
        UIView.performWithoutAnimation {
            table.beginUpdates()
            table.endUpdates()
        }
    }
}

/// One tile: the placeholder, the image or poster, the broken glyph, the play badge, the duration
/// pill and "+N" — v5's `GalleryMediaTile.configure` (`:444-490`, `:537`).
@MainActor
final class MediaTileView: UIControl {
    enum Source: Equatable {
        case image(URL?), poster(URL?)

        var url: URL? {
            switch self {
            case .image(let url), .poster(let url): url
            }
        }
    }

    /// What a grid tile loads: the Thumbnail Generation extension's image when the tile has one
    /// (tile 0, MABU `:240-256`), else its own file — an image, or a frame of a video.
    ///
    /// The thumbnail falls back to the tile's own source when it gives no image (ENG-40725). The
    /// send result names the thumbnail before the extension has written it, so on the sender's
    /// side a fresh upload's `url_medium` fails to load for a few seconds; loaded once and never
    /// again, the tile stayed a blank grey box until the chat was reopened. v5's gallery tile did
    /// the same (`CometChatMultiAttachmentBubbles.swift:486-494`, "the thumbnail can 404 … not
    /// generated yet for a fresh upload"); Kotlin's does not (android-bugs.md L309).
    ///
    /// An animated GIF (`animated`) loads its own file first and the thumbnail only when that gives
    /// no image: the extension's thumbnails are still PNGs, which would never play (ENG-57503).
    static func sources(kind: MediaBubbleKind, thumbnail: URL?, file: URL?,
                        animated: Bool = false) -> (primary: Source, fallback: Source?) {
        let own: Source = kind == .video ? .poster(file) : .image(file)
        guard let thumbnail else { return (own, nil) }
        if animated, kind == .image { return (own, .image(thumbnail)) }
        return (.image(thumbnail), own)
    }

    /// The legacy single bubble's sources: the thumbnail, else the file, then the file — or a GIF's
    /// file, then its thumbnail.
    static func legacySources(thumbnail: URL?, file: URL?, animated: Bool) -> (primary: Source, fallback: Source?) {
        if animated, let thumbnail { return (.image(file), .image(thumbnail)) }
        return (.image(thumbnail ?? file), .image(file))
    }

    /// The image `source` decodes to, if any — every frame of an animated GIF.
    private static func image(from source: Source) async -> UIImage? {
        switch source {
        case .image(let url?): await CometChatImageLoader.shared.animatedImage(for: url)
        case .poster(let url?): await VideoPosterLoader.shared.poster(for: url)
        case .image(nil), .poster(nil): nil
        }
    }

    let imageView = UIImageView()
    let brokenGlyph = UIImageView(image: CometChatAsset.unsupported.uiImage)
    let playBadge = UIView()
    let durationLabel = PaddedLabel()
    let overflowLabel = UILabel()
    let scrim = UIView()
    let spinner = UIActivityIndicatorView(style: .medium)
    var onTap: (() -> Void)?
    var onLoaded: ((CGSize) -> Void)?
    private var tasks: [Task<Void, Never>] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        layer.cornerRadius = 8                                                         // r2
        for v in [imageView, scrim] as [UIView] {
            v.frame = bounds
            v.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            v.isUserInteractionEnabled = false
            addSubview(v)
        }
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        for v in [spinner, brokenGlyph, playBadge, durationLabel, overflowLabel] as [UIView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            v.isUserInteractionEnabled = false
            addSubview(v)
        }
        let glyph = UIImageView(image: UIImage(systemName: "play.fill"))
        glyph.translatesAutoresizingMaskIntoConstraints = false
        glyph.contentMode = .scaleAspectFit
        playBadge.addSubview(glyph)
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: centerXAnchor), spinner.centerYAnchor.constraint(equalTo: centerYAnchor),
            brokenGlyph.centerXAnchor.constraint(equalTo: centerXAnchor), brokenGlyph.centerYAnchor.constraint(equalTo: centerYAnchor),
            brokenGlyph.widthAnchor.constraint(equalToConstant: MediaBubbleMetrics.unsupportedGlyph),
            brokenGlyph.heightAnchor.constraint(equalToConstant: MediaBubbleMetrics.unsupportedGlyph),
            playBadge.centerXAnchor.constraint(equalTo: centerXAnchor), playBadge.centerYAnchor.constraint(equalTo: centerYAnchor),
            playBadge.widthAnchor.constraint(equalToConstant: MediaBubbleMetrics.playBadge),
            playBadge.heightAnchor.constraint(equalToConstant: MediaBubbleMetrics.playBadge),
            glyph.centerXAnchor.constraint(equalTo: playBadge.centerXAnchor),
            glyph.centerYAnchor.constraint(equalTo: playBadge.centerYAnchor),
            glyph.widthAnchor.constraint(equalToConstant: MediaBubbleMetrics.playGlyph),
            glyph.heightAnchor.constraint(equalToConstant: MediaBubbleMetrics.playGlyph),
            durationLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: MediaBubbleMetrics.durationInset),
            durationLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -MediaBubbleMetrics.durationInset),
            overflowLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            overflowLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        playBadge.layer.cornerRadius = MediaBubbleMetrics.playBadge / 2
        durationLabel.layer.cornerRadius = 4
        durationLabel.clipsToBounds = true
        durationLabel.insets = UIEdgeInsets(top: 2, left: 5, bottom: 2, right: 5)
        addTarget(self, action: #selector(tapped), for: .touchUpInside)
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(kind: MediaBubbleKind, broken: Bool, overflow: Int, theme t: CometChatUIKitTheme, legacy: Bool) {
        backgroundColor = t.neutral300
        brokenGlyph.isHidden = !broken
        let video = kind == .video && !broken
        playBadge.isHidden = !video
        if legacy {
            playBadge.backgroundColor = t.composerConstant(.bubbleLegacyVideoPlayButton)
            playBadge.layer.cornerRadius = MediaBubbleMetrics.legacyPlayButton / 2
        } else {
            playBadge.backgroundColor = t.composerConstant(.bubbleMediaPlayBadge)
        }
        playBadge.subviews.first?.tintColor = t.white
        durationLabel.isHidden = true
        durationLabel.backgroundColor = t.composerConstant(.bubbleMediaDurationPill)
        durationLabel.textColor = t.white
        durationLabel.font = UIFontMetrics.default.scaledFont(for: .systemFont(ofSize: 11, weight: .medium))
        scrim.isHidden = overflow == 0
        scrim.backgroundColor = t.composerConstant(.bubbleMediaOverflowScrim)
        overflowLabel.isHidden = overflow == 0
        overflowLabel.text = MediaGridLayout.overflowLabel(overflow)
        overflowLabel.textColor = t.white
        overflowLabel.font = UIFontMetrics.default.scaledFont(for: .systemFont(ofSize: 22, weight: .semibold))
        spinner.color = t.iconTintSecondary
        accessibilityLabel = kind == .video ? CometChatStrings.mediaVideoLabel : CometChatStrings.mediaImageLabel
        accessibilityTraits = [.image, .button]
    }

    /// Loads `source`, then `fallback` when `source` gives no image.
    func load(_ source: Source, fallback: Source? = nil, showsDuration: Bool, durationURL: URL?) {
        tasks.forEach { $0.cancel() }
        tasks = []
        imageView.image = nil
        guard source.url != nil else { return }
        spinner.startAnimating()
        tasks.append(Task { [weak self] in
            var image = await Self.image(from: source)
            if image == nil, let fallback, fallback != source {
                image = await Self.image(from: fallback)
            }
            guard !Task.isCancelled, let self else { return }
            self.spinner.stopAnimating()
            // Under Reduce Motion a GIF shows its first frame (ENG-57503).
            self.imageView.image = image?.respectingReduceMotion(UIAccessibility.isReduceMotionEnabled)
            if let image { self.onLoaded?(image.size) }
        })
        if showsDuration, let durationURL {
            tasks.append(Task { [weak self] in
                let seconds = await VideoPosterLoader.shared.duration(for: durationURL)
                guard !Task.isCancelled, let self, let text = MediaDurationLabel.text(seconds: seconds) else { return }
                self.durationLabel.text = text
                self.durationLabel.isHidden = false
            })
        }
    }

    @objc private func tapped() { onTap?() }

    override func removeFromSuperview() {
        tasks.forEach { $0.cancel() }
        super.removeFromSuperview()
    }
}

/// A label with padding — the duration pill.
@MainActor
final class PaddedLabel: UILabel {
    var insets = UIEdgeInsets.zero
    override func drawText(in rect: CGRect) { super.drawText(in: rect.inset(by: insets)) }
    override var intrinsicContentSize: CGSize {
        let s = super.intrinsicContentSize
        return CGSize(width: s.width + insets.left + insets.right, height: s.height + insets.top + insets.bottom)
    }
}
