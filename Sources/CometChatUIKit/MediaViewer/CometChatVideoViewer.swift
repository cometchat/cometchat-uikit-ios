import UIKit
import CometChatCore

// The Kotlin toolkit's video viewer (KVA = `shared/mediaviewer/CometChatVideoViewerActivity.kt`)
// in v5's look (V5M = v5 `CometChatMediaViewer.swift`, its `VideoPlayerView`); imageviewer.md
// §3.5, §5.3, §6. The rules are Core's `VideoPagerPlayback` and `VideoControllerRules`.

/// **The full-screen video viewer** — Android's `CometChatVideoViewerActivity`: a pager of
/// videos, only the current one playing, with download and share.
///
/// ```swift
/// present(CometChatVideoViewer(url: url, fileName: "clip.mp4", mimeType: "video/mp4"), animated: true)
/// ```
///
/// Presents itself `.overFullScreen` with a cross-dissolve. Every page tries to play —
/// there is no MIME check, as in Kotlin. An empty list closes the viewer at once. Leaving
/// the app pauses the video; coming back starts it again, even if it had been paused
/// (L70). A video that cannot play shows "Can't play this video." with OK.
@objc(CometChatVideoViewer)
@MainActor
public final class CometChatVideoViewer: UIViewController {

    // MARK: - Input

    package let urls: [String]
    package let fileNames: [String]
    package let mimeTypes: [String]
    package let initialPage: Int
    package var currentPage: Int { playback.currentPage }
    package private(set) var playback: VideoPagerPlayback

    // MARK: - Seams

    /// Makes each page's player. Set before the view loads.
    package var playerMaker: any MediaVideoPlayerMaking = AVMediaVideoPlayerMaker()
    package var downloader = MediaDownloader(behavior: .uiKit)
    /// Where the app's foreground and background notifications come from.
    package var notificationCenter: NotificationCenter = .default
    /// `MediaController`'s 3 s; tests shorten it.
    package var autoHideDelay: TimeInterval = VideoControllerRules.autoHideDelay
    /// The theme whose render path lets the bar be glass and whose `textPrimary` tints the error alert.
    package var theme = CometChatUIKitTheme.shared
    package lazy var presentShareSheet: (UIActivityViewController) -> Void = { [weak self] sheet in
        self?.present(sheet, animated: true)
    }
    package lazy var presentAlert: (UIAlertController) -> Void = { [weak self] alert in
        self?.present(alert, animated: true)
    }
    /// Closes the viewer — `finish()`.
    package lazy var performClose: (_ animated: Bool) -> Void = { [weak self] animated in
        self?.dismiss(animated: animated)
    }
    package private(set) var lastTask: Task<Void, Never>?
    /// The empty-list close ran (KVA:111-115).
    package private(set) var closedForEmptyList = false

    // MARK: - Views

    package let barView = MediaViewerBarView()
    package let pager = UIScrollView()
    package private(set) var pages: [Int: MediaVideoPageView] = [:]
    private var laidOutWidth: CGFloat = 0
    private var observers: [NSObjectProtocol] = []
    private var pendingErrors: [Int] = []
    private var isShowingError = false

    // MARK: - Init

    /// Android's single-video `createIntent(context, url, fileName, mimeType)` (KVA:45-50).
    @objc public convenience init(url: String, fileName: String, mimeType: String) {
        self.init(urls: [url], fileNames: [fileName], mimeTypes: [mimeType], startIndex: 0)
    }

