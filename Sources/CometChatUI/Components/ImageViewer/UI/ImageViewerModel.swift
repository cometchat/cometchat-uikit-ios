import SwiftUI
import UIKit

// The SwiftUI image viewer's state and gesture handling — Compose's
// `CometChatImageViewerScreen` (CIS) and `CometChatImagePreview` (CIP), with the maths
// in Core's `ImageViewerGestures.swiftUI`.
//
// Kept out of the views so every rule is drivable from a test: which page shows a
// spinner (L64), how far the background has faded (L66), what a double tap does.
//
// Units: gesture maths runs in pixels, as Android's; the views convert with the
// display scale.

/// One page's state. Compose keeps the equivalent in `remember`s per page.
package struct ImagePageState: Equatable {
    /// Compose starts every page loading (CIS:89) and clears it on success **or**
    /// failure (CIP:114-131) — L64: a failed page is empty, with no spinner.
    package var isLoading = true
    package var image: Image?
    /// `image` with every frame, when it is an animated GIF the source answered (ENG-57503).
    package var animatedImage: UIImage?
    package var failed = false
    /// The image's own size, pixels; `.zero` until measured.
    package var sourcePixels: CGSize = .zero
    /// The size the scale multiplies and a pan is clamped against — `sourcePixels` laid
    /// out to fit, as drawn (`ImageViewerGestures.contentSize`; ENG-57504) — pixels.
    package var imagePixels: CGSize = .zero
    package var minScale: Double = 1
    package var maxScale: Double = 5
    package var scale: Double = 1
    /// Pan offset, pixels.
    package var offset: CGPoint = .zero
    /// Dismiss drag, pixels.
    package var dragOffsetY: Double = 0

    package var range: ClosedRange<Double> { minScale...maxScale }

    package init() {}
}

/// States a story or test can start the viewer in.
package struct ImageViewerSeed {
    package var images: [Int: (image: Image, pixels: CGSize)] = [:]
    package var failedPages: Set<Int> = []
    package var toolbarVisible = true
    /// A dismiss drag in progress on the current page, as a fraction of the screen height.
    package var dragFraction: Double?
    /// A double tap at the centre of the current page, already applied.
    package var zoomedIn = false

    package init(images: [Int: (image: Image, pixels: CGSize)] = [:], failedPages: Set<Int> = [],
                 toolbarVisible: Bool = true, dragFraction: Double? = nil, zoomedIn: Bool = false) {
        self.images = images; self.failedPages = failedPages
        self.toolbarVisible = toolbarVisible; self.dragFraction = dragFraction; self.zoomedIn = zoomedIn
    }
}

