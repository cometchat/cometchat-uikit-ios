import SwiftUI
import CometChatCore

// The image and video bubbles (bubbles.md §4.2, §4.3, B3, B6; plan state 27). Behaviour is
// Compose's at ff3d94b42 — `CometChatImagesBubble` / `CometChatVideosBubble` over
// `MultiAttachmentBubbleUtils.kt` (MABU) with `enableMultipleAttachments` on, the legacy
// `CometChatImageBubble` / `CometChatVideoBubble` with it off, routed by
// `InternalContentRenderer.kt:827-899`. The look is v5's gallery (`CometChatMultiAttachmentBubbles.swift`
// `GalleryGridView` `:89-289`, `GalleryMediaTile` `:293-551`, `CometChatMediaGridBubble`
// `:980-1119`; `GalleryBubbleStyle.swift`) and, for the legacy layouts, v5's classic bubbles
// (`Image Bubble/CometChatImageBubble.swift`, `Video Bubble/CometChatVideoBubble.swift`).
//
//   content        p1 (4) on every side (`:1006-1009`)
//   ├─ grid        62 % of the list's width, clamped 210–300 (`GalleryBubbleStyle.swift:37`);
//   │              corner r3, tiles r2, 3 apart with the bubble's colour between (`:59-66`)
//   │              1 → width × 0.75 · 2 → side by side · 3 → a tall lead at 62 % beside two
//   │              when the lead is portrait, else a 16:9 lead over two · 4+ → 2 × 2, "+N" on
//   │              the fourth over a 45 % scrim (`:217-288`)
//   │  └─ tile     placeholder · spinner · image or poster · a 40 pt `cc-unsupported` on a
//   │              broken tile · 44 pt play badge on every video tile but a broken one ·
//   │              duration pill 6 from the bottom-leading corner except under "+N"
//   └─ caption     6 below (`:101`), drawn by the text bubble so markdown matches (`:986-996`)
//
// "Edited" is the status line's (`message-list/receipts`), never the caption's. Strings: the
// accessibility labels are Core's; "+N" is Android's literal, from Core (MABU `:543`); "Failed to load"
// is the mapper's (L19).

// MARK: - Environment

extension EnvironmentValues {
    /// Which layout the media bubbles draw — Compose's `LocalEnableMultipleAttachments`
    /// (MABU `:98`). The message list sets it from its `enableMultipleAttachments`.
    @Entry public var cometChatEnableMultipleAttachments: Bool = true
    /// The message list's width, which the media grid takes a share of (v5 takes the screen's,
    /// `GalleryBubbleStyle.swift:53-56`). `nil` outside a list.
    @Entry public var cometChatMessageListWidth: CGFloat? = nil
    /// Where a media tap goes when the bubble's factory has no `onMediaClick` — the connected
    /// list opens the viewers (imageviewer.md §2, §8; Core's `MessageMediaRoute`).
    @Entry public var cometChatMessageMediaClick: MessageMediaClickAction? = nil
}

/// A media tile was tapped: the message, the tile's index, its attachment. "+N" raises the
/// first tile's, as Compose's `onMoreClick` opens page 0 (ICR `:849`, `:885`).
public struct MessageMediaClickAction: Sendable {
    let handler: @MainActor @Sendable (ChatMessage, Int, ChatAttachment) -> Void

    public init(_ handler: @escaping @MainActor @Sendable (ChatMessage, Int, ChatAttachment) -> Void) {
        self.handler = handler
    }

    @MainActor public func callAsFunction(_ message: ChatMessage, _ index: Int, _ attachment: ChatAttachment) {
        handler(message, index, attachment)
    }
}

extension View {
    /// Handles taps on the image and video bubbles' tiles.
    public func cometChatMessageMediaClick(_ action: MessageMediaClickAction?) -> some View {
        environment(\.cometChatMessageMediaClick, action)
    }
}

// MARK: - Factories

/// Image messages — 1…N attachments in a grid, or Android's legacy single bubble with
/// `enableMultipleAttachments` off (bubbles.md §4.2, B3).
public struct ImageBubbleFactory: BubbleFactory {
    /// A tapped tile. `nil` hands the tap to the environment's ``MessageMediaClickAction``.
    public let onMediaClick: (@MainActor @Sendable (Int, ChatAttachment) -> Void)?

    public init(onMediaClick: (@MainActor @Sendable (Int, ChatAttachment) -> Void)? = nil) {
        self.onMediaClick = onMediaClick
    }