    /// Android's `createIntent(context, urls, fileNames, mimeTypes, startIndex)` (KVA:64-77).
    @objc public init(urls: [String], fileNames: [String], mimeTypes: [String], startIndex: Int = 0) {
        self.urls = urls
        self.fileNames = fileNames
        self.mimeTypes = mimeTypes
        self.initialPage = MediaViewerRules.clampedPage(startIndex, count: urls.count)
        self.playback = VideoPagerPlayback(currentPage: initialPage)
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    package convenience init(request: MediaViewerRequest) {
        self.init(urls: request.urls, fileNames: request.fileNames, mimeTypes: request.mimeTypes,
                  startIndex: request.startIndex)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // MARK: - Lifecycle

    public override func viewDidLoad() {
        super.viewDidLoad()
        // Always dark, in a light app too, so the bar's glass is dark (L62, ENG-57717).
        overrideUserInterfaceStyle = .dark
        view.backgroundColor = .black
        view.accessibilityIdentifier = "videoViewer"

        pager.isPagingEnabled = true
        pager.showsHorizontalScrollIndicator = false
        pager.showsVerticalScrollIndicator = false
        pager.contentInsetAdjustmentBehavior = .never
        pager.alwaysBounceVertical = false
        pager.delegate = self
        pager.accessibilityIdentifier = "videoViewer.pager"
        pager.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(pager)

        barView.renderPath = theme.renderPath
        barView.install(in: view)
        barView.closeButton.addTarget(self, action: #selector(close), for: .touchUpInside)
        barView.downloadButton.addTarget(self, action: #selector(downloadCurrent), for: .touchUpInside)
        barView.shareButton.addTarget(self, action: #selector(shareCurrent), for: .touchUpInside)

        NSLayoutConstraint.activate([
            pager.topAnchor.constraint(equalTo: barView.bottomAnchor),
            pager.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pager.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: CometChatMediaViewer.pageSpacing),
            pager.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        // `onPause` / `onResume` (KVA:174-182).
        observers = [
            notificationCenter.addObserver(forName: UIApplication.willResignActiveNotification, object: nil,
                                           queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.enterBackground() }
            },
            notificationCenter.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil,
                                           queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.enterForeground() }
            },
        ]
    }

    public override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // "No video url to display" → `finish()` (KVA:111-115).
        if urls.isEmpty, !closedForEmptyList {
            closedForEmptyList = true
            CometChatLog.emit(.warning, .data, "video viewer: no video url to display")
            performClose(false)
        }
    }

    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let width = view.bounds.width
        guard width > 0, !urls.isEmpty else { return }
        let stride = width + CometChatMediaViewer.pageSpacing
        pager.contentSize = CGSize(width: stride * CGFloat(urls.count), height: pager.bounds.height)
        let first = laidOutWidth == 0
        if laidOutWidth != width {
            laidOutWidth = width
            pager.contentOffset = CGPoint(x: stride * CGFloat(currentPage), y: 0)
        }
        populate()
        for (index, page) in pages { page.frame = pageFrame(index) }
        // `viewPager.post { playOnly(initialPos) }` (KVA:143).
        if first { applyPlayback() }
    }

    public override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        // `onDestroy` → `releaseAll()` (KVA:184-188), once the viewer is gone.
        if isBeingDismissed || presentingViewController == nil { releaseAll() }
    }

    public override func accessibilityPerformEscape() -> Bool {
        close()
        return true
    }

    // MARK: - Pager

    private func pageFrame(_ index: Int) -> CGRect {
        let width = view.bounds.width
        return CGRect(x: CGFloat(index) * (width + CometChatMediaViewer.pageSpacing), y: 0,
                      width: width, height: pager.bounds.height)
    }

    /// The current page and its neighbours exist; the rest are destroyed (`destroyItem`
    /// stops playback, KVA:229-233).
    private func populate() {
        guard !urls.isEmpty else { return }
        let window = max(0, currentPage - 1)...min(urls.count - 1, currentPage + 1)
        for index in window where pages[index] == nil { instantiatePage(index) }
        for index in Array(pages.keys) where !window.contains(index) {
            let page = pages.removeValue(forKey: index)
            page?.player.release()
            page?.removeFromSuperview()
        }
    }

