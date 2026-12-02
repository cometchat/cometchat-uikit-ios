import UIKit
import CometChatCore
import CometChatSDK

// The Kotlin toolkit's image viewer (KIA = `shared/mediaviewer/CometChatImageViewerActivity.kt`)
// under v5's name and in v5's look (V5M = v5 `CometChatMediaViewer.swift`); imageviewer.md §5.

/// **The full-screen image viewer** — Android's `CometChatImageViewerActivity`, under v5's
/// name: a pager of images with pinch and double-tap zoom, drag or fling to dismiss,
/// download and share.
///
/// ```swift
/// let viewer = CometChatMediaViewer(urls: urls, mimeTypes: mimes, fileNames: names, startIndex: 2)
/// present(viewer, animated: true)
/// ```
///
/// Presents itself `.overFullScreen` with a cross-dissolve. A page whose MIME is
/// non-empty and not `image/*` shows "No preview available" with its own Download; an
/// empty MIME tries the image. Download saves the current page to `Documents/`; share
/// saves it there and opens the share sheet — neither reports a failure, and download
/// shows nothing on success either (L73). There is no style: the look is fixed, as
/// Kotlin's and v5's.
///
/// Behaviour follows Android's View toolkit, bugs included: one spinner for the whole
/// viewer, hidden when *any* page loads and never on failure (L64); the background does
/// not fade while dragging (L66).
@objc(CometChatMediaViewer)
@MainActor
public final class CometChatMediaViewer: UIViewController {

    // MARK: - Input (Android's intent extras)

    package let urls: [String]
    package let mimeTypes: [String]
    package let fileNames: [String]
    /// `ARGS_START_INDEX`, clamped (KIA:103-104).
    package let initialPage: Int
    /// The page the pager shows (`ImageAdapter.currentPos`).
    package private(set) var currentPage: Int

    // MARK: - Seams

    /// The theme the no-preview Download takes its colour from, and whose render path
    /// lets the bar be glass.
    package var theme = CometChatUIKitTheme.shared
    /// Loads each page's image. Set before the view loads.
    package var imageLoader: any MediaViewerImageLoading = CometChatImageLoader.shared
    /// Kotlin's download and share (`MediaUtils`).
    package var downloader = MediaDownloader(behavior: .uiKit)
    /// Presents the share sheet.
    package lazy var presentShareSheet: (UIActivityViewController) -> Void = { [weak self] sheet in
        self?.present(sheet, animated: true)
    }
    /// Closes the viewer — `finish()`.
    package lazy var performClose: (_ animated: Bool) -> Void = { [weak self] animated in
        self?.dismiss(animated: animated)
    }
    /// The last download or share in flight, so a test can wait for it.
    package private(set) var lastTask: Task<Void, Never>?

    // MARK: - Views

    package let barView = MediaViewerBarView()
    package let pager = UIScrollView()
    /// Kotlin's single `progress_bar` (KIA:113).
    package let spinner = makeMediaViewerSpinner()
    package private(set) var imagePages: [Int: MediaImagePageView] = [:]
    package private(set) var noPreviewPages: [Int: MediaViewerNoPreviewView] = [:]
    /// Kotlin's `previewMap`: a gesture handler per page whose image loaded.
    package private(set) var previews: [Int: CometChatImagePreview] = [:]
    private var loadTasks: [Int: Task<Void, Never>] = [:]
    private lazy var translateListener = TranslateListener(owner: self)
    private var laidOutWidth: CGFloat = 0

    /// Pages 16 pt apart (V5M:26).
    static let pageSpacing: CGFloat = 16

    // MARK: - Init