    public var kind: MessageKind { .image }

    @MainActor public func content(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView {
        AnyView(CometChatImageBubble(message: message, alignment: alignment, onMediaClick: onMediaClick))
    }
}

/// Video messages — the image grid with play badges and durations, or Android's legacy single
/// bubble (bubbles.md §4.3, B3).
public struct VideoBubbleFactory: BubbleFactory {
    /// A tapped tile. `nil` hands the tap to the environment's ``MessageMediaClickAction``.
    public let onMediaClick: (@MainActor @Sendable (Int, ChatAttachment) -> Void)?

    public init(onMediaClick: (@MainActor @Sendable (Int, ChatAttachment) -> Void)? = nil) {
        self.onMediaClick = onMediaClick
    }

    public var kind: MessageKind { .video }

    @MainActor public func content(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView {
        AnyView(CometChatVideoBubble(message: message, alignment: alignment, onMediaClick: onMediaClick))
    }
}

// MARK: - Public views

/// An image message's content — Compose's `CometChatImagesBubble`, and its legacy
/// `CometChatImageBubble` under `enableMultipleAttachments` off.
///
/// Style: `style` over the row's `imageBubbleStyle`, over v5's defaults.
public struct CometChatImageBubble: View {
    let message: ChatMessage
    let alignment: MessageAlignment
    let style: ImageBubbleStyle?
    let onMediaClick: (@MainActor @Sendable (Int, ChatAttachment) -> Void)?

    public init(message: ChatMessage, alignment: MessageAlignment, style: ImageBubbleStyle? = nil,
                onMediaClick: (@MainActor @Sendable (Int, ChatAttachment) -> Void)? = nil) {
        self.message = message; self.alignment = alignment; self.style = style; self.onMediaClick = onMediaClick
    }

    @Environment(\.cometChatMessageBubbleStyle) private var bubbleStyle

    public var body: some View {
        MediaBubble(message: message, alignment: alignment, kind: .image,
                    image: (style ?? ImageBubbleStyle()).merged(over: bubbleStyle?.imageBubbleStyle), video: nil,
                    onMediaClick: onMediaClick)
    }
}

/// A video message's content — Compose's `CometChatVideosBubble`, and its legacy
/// `CometChatVideoBubble` under `enableMultipleAttachments` off.
///
/// Style: `style` over the row's `videoBubbleStyle`, over v5's defaults.
public struct CometChatVideoBubble: View {
    let message: ChatMessage
    let alignment: MessageAlignment
    let style: VideoBubbleStyle?
    let onMediaClick: (@MainActor @Sendable (Int, ChatAttachment) -> Void)?

    public init(message: ChatMessage, alignment: MessageAlignment, style: VideoBubbleStyle? = nil,
                onMediaClick: (@MainActor @Sendable (Int, ChatAttachment) -> Void)? = nil) {
        self.message = message; self.alignment = alignment; self.style = style; self.onMediaClick = onMediaClick
    }

    @Environment(\.cometChatMessageBubbleStyle) private var bubbleStyle

    public var body: some View {
        MediaBubble(message: message, alignment: alignment, kind: .video, image: nil,
                    video: (style ?? VideoBubbleStyle()).merged(over: bubbleStyle?.videoBubbleStyle),
                    onMediaClick: onMediaClick)
    }
}

// MARK: - Metrics

/// v5's measurements; padding tokens named as v5 names them.
enum MediaBubbleMetrics {
    /// The grid's width: 62 % of the list's, clamped to 210…300 (`GalleryBubbleStyle.swift:37`,
    /// `:53-56`). Outside a list, v5's value on a 375 pt screen.
    static func gridWidth(listWidth: CGFloat?) -> CGFloat {
        min(max((listWidth ?? 375) * 0.62, 210), 300)
    }
    /// The content's inset on every side — `p1` (`CometChatMultiAttachmentBubbles.swift:1006-1009`).
    static let contentInset: CGFloat = 4
    /// Between the grid and the caption (`GalleryBubbleStyle.swift:101`).
    static let sectionSpacing: CGFloat = 6
    static let singleAspectRatio: CGFloat = 0.75               // `:69`
    static let threeUpLargeRatio: CGFloat = 0.62              // `:72`
    static let unsupportedGlyph: CGFloat = 40                 // `CometChatMultiAttachmentBubbles.swift:425-426`
    static let playBadge: CGFloat = 44                        // `:430-431`
    static let playGlyph: CGFloat = 18                        // `:334-335`
    static let durationInset: CGFloat = 6                     // `:433-434`
    static let durationPadding = EdgeInsets(top: 2, leading: 5, bottom: 2, trailing: 5)   // `:357-360`
    static let durationCorner: CGFloat = 4                    // `:353`

