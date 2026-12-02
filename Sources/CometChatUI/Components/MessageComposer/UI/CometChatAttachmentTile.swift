import SwiftUI
import UIKit
import AVFoundation

// One staged attachment in the composer's tray — Compose's public `CometChatAttachmentTile`
// (`messagecomposer/ui/CometChatAttachmentTile.kt`, ff3d94b42), on v5's tray tile
// (`Attachment Tray/CometChatAttachmentTileCell.swift`, origin/master-v5).
//
//   media (image, video)   a square thumbnail — a play badge and the duration once uploaded
//   audio                  a card: play button, name, seek bar, "00:00/00:32"
//   document               a card: file-type icon, name, "PDF · 2.4 MB"
//
// The PICKER decides the shape, through the tile's category — a photo picked as a document
// is a document card (`tileKind()`, `CometChatAttachmentTile.kt:79-84`).
//
// Upload state lives in the tile's leading visual: dimmed with v5's progress ring while
// uploading (D-58), dimmed under a red badge on failure — ↻ retryable, ! rejected — with
// the card's border and meta line in the error colour. A ✕ straddles the top-trailing
// corner of every tile: it cancels while uploading and removes otherwise. A tap retries a
// failed tile, explains a rejected one, and opens an uploaded one.
//
// The look is v5's tile (appearance spec 4.14): 72-pt media tiles and 200 × 72 cards, the
// ✕ drawn outside the tile's frame as v5's overhangs its cell, and v5's file-type glyphs.

/// The shape a tile takes — Compose's `AttachmentTileKind`.
enum AttachmentTileKind: Equatable, Sendable {
    case media, audio, file

    /// `tileKind()` — `image` and `video` are media, `audio` an audio card, anything else a
    /// document card.
    init(category: String) {
        switch category {
        case "image", "video": self = .media
        case "audio": self = .audio
        default: self = .file
        }
    }
}

/// What a tap on a tile's body does (`CometChatAttachmentTile.kt:187-193, 303-309, 469`).
enum AttachmentTileTap: Equatable, Sendable {
    case retry, showReason, open
}

/// A staged attachment — Compose's `CometChatAttachmentTile`.
public struct CometChatAttachmentTile: View {
    let tile: AttachmentUploadTile
    let style: CometChatAttachmentTileStyle
    let onCancel: () -> Void
    let onRemove: () -> Void
    let onRetry: () -> Void
    let onClick: () -> Void
    let onRejected: () -> Void

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    /// Creates a tile for one staged attachment.
    ///
    /// - Parameters:
    ///   - onCancel: the ✕ while uploading.
    ///   - onRemove: the ✕ in any other state.
    ///   - onRetry: a tap on a failed tile.
    ///   - onClick: a tap on an uploaded tile.
    ///   - onRejected: a tap on a rejected tile — show the SDK's reason.
    public init(tile: AttachmentUploadTile, style: CometChatAttachmentTileStyle = .init(),
                onCancel: @escaping () -> Void = {}, onRemove: @escaping () -> Void = {},
                onRetry: @escaping () -> Void = {}, onClick: @escaping () -> Void = {},
                onRejected: @escaping () -> Void = {}) {
        self.tile = tile; self.style = style
        self.onCancel = onCancel; self.onRemove = onRemove; self.onRetry = onRetry
        self.onClick = onClick; self.onRejected = onRejected
    }

    // MARK: Rules — each one Compose line

    /// The body's tap, per shape and status. Media and document bodies take an uploaded
    /// tile's tap; the audio card's body only a failed or rejected one — its play button
    /// takes the rest. Uploading bodies take none.
    static func tap(kind: AttachmentTileKind, status: AttachmentUploadStatus) -> AttachmentTileTap? {
        switch status {
        case .failed: return .retry
        case .rejected: return .showReason
        case .done: return kind == .audio ? nil : .open
        case .uploading, .cancelled: return nil
        }
    }

    /// The ✕ cancels while uploading and removes otherwise (`CornerBadge`, `:683-684`).
    static func cornerCancels(_ status: AttachmentUploadStatus) -> Bool { status == .uploading }

    /// The ✕'s description — Compose's `CornerBadge` icon (`:685-687`).
    static func cornerBadgeLabel(_ status: AttachmentUploadStatus) -> String {
        cornerCancels(status) ? CometChatStrings.attachmentCancel : CometChatStrings.attachmentRemove
    }

