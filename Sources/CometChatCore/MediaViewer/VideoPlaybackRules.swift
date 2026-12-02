import Foundation

// The video viewer's playback rules as values (imageviewer.md §3.5).
//
// Android plays with the framework `VideoView` and `MediaController` (CVS:118-148;
// KVA:205-227). Their rules live here so both toolkits' players obey one set:
// which page plays, what backgrounding does, and what the controller's buttons do.

/// Which page of a video pager plays.
///
/// - Only the current page plays (CVS:135-137; KVA:136-143, 235-239).
/// - Leaving the app pauses every page (CVS:108; KVA:174-177).
/// - Coming back **starts the current page again, even if the user had paused it**
///   (CVS:109; KVA:179-182) — L70.
/// - Selecting a page starts it (the pager's `update` / `playOnly`), whatever its
///   paused state was.
package struct VideoPagerPlayback: Hashable, Sendable {

    /// The page the pager shows.
    package private(set) var currentPage: Int
    /// `false` between leaving the app and coming back.
    package private(set) var isInForeground: Bool = true
    /// The user paused the current page with the controller.
    package private(set) var isPausedByUser: Bool = false

    package init(currentPage: Int) { self.currentPage = currentPage }

    /// Whether `page`'s player should be playing now.
    package func shouldPlay(page: Int) -> Bool {
        page == currentPage && isInForeground && !isPausedByUser
    }

    /// The pager settled on `page`: it plays, the rest pause.
    package mutating func select(page: Int) {
        currentPage = page
        isPausedByUser = false
    }

    /// The controller's pause / play on the current page.
    package mutating func setPausedByUser(_ paused: Bool) { isPausedByUser = paused }

    /// `ON_PAUSE` / `onPause` — every page pauses.
    package mutating func enterBackground() { isInForeground = false }

    /// `ON_RESUME` / `onResume` — the current page starts again, a user pause
    /// notwithstanding (L70).
    package mutating func enterForeground() {
        isInForeground = true
        isPausedByUser = false
    }
}

/// The framework `MediaController`'s rules.
package enum VideoControllerRules {

    /// The controller hides this long after it was last shown or touched
    /// (`MediaController.sDefaultTimeout` = 3000 ms).
    package static let autoHideDelay: TimeInterval = 3
    /// Back button: 5 s (`MediaController.mRewListener`, `pos -= 5000`).
    package static let rewindInterval: TimeInterval = 5
    /// Forward button: 15 s (`MediaController.mFfwdListener`, `pos += 15000`).
    package static let fastForwardInterval: TimeInterval = 15

    /// Where back 5 s lands — never before the start.
    package static func rewound(from time: TimeInterval) -> TimeInterval {
        max(0, time - rewindInterval)
    }

    /// Where forward 15 s lands — never past the end (`VideoView.seekTo` clamps).
    package static func fastForwarded(from time: TimeInterval, duration: TimeInterval) -> TimeInterval {
        let target = time + fastForwardInterval
        return duration > 0 ? min(target, duration) : target
    }

    /// Where play starts: from the beginning once playback completed (`MediaPlayer.start`
    /// after `PLAYBACK_COMPLETED`), else where it is.
    package static func playStart(from time: TimeInterval, hasEnded: Bool) -> TimeInterval {
        hasEnded ? 0 : time
    }

    /// Whether the controller shows after an event. It hides at the end of playback
    /// (`VideoView`'s completion listener hides it) and when playback becomes ready
    /// and playing it shows (`VideoView.onPrepared`, `mMediaController.show()`).
    package static func controlsVisible(after event: ControllerEvent, wereVisible: Bool) -> Bool {
        switch event {
        case .tap: return !wereVisible
        case .buttonPressed, .startedPlaying, .seekChanged: return true
        case .playedToEnd, .timedOut: return false
        }
    }

    /// What happened to the controller.
    package enum ControllerEvent: Hashable, Sendable {
        /// A tap on the video toggles it (`VideoView.toggleMediaControlsVisiblity`).
        case tap
        /// Play / pause, back or forward — shows it for another 3 s.
        case buttonPressed
        /// Playback began after the player became ready.
        case startedPlaying
        /// The seek bar moved.
        case seekChanged
        /// Playback reached the end.
        case playedToEnd
        /// 3 s passed with no interaction.
        case timedOut
    }
}