    // The legacy layouts — v5's classic bubbles.
    /// The whole bubble, 232 wide (`MessagesDataSource.swift:1152`; `CometChatVideoBubble.swift:120`).
    static let legacyWidth: CGFloat = 232
    /// `p1` top, leading and trailing, 0 bottom (`CometChatImageBubble.swift:62-67`).
    static let legacyInsets = EdgeInsets(top: 4, leading: 4, bottom: 0, trailing: 4)
    /// The image bubble is 232 tall, the video bubble 140, insets included
    /// (`MessagesDataSource.swift:1152`; `CometChatVideoBubble.swift:119`).
    static let legacyImageHeight: CGFloat = 232 - 4
    static let legacyVideoHeight: CGFloat = 140 - 4
    static let legacyPlayButton: CGFloat = 48                 // `CometChatVideoBubble.swift:43`
    static let legacyPlayGlyph: CGFloat = 24                  // `:35`
}

/// v5's grid geometry (`GalleryGridView.preferredHeight` / `frames`, `:217-288`) for a Core layout.
enum MediaGridGeometry {
    static func height(_ layout: MediaGridLayout, width w: CGFloat, gap: CGFloat) -> CGFloat {
        switch layout {
        case .single: (w * MediaBubbleMetrics.singleAspectRatio).rounded()
        case .pair: ((w - gap) / 2).rounded()
        case .threeWide: (w * 9 / 16).rounded() + gap + ((w - gap) / 2).rounded()
        case .threeTall: ((w - gap) * (1 - MediaBubbleMetrics.threeUpLargeRatio) * 2 + gap).rounded()
        case .quad: w
        }
    }

    static func frames(_ layout: MediaGridLayout, width w: CGFloat, gap: CGFloat) -> [CGRect] {
        let h = height(layout, width: w, gap: gap)
        switch layout {
        case .single:
            return [CGRect(x: 0, y: 0, width: w, height: h)]
        case .pair:
            let tile = (w - gap) / 2
            return [CGRect(x: 0, y: 0, width: tile, height: h), CGRect(x: tile + gap, y: 0, width: tile, height: h)]
        case .threeWide:
            let bottomWidth = (w - gap) / 2, bottomHeight = bottomWidth.rounded(), top = h - gap - bottomHeight
            return [CGRect(x: 0, y: 0, width: w, height: top),
                    CGRect(x: 0, y: top + gap, width: bottomWidth, height: bottomHeight),
                    CGRect(x: bottomWidth + gap, y: top + gap, width: bottomWidth, height: bottomHeight)]
        case .threeTall:
            let left = ((w - gap) * MediaBubbleMetrics.threeUpLargeRatio).rounded(), right = w - gap - left
            let rightHeight = (h - gap) / 2
            return [CGRect(x: 0, y: 0, width: left, height: h),
                    CGRect(x: left + gap, y: 0, width: right, height: rightHeight),
                    CGRect(x: left + gap, y: rightHeight + gap, width: right, height: rightHeight)]
        case .quad:
            let tw = (w - gap) / 2, th = (h - gap) / 2
            return [CGRect(x: 0, y: 0, width: tw, height: th), CGRect(x: tw + gap, y: 0, width: tw, height: th),
                    CGRect(x: 0, y: th + gap, width: tw, height: th), CGRect(x: tw + gap, y: th + gap, width: tw, height: th)]
        }
    }
}

/// What a tile draws over its fill — v5's `GalleryMediaTile.configure` (`:444-490`, `:537`).
enum MediaTileChrome {
    /// The play badge: every video tile, "+N" included; never a broken one (`:454`, `:471`).
    static func showsPlayBadge(kind: MediaBubbleKind, broken: Bool) -> Bool {
        kind == .video && !broken
    }

    /// The duration pill: a video tile that is not broken and not under "+N" (`:537`), when the
    /// style shows durations (Compose's `showVideoDuration`) and the length is known.
    static func showsDuration(kind: MediaBubbleKind, broken: Bool, overflow: Int, showVideoDuration: Bool,
                              label: String?) -> Bool {
        kind == .video && !broken && overflow == 0 && showVideoDuration && label != nil
    }

