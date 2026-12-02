import SwiftUI

// The SwiftUI video viewer's state — Compose's `CometChatVideoViewerScreen` (CVS) and the
// framework `VideoView` / `MediaController` it hosts, by Core's `VideoPagerPlayback` and
// `VideoControllerRules`.

/// States a story or test can start the video viewer in.
package struct VideoViewerSeed {
    /// The controller's visibility on the current page; `nil` follows the rules.
    package var controlsVisible: Bool?
    /// `false` keeps the controller where the seed put it.
    package var autoHides = true
    package init(controlsVisible: Bool? = nil, autoHides: Bool = true) {
        self.controlsVisible = controlsVisible; self.autoHides = autoHides
    }
}

@MainActor
@Observable
package final class VideoViewerModel {

    package let pageCount: Int
    package private(set) var playback: VideoPagerPlayback
    package var currentPage: Int { playback.currentPage }
    package private(set) var pageDragX: CGFloat = 0
    package private(set) var pageWidth: CGFloat = 0
    /// The controller per page (`MediaController`).
    package private(set) var controlsVisible: [Int: Bool] = [:]
    /// The page whose "Can't play this video." dialog is up.
    package var errorPage: Int?
    /// Made on first render; not observed, so making one never re-renders the body.
    @ObservationIgnored package private(set) var players: [Int: any CometChatVideoPlayer] = [:]

    /// `MediaController`'s 3 s; tests shorten it.
    package var autoHideDelay: TimeInterval = VideoControllerRules.autoHideDelay
    private var autoHides = true
    private var hideTasks: [Int: Task<Void, Never>] = [:]
    private var pendingErrors: [Int] = []

    package init(pageCount: Int, initialPage: Int, seed: VideoViewerSeed? = nil) {
        self.pageCount = pageCount
        let start = pageCount > 0 ? min(max(initialPage, 0), pageCount - 1) : 0
        self.playback = VideoPagerPlayback(currentPage: start)
        if let seed {
            autoHides = seed.autoHides
            if let visible = seed.controlsVisible { controlsVisible[start] = visible }
        }
    }

    // MARK: - Players

    /// The page's player, made once from the surface.
    package func player(for page: Int, url: String, surface: any VideoSurface) -> any CometChatVideoPlayer {
        if let existing = players[page] { return existing }
        let player = surface.makePlayer(for: url.isEmpty ? nil : URL(string: url))
        players[page] = player
        return player
    }

    /// Releases the players of pages that left the pager (CVS:140-143).
    package func releasePlayers(outside window: ClosedRange<Int>) {
        for (page, player) in players where !window.contains(page) {
            player.release()
            players[page] = nil
            hideTasks[page]?.cancel(); hideTasks[page] = nil
        }
    }

    /// Bumped when a viewer shown again after ``releaseAllPlayers()`` needs new players; the
    /// pager is keyed on it.
    package private(set) var session = 0
    @ObservationIgnored private var released = false

    /// The viewer left the screen: every player is released, which is what ends the audio
    /// session it activated (uikit-ios#1483 F5). The UIKit viewer does the same on
    /// `viewDidDisappear`.
    package func releaseAllPlayers() {
        for player in players.values { player.release() }
        players.removeAll()
        for task in hideTasks.values { task.cancel() }
        hideTasks.removeAll()
        released = true
    }

    /// The viewer is on screen again after ``releaseAllPlayers()``: the pager is rebuilt, so
    /// each page makes a new player.
    package func reappeared() {
        guard released else { return }
        released = false
        session += 1
    }

    /// Plays the current page, pauses the rest (`update`, CVS:135-137).
    /// `only` limits it to one page — a neighbour becoming ready must not restart the
    /// current page.
    package func applyPlayback(only: Int? = nil) {
        for (page, player) in players where only == nil || only == page {
            if playback.shouldPlay(page: page) {
                if player.hasPlayedToEnd { player.seek(to: 0) }
                player.play()
            } else {
                player.pause()
            }
        }
    }

    // MARK: - Player events

    /// `onPrepared`: the spinner goes; a current page starts and shows its controller.
    package func playerBecameReady(_ page: Int) {
        applyPlayback(only: page)
        if playback.shouldPlay(page: page) { event(.startedPlaying, on: page) }
    }

    /// `onError` returning `false`: the spinner goes and the framework dialog shows.
    package func playerFailed(_ page: Int) {
        if errorPage == nil { errorPage = page } else { pendingErrors.append(page) }
    }

    package func errorDismissed() {
        errorPage = pendingErrors.isEmpty ? nil : pendingErrors.removeFirst()
    }

    /// Completion: the controller hides.
    package func playerEnded(_ page: Int) { event(.playedToEnd, on: page) }

    // MARK: - Controller

    package func areControlsVisible(_ page: Int) -> Bool { controlsVisible[page] ?? false }

    package func tapVideo(_ page: Int) {
        guard players[page]?.status == .ready else { return }
        event(.tap, on: page)
    }

    package func togglePlayPause(_ page: Int) {
        guard let player = players[page] else { return }
        if player.isPlaying {
            player.pause()
            playback.setPausedByUser(true)
        } else {
            player.seek(to: VideoControllerRules.playStart(from: player.currentTime, hasEnded: player.hasPlayedToEnd))
            playback.setPausedByUser(false)
            player.play()
        }
        event(.buttonPressed, on: page)
    }

    package func rewind(_ page: Int) {
        guard let player = players[page] else { return }
        player.seek(to: VideoControllerRules.rewound(from: player.currentTime))
        event(.buttonPressed, on: page)
    }

    package func fastForward(_ page: Int) {
        guard let player = players[page] else { return }
        player.seek(to: VideoControllerRules.fastForwarded(from: player.currentTime, duration: player.duration))
        event(.buttonPressed, on: page)
    }

    package func seek(_ page: Int, to time: TimeInterval) {
        players[page]?.seek(to: time)
        event(.seekChanged, on: page)
    }

    private func event(_ e: VideoControllerRules.ControllerEvent, on page: Int) {
        let visible = VideoControllerRules.controlsVisible(after: e, wereVisible: areControlsVisible(page))
        withAnimation(.easeInOut(duration: 0.2)) { controlsVisible[page] = visible }
        hideTasks[page]?.cancel()
        guard visible, autoHides else { return }
        let delay = autoHideDelay
        hideTasks[page] = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            self?.event(.timedOut, on: page)
        }
    }

    // MARK: - Pager and lifecycle

    package func select(page: Int) {
        guard pageCount > 0 else { return }
        playback.select(page: min(max(page, 0), pageCount - 1))
        applyPlayback()
    }

    package func setPageWidth(_ width: CGFloat) { pageWidth = width }

    /// The layout direction the pager mirrors for.
    package var isRightToLeft = false

    package func dragChanged(translation: CGSize) {
        guard abs(translation.width) >= abs(translation.height) else { return }
        pageDragX = PagerSnap.clampedDrag(translation.width, current: currentPage, count: pageCount,
                                              rightToLeft: isRightToLeft)
    }

    package func dragEnded(velocity: CGSize) {
        let target = PagerSnap.target(current: currentPage, count: pageCount, dragX: pageDragX,
                                      velocityX: velocity.width, pageWidth: pageWidth, rightToLeft: isRightToLeft)
        withAnimation(.spring(duration: 0.3)) {
            pageDragX = 0
            if target != currentPage { select(page: target) }
        }
    }

    /// `ON_PAUSE` — every page pauses.
    package func enterBackground() {
        playback.enterBackground()
        applyPlayback()
    }

    /// `ON_RESUME` — the current page starts again, even if it had been paused (L70).
    package func enterForeground() {
        playback.enterForeground()
        applyPlayback()
    }
}