    /// `statusLabel` (`:712-717`) — empty for an uploaded tile.
    static func statusLabel(_ status: AttachmentUploadStatus) -> String {
        switch status {
        case .uploading: return CometChatStrings.attachmentUploading
        case .failed: return CometChatStrings.attachmentTapToRetry
        case .rejected: return CometChatStrings.attachmentUploadFailed
        case .done, .cancelled: return ""
        }
    }

    /// The tile's one accessibility label — `"<name>, <status>"`, so an uploaded tile reads
    /// "clip.mp4, " with the separator and nothing after it (android-bugs #96).
    static func description(_ tile: AttachmentUploadTile) -> String {
        CometChatStrings.attachmentTileDescription(tile.name, statusLabel(tile.status))
    }

    /// `fileMetaLabel` (`:721-725`): "PDF · 2.4 MB", or the size alone with no extension.
    static func fileMetaLabel(name: String, size: Int64, locale: Locale = .current) -> String {
        let ext = fileExtension(name).uppercased()
        let formatted = formatFileSize(size, locale: locale)
        return ext.isEmpty ? formatted : "\(ext) · \(formatted)"
    }

    /// Compose's `getFileExtension` (`FileTypeUtils.kt`): after the last dot, less any query.
    static func fileExtension(_ name: String) -> String {
        guard let dot = name.lastIndex(of: "."), name.index(after: dot) != name.endIndex else { return "" }
        let ext = name[name.index(after: dot)...]
        return String(ext.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false).first ?? "")
    }

    /// Compose's `formatFileSize`: B, KB, MB, GB, TB in steps of 1024; a whole number
    /// without decimals, otherwise one decimal in the device's locale (`String.format`).
    static func formatFileSize(_ bytes: Int64, locale: Locale = .current) -> String {
        guard bytes > 0 else { return "0 B" }
        let units = ["B", "KB", "MB", "GB", "TB"]
        let groups = Int(log10(Double(bytes)) / log10(1024.0))
        let index = min(max(groups, 0), units.count - 1)
        let size = Double(bytes) / pow(1024.0, Double(index))
        if size == size.rounded(.towardZero) { return "\(Int64(size)) \(units[index])" }
        return String(format: "%.1f %@", locale: locale, size, units[index])
    }

    /// `formatDuration` (`:728-733`) — "mm:ss", the audio card's time.
    static func formatDuration(_ millis: Int64) -> String {
        let seconds = max(millis / 1000, 0)
        return String(format: "%02lld:%02lld", seconds / 60, seconds % 60)
    }

    /// `formatVideoDuration` (`:736-739`) — "m:ss", the video's chip.
    static func formatVideoDuration(_ millis: Int64) -> String {
        let seconds = max(millis / 1000, 0)
        return String(format: "%lld:%02lld", seconds / 60, seconds % 60)
    }

    /// What a tile previews from: its local copy, else the uploaded file (`:200, 384`). A
    /// bare path is a file URL.
    static func sourceURL(_ tile: AttachmentUploadTile) -> URL? {
        guard let raw = tile.localUri ?? tile.attachment?.fileUrl else { return nil }
        if raw.hasPrefix("/") { return URL(fileURLWithPath: raw) }
        return URL(string: raw)
    }

    // MARK: Body

    /// A thumbnail for images and video, an audio card or a document card, with the ✕ on
    /// its top-trailing corner; nothing once the tile is cancelled.
    public var body: some View {
        if tile.status != .cancelled {                                               // `:128`
            let s = ResolvedAttachmentTileStyle(style, theme: theme, colorScheme: colorScheme)
            let kind = AttachmentTileKind(category: tile.category)
            let tap = Self.tap(kind: kind, status: tile.status)
            ZStack(alignment: .topTrailing) {
                bodyView(kind, s, tap: tap)
                    .padding(.top, s.cornerBadgeOverhang)
                    .padding(.trailing, s.cornerBadgeOverhang)
                cornerBadge(s)
            }
            // The ✕ overhangs the tile without taking room, as v5's overhangs its cell: the
            // tray's top padding and the gap between tiles hold it.
            .padding(.top, -s.cornerBadgeOverhang)
            .padding(.trailing, -s.cornerBadgeOverhang)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Self.description(tile))
            .modifier(TileAccessibilityActions(tile: tile, kind: kind, tap: tap, perform: perform,
                                               onCorner: cornerTapped))
            .accessibilityIdentifier("cometchat.composer.attachmentTile.\(tile.fileId)")
        }
    }

    func perform(_ tap: AttachmentTileTap) {
        switch tap {
        case .retry: onRetry()
        case .showReason: onRejected()
        case .open: onClick()
        }
    }

    func cornerTapped() {
        if Self.cornerCancels(tile.status) { onCancel() } else { onRemove() }
    }

    @ViewBuilder
    private func bodyView(_ kind: AttachmentTileKind, _ s: ResolvedAttachmentTileStyle,
                          tap: AttachmentTileTap?) -> some View {
        let content = Group {
            switch kind {
            case .media: MediaTileBody(tile: tile, style: s)
            case .audio: AudioTileBody(tile: tile, style: s)
            case .file: FileTileBody(tile: tile, style: s)
            }
        }
        if let tap {
            content
                .contentShape(Rectangle())
                .onTapGesture { perform(tap) }
        } else {
            content
        }
    }

    /// The ✕ — Compose's `CornerBadge` (`:675-705`) in v5's look (TILE:260-276, 362-370):
    /// a 20-pt circle, a bold `xmark` fitted in 11 pt, no ring by default; a 44 pt target.
    private func cornerBadge(_ s: ResolvedAttachmentTileStyle) -> some View {
        Button(action: cornerTapped) {
            ZStack {
                Circle().fill(s.cornerBadgeBackgroundColor)
                if s.cornerBadgeBorderWidth > 0 {
                    Circle().strokeBorder(s.cornerBadgeBorderColor, lineWidth: s.cornerBadgeBorderWidth)
                }
                // v5's bold `xmark` in an 11-pt aspect-fit image view (TILE:268-276, 367-371).
                ComposerButtonGlyph(image: Image(systemName: "xmark"), tint: s.cornerBadgeIconTint,
                                    box: ComposerAttachmentLayout.cornerGlyphSize, mode: .aspectFit, weight: .bold,
                                    uiImage: UIImage(systemName: "xmark",
                                                     withConfiguration: UIImage.SymbolConfiguration(weight: .bold)))
            }
            .frame(width: s.cornerBadgeSize, height: s.cornerBadgeSize)
            .frame(width: 44, height: 44)                                   // hit area (D-60)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(-(44 - s.cornerBadgeSize) / 2)
        .accessibilityLabel(Self.cornerBadgeLabel(tile.status))
        .accessibilityIdentifier("cometchat.composer.attachmentTile.close")
    }
}