    /// What a grid tile is called. Compose's descriptions, copied: an image tile and a broken tile
    /// are named by their **file name**, the localised "Image" / "Unsupported attachment" standing in
    /// only where the attachment carries none (`MultiAttachmentBubbleUtils.kt:510`, `:529` —
    /// android-bugs L301); a video tile is the fixed "Video, Play" of its thumbnail and badge
    /// (`:645`, `:652`, `:670`).
    static func label(fileName: String, kind: MediaBubbleKind, broken: Bool) -> String {
        if broken { return fileName.isEmpty ? CometChatStrings.unsupportedAttachment : fileName }
        if kind == .video { return [CometChatStrings.mediaVideo, CometChatStrings.mediaPlay].joined(separator: ", ") }
        return fileName.isEmpty ? CometChatStrings.mediaImageLabel : fileName
    }
}

// MARK: - The bubble

/// Both kinds, both layouts.
struct MediaBubble: View {
    let message: ChatMessage
    let alignment: MessageAlignment
    let kind: MediaBubbleKind
    let image: ImageBubbleStyle?
    let video: VideoBubbleStyle?
    let onMediaClick: (@MainActor @Sendable (Int, ChatAttachment) -> Void)?

    @Environment(\.cometChatEnableMultipleAttachments) private var enableMultipleAttachments
    @Environment(\.cometChatMessageMediaClick) private var mediaClick
    @Environment(\.cometChatMessageListWidth) private var listWidth
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var resolved: ResolvedMediaBubbleStyle {
        ResolvedMediaBubbleStyle(image: image, video: video, alignment: alignment, theme: theme,
                                 colorScheme: colorScheme, dynamicTypeSize: dynamicTypeSize)
    }

    /// The tiles: the grid's resolved list, or B3's legacy list (never the SDK's).
    var attachments: [ChatAttachment] {
        guard !enableMultipleAttachments else { return message.attachments }
        return message.media?.legacyAttachments(.swiftUI) ?? message.attachments
    }

    var body: some View {
        let s = resolved
        let items = attachments
        if enableMultipleAttachments {
            let width = MediaBubbleMetrics.gridWidth(listWidth: listWidth)
            VStack(alignment: .leading, spacing: MediaBubbleMetrics.sectionSpacing) {
                if !items.isEmpty {
                    MediaGrid(kind: kind, attachments: items, thumbnailURL: message.media?.thumbnailURL,
                              width: width, style: s, raise: raise)
                        .clipShape(RoundedRectangle(cornerRadius: theme.shapes.medium))   // r3 (`:62`)
                }
                caption(s, width: width)
            }
            .padding(MediaBubbleMetrics.contentInset)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(CometChatStrings.mediaMessage(
                kind: kind == .video ? CometChatStrings.mediaVideoLabel : CometChatStrings.mediaImageLabel,
                items: items.count))
            .accessibilityIdentifier("cometchat.message.media")
        } else {
            let width = MediaBubbleMetrics.legacyWidth - MediaBubbleMetrics.legacyInsets.leading
                - MediaBubbleMetrics.legacyInsets.trailing
            VStack(alignment: .leading, spacing: 0) {
                LegacyMediaContent(kind: kind, attachments: items, thumbnailURL: message.media?.thumbnailURL,
                                   failedText: message.strings.mediaLoadFailed, width: width, style: s, raise: raise)
                caption(s, width: width)
            }
            .padding(MediaBubbleMetrics.legacyInsets)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(kind == .video ? CometChatStrings.videoMessage(videos: items.count)
                                               : CometChatStrings.imageMessage(images: items.count))
            .accessibilityIdentifier("cometchat.message.media.legacy")
        }
    }

    /// The caption — the message's text through the text bubble, so markdown, mentions, code and
    /// quotes match a text message (v5 `:986-996`, Compose `MultiAttachmentCaption` `:731-763`).
    /// Drawn when non-empty (MABU `:741`).
    @ViewBuilder
    private func caption(_ s: ResolvedMediaBubbleStyle, width: CGFloat) -> some View {
        if let text = message.text, !text.isEmpty {
            CometChatTextBubble(message: message, alignment: alignment,
                                style: TextBubbleStyle(textColor: s.captionColor, textFont: s.captionFont))
                .frame(width: width, alignment: .leading)
                .accessibilityIdentifier("cometchat.message.media.caption")
        }
    }

