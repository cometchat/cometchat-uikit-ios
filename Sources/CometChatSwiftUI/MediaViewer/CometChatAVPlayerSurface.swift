import SwiftUI
import AVFoundation
import AVKit
#if canImport(CometChatUI)
import CometChatUI
#endif

/// The video viewer's default players: one `AVPlayer` per page, drawn by an
/// `AVPlayerLayer` — Android's framework `VideoView` (CVS:118-148). No AirPlay, no
/// picture in picture: Android's player has neither.
public struct CometChatAVPlayerSurface: VideoSurface {
    public init() {}
    @MainActor public func makePlayer(for url: URL?) -> any CometChatVideoPlayer {
        AVPlayerVideoPlayer(url: url)
    }
}

@MainActor
@Observable
final class AVPlayerVideoPlayer: CometChatVideoPlayer {
    private(set) var status: CometChatVideoPlayerStatus = .loading
    private(set) var isPlaying = false
    private(set) var currentTime: TimeInterval = 0
    private(set) var duration: TimeInterval = 0
    private(set) var hasPlayedToEnd = false

    @ObservationIgnored let player: AVPlayer?
    @ObservationIgnored private var statusObservation: NSKeyValueObservation?
    @ObservationIgnored private var rateObservation: NSKeyValueObservation?
    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var endObserver: NSObjectProtocol?
    @ObservationIgnored private var activatedAudio = false

    init(url: URL?) {
        guard let url else { player = nil; status = .failed; return }
        let player = AVPlayer(url: url)
        self.player = player
        statusObservation = player.currentItem?.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            let s = item.status
            Task { @MainActor in self?.itemStatusChanged(s) }
        }
        rateObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] p, _ in
            let playing = p.timeControlStatus != .paused
            Task { @MainActor in self?.isPlaying = playing }
        }
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.1, preferredTimescale: 600),
                                                      queue: .main) { [weak self] time in
            let seconds = CMTimeGetSeconds(time)
            MainActor.assumeIsolated {
                guard let self else { return }
                if seconds.isFinite { self.currentTime = seconds }
                if let d = self.player?.currentItem?.duration, CMTimeGetSeconds(d).isFinite {
                    self.duration = CMTimeGetSeconds(d)
                }
            }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: player.currentItem, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.hasPlayedToEnd = true
                self?.isPlaying = false
            }
        }
    }

    private func itemStatusChanged(_ s: AVPlayerItem.Status) {
        switch s {
        case .readyToPlay: status = .ready
        case .failed: status = .failed
        default: break
        }
    }

    func play() {
        guard let player else { return }
        if !activatedAudio {
            // Deferred to the first play: pages the pager pre-builds must not interrupt
            // the user's audio just by existing (v5, V5M:743-747).
            try? AVAudioSession.sharedInstance().setCategory(.playback)
            try? AVAudioSession.sharedInstance().setActive(true)
            activatedAudio = true
        }
        hasPlayedToEnd = false
        player.play()
    }

    func pause() { player?.pause() }

    func seek(to time: TimeInterval) {
        currentTime = time
        player?.seek(to: CMTime(seconds: time, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
    }

    /// `stopPlayback` — frees the decoder and hands audio back.
    func release() {
        player?.pause()
        if let timeObserver { player?.removeTimeObserver(timeObserver) }
        timeObserver = nil
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = nil
        statusObservation = nil
        rateObservation = nil
        player?.replaceCurrentItem(with: nil)
        if activatedAudio {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            activatedAudio = false
        }
    }

    func makeView() -> AnyView { AnyView(PlayerLayerView(player: player)) }
}

/// An `AVPlayerLayer`, aspect-fit on black.
struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer?

    final class LayerView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }

    func makeUIView(context: Context) -> LayerView {
        let view = LayerView()
        view.backgroundColor = .black
        view.playerLayer.videoGravity = .resizeAspect
        view.playerLayer.player = player
        return view
    }

    func updateUIView(_ view: LayerView, context: Context) {
        if view.playerLayer.player !== player { view.playerLayer.player = player }
    }
}

// MARK: - The system player

/// Android's `ACTION_VIEW` hand-off, on iOS: `AVPlayerViewController`, full screen,
/// playing at once (imageviewer.md §2). For the list's plural video tile on UIKit and
/// both composers' video tiles; internal to the toolkit.
struct SystemVideoPlayer: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        let player = AVPlayer(url: url)
        controller.player = player
        player.play()
        return controller
    }

    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {}

    static func dismantleUIViewController(_ controller: AVPlayerViewController, coordinator: ()) {
        controller.player?.pause()
    }
}

extension View {
    /// Presents the system player for `url`, full screen; clears the binding on close.
    func cometChatSystemVideoPlayer(url: Binding<URL?>) -> some View {
        fullScreenCover(item: Binding(
            get: { url.wrappedValue.map(IdentifiedURL.init) },
            set: { url.wrappedValue = $0?.url })) { item in
            SystemVideoPlayer(url: item.url).ignoresSafeArea()
        }
    }
}

struct IdentifiedURL: Identifiable {
    let url: URL
    var id: URL { url }
}