/// The tile's actions for VoiceOver, since it reads as one element (D-60).
private struct TileAccessibilityActions: ViewModifier {
    let tile: AttachmentUploadTile
    let kind: AttachmentTileKind
    let tap: AttachmentTileTap?
    let perform: (AttachmentTileTap) -> Void
    let onCorner: () -> Void

    func body(content: Content) -> some View {
        let corner = CometChatAttachmentTile.cornerBadgeLabel(tile.status)
        if let tap {
            content
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { perform(tap) }
                .accessibilityAction(named: Text(corner), onCorner)
        } else {
            content
                .accessibilityAction(named: Text(corner), onCorner)
        }
    }
}

// MARK: - Media

private struct MediaTileBody: View {
    let tile: AttachmentUploadTile
    let style: ResolvedAttachmentTileStyle

    var body: some View {
        let s = style
        let uploaded = tile.status == .done
        let uploading = tile.status == .uploading
        let isError = tile.status == .failed || tile.status == .rejected
        let isVideo = tile.category == "video"
        let shape = RoundedRectangle(cornerRadius: s.mediaCornerRadius)
        ZStack {
            s.placeholderColor
            // The thumbnail shows in every state — dimmed while uploading or failed
            // (`:196-214`; v5's dim has no blur, TILE:217-235).
            TileThumbnail(url: CometChatAttachmentTile.sourceURL(tile), isVideo: isVideo)
            if uploaded && isVideo {
                // v5's play badge and duration pill (TILE:62-95, 333-334).
                ZStack {
                    Circle().fill(s.videoPlayBadgeColor)
                    // v5's 12-pt aspect-fit image view: the whole image, padding included.
                    ComposerButtonGlyph(image: Image(systemName: "play.fill"), tint: s.videoPlayIconTint,
                                        box: 12, mode: .aspectFit,
                                        uiImage: UIImage(systemName: "play.fill"))
                }
                .frame(width: 28, height: 28)
                if let duration = tile.durationMillis {
                    Text(CometChatAttachmentTile.formatVideoDuration(duration))
                        .font(s.durationTextStyle)
                        .foregroundStyle(s.durationTextColor)
                        .lineLimit(1)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(RoundedRectangle(cornerRadius: 4).fill(s.durationLabelColor))
                        .padding(6)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                }
            }
            if uploading || isError {
                s.mediaDimColor
                if uploading {
                    TileProgressRing(percent: tile.percent, color: s.loadingIndicatorColor)
                } else {
                    TileErrorBadge(retryable: tile.status == .failed, style: s)
                }
            }
        }
        .frame(width: s.mediaTileSize, height: s.mediaTileSize)
        .clipShape(shape)
        .overlay(shape.strokeBorder(isError ? s.cardErrorStrokeColor : s.mediaStrokeColor,
                                    lineWidth: isError ? s.cardErrorStrokeWidth : s.mediaStrokeWidth))
    }
}

