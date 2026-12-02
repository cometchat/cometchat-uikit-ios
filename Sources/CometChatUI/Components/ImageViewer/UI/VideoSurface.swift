import SwiftUI

// Video playback — the L1 half, as `ImageSource` is for images. The pure viewer never
// plays anything itself: it asks the environment's `VideoSurface` for a player per page
// and drives it by Core's rules. The connected toolkit supplies an `AVPlayer` surface;
// the default draws black and never becomes ready, so every state renders from fixtures.

/// Where a video player is.
public enum CometChatVideoPlayerStatus: Hashable, Sendable {
    /// Preparing — the page shows its spinner.
    case loading
    /// Playable.
    case ready
    /// Cannot play — the spinner goes and "Can't play this video." shows (CVS:126-129).
    case failed
}

/// One page's player. Observable, so the controls follow its time and state.
@MainActor
public protocol CometChatVideoPlayer: AnyObject, Observable {
    var status: CometChatVideoPlayerStatus { get }
    var isPlaying: Bool { get }
    /// Seconds.
    var currentTime: TimeInterval { get }
    /// Seconds; `0` until known.
    var duration: TimeInterval { get }
    /// Playback reached the end and has not restarted.
    var hasPlayedToEnd: Bool { get }
    func play()
    func pause()
    func seek(to time: TimeInterval)
    /// The page left the pager — free the decoder (CVS:140-143).
    func release()
    /// The video's drawing.
    func makeView() -> AnyView
}

/// Makes the player for a page.
public protocol VideoSurface: Sendable {
    /// `url` is `nil` when the page's string is not a URL.
    @MainActor func makePlayer(for url: URL?) -> any CometChatVideoPlayer
}

/// Default: black, no player — every page stays loading.
public struct NoVideoSurface: VideoSurface {
    public init() {}
    @MainActor public func makePlayer(for url: URL?) -> any CometChatVideoPlayer { IdleVideoPlayer() }
}

/// A player that never plays.
@MainActor
@Observable
final class IdleVideoPlayer: CometChatVideoPlayer {
    var status: CometChatVideoPlayerStatus { .loading }
    var isPlaying: Bool { false }
    var currentTime: TimeInterval { 0 }
    var duration: TimeInterval { 0 }
    var hasPlayedToEnd: Bool { false }
    func play() {}
    func pause() {}
    func seek(to time: TimeInterval) {}
    func release() {}
    func makeView() -> AnyView { AnyView(Color.black) }
}

extension EnvironmentValues {
    @Entry public var cometChatVideoSurface: any VideoSurface = NoVideoSurface()
}

extension View {
    /// Supplies the players the video viewer draws with.
    public func cometChatVideoSurface(_ surface: any VideoSurface) -> some View {
        environment(\.cometChatVideoSurface, surface)
    }
}