    /// The factory's callback, else the environment's.
    private func raise(_ index: Int, _ attachment: ChatAttachment) {
        if let onMediaClick { onMediaClick(index, attachment) } else { mediaClick?(message, index, attachment) }
    }
}

// MARK: - The grid

struct MediaGrid: View {
    let kind: MediaBubbleKind
    let attachments: [ChatAttachment]
    let thumbnailURL: URL?
    let width: CGFloat
    let style: ResolvedMediaBubbleStyle
    let raise: (Int, ChatAttachment) -> Void

    @State private var leadIsPortrait: Bool?

    init(kind: MediaBubbleKind, attachments: [ChatAttachment], thumbnailURL: URL?, width: CGFloat,
         style: ResolvedMediaBubbleStyle, raise: @escaping (Int, ChatAttachment) -> Void) {
        self.kind = kind; self.attachments = attachments; self.thumbnailURL = thumbnailURL
        self.width = width; self.style = style; self.raise = raise
        // A lead already measured keeps its layout across re-renders and recycled rows, as v5's
        // `leadAspectCache` (`:100-102`).
        _leadIsPortrait = State(initialValue: Self.leadSource(kind, attachments, thumbnailURL)
            .flatMap { MediaLeadOrientationCache.portrait[$0.url] })
    }

    static func leadSource(_ kind: MediaBubbleKind, _ attachments: [ChatAttachment], _ thumbnail: URL?) -> (url: URL, asVideo: Bool)? {
        guard attachments.count == 3 else { return nil }
        return MediaGridLayout.leadOrientationSource(kind: kind, lead: attachments[0], thumbnailURL: thumbnail)
    }

    var layout: MediaGridLayout {
        MediaGridLayout.select(count: attachments.count, leadIsPortrait: leadIsPortrait) ?? .single
    }

    var body: some View {
        let layout = layout
        let frames = MediaGridGeometry.frames(layout, width: width, gap: style.gridSpacing)
        ZStack(alignment: .topLeading) {
            ForEach(Array(frames.enumerated()), id: \.offset) { index, frame in
                let attachment = attachments[index]
                let overflow = index == layout.visibleCount - 1 ? layout.overflowCount : 0
                let sources = Self.sources(kind: kind, thumbnail: index == 0 ? thumbnailURL : nil, file: attachment.url,
                                           animated: attachment.isGIF)
                MediaTile(attachment: attachment, index: index, kind: kind,
                          fill: sources.primary, fallback: sources.fallback, showsDuration: true,
                          overflow: overflow, size: frame.size, style: style,
                          action: { overflow > 0 ? raise(0, attachments[0]) : raise(index, attachment) })
                    .padding(.leading, frame.minX)       // leading, so the grid mirrors right-to-left
                    .padding(.top, frame.minY)
            }
        }
        .frame(width: width, height: MediaGridGeometry.height(layout, width: width, gap: style.gridSpacing),
               alignment: .topLeading)
        .background {
            if let source = Self.leadSource(kind, attachments, thumbnailURL), leadIsPortrait == nil {
                MediaLeadOrientationProbe(url: source.url, asVideo: source.asVideo) { leadIsPortrait = $0 }
            }
        }
    }

    /// What a tile loads: the Thumbnail Generation extension's image when it has one (tile 0 only,
    /// MABU `:338`, `:355`, `:516-519`, `:641-656`), else its own file — an image, or a frame of a
    /// video.
    ///
    /// The thumbnail falls back to the tile's own source when it gives no image (ENG-40643). The
    /// send result names the thumbnail before the extension has written it, so on the sender's side
    /// a fresh upload's `url_medium` answers 403 for about a second; loaded once and never again, the
    /// tile stayed a blank grey box until the chat was reopened. v5's gallery tile falls back the same
    /// way, and so does the UIKit toolkit's (`MediaTileView.sources`); Kotlin's does not
    /// (android-bugs.md L309).
    ///
    /// An animated GIF (`animated`) loads its own file first and the thumbnail only when that gives
    /// no image: the extension's thumbnails are still PNGs, which would never play (ENG-57503).
    static func sources(kind: MediaBubbleKind, thumbnail: URL?, file: URL?,
                        animated: Bool = false) -> (primary: MediaTileFill.Source, fallback: MediaTileFill.Source?) {
        let own: MediaTileFill.Source = kind == .video ? .poster(file) : .image(file)
        guard let thumbnail else { return (own, nil) }
        if animated, kind == .image { return (own, .image(thumbnail)) }
        return (.image(thumbnail), own)
    }
}

/// Orientations already read, by URL.
@MainActor
enum MediaLeadOrientationCache {
    static var portrait: [URL: Bool] = [:]
}

/// Reads the three-tile grid's lead orientation — Compose's `rememberFirstMediaPortrait`
/// (MABU `:579-606`): the image source, or the poster source for a video grid (L131). The
/// decoded image is laid out at its own size, unseen, and measured.
struct MediaLeadOrientationProbe: View {
    let url: URL
    let asVideo: Bool
    let onResult: (Bool?) -> Void

