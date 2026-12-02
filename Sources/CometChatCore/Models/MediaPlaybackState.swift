import Foundation

// The states a media bubble draws, as values (bubbles.md B6). A bubble is handed one of these
// and renders it; where the bytes come from is an injected source's business, so every state
// renders from fixtures with no network.

/// Where a remote file is on its way to the device — the file, audio and video bubbles'
/// download affordance (Android: `isDownloading` / `downloadProgress`,
/// `CometChatAudioBubble.kt:110-111`).
public enum MediaTransferState: Equatable, Sendable {
    /// Not on the device.
    case remote
    /// Downloading; `fraction` in `0...1`, or `nil` while the size is unknown — Android draws
    /// an indeterminate spinner until the first progress (`CometChatAudioBubble.kt:235-236`).
    case downloading(fraction: Double?)
    /// On the device, at `url`.
    case downloaded(URL)
    case failed
}

/// Where an audio bubble's player is (Android's `PlayState` with its progress,
/// `CometChatAudioBubble.kt:112-156`).
public enum AudioPlaybackState: Equatable, Sendable {
    /// Nothing loaded — the play button.
    case idle
    /// Fetching or preparing the file; the play button shows a spinner.
    case preparing(MediaTransferState)
    /// Playing, at `position` of `duration` seconds.
    case playing(position: TimeInterval, duration: TimeInterval)
    /// Paused, at `position` of `duration` seconds.
    case paused(position: TimeInterval, duration: TimeInterval)
    case failed
    /// Loaded and at the start, `duration` seconds long — prepared from the cache, or played to
    /// the end (Android's `PlayState.STOPPED`, `AudioBubblePlaybackState.kt:54`, `:92-97`). The
    /// audio cards cannot seek here; the voice note can (`CometChatAudiosBubble.kt:298`,
    /// `CometChatAudioBubble.kt:209`; message-list/bubble-audio).
    case stopped(duration: TimeInterval)

    /// `0...1` along the waveform; `0` when nothing is loaded.
    public var progress: Double {
        switch self {
        case .playing(let p, let d), .paused(let p, let d): d > 0 ? min(max(p / d, 0), 1) : 0
        case .idle, .preparing, .failed, .stopped: 0
        }
    }

    public var isPlaying: Bool {
        if case .playing = self { return true }
        return false
    }
}
