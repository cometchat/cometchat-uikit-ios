import UIKit
import AVFoundation
import AVKit
import CometChatCore

// The UIKit video viewer's players — Android's framework `VideoView` (KVA:205-227) as an
// `AVPlayer` drawn by an `AVPlayerLayer`. Behind a protocol so the viewer's rules run
// against a scripted player in tests: no network, no decoder.

/// Where a page's player is.
package enum MediaVideoStatus: Hashable, Sendable {
    /// Preparing — the page shows its spinner.
    case loading
    /// `onPrepared`.
    case ready
    /// `onError` — the spinner goes and "Can't play this video." shows.
    case failed
}

/// One page's player.
@MainActor
package protocol MediaVideoPlaying: AnyObject {
    var status: MediaVideoStatus { get }
    var isPlaying: Bool { get }
    /// Seconds.
    var currentTime: TimeInterval { get }
    /// Seconds; `0` until known.
    var duration: TimeInterval { get }
    /// Playback reached the end and has not restarted.
    var hasPlayedToEnd: Bool { get }
    /// Called on the main actor whenever any of the above changes.
    var onChange: (() -> Void)? { get set }
    /// The video's drawing.
    var view: UIView { get }
    func play()
    func pause()
    func seek(to time: TimeInterval)
    /// `stopPlayback` — the page left the pager.
    func release()
}

/// Makes the player for a page.
package protocol MediaVideoPlayerMaking {
    /// `url` is `nil` when the page's string is not a URL.
    @MainActor func makePlayer(for url: URL?) -> any MediaVideoPlaying
}

/// The default: an `AVPlayer` per page.
package struct AVMediaVideoPlayerMaker: MediaVideoPlayerMaking {
    package init() {}
    @MainActor package func makePlayer(for url: URL?) -> any MediaVideoPlaying { AVMediaVideoPlayer(url: url) }
}

/// `AVPlayer` + `AVPlayerLayer`, aspect-fit on black. No AirPlay, no picture in picture:
/// Android's `VideoView` has neither.
@MainActor
final class AVMediaVideoPlayer: MediaVideoPlaying {

    private(set) var status: MediaVideoStatus = .loading { didSet { if status != oldValue { onChange?() } } }
    private(set) var isPlaying = false { didSet { if isPlaying != oldValue { onChange?() } } }
    private(set) var currentTime: TimeInterval = 0
    private(set) var duration: TimeInterval = 0
    private(set) var hasPlayedToEnd = false { didSet { if hasPlayedToEnd != oldValue { onChange?() } } }
    var onChange: (() -> Void)?

    private let player: AVPlayer?
    private let layerView = PlayerLayerView()
    var view: UIView { layerView }

    private var statusObservation: NSKeyValueObservation?
    private var rateObservation: NSKeyValueObservation?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var activatedAudio = false

    init(url: URL?) {
        guard let url else {
            player = nil
            status = .failed
            return
        }
        let player = AVPlayer(url: url)
        self.player = player
        layerView.playerLayer.player = player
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
                self.onChange?()
            }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: player.currentItem, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.isPlaying = false
                self?.hasPlayedToEnd = true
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
            // Deferred to the first play: neighbour pages the pager builds must not
            // interrupt the user's audio just by existing (v5, V5M:743-747).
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
        onChange?()
    }

    func release() {
        player?.pause()
        if let timeObserver { player?.removeTimeObserver(timeObserver) }
        timeObserver = nil
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = nil
        statusObservation = nil
        rateObservation = nil
        player?.replaceCurrentItem(with: nil)
        onChange = nil
        if activatedAudio {
            // Hands audio back so the user's music resumes (V5M:809-814).
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            activatedAudio = false
        }
    }
}

/// An `AVPlayerLayer`-backed view.
final class PlayerLayerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }   // swiftlint:disable:this force_cast

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        playerLayer.videoGravity = .resizeAspect
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

// MARK: - The system player

/// Android's `ACTION_VIEW` hand-off, on iOS: `AVPlayerViewController`, full screen, playing
/// at once (imageviewer.md §2). For the list's plural video tile and the composer's video
/// tile; internal to the toolkit.
package enum SystemVideoPlayer {

    /// The controller, its player already playing.
    @MainActor package static func makeController(url: URL) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.modalPresentationStyle = .fullScreen
        let player = AVPlayer(url: url)
        controller.player = player
        player.play()
        return controller
    }

    /// Presents it from `responder`'s controller. Returns whether it did.
    @discardableResult
    @MainActor package static func present(url: URL, from responder: UIResponder) -> Bool {
        MediaViewerPresenter.present(makeController(url: url), from: responder)
    }
}