    @Environment(\.cometChatImageSource) private var images
    @Environment(\.cometChatVideoPosterSource) private var posters
    @State private var image: Image?

    var body: some View {
        ZStack {
            if let image {
                image.fixedSize()
                    .onGeometryChange(for: CGSize.self, of: { $0.size }) { size in
                        let portrait = MediaGridLayout.isPortrait(width: size.width, height: size.height)
                        if let portrait { MediaLeadOrientationCache.portrait[url] = portrait }
                        onResult(portrait ?? false)
                    }
            }
        }
        .frame(width: 0, height: 0)
        .hidden()
        .accessibilityHidden(true)
        .task(id: url) {
            let loaded = asVideo ? await posters.poster(for: url) : await images.image(for: url)
            if let loaded { image = loaded } else { onResult(false) }   // unreadable: wide (`:601-603`)
        }
    }
}

// MARK: - A tile

struct MediaTile: View {
    let attachment: ChatAttachment
    let index: Int
    let kind: MediaBubbleKind
    let fill: MediaTileFill.Source
    /// Loaded when `fill` gives no image — the tile's own file behind a thumbnail.
    var fallback: MediaTileFill.Source? = nil
    /// Whether the tile reads its video's length — the grid's, not the legacy bubbles'.
    let showsDuration: Bool
    let overflow: Int
    let size: CGSize
    let style: ResolvedMediaBubbleStyle
    /// `nil`: the tile does nothing.
    let action: (() -> Void)?

    @Environment(\.cometChatVideoPosterSource) private var posters
    @State private var duration: String?

    var broken: Bool { !attachment.matches(kind) }

    var body: some View {
        ZStack {
            if broken {
                style.placeholderColor
                // v5's unsupported glyph, under "+N" when this is the overflow tile (`:365-374`).
                Image(CometChatAsset.unsupported)
                    .resizable()
                    .scaledToFit()
                    .frame(width: MediaBubbleMetrics.unsupportedGlyph, height: MediaBubbleMetrics.unsupportedGlyph)
            } else {
                MediaTileFill(source: fill, fallback: fallback, style: style)
            }
            if MediaTileChrome.showsPlayBadge(kind: kind, broken: broken) {
                playBadge
            }
            if MediaTileChrome.showsDuration(kind: kind, broken: broken, overflow: overflow,
                                             showVideoDuration: style.showVideoDuration && showsDuration,
                                             label: duration) {
                durationPill
            }
            if overflow > 0 {
                style.overflowScrimColor
                Text(verbatim: MediaGridLayout.overflowLabel(overflow))
                    .font(style.overflowTextFont)
                    .foregroundStyle(style.overflowTextColor)
                    .accessibilityIdentifier("cometchat.message.media.overflow")
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: style.tileCornerRadius))
        .contentShape(Rectangle())
        .onTapGesture { action?() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(action == nil ? [.isImage] : [.isImage, .isButton])
        .accessibilityIdentifier("cometchat.message.media.tile.\(index)")
        .task(id: attachment.url) {
            guard kind == .video, !broken, showsDuration, style.showVideoDuration, let url = attachment.url else { return }
            duration = MediaDurationLabel.text(seconds: await posters.duration(for: url))
        }
    }

    /// Compose's descriptions (MABU `:510`, `:529`, `:645`, `:670`) — the file name on an image tile
    /// is Compose's own, copied (android-bugs L301).
    private var label: String {
        MediaTileChrome.label(fileName: attachment.fileName, kind: kind, broken: broken)
    }

    private var playBadge: some View {
        Circle()
            .fill(style.playBadgeBackground)
            .frame(width: MediaBubbleMetrics.playBadge, height: MediaBubbleMetrics.playBadge)
            .overlay {
                Image(systemName: "play.fill")
                    .resizable()
                    .scaledToFit()
                    .frame(width: MediaBubbleMetrics.playGlyph, height: MediaBubbleMetrics.playGlyph)
                    .foregroundStyle(style.playIconTint)
            }
            .accessibilityIdentifier("cometchat.message.media.play")
    }

    private var durationPill: some View {
        Text(verbatim: duration ?? "")
            .font(style.durationTextFont)
            .foregroundStyle(style.durationTextColor)
            .padding(MediaBubbleMetrics.durationPadding)
            .background(style.durationPillBackground,
                        in: RoundedRectangle(cornerRadius: MediaBubbleMetrics.durationCorner))
            .padding(MediaBubbleMetrics.durationInset)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            .accessibilityIdentifier("cometchat.message.media.duration")
    }
}

/// A tile's picture and its states (B6): the placeholder with a spinner while loading, the
/// picture once loaded, the placeholder alone when it fails or there is no URL — v5 stops the
/// spinner and keeps the placeholder (`:513-521`, `:531-536`).
struct MediaTileFill: View {
    enum Source: Hashable {
        /// Through the environment's `ImageSource`.
        case image(URL?)
        /// A frame of the video, through the environment's `VideoPosterSource`.
        case poster(URL?)