@MainActor
@Observable
package final class ImageViewerModel {

    package let gestures = ImageViewerGestures.swiftUI
    package let pageCount: Int
    package private(set) var currentPage: Int
    /// A page drag in progress, points.
    package private(set) var pageDragX: CGFloat = 0
    /// Slides up when a dismiss drag starts, back when it is restored (CIS:96-97).
    package private(set) var toolbarVisible = true
    /// `1 − |drag| ÷ screen height` while dragging (CIS:99-102).
    package private(set) var backgroundAlpha: Double = 1
    package private(set) var pages: [Int: ImagePageState] = [:]

    /// The page's size, points.
    package private(set) var containerSize: CGSize = .zero
    /// The screen's height, points — Compose's `screenHeightDp`.
    package private(set) var screenHeight: CGFloat = 0
    package private(set) var displayScale: CGFloat = 3

    /// The layout direction the pager mirrors for.
    package var isRightToLeft = false

    /// Set by the view: the screen's `onBack` — the dismiss gesture calls it.
    package var onDismiss: () -> Void = {}

    private enum DragMode { case page, dismiss, pan }
    private var dragMode: DragMode?
    private var dragStartOffset: CGPoint = .zero
    private var dragStartDy: Double = 0
    private var lastMagnification: CGFloat = 1
    private var pendingSeed: ImageViewerSeed?

    package init(pageCount: Int, initialPage: Int, seed: ImageViewerSeed? = nil) {
        self.pageCount = pageCount
        self.currentPage = pageCount > 0 ? min(max(initialPage, 0), pageCount - 1) : 0
        if let seed { apply(seed) }
    }

    package func state(_ page: Int) -> ImagePageState { pages[page] ?? ImagePageState() }

    private var current: ImagePageState {
        get { state(currentPage) }
        set { pages[currentPage] = newValue }
    }

    // MARK: - Geometry

    package func setGeometry(container: CGSize, screenHeight: CGFloat, displayScale: CGFloat) {
        guard container != containerSize || screenHeight != self.screenHeight
                || displayScale != self.displayScale else { return }
        self.containerSize = container
        self.screenHeight = screenHeight
        self.displayScale = max(displayScale, 1)
        for (index, page) in pages where page.sourcePixels != .zero { applyRange(index, page.sourcePixels) }
        if let seed = pendingSeed, container != .zero { pendingSeed = nil; applyGestureSeed(seed) }
    }

    private var containerPixels: CGSize {
        CGSize(width: containerSize.width * displayScale, height: containerSize.height * displayScale)
    }
    private var screenHeightPixels: Double { Double(screenHeight * displayScale) }

    // MARK: - Loading

    /// Compose's `AsyncImage` with `onState` (CIP:105-133).
    package func load(page: Int, url: String, source: any ImageSource) async {
        let existing = state(page)
        if existing.image != nil || existing.failed { return }
        var s = existing
        s.isLoading = true
        pages[page] = s
        var image: LoadedImage?
        if !url.isEmpty, let u = URL(string: url) { image = await source.loadedImage(for: u) }
        var done = state(page)
        done.isLoading = false
        done.image = image?.still
        done.animatedImage = image?.animated
        done.failed = image == nil
        pages[page] = done
    }

    /// The loaded image's decoded size, pixels. Sets the scale range and opens at its
    /// minimum (CIP:114-127).
    package func measured(page: Int, pixels: CGSize) {
        guard pixels.width > 0, pixels.height > 0, state(page).sourcePixels != pixels else { return }
        applyRange(page, pixels)
    }

    private func applyRange(_ page: Int, _ pixels: CGSize) {
        var s = state(page)
        let wasAtMin = s.scale == s.minScale || s.sourcePixels == .zero
        s.sourcePixels = pixels
        s.imagePixels = gestures.contentSize(image: pixels, container: containerPixels)
        let range = gestures.initialScaleRange(container: containerPixels, image: pixels)
        s.minScale = range.lowerBound
        s.maxScale = range.upperBound
        if wasAtMin { s.scale = range.lowerBound; s.offset = .zero }
        pages[page] = s
    }

    // MARK: - Pinch (CIP:148-178)

    package var isZoomed: Bool { current.scale > current.minScale }

    package func pinchChanged(magnification: CGFloat) {
        let factor = lastMagnification > 0 ? Double(magnification / lastMagnification) : 1
        lastMagnification = magnification
        guard factor != 1, current.image != nil else { return }
        var s = current
        let newScale = gestures.pinchedScale(current: s.scale, factor: factor, range: s.range)
        s.offset = newScale > s.minScale
            ? ImageViewerGestures.constrainOffset(s.offset, scale: newScale, image: s.imagePixels, container: containerPixels)
            : .zero
        s.scale = newScale
        current = s
    }

    package func pinchEnded() { lastMagnification = 1 }

    // MARK: - Double tap (CIP:180-238)

    /// `location` in the page's coordinates, points. Springs to the target.
    package func doubleTap(at location: CGPoint) {
        guard current.image != nil else { return }
        var s = current
        let target = gestures.doubleTapTargetScale(current: s.scale, range: s.range)
        if s.scale <= s.minScale {
            let tap = CGPoint(x: location.x * displayScale, y: location.y * displayScale)
            s.offset = ImageViewerGestures.zoomOffset(tap: tap, scale: s.scale, target: target,
                                                      image: s.imagePixels, container: containerPixels)
        } else {
            s.offset = .zero
        }
        s.scale = target
        withAnimation(.spring) { current = s }
    }

    // MARK: - One-finger drag: page, pan or dismiss

    package func dragChanged(translation: CGSize) {
        let dx = Double(translation.width * displayScale), dy = Double(translation.height * displayScale)
        if dragMode == nil {
            if isZoomed {
                dragMode = .pan
                dragStartOffset = current.offset
            } else if gestures.dragStarts(scale: current.scale, minScale: current.minScale,
                                          totalDx: dx, totalDy: dy) {
                dragMode = .dismiss
                dragStartDy = dy
                withAnimation(.easeInOut(duration: 0.25)) { toolbarVisible = false }
            } else if abs(dx) > (gestures.behavior.dragStartSlopPixels ?? 0), abs(dx) >= abs(dy) {
                dragMode = .page
            }
        }
        switch dragMode {
        case .pan:
            var s = current
            s.offset = ImageViewerGestures.constrainOffset(
                CGPoint(x: dragStartOffset.x + dx, y: dragStartOffset.y + dy),
                scale: s.scale, image: s.imagePixels, container: containerPixels)
            current = s
        case .dismiss:
            var s = current
            s.dragOffsetY = dy - dragStartDy
            current = s
            backgroundAlpha = gestures.backgroundAlpha(dragOffsetY: s.dragOffsetY, screenHeight: screenHeightPixels)
        case .page:
            pageDragX = PagerSnap.clampedDrag(translation.width, current: currentPage, count: pageCount,
                                              rightToLeft: isRightToLeft)
        case nil:
            break
        }
    }

    /// `velocity` in points/s.
    package func dragEnded(translation: CGSize, velocity: CGSize) {
        defer { dragMode = nil }
        switch dragMode {
        case .dismiss:
            let drag = current.dragOffsetY
            let velocityPixels = Double(velocity.height * displayScale)
            if gestures.shouldFlingDismiss(velocityPixels: velocityPixels) {
                dismiss(direction: velocityPixels < 0 ? -1 : 1)
            } else if gestures.shouldDismiss(dragOffsetY: drag, referenceHeight: screenHeightPixels) {
                dismiss(direction: drag < 0 ? -1 : 1)
            } else {
                restore()
            }
        case .page:
            let target = PagerSnap.target(current: currentPage, count: pageCount, dragX: pageDragX,
                                          velocityX: velocity.width, pageWidth: containerSize.width,
                                          rightToLeft: isRightToLeft)
            withAnimation(.spring(duration: 0.3)) {
                currentPage = target
                pageDragX = 0
            }
        case .pan, nil:
            break
        }
    }

    /// Springs off-screen, then closes (CIP:269-293). The background keeps the fade it
    /// had when the finger lifted — Compose reports progress only while dragging.
    private func dismiss(direction: Double) {
        var s = current
        s.dragOffsetY = direction * screenHeightPixels
        withAnimation(.spring(duration: Self.settleDuration)) { current = s }
        afterSettling { $0.onDismiss() }
    }

    /// Springs back; then the background is opaque again and the bar returns (CIP:296-304).
    private func restore() {
        var s = current
        s.dragOffsetY = 0
        withAnimation(.spring(duration: Self.settleDuration)) { current = s }
        afterSettling { model in
            model.backgroundAlpha = 1
            withAnimation(.easeInOut(duration: 0.25)) { model.toolbarVisible = true }
        }
    }

    /// How long the dismiss and restore springs run before their callback — Compose
    /// calls `onDismiss` / `onDragEnd` when its spring settles.
    package static let settleDuration: TimeInterval = 0.35

    /// Runs after the spring, on a clock rather than an animation completion, so it fires
    /// whether or not anything is rendering.
    private func afterSettling(_ body: @escaping @MainActor (ImageViewerModel) -> Void) {
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.settleDuration))
            if let self { body(self) }
        }
    }

    // MARK: - Accessibility paging

    package func goToPage(_ page: Int) {
        guard pageCount > 0 else { return }
        withAnimation(.spring(duration: 0.3)) { currentPage = min(max(page, 0), pageCount - 1) }
    }

    // MARK: - Seeds

    private func apply(_ seed: ImageViewerSeed) {
        for (index, entry) in seed.images {
            var s = ImagePageState()
            s.isLoading = false
            s.image = entry.image
            s.sourcePixels = entry.pixels
            s.imagePixels = entry.pixels
            pages[index] = s
        }
        for index in seed.failedPages {
            var s = ImagePageState()
            s.isLoading = false
            s.failed = true
            pages[index] = s
        }
        toolbarVisible = seed.toolbarVisible
        pendingSeed = seed
    }

    /// The parts of a seed that need the container's size.
    private func applyGestureSeed(_ seed: ImageViewerSeed) {
        if let fraction = seed.dragFraction {
            var s = current
            s.dragOffsetY = fraction * screenHeightPixels
            current = s
            backgroundAlpha = gestures.backgroundAlpha(dragOffsetY: s.dragOffsetY, screenHeight: screenHeightPixels)
        }
        if seed.zoomedIn {
            var s = current
            s.scale = gestures.doubleTapTargetScale(current: s.minScale, range: s.range)
            current = s
        }
    }
}