    /// `instantiateItem` (KVA:205-227): a player, a spinner, a controller.
    private func instantiatePage(_ index: Int) {
        let data = MediaViewerRules.page(index, urls: urls, fileNames: fileNames, mimeTypes: mimeTypes)
        let player = playerMaker.makePlayer(for: data.url.isEmpty ? nil : URL(string: data.url))
        let page = MediaVideoPageView(index: index, player: player)
        page.frame = pageFrame(index)
        page.delegate = self
        pager.addSubview(page)
        pages[index] = page
        page.statusChanged()
    }

    private func settle() {
        let stride = view.bounds.width + CometChatMediaViewer.pageSpacing
        guard stride > 0, !urls.isEmpty else { return }
        let index = MediaViewerRules.clampedPage(Int((pager.contentOffset.x / stride).rounded()), count: urls.count)
        guard index != currentPage else { return }
        select(page: index)
    }

    /// `onPageSelected` → `playOnly(position)` (KVA:136-141).
    package func select(page index: Int) {
        guard !urls.isEmpty else { return }
        playback.select(page: MediaViewerRules.clampedPage(index, count: urls.count))
        populate()
        applyPlayback()
    }

    /// Moves the pager — VoiceOver's three-finger swipe and tests.
    package func showPage(_ index: Int) {
        guard !urls.isEmpty else { return }
        let target = MediaViewerRules.clampedPage(index, count: urls.count)
        pager.setContentOffset(CGPoint(x: (view.bounds.width + CometChatMediaViewer.pageSpacing) * CGFloat(target), y: 0),
                               animated: false)
        select(page: target)
    }

    /// `playOnly`: the current page plays unless paused by the user, the rest pause.
    package func applyPlayback() {
        for (index, page) in pages { apply(page, index) }
    }

    private func apply(_ page: MediaVideoPageView, _ index: Int) {
        if playback.shouldPlay(page: index) {
            let player = page.player
            // `start()` after completion plays from the beginning.
            if player.hasPlayedToEnd {
                player.seek(to: VideoControllerRules.playStart(from: player.currentTime, hasEnded: true))
            }
            player.play()
        } else {
            page.player.pause()
        }
    }

    // MARK: - Lifecycle rules

    /// `onPause` → `pauseAll()`.
    package func enterBackground() {
        playback.enterBackground()
        applyPlayback()
    }

    /// `onResume` → `playOnly(currentPos)` — even a paused video starts again (L70).
    package func enterForeground() {
        playback.enterForeground()
        applyPlayback()
    }

    private func releaseAll() {
        for page in pages.values { page.player.release() }
        for o in observers { notificationCenter.removeObserver(o) }
        observers = []
    }

    // MARK: - Actions

    @objc private func close() { performClose(true) }

    /// `downloadMessage` (KVA:146-156): URL and name non-empty. No feedback (L73).
    @objc package func downloadCurrent() {
        let data = MediaViewerRules.page(currentPage, urls: urls, fileNames: fileNames, mimeTypes: mimeTypes)
        guard !data.url.isEmpty, !data.fileName.isEmpty else {
            CometChatLog.emit(.warning, .data, "video viewer: cannot download, url or file name empty")
            return
        }
        guard let task = downloader.download(url: data.url, fileName: data.fileName) else { return }
        lastTask = Task { _ = await task.value }
    }

    /// `shareMessage` (KVA:158-167): URL, name and MIME all non-empty.
    @objc package func shareCurrent() {
        let data = MediaViewerRules.page(currentPage, urls: urls, fileNames: fileNames, mimeTypes: mimeTypes)
        guard !data.url.isEmpty, !data.fileName.isEmpty, !data.mimeType.isEmpty else {
            CometChatLog.emit(.warning, .data, "video viewer: cannot share, url, file name or mime type empty")
            return
        }
        let downloader = self.downloader
        lastTask = Task { [weak self] in
            guard let file = await downloader.fileToShare(url: data.url, fileName: data.fileName,
                                                          mimeType: data.mimeType),
                  let self else { return }
            let sheet = UIActivityViewController(activityItems: [file], applicationActivities: nil)
            sheet.popoverPresentationController?.sourceView = self.barView.shareButton
            self.presentShareSheet(sheet)
        }
    }