        var url: URL? {
            switch self {
            case .image(let url), .poster(let url): url
            }
        }
    }

    let source: Source
    /// Loaded when `source` gives no image.
    var fallback: Source? = nil
    let style: ResolvedMediaBubbleStyle

    @Environment(\.cometChatImageSource) private var images
    @Environment(\.cometChatVideoPosterSource) private var posters
    @State private var state: ImageState = .none
    /// The loaded image's frames, when it animates (ENG-57503).
    @State private var animated: UIImage?

    var body: some View {
        ZStack {
            style.placeholderColor
            switch state {
            case .loaded(let image):
                LoadedImageView(LoadedImage(still: image, animated: animated), contentMode: .fill)   // a GIF plays
            case .loading:
                ProgressView().tint(style.spinnerTint)
                    .accessibilityHidden(true)
            case .none, .failed:
                EmptyView()
            }
        }
        .task(id: [source, fallback]) {
            let loaded = await load()
            state = loaded.state
            animated = loaded.animated
        }
    }

    /// The load's final state and, for a GIF, its frames; `.loading` is published first. `source`,
    /// then `fallback` when `source` gives no image.
    private func load() async -> (state: ImageState, animated: UIImage?) {
        guard source.url != nil else { return (.none, nil) }
        state = .loading
        if let image = await image(from: source) { return (.loaded(image.still), image.animated) }
        if let fallback, fallback != source, let image = await image(from: fallback) {
            return (.loaded(image.still), image.animated)
        }
        return (.failed, nil)
    }

    private func image(from source: Source) async -> LoadedImage? {
        switch source {
        case .image(let url?): await images.loadedImage(for: url)
        case .poster(let url?): await posters.poster(for: url).map { LoadedImage(still: $0) }
        case .image(nil), .poster(nil): nil
        }
    }
}

// MARK: - Legacy — `enableMultipleAttachments` off

/// Android's legacy single-attachment bubbles (B3, L22) in v5's classic look: one attachment at
/// v5's classic size, or Compose's square grid when the metadata carries several.
struct LegacyMediaContent: View {
    let kind: MediaBubbleKind
    let attachments: [ChatAttachment]
    let thumbnailURL: URL?
    let failedText: String?
    let width: CGFloat
    let style: ResolvedMediaBubbleStyle
    let raise: (Int, ChatAttachment) -> Void

    var body: some View {
        let layout = LegacyMediaLayout.select(count: attachments.count)
        switch layout {
        case .empty:
            // An upload in flight: the placeholder, and a tap does nothing (`CometChatImageBubble.kt:135-145`).
            LegacySingle(kind: kind, attachment: nil, thumbnailURL: nil, failedText: failedText, width: width,
                         style: style, action: nil)
        case .single:
            LegacySingle(kind: kind, attachment: attachments[0], thumbnailURL: thumbnailURL, failedText: failedText,
                         width: width, style: style, action: { raise(0, attachments[0]) })
        case .pair, .twoOverOne, .quad:
            grid(layout)
        }
    }

    /// Two square tiles a row, `gridSpacing` apart (`CometChatImageBubble.kt:403-526`); every tile
    /// hands its file's URL to the image source — a video's too (L22). "+N" does nothing (L130).
    private func grid(_ layout: LegacyMediaLayout) -> some View {
        let tile = (width - style.gridSpacing) / 2
        let visible = min(attachments.count, MediaGridLayout.maxVisible)
        let rows = stride(from: 0, to: visible, by: 2).map { Array($0..<min($0 + 2, visible)) }
        return VStack(alignment: .leading, spacing: style.gridSpacing) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: style.gridSpacing) {
                    ForEach(row, id: \.self) { index in
                        let overflow = index == visible - 1 ? layout.overflowCount : 0
                        MediaTile(attachment: attachments[index], index: index, kind: kind,
                                  fill: .image(attachments[index].url), showsDuration: false, overflow: overflow,
                                  size: CGSize(width: tile, height: tile), style: style,
                                  action: overflow > 0 ? nil : { raise(index, attachments[index]) })
                    }
                }
            }
        }
        .frame(width: width, alignment: .leading)
    }
}

