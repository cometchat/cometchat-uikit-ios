import SwiftUI

// Compose's `CometChatVideoViewerScreen` (CVS:50-215), pure: lists in, callbacks out.
// Behaviour is Compose's (imageviewer.md §4.3, §3.5); the look is v5's player (§6).

/// The full-screen video viewer — a pager of videos, only the current one playing.
///
/// Players come from the environment's `VideoSurface`. A page whose MIME is non-empty
/// and not `video/*` shows "No preview available" (CVS:79-91). The bar is always shown;
/// there is no zoom and no drag to dismiss.
public struct CometChatVideoViewer: View {

    private let videoUrls: [String]
    private let fileNames: [String]
    private let mimeTypes: [String]
    private let style: CometChatImageViewerStyle
    private let onBack: () -> Void
    private let onDownload: (_ url: String, _ fileName: String, _ mimeType: String) -> Void
    private let onShare: (_ url: String, _ fileName: String, _ mimeType: String) -> Void

    @State private var model: VideoViewerModel
    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.cometChatVideoSurface) private var surface
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.layoutDirection) private var layoutDirection

    /// - Parameters: as ``CometChatImageViewer``'s. An empty list renders nothing (CVS:61).
    public init(videoUrls: [String], fileNames: [String], mimeTypes: [String],
                initialPage: Int = 0,
                style: CometChatImageViewerStyle = CometChatImageViewerStyle(),
                onBack: @escaping () -> Void,
                onDownload: @escaping (_ url: String, _ fileName: String, _ mimeType: String) -> Void = { _, _, _ in },
                onShare: @escaping (_ url: String, _ fileName: String, _ mimeType: String) -> Void) {
        self.init(videoUrls: videoUrls, fileNames: fileNames, mimeTypes: mimeTypes,
                  initialPage: initialPage, style: style, seed: nil,
                  onBack: onBack, onDownload: onDownload, onShare: onShare)
    }

    /// One video — Compose's single-item overload (CVS:195-215).
    public init(videoUrl: String, fileName: String, mimeType: String,
                style: CometChatImageViewerStyle = CometChatImageViewerStyle(),
                onBack: @escaping () -> Void,
                onDownload: @escaping (_ url: String, _ fileName: String, _ mimeType: String) -> Void = { _, _, _ in },
                onShare: @escaping (_ url: String, _ fileName: String, _ mimeType: String) -> Void) {
        self.init(videoUrls: [videoUrl], fileNames: [fileName], mimeTypes: [mimeType],
                  initialPage: 0, style: style, onBack: onBack, onDownload: onDownload, onShare: onShare)
    }

    /// Stories and tests: start in a given state.
    package init(videoUrls: [String], fileNames: [String], mimeTypes: [String],
                 initialPage: Int, style: CometChatImageViewerStyle, seed: VideoViewerSeed?,
                 onBack: @escaping () -> Void,
                 onDownload: @escaping (String, String, String) -> Void,
                 onShare: @escaping (String, String, String) -> Void) {
        self.videoUrls = videoUrls
        self.fileNames = fileNames
        self.mimeTypes = mimeTypes
        self.style = style
        self.onBack = onBack
        self.onDownload = onDownload
        self.onShare = onShare
        _model = State(wrappedValue: VideoViewerModel(pageCount: videoUrls.count,
                                                      initialPage: initialPage, seed: seed))
    }

    package var viewModel: VideoViewerModel { model }

    public var body: some View {
        if videoUrls.isEmpty {
            EmptyView()
        } else {
            content
        }
    }

    private var content: some View {
        let resolved = ResolvedImageViewerStyle(style, renderPath: renderPath,
                                                reduceTransparency: reduceTransparency)
        return ZStack(alignment: .top) {
            resolved.backgroundColor.ignoresSafeArea()
            VStack(spacing: 0) {
                Color.clear.frame(height: MediaViewerBar.height)
                pager(resolved).ignoresSafeArea(edges: .bottom).id(model.session)
            }
            MediaViewerBar(style: resolved, onBack: onBack,
                           onDownload: { act(onDownload) }, onShare: { act(onShare) })
        }
        .accessibilityAction(.escape, onBack)
        .onAppear { model.reappeared() }
        .onDisappear { model.releaseAllPlayers() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.enterForeground() } else { model.enterBackground() }
        }
        // On its own presenter, so OK is drawn in `textPrimary` and the viewer keeps the host's
        // tint (`cometChatAlertTint`, ENG-57722).
        .background {
            Color.clear
                .alert(CometChatStrings.cantPlayVideo, isPresented: Binding(
                    get: { model.errorPage != nil },
                    set: { if !$0 { model.errorDismissed() } })) {
                    Button(CometChatStrings.ok) { model.errorDismissed() }
                }
                .cometChatAlertTint()
        }
    }

    private func pagerLayout(_ resolved: ResolvedImageViewerStyle) -> some View {
        GeometryReader { geo in
            PagerLayout(count: videoUrls.count, current: model.currentPage, dragX: model.pageDragX,
                        rightToLeft: layoutDirection == .rightToLeft) { index in
                page(index, resolved).environment(\.layoutDirection, layoutDirection)
            }
            .onAppear { model.setPageWidth(geo.size.width) }
            .onChange(of: geo.size.width) { _, width in model.setPageWidth(width) }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 10)
                .onChanged { model.dragChanged(translation: $0.translation) }
                .onEnded { model.dragEnded(velocity: $0.velocity) }
        )
    }

    private func pager(_ resolved: ResolvedImageViewerStyle) -> some View {
        let rtl = layoutDirection == .rightToLeft
        let count = videoUrls.count
        return pagerLayout(resolved)
            // Drag and offsets share one unmirrored space; RTL is applied by the pager.
            .environment(\.layoutDirection, .leftToRight)
            .onAppear { model.isRightToLeft = rtl }
            .onChange(of: rtl) { _, value in model.isRightToLeft = value }
            .onChange(of: model.currentPage) { _, page in
                model.releasePlayers(outside: max(0, page - 1)...min(count - 1, page + 1))
            }
            .accessibilityElement(children: .contain)
            .accessibilityScrollAction { edge in scrollPage(edge) }
    }

    private func scrollPage(_ edge: Edge) {
        let next = edge == .trailing || edge == .bottom
        withAnimation { model.select(page: model.currentPage + (next ? 1 : -1)) }
    }

    @ViewBuilder
    private func page(_ index: Int, _ resolved: ResolvedImageViewerStyle) -> some View {
        let data = MediaViewerRules.page(index, urls: videoUrls, fileNames: fileNames, mimeTypes: mimeTypes)
        if MediaViewerRules.showsNoPreview(mimeType: data.mimeType, in: .video) {
            NoPreviewPage { onDownload(data.url, data.fileName, data.mimeType) }
        } else {
            VideoPage(index: index, player: model.player(for: index, url: data.url, surface: surface),
                      model: model, spinnerColor: resolved.loadingIndicatorColor)
        }
    }

    private func act(_ action: (String, String, String) -> Void) {
        let data = MediaViewerRules.page(model.currentPage, urls: videoUrls, fileNames: fileNames, mimeTypes: mimeTypes)
        action(data.url, data.fileName, data.mimeType)
    }
}