    /// Android's `createIntent(context, urls, mimeType, filenames, startIndex)` (KIA:57-70),
    /// in Kotlin's order.
    @objc public init(urls: [String], mimeTypes: [String], fileNames: [String], startIndex: Int = 0) {
        self.urls = urls
        self.mimeTypes = mimeTypes
        self.fileNames = fileNames
        self.initialPage = MediaViewerRules.clampedPage(startIndex, count: urls.count)
        self.currentPage = initialPage
        super.init(nibName: nil, bundle: nil)
        // The activity is translucent (`themes.xml:1329-1333`); it fades in and out.
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    /// v5's initialiser (V5M:87): the attachments' URLs, MIME types and names.
    @objc public convenience init(mediaItems: [Attachment], startIndex: Int) {
        self.init(urls: mediaItems.map(\.fileUrl), mimeTypes: mediaItems.map(\.fileMimeType),
                  fileNames: mediaItems.map(\.fileName), startIndex: startIndex)
    }

    /// A request built by the list or the composer.
    package convenience init(request: MediaViewerRequest) {
        self.init(urls: request.urls, mimeTypes: request.mimeTypes, fileNames: request.fileNames,
                  startIndex: request.startIndex)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // MARK: - Lifecycle

    public override func viewDidLoad() {
        super.viewDidLoad()
        // Opaque black (`cometchat_activity_image_viewer.xml:8`) — which is why the drag
        // never fades anything (L66). Always dark, in a light app too, so the bar's glass
        // and the no-preview colours are dark's (L62, ENG-57717).
        overrideUserInterfaceStyle = .dark
        view.backgroundColor = .black
        view.accessibilityIdentifier = "mediaViewer"

        pager.isPagingEnabled = true
        pager.showsHorizontalScrollIndicator = false
        pager.showsVerticalScrollIndicator = false
        pager.contentInsetAdjustmentBehavior = .never
        pager.alwaysBounceVertical = false
        pager.clipsToBounds = true
        pager.delegate = self
        pager.accessibilityIdentifier = "mediaViewer.pager"
        pager.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(pager)

        barView.renderPath = theme.renderPath
        barView.install(in: view)
        barView.closeButton.addTarget(self, action: #selector(close), for: .touchUpInside)
        barView.downloadButton.addTarget(self, action: #selector(downloadCurrent), for: .touchUpInside)
        barView.shareButton.addTarget(self, action: #selector(shareCurrent), for: .touchUpInside)

        view.addSubview(spinner)

        NSLayoutConstraint.activate([
            // Media below the bar, down to the bottom edge (V5M:137-141); the scroll view
            // is one spacing wider so pages sit 16 pt apart.
            pager.topAnchor.constraint(equalTo: barView.bottomAnchor),
            pager.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pager.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: Self.pageSpacing),
            pager.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ])

        // `toggleProgressBarVisibility(VISIBLE)` before anything loads (KIA:113).
        spinner.startAnimating()
        view.bringSubviewToFront(barView)
    }

    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let pageWidth = view.bounds.width
        guard pageWidth > 0 else { return }
        let stride = pageWidth + Self.pageSpacing
        let height = pager.bounds.height
        pager.contentSize = CGSize(width: stride * CGFloat(urls.count), height: height)
        if laidOutWidth != pageWidth {
            laidOutWidth = pageWidth
            pager.contentOffset = CGPoint(x: stride * CGFloat(currentPage), y: 0)
        }
        populate()
        for (index, page) in imagePages { page.frame = pageFrame(index, width: pageWidth, height: height) }
        for (index, page) in noPreviewPages { page.frame = pageFrame(index, width: pageWidth, height: height) }
    }

    private func pageFrame(_ index: Int, width: CGFloat, height: CGFloat) -> CGRect {
        CGRect(x: CGFloat(index) * (width + Self.pageSpacing), y: 0, width: width, height: height)
    }

    public override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        // `onDestroy` → `adapter.clear()` (KIA:175-179), once the viewer is gone.
        if isBeingDismissed || presentingViewController == nil { clear() }
    }

    /// VoiceOver's escape gesture — Android's system back.
    public override func accessibilityPerformEscape() -> Bool {
        close()
        return true
    }

    // MARK: - Pager (`ViewPager` with an offscreen limit of 1)

    /// Instantiates the current page and its neighbours; destroys the rest.
    private func populate() {
        guard !urls.isEmpty else { return }
        let window = max(0, currentPage - 1)...min(urls.count - 1, currentPage + 1)
        for index in window where imagePages[index] == nil && noPreviewPages[index] == nil {
            instantiatePage(index)
        }
        for index in Array(imagePages.keys) where !window.contains(index) { destroyPage(index) }
        for index in Array(noPreviewPages.keys) where !window.contains(index) { destroyPage(index) }
    }

    /// `instantiateItem` (KIA:212-234).
    private func instantiatePage(_ index: Int) {
        let data = page(index)
        let frame = pageFrame(index, width: view.bounds.width, height: pager.bounds.height)
        if MediaViewerRules.showsNoPreview(mimeType: data.mimeType, in: .image) {
            let noPreview = MediaViewerNoPreviewView(theme: theme) { [weak self] in
                self?.noPreviewDownload(index)
            }
            noPreview.frame = frame
            pager.addSubview(noPreview)
            noPreviewPages[index] = noPreview
            // KIA:220-223 — a no-preview page at the start hides the spinner.
            if index == initialPage { spinner.stopAnimating() }
            return
        }
        let imagePage = MediaImagePageView(frame: frame)
        pager.addSubview(imagePage)
        imagePages[index] = imagePage
        load(index, into: imagePage)
    }

    /// `destroyItem` — the view goes; its handler stays in the map until `clear()`.
    private func destroyPage(_ index: Int) {
        loadTasks[index]?.cancel()
        loadTasks[index] = nil
        imagePages.removeValue(forKey: index)?.removeFromSuperview()
        noPreviewPages.removeValue(forKey: index)?.removeFromSuperview()
    }

    /// Glide's load with its listener (KIA:283-331).
    private func load(_ index: Int, into imagePage: MediaImagePageView) {
        let url = URL(string: page(index).url)
        let loader = imageLoader
        loadTasks[index] = Task { [weak self] in
            let image: UIImage? = if let url { await Self.image(for: url, from: loader) } else { nil }
            guard !Task.isCancelled, let self else { return }
            self.loadTasks[index] = nil
            // `onLoadFailed` only resumes the postponed transition: the spinner stays and
            // the page stays empty (L64).
            guard let image else { return }
            self.imageLoaded(image, page: index, into: imagePage)
        }
    }

    /// The page's image: every frame of a GIF when the loader has them (ENG-57503) — the
    /// `UIImageView` plays it, and zoom and pan act on the view as on a still.
    nonisolated static func image(for url: URL, from loader: any MediaViewerImageLoading) async -> UIImage? {
        if let animating = loader as? any AnimatedImageLoading { return await animating.animatedImage(for: url) }
        return await loader.image(for: url)
    }

    /// `onResourceReady`: the spinner goes — whichever page it was (L64) — and the page
    /// gets its gesture handler.
    private func imageLoaded(_ image: UIImage, page index: Int, into imagePage: MediaImagePageView) {
        spinner.stopAnimating()
        // Under Reduce Motion a GIF shows its first frame (ENG-57503).
        imagePage.imageView.image = image.respectingReduceMotion(UIAccessibility.isReduceMotionEnabled)
        imagePage.imageView.accessibilityLabel = CometChatStrings.imagePreview
        let preview = CometChatImagePreviewUtils.createImagePreview(imageView: imagePage.imageView,
                                                                    container: imagePage.container)
        preview.setOnViewTranslateListener(translateListener)
        preview.onScaleStateChange = { [weak self] atMinimum in
            // `requestDisallowInterceptTouchEvent(scale != minScale)` (KIP:462).
            self?.pager.isScrollEnabled = atMinimum
        }
        previews[index] = preview
    }

    /// The page settled.
    private func settle() {
        let stride = view.bounds.width + Self.pageSpacing
        guard stride > 0, !urls.isEmpty else { return }
        let index = MediaViewerRules.clampedPage(Int((pager.contentOffset.x / stride).rounded()), count: urls.count)
        guard index != currentPage else { return }
        currentPage = index
        populate()
    }

    /// Moves to `index` — VoiceOver's three-finger swipe and tests.
    package func showPage(_ index: Int, animated: Bool = false) {
        guard !urls.isEmpty else { return }
        let target = MediaViewerRules.clampedPage(index, count: urls.count)
        let stride = view.bounds.width + Self.pageSpacing
        pager.setContentOffset(CGPoint(x: stride * CGFloat(target), y: 0), animated: animated)
        if !animated {
            currentPage = target
            populate()
        }
    }

    private func page(_ index: Int) -> MediaViewerPage {
        MediaViewerRules.page(index, urls: urls, fileNames: fileNames, mimeTypes: mimeTypes)
    }

    // MARK: - Actions

    /// The ✕ — `onSupportNavigateUp` (KIA:181-185).
    @objc private func close() {
        performClose(true)
    }

    /// `downloadMessage` (KIA:135-149): the current page, straight to `Documents/`. No
    /// toast, no progress — Kotlin shows nothing (L73).
    @objc package func downloadCurrent() {
        guard !urls.isEmpty, !fileNames.isEmpty else {
            CometChatLog.emit(.warning, .data, "media viewer: cannot download, urls or file names empty")
            return
        }
        let data = page(currentPage)
        start(downloader.download(url: data.url, fileName: data.fileName))
    }

    /// The no-preview page's Download (KIA:261-267): only with a URL.
    private func noPreviewDownload(_ index: Int) {
        let data = page(index)
        guard !data.url.isEmpty else { return }
        start(downloader.download(url: data.url, fileName: data.fileName))
    }

    private func start(_ task: Task<URL?, Never>?) {
        guard let task else { return }
        lastTask = Task { _ = await task.value }
    }

    /// `shareMessage` (KIA:151-163): the three lists non-empty, nothing more — an empty
    /// MIME still shares (L69). Then `Documents/<name>` or a fetch, and the share sheet.
    @objc package func shareCurrent() {
        guard !urls.isEmpty, !mimeTypes.isEmpty, !fileNames.isEmpty else {
            CometChatLog.emit(.warning, .data, "media viewer: cannot share, urls, mime types or file names empty")
            return
        }
        let data = page(currentPage)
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

    // MARK: - Drag to dismiss (KIA:306-322)

    fileprivate func dragStarted() { barView.setSlidAway(true) }
    fileprivate func dragRestored() { barView.setSlidAway(false) }
    /// `finishAfterTransition`.
    fileprivate func dragDismissed() { performClose(true) }

    /// `adapter.clear()` — every handler detaches.
    private func clear() {
        for preview in previews.values { preview.cleanup() }
        previews.removeAll()
        for task in loadTasks.values { task.cancel() }
        loadTasks.removeAll()
    }
}

extension CometChatMediaViewer: UIScrollViewDelegate {
    public func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) { settle() }
    public func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) { settle() }
    public func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate { settle() }
    }
}

/// The activity's anonymous `OnViewTranslateListener` (KIA:306-322), kept off the
/// viewer's public surface.
@MainActor
private final class TranslateListener: NSObject, CometChatImagePreview.OnViewTranslateListener {
    weak var owner: CometChatMediaViewer?
    init(owner: CometChatMediaViewer) { self.owner = owner }
    func onStart(_ view: UIImageView) { owner?.dragStarted() }
    func onViewTranslate(_ view: UIImageView, amount: CGFloat) {}
    func onDismiss(_ view: UIImageView) { owner?.dragDismissed() }
    func onRestore(_ view: UIImageView) { owner?.dragRestored() }
}

/// One image page — `cometchat_item_image`: a container and its image view.
@MainActor
package final class MediaImagePageView: UIView {
    package let container = UIView()
    package let imageView = UIImageView()

    override package init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        clipsToBounds = true
        container.frame = bounds
        container.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(container)
        imageView.frame = container.bounds
        imageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        imageView.contentMode = .scaleAspectFit
        imageView.isAccessibilityElement = true
        imageView.accessibilityTraits = .image
        imageView.accessibilityIdentifier = "mediaViewer.image"
        container.addSubview(imageView)
    }

    package required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