/// v5's classic image (232 × 232) or video (232 × 140) bubble over one attachment, with
/// Compose's behaviour: the thumbnail first, then the file (`CometChatImageBubble.kt:146-173`,
/// `CometChatVideoBubble.kt:185-213`) — for a video, handed to the **image** source, which cannot
/// decode it (L22).
struct LegacySingle: View {
    let kind: MediaBubbleKind
    let attachment: ChatAttachment?
    let thumbnailURL: URL?
    let failedText: String?
    let width: CGFloat
    let style: ResolvedMediaBubbleStyle
    let action: (() -> Void)?

    @Environment(\.cometChatImageSource) private var images
    @State private var state: ImageState = .none
    /// The loaded image's frames, when it animates (ENG-57503).
    @State private var animated: UIImage?

    private var primary: URL? { Self.sources(thumbnail: thumbnailURL, attachment: attachment).primary }
    private var fallback: URL? { Self.sources(thumbnail: thumbnailURL, attachment: attachment).fallback }

    /// The thumbnail, then the file — or a GIF's file, then its still PNG thumbnail (ENG-57503).
    static func sources(thumbnail: URL?, attachment: ChatAttachment?) -> (primary: URL?, fallback: URL?) {
        guard let thumbnail else { return (attachment?.url, nil) }
        if attachment?.isGIF == true { return (attachment?.url, thumbnail) }
        return (thumbnail, attachment?.url)
    }

    var body: some View {
        ZStack {
            style.placeholderColor
            switch state {
            case .loaded(let image):
                LoadedImageView(LoadedImage(still: image, animated: animated), contentMode: .fill)   // a GIF plays
            case .loading:
                style.legacyLoadingBackground                    // v5's spinner fill (`:20-25`)
                ProgressView().accessibilityHidden(true)
            case .failed:
                if kind == .image {
                    // Compose's failed box (`CometChatImageBubble.kt:368-385`); v5 has none.
                    style.failedBackground
                    if let failedText {
                        Text(failedText).font(style.failedTextFont).foregroundStyle(style.failedTextColor)
                            .accessibilityIdentifier("cometchat.message.media.failed")
                    }
                }
            case .none:
                EmptyView()
            }
            if kind == .video { playButton }
        }
        .frame(width: width,
               height: kind == .video ? MediaBubbleMetrics.legacyVideoHeight : MediaBubbleMetrics.legacyImageHeight)
        .clipShape(RoundedRectangle(cornerRadius: style.tileCornerRadius))
        .contentShape(Rectangle())
        .onTapGesture { action?() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(kind == .video ? CometChatStrings.videoThumbnail : CometChatStrings.mediaImageLabel)
        .accessibilityAddTraits(action == nil ? [.isImage] : [.isImage, .isButton])
        .accessibilityIdentifier("cometchat.message.media.tile.0")
        .task(id: primary) {
            guard let primary else { state = .none; return }
            state = .loading
            var image = await images.loadedImage(for: primary)
            if image == nil, let fallback { image = await images.loadedImage(for: fallback) }
            animated = image?.animated
            state = image.map { .loaded($0.still) } ?? .failed
        }
    }

    /// v5's classic play button: a 48 pt circle, #141414 60 %, a 24 pt `play.fill`
    /// (`CometChatVideoBubble.swift:33-51`, `:137-138`).
    private var playButton: some View {
        Circle()
            .fill(style.legacyPlayBackground)
            .frame(width: MediaBubbleMetrics.legacyPlayButton, height: MediaBubbleMetrics.legacyPlayButton)
            .overlay {
                Image(systemName: "play.fill")
                    .resizable()
                    .scaledToFit()
                    .frame(width: MediaBubbleMetrics.legacyPlayGlyph, height: MediaBubbleMetrics.legacyPlayGlyph)
                    .foregroundStyle(style.playIconTint)
            }
            .accessibilityIdentifier("cometchat.message.media.play")
    }
}