    // MARK: - Errors

    /// `onError` returning `false`: the framework's "Can't play this video." with OK. One
    /// at a time; a second failure waits for the first to be dismissed.
    private func showError(for index: Int) {
        guard !isShowingError else { pendingErrors.append(index); return }
        isShowingError = true
        let alert = CometChatAlert.controller(title: nil, message: CometChatStrings.cantPlayVideo, style: .alert,
                                              theme: theme)
        alert.addAction(UIAlertAction(title: CometChatStrings.ok, style: .default) { [weak self] _ in
            MainActor.assumeIsolated { self?.errorDismissed() }
        })
        presentAlert(alert)
    }

    package func errorDismissed() {
        isShowingError = false
        if !pendingErrors.isEmpty { showError(for: pendingErrors.removeFirst()) }
    }
}

extension CometChatVideoViewer: UIScrollViewDelegate {
    public func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) { settle() }
    public func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) { settle() }
    public func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate { settle() }
    }
}

extension CometChatVideoViewer: MediaVideoPageDelegate {

    /// `onPrepared`: the spinner goes; the current page starts (KVA:214-217).
    func pageBecameReady(_ page: MediaVideoPageView) {
        apply(page, page.index)
        if playback.shouldPlay(page: page.index) { page.controllerEvent(.startedPlaying) }
    }

    func pageFailed(_ page: MediaVideoPageView) {
        CometChatLog.emit(.warning, .data, "video viewer: failed to play video")
        showError(for: page.index)
    }

    func pageTogglePlayPause(_ page: MediaVideoPageView) {
        let player = page.player
        if player.isPlaying {
            player.pause()
            if page.index == currentPage { playback.setPausedByUser(true) }
        } else {
            player.seek(to: VideoControllerRules.playStart(from: player.currentTime, hasEnded: player.hasPlayedToEnd))
            if page.index == currentPage { playback.setPausedByUser(false) }
            player.play()
        }
    }

    func pageAutoHideDelay(_ page: MediaVideoPageView) -> TimeInterval { autoHideDelay }
}

// MARK: - A video page

@MainActor
protocol MediaVideoPageDelegate: AnyObject {
    func pageBecameReady(_ page: MediaVideoPageView)
    func pageFailed(_ page: MediaVideoPageView)
    func pageTogglePlayPause(_ page: MediaVideoPageView)
    func pageAutoHideDelay(_ page: MediaVideoPageView) -> TimeInterval
}