/// A media tile's picture: an image through the Kit's image source, a video's first frame
/// read from the local copy (Compose's `VideoFrameDecoder`, `:200-213`). Nothing is fetched
/// for a remote video — the pure layer never fetches.
private struct TileThumbnail: View {
    let url: URL?
    let isVideo: Bool
    @State private var frame: UIImage?

    var body: some View {
        if isVideo {
            Color.clear
                .overlay {
                    if let frame { Image(uiImage: frame).resizable().scaledToFill() }
                }
                .task(id: url) { frame = await Self.firstFrame(url) }
        } else {
            CometChatAsyncImage(url: url) { Color.clear }
        }
    }

    static func firstFrame(_ url: URL?) async -> UIImage? {
        guard let url, url.isFileURL else { return nil }
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 240, height: 240)
        guard let image = try? await generator.image(at: .zero).image else { return nil }
        return UIImage(cgImage: image)
    }
}

// MARK: - Document

private struct FileTileBody: View {
    let tile: AttachmentUploadTile
    let style: ResolvedAttachmentTileStyle

    var body: some View {
        let s = style
        let failed = tile.status == .failed
        let rejected = tile.status == .rejected
        let isError = failed || rejected
        let shape = RoundedRectangle(cornerRadius: s.cardCornerRadius)
        let iconShape = RoundedRectangle(cornerRadius: s.fileIconCornerRadius)
        HStack(spacing: ComposerAttachmentLayout.cardSpacing) {
            ZStack {
                iconShape.fill(s.fileIconBackgroundColor)
                if s.fileIconStrokeWidth > 0 {
                    iconShape.strokeBorder(s.fileIconStrokeColor, lineWidth: s.fileIconStrokeWidth)
                }
                ComposerFileTypeGlyph(type: ComposerFileType(mimeType: tile.mimeType, name: tile.name))
                    .frame(width: s.fileTypeIconSize, height: s.fileTypeIconHeight)
                if tile.status == .uploading || isError {
                    TileSlotOverlay(tile: tile, style: s, shape: iconShape)
                }
            }
            .frame(width: s.fileIconSize, height: s.fileIconSize)
            VStack(alignment: .leading, spacing: ComposerAttachmentLayout.cardTextSpacing) {
                Text(tile.name)
                    .font(s.fileNameTextStyle)
                    .foregroundStyle(s.fileNameTextColor)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(failed ? CometChatStrings.attachmentTapToRetry
                     : rejected ? CometChatStrings.attachmentUploadFailed
                     : CometChatAttachmentTile.fileMetaLabel(name: tile.name, size: tile.size))
                    .font(s.fileMetaTextStyle)
                    .foregroundStyle(isError ? s.errorTextColor : s.fileMetaTextColor)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, ComposerAttachmentLayout.cardHorizontalPadding)
        .frame(width: s.cardWidth)
        .frame(minHeight: ComposerAttachmentLayout.cardHeight)
        .background(shape.fill(s.cardBackgroundColor))
        .clipShape(shape)
        .overlay(shape.strokeBorder(isError ? s.cardErrorStrokeColor : s.cardStrokeColor,
                                    lineWidth: isError ? s.cardErrorStrokeWidth : s.cardStrokeWidth))
    }
}

// MARK: - Audio

private struct AudioTileBody: View {
    let tile: AttachmentUploadTile
    let style: ResolvedAttachmentTileStyle
    @State private var player = TileAudioPlayer()