/// One video page: the player's drawing, its spinner and its controller.
struct VideoPage: View {
    let index: Int
    let player: any CometChatVideoPlayer
    let model: VideoViewerModel
    let spinnerColor: Color

    var body: some View {
        ZStack {
            player.makeView()
                .contentShape(Rectangle())
                .onTapGesture { model.tapVideo(index) }
            if player.status == .loading {
                MediaViewerSpinner(color: spinnerColor)
            }
            if player.status == .ready {
                VideoControls(index: index, player: player, model: model)
                    .opacity(model.areControlsVisible(index) ? 1 : 0)
                    .allowsHitTesting(model.areControlsVisible(index))
            }
        }
        .onAppear {
            model.applyPlayback(only: index)
            if player.status == .ready { model.playerBecameReady(index) }
            if player.status == .failed { model.playerFailed(index) }
        }
        .onChange(of: player.status) { _, status in
            switch status {
            case .ready: model.playerBecameReady(index)
            case .failed: model.playerFailed(index)
            case .loading: break
            }
        }
        .onChange(of: player.hasPlayedToEnd) { _, ended in if ended { model.playerEnded(index) } }
    }
}

/// v5's player controls (V5M:627-856) plus Android's back 5 s and forward 15 s: a 52 pt
/// play / pause centred between them; a bottom bar with elapsed time, a white seek bar
/// and remaining time.
struct VideoControls: View {
    let index: Int
    let player: any CometChatVideoPlayer
    let model: VideoViewerModel

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ZStack {
            HStack(spacing: 40) {
                Button { model.rewind(index) } label: {
                    Image(systemName: "gobackward.5").font(.system(size: 30, weight: .regular))
                }
                .accessibilityLabel(CometChatStrings.rewind)
                Button { model.togglePlayPause(index) } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 52, weight: .regular))
                        .frame(width: 64, height: 64)
                }
                .accessibilityLabel(CometChatStrings.playPause)
                .accessibilityIdentifier("videoViewer.playPause")
                Button { model.fastForward(index) } label: {
                    Image(systemName: "goforward.15").font(.system(size: 30, weight: .regular))
                }
                .accessibilityLabel(CometChatStrings.fastForward)
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color.white)

            VStack {
                Spacer()
                HStack(spacing: 10) {
                    Text(Self.format(player.currentTime))
                    VideoSeekBar(time: player.currentTime, duration: player.duration) { model.seek(index, to: $0) }
                    Text("-" + Self.format(max(0, player.duration - player.currentTime)))
                }
                .font(Font(Self.timeFont(dynamicTypeSize)))
                .foregroundStyle(Color.white)
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
        }
    }

    /// v5's times, 12 pt medium (V5M:694), scaled on the spec §2 curve.
    static func timeFont(_ d: DynamicTypeSize) -> UIFont { mediaViewerFont(12, .medium, d) }

    /// `m:ss`, v5's format (V5M:852-855).
    static func format(_ seconds: TimeInterval) -> String {
        let total = seconds.isFinite ? Int(seconds.rounded()) : 0
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

/// White track at 35 %, white fill, a 14 pt thumb (V5M:700-703). Adjustable by VoiceOver.
struct VideoSeekBar: View {
    let time: TimeInterval
    let duration: TimeInterval
    let onSeek: (TimeInterval) -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { geo in
            let fraction = duration > 0 ? min(max(time / duration, 0), 1) : 0
            ZStack(alignment: .leading) {
                Capsule().fill(mediaViewerConstant(.mediaViewerSeekTrack, colorScheme)).frame(height: 3)
                Capsule().fill(Color.white).frame(width: geo.size.width * fraction, height: 3)
                Circle().fill(Color.white).frame(width: 14, height: 14)
                    .offset(x: max(0, geo.size.width * fraction - 7)) // RTL-pinned: the bar is pinned left-to-right
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                guard duration > 0, geo.size.width > 0 else { return }
                onSeek(min(max(value.location.x / geo.size.width, 0), 1) * duration)
            })
        }
        .frame(height: 28)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement()
        .accessibilityValue(VideoControls.format(time))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: onSeek(min(duration, time + 5))
            case .decrement: onSeek(max(0, time - 5))
            @unknown default: break
            }
        }
    }
}