/// One page — `cometchat_item_video`: the video, its spinner, and v5's player controls
/// (V5M:627-856) with Android's back 5 s and forward 15 s beside the centre button.
@MainActor
package final class MediaVideoPageView: UIView {

    package let index: Int
    package let player: any MediaVideoPlaying
    weak var delegate: MediaVideoPageDelegate?

    package let spinner = makeMediaViewerSpinner()
    package let controls = UIView()
    package let playPauseButton = UIButton(type: .system)
    package let rewindButton = UIButton(type: .system)
    package let forwardButton = UIButton(type: .system)
    package let slider = UISlider()
    package let currentTimeLabel = UILabel()
    package let remainingTimeLabel = UILabel()
    package private(set) var controlsVisible = false
    private var hideTask: Task<Void, Never>?
    private var lastStatus: MediaVideoStatus?
    private var lastEnded = false
    private var isScrubbing = false

    init(index: Int, player: any MediaVideoPlaying) {
        self.index = index
        self.player = player
        super.init(frame: .zero)
        backgroundColor = .black
        clipsToBounds = true

        let video = player.view
        video.frame = bounds
        video.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(video)

        buildControls()
        addSubview(spinner)
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        spinner.startAnimating()                       // `item_progress_bar`, per page

        let tap = UITapGestureRecognizer(target: self, action: #selector(tapVideo))
        tap.delegate = self
        addGestureRecognizer(tap)

        player.onChange = { [weak self] in self?.playerChanged() }
    }

    package required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func buildControls() {
        controls.translatesAutoresizingMaskIntoConstraints = false
        controls.alpha = 0
        controls.isUserInteractionEnabled = false
        addSubview(controls)

        playPauseButton.tintColor = .white
        playPauseButton.setPreferredSymbolConfiguration(UIImage.SymbolConfiguration(pointSize: 52), forImageIn: .normal)
        playPauseButton.setImage(UIImage(systemName: "play.fill"), for: .normal)
        playPauseButton.accessibilityLabel = CometChatStrings.playPause
        playPauseButton.accessibilityIdentifier = "videoViewer.playPause"
        playPauseButton.addTarget(self, action: #selector(tapPlayPause), for: .touchUpInside)

        for (button, symbol, label) in [(rewindButton, "gobackward.5", CometChatStrings.rewind),
                                        (forwardButton, "goforward.15", CometChatStrings.fastForward)] {
            button.tintColor = .white
            button.setPreferredSymbolConfiguration(UIImage.SymbolConfiguration(pointSize: 30), forImageIn: .normal)
            button.setImage(UIImage(systemName: symbol), for: .normal)
            button.accessibilityLabel = label
        }
        rewindButton.addTarget(self, action: #selector(tapRewind), for: .touchUpInside)
        forwardButton.addTarget(self, action: #selector(tapForward), for: .touchUpInside)

        let centre = UIStackView(arrangedSubviews: [rewindButton, playPauseButton, forwardButton])
        centre.axis = .horizontal
        centre.alignment = .center
        centre.spacing = 40
        centre.translatesAutoresizingMaskIntoConstraints = false
        centre.semanticContentAttribute = .forceLeftToRight
        controls.addSubview(centre)

        for label in [currentTimeLabel, remainingTimeLabel] {
            label.font = mediaViewerFont(12, .medium)            // V5M:694, scaled (spec §2)
            label.adjustsFontForContentSizeCategory = true
            label.textColor = .white
        }
        currentTimeLabel.text = "0:00"
        remainingTimeLabel.text = "-0:00"

        slider.minimumTrackTintColor = .white
        slider.maximumTrackTintColor = mediaViewerConstant(.mediaViewerSeekTrack)   // V5M:701
        slider.setThumbImage(Self.thumbImage, for: .normal)
        slider.setThumbImage(Self.thumbImage, for: .highlighted)
        slider.accessibilityIdentifier = "videoViewer.seek"
        slider.addTarget(self, action: #selector(scrubStart), for: .touchDown)
        slider.addTarget(self, action: #selector(scrubChanged), for: .valueChanged)
        slider.addTarget(self, action: #selector(scrubEnd), for: [.touchUpInside, .touchUpOutside, .touchCancel])

        let bottom = UIStackView(arrangedSubviews: [currentTimeLabel, slider, remainingTimeLabel])
        bottom.axis = .horizontal
        bottom.alignment = .center
        bottom.spacing = 10
        bottom.translatesAutoresizingMaskIntoConstraints = false
        bottom.semanticContentAttribute = .forceLeftToRight
        controls.addSubview(bottom)

        NSLayoutConstraint.activate([
            controls.topAnchor.constraint(equalTo: topAnchor),
            controls.leadingAnchor.constraint(equalTo: leadingAnchor),
            controls.trailingAnchor.constraint(equalTo: trailingAnchor),
            controls.bottomAnchor.constraint(equalTo: bottomAnchor),

            centre.centerXAnchor.constraint(equalTo: controls.centerXAnchor),
            centre.centerYAnchor.constraint(equalTo: controls.centerYAnchor),
            playPauseButton.widthAnchor.constraint(equalToConstant: 64),
            playPauseButton.heightAnchor.constraint(equalToConstant: 64),

            bottom.leadingAnchor.constraint(equalTo: controls.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            bottom.trailingAnchor.constraint(equalTo: controls.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            bottom.bottomAnchor.constraint(equalTo: controls.safeAreaLayoutGuide.bottomAnchor, constant: -12),
        ])
    }

    /// White, 14 pt (V5M:734-740).
    private static let thumbImage: UIImage = {
        let size = CGSize(width: 14, height: 14)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            ctx.cgContext.setFillColor(UIColor.white.cgColor)
            ctx.cgContext.fillEllipse(in: CGRect(origin: .zero, size: size))
        }
    }()

    // MARK: - Player events

    private func playerChanged() {
        statusChanged()
        if player.hasPlayedToEnd != lastEnded {
            lastEnded = player.hasPlayedToEnd
            if lastEnded { controllerEvent(.playedToEnd) }
        }
        refreshControls()
    }

    /// Reacts to a status the page has not seen.
    func statusChanged() {
        guard player.status != lastStatus else { return }
        lastStatus = player.status
        switch player.status {
        case .loading:
            spinner.startAnimating()
        case .ready:
            spinner.stopAnimating()
            delegate?.pageBecameReady(self)
        case .failed:
            spinner.stopAnimating()
            delegate?.pageFailed(self)
        }
        refreshControls()
    }

    private func refreshControls() {
        playPauseButton.setImage(UIImage(systemName: player.isPlaying ? "pause.fill" : "play.fill"), for: .normal)
        guard !isScrubbing else { return }
        let duration = player.duration, time = player.currentTime
        slider.maximumValue = Float(max(duration, 0))
        slider.value = Float(min(max(time, 0), max(duration, 0)))
        currentTimeLabel.text = Self.format(time)
        remainingTimeLabel.text = "-" + Self.format(max(0, duration - time))
        slider.accessibilityValue = Self.format(time)
    }

    // MARK: - Controller (`MediaController`)

    package func controllerEvent(_ event: VideoControllerRules.ControllerEvent) {
        let visible = VideoControllerRules.controlsVisible(after: event, wereVisible: controlsVisible)
        setControls(visible: visible)
        hideTask?.cancel()
        hideTask = nil
        guard visible else { return }
        let delay = delegate?.pageAutoHideDelay(self) ?? VideoControllerRules.autoHideDelay
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            self?.controllerEvent(.timedOut)
        }
    }

    private func setControls(visible: Bool) {
        controlsVisible = visible
        controls.isUserInteractionEnabled = visible
        UIView.animate(withDuration: 0.2) { self.controls.alpha = visible ? 1 : 0 }
    }

    /// A tap on the video toggles the controller — once the video is ready.
    @objc package func tapVideo() {
        guard player.status == .ready else { return }
        controllerEvent(.tap)
    }

    @objc package func tapPlayPause() {
        delegate?.pageTogglePlayPause(self)
        refreshControls()
        controllerEvent(.buttonPressed)
    }

    @objc package func tapRewind() {
        player.seek(to: VideoControllerRules.rewound(from: player.currentTime))
        refreshControls()
        controllerEvent(.buttonPressed)
    }

    @objc package func tapForward() {
        player.seek(to: VideoControllerRules.fastForwarded(from: player.currentTime, duration: player.duration))
        refreshControls()
        controllerEvent(.buttonPressed)
    }

    @objc private func scrubStart() { isScrubbing = true; hideTask?.cancel() }

    @objc private func scrubChanged() {
        currentTimeLabel.text = Self.format(Double(slider.value))
        remainingTimeLabel.text = "-" + Self.format(max(0, player.duration - Double(slider.value)))
        if !isScrubbing { scrubEnd() }       // VoiceOver's adjust sends no touch
    }

    @objc private func scrubEnd() {
        isScrubbing = false
        player.seek(to: Double(slider.value))
        controllerEvent(.seekChanged)
    }

    /// `m:ss` (V5M:852-855).
    static func format(_ seconds: TimeInterval) -> String {
        let total = seconds.isFinite ? Int(seconds.rounded()) : 0
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

extension MediaVideoPageView: UIGestureRecognizerDelegate {
    /// The toggle tap never fires on the controls themselves (V5M:860-863).
    package func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        !(touch.view is UIControl)
    }
}