    var body: some View {
        let s = style
        let failed = tile.status == .failed
        let rejected = tile.status == .rejected
        let isError = failed || rejected
        let done = tile.status == .done
        let source = CometChatAttachmentTile.sourceURL(tile)
        let shape = RoundedRectangle(cornerRadius: s.cardCornerRadius)
        let total = player.totalMillis > 0 ? player.totalMillis : (tile.durationMillis ?? 0)
        HStack(spacing: ComposerAttachmentLayout.cardSpacing) {
            Button { if let source { player.toggle(source) } } label: {
                ZStack {
                    Circle().fill(s.audioPlayButtonColor)
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .resizable().scaledToFit()
                        .foregroundStyle(s.audioPlayIconTint)
                        .frame(width: 15, height: 15)
                    if tile.status == .uploading || isError {
                        TileSlotOverlay(tile: tile, style: s, shape: Circle())
                    }
                }
                .frame(width: s.audioPlayButtonSize, height: s.audioPlayButtonSize)
            }
            .buttonStyle(.plain)
            .disabled(!(done && source != nil))                                  // `:479`
            VStack(alignment: .leading, spacing: ComposerAttachmentLayout.cardTextSpacing) {
                Text(tile.name)
                    .font(s.audioNameTextStyle)
                    .foregroundStyle(s.fileNameTextColor)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if !isError {
                    TileSeekBar(fraction: total > 0 ? min(max(Double(player.positionMillis) / Double(total), 0), 1) : 0,
                                style: s, enabled: done && player.isLoaded) { fraction in
                        player.seek(to: Int64(fraction * Double(total)), total: total)
                    }
                }
                Text(failed ? CometChatStrings.attachmentTapToRetry
                     : rejected ? CometChatStrings.attachmentUploadFailed
                     : CometChatAttachmentTile.formatDuration(player.positionMillis) + "/"
                        + CometChatAttachmentTile.formatDuration(total))
                    .font(s.audioTimeTextStyle)
                    .foregroundStyle(isError ? s.errorTextColor : s.audioTimeTextColor)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, ComposerAttachmentLayout.cardHorizontalPadding)
        .frame(width: s.audioCardWidth)
        .frame(minHeight: s.audioCardHeight)
        .background(shape.fill(s.cardBackgroundColor))
        .clipShape(shape)
        .overlay(shape.strokeBorder(isError ? s.cardErrorStrokeColor : s.cardStrokeColor,
                                    lineWidth: isError ? s.cardErrorStrokeWidth : s.cardStrokeWidth))
        .onDisappear { player.release() }
    }
}

/// The audio card's flat seek bar (`AudioSeekBar`, `:544-591`) in v5's slider's look
/// (TILE:150-160, 600-602) — the shared `AudioSeekBar` element (`Elements/AudioSeekBar.swift`), which
/// the message list's audio cards draw too. A tap seeks while enabled.
private struct TileSeekBar: View {
    let fraction: Double
    let style: ResolvedAttachmentTileStyle
    let enabled: Bool
    let onSeek: (Double) -> Void

    var body: some View {
        AudioSeekBar(fraction: fraction, trackColor: style.audioSeekTrackColor, fillColor: style.audioSeekFillColor,
                     knobColor: style.audioSeekKnobColor, knobStrokeColor: style.audioSeekKnobStrokeColor,
                     trackHeight: ComposerAttachmentLayout.seekTrackHeight, knobSize: ComposerAttachmentLayout.seekKnobSize,
                     enabled: enabled, onSeek: onSeek)
    }
}

/// Layout rules shared by the tile's pieces, and v5's tile geometry (TILE:22-200, 260-370).
enum ComposerAttachmentLayout {
    /// v5's chip height (`chipSize`, 200 × 72) — a minimum here: the text grows with Dynamic Type.
    static let cardHeight: CGFloat = 72
    /// v5's chip margins: 12 at the sides, none above or below.
    static let cardHorizontalPadding: CGFloat = 12
    /// Between a chip's icon and its text, and between the text's lines.
    static let cardSpacing: CGFloat = 10
    static let cardTextSpacing: CGFloat = 2
    /// The ✕'s glyph box.
    static let cornerGlyphSize: CGFloat = 11
    /// The upload ring: v5's `CircularProgressView`, 26 pt, 2.5 wide.
    static let progressRingSize: CGFloat = 26
    static let progressRingLineWidth: CGFloat = 2.5
    /// The audio chip's seek bar: v5's slider thumb (12) and `UISlider`'s 4-pt track.
    static let seekKnobSize: CGFloat = AudioSeekBarMetrics.knobSize
    static let seekTrackHeight: CGFloat = AudioSeekBarMetrics.trackHeight

    /// Compose's seek mapping: the tap's x over the bar's width, clamped — whatever the
    /// layout direction (android-bugs #100).
    static func seekFraction(x: CGFloat, width: CGFloat) -> Double {
        AudioSeekBarMetrics.fraction(x: x, width: width)
    }
}

/// The staged audio file's inline player — Compose's `MediaPlayer`, created on the first
/// play and released when the tile goes (`:381-456`); v5 plays through `AVAudioPlayer`.
@MainActor
@Observable
final class TileAudioPlayer: NSObject, AVAudioPlayerDelegate {
    private(set) var isPlaying = false
    private(set) var positionMillis: Int64 = 0
    private(set) var totalMillis: Int64 = 0
    private var player: AVAudioPlayer?
    private var timer: Timer?
    var isLoaded: Bool { player != nil }

    func toggle(_ url: URL) {
        if let player {
            if player.isPlaying { player.pause(); stopTimer(); isPlaying = false }
            else { player.play(); startTimer(); isPlaying = true }
            return
        }
        guard let created = try? AVAudioPlayer(contentsOf: url) else { return }
        created.delegate = self
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        try? AVAudioSession.sharedInstance().setActive(true)
        player = created
        totalMillis = Int64((created.duration * 1000).rounded())
        created.play()
        isPlaying = true
        startTimer()
    }

    func seek(to millis: Int64, total: Int64) {
        guard let player else { return }
        let target = min(max(millis, 0), total)
        player.currentTime = TimeInterval(target) / 1000
        positionMillis = target
    }

    func release() {
        stopTimer()
        player?.stop()
        player = nil
        isPlaying = false
    }

    private func startTimer() {
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let player = self.player else { return }
                self.positionMillis = Int64((player.currentTime * 1000).rounded())
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        MainActor.assumeIsolated {
            isPlaying = false
            positionMillis = 0
            stopTimer()
            self.player?.currentTime = 0
        }
    }
}

// MARK: - Shared state visuals

/// The scrim over a card's leading slot, with the ring or the red badge (`:601-626`).
private struct TileSlotOverlay<S: Shape>: View {
    let tile: AttachmentUploadTile
    let style: ResolvedAttachmentTileStyle
    let shape: S

    var body: some View {
        ZStack {
            shape.fill(style.stateOverlayColor)
            if tile.status == .uploading {
                TileProgressRing(percent: tile.percent, color: style.loadingIndicatorColor)
            } else {
                TileErrorBadge(retryable: tile.status == .failed, style: style)
            }
        }
    }
}

/// The red badge: ↻ on a retryable failure, ! on a rejection (`ErrorBadge`, `:633-663`),
/// in v5's look (TILE:246-252, 513-526): a 24-pt circle, the glyph at 11 pt bold.
private struct TileErrorBadge: View {
    let retryable: Bool
    let style: ResolvedAttachmentTileStyle

    var body: some View {
        ZStack {
            Circle().fill(style.errorBadgeColor)
            Image(systemName: retryable ? "arrow.clockwise" : "exclamationmark")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(style.errorBadgeIconTint)
        }
        .frame(width: style.errorBadgeSize, height: style.errorBadgeSize)
        .accessibilityHidden(true)
    }
}

/// v5's white progress ring over a translucent track, filled to the upload's percent
/// (`CircularProgressView`); Compose spins an indeterminate one (android-bugs D-58).
private struct TileProgressRing: View {
    let percent: Int
    let color: Color
    var lineWidth: CGFloat = ComposerAttachmentLayout.progressRingLineWidth

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.3), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: CGFloat(min(max(percent, 0), 100)) / 100)
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))   // RTL-pinned: starts at 12 o'clock and fills clockwise either way, as v5's
        }
        .padding(lineWidth / 2)   // stroke inside the 26-pt box, as v5's ring is laid out in its bounds
        .frame(width: ComposerAttachmentLayout.progressRingSize, height: ComposerAttachmentLayout.progressRingSize)
        .accessibilityHidden(true)
    }
}

// MARK: - File type

// The classifier and the glyph are shared with the message list's file bubble — `FileType` and
// `FileTypeGlyph` in `Elements/FileTypeGlyph.swift` (message-list/bubble-file). The composer's names
// stay, so the tile and its tests read as before.
typealias ComposerFileType = FileType
typealias ComposerFileTypeGlyph = FileTypeGlyph
