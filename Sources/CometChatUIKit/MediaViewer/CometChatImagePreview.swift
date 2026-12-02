import UIKit
import CometChatCore

// The Kotlin toolkit's gesture handler, `CometChatImagePreview` (KIP =
// `shared/mediaviewer/CometChatImagePreview.kt`), over a `UIImageView` and its container:
// pinch and double-tap zoom, pan with overscroll and momentum, drag and fling to dismiss.
// The maths is Core's `ImageViewerGestures.uiKit`.
//
// The image view fills its container with `.scaleAspectFit`, so scale 1 is Kotlin's
// minimum (the fit ratio, KIP:343-349); zoom and pan are the view's transform, the
// dismiss drag its vertical translation (Kotlin moves `imageView.y`, KIP:911-932).

/// Pinch, double-tap, pan, drag-to-dismiss and fling-to-dismiss for a full-screen image.
///
/// ```swift
/// let preview = CometChatImagePreview.create(imageView: imageView, container: container)
/// preview.setOnViewTranslateListener(self)
/// ```
@objc(CometChatImagePreview)
@MainActor
public final class CometChatImagePreview: NSObject {

    /// Drag-to-dismiss progress. Android `OnViewTranslateListener` (KIP:45-50).
    @objc(CometChatImagePreviewOnViewTranslateListener)
    @MainActor
    public protocol OnViewTranslateListener: AnyObject {
        /// A dismiss drag started.
        func onStart(_ view: UIImageView)
        /// The drag moved; `amount` is the distance over the view's height, 0…1.
        func onViewTranslate(_ view: UIImageView, amount: CGFloat)
        /// The image left the screen; close the viewer.
        func onDismiss(_ view: UIImageView)
        /// The drag was released short and the image is back.
        func onRestore(_ view: UIImageView)
    }

    /// Zoom changes. Android `OnScaleChangedListener` (KIP:55-57).
    @objc(CometChatImagePreviewOnScaleChangedListener)
    @MainActor
    public protocol OnScaleChangedListener: AnyObject {
        func onScaleChange(_ scaleFactor: CGFloat, focusX: CGFloat, focusY: CGFloat)
    }

    // MARK: - Android's public constants (KIP:60-69)

    @objc public static let defaultMaxZoom: CGFloat = 5
    /// Seconds (Android: 250 ms).
    @objc public static let defaultAnimDuration: TimeInterval = 0.25
    /// Seconds (Android: 375 ms).
    @objc public static let defaultAnimDurationLong: TimeInterval = 0.375
    @objc public static let defaultViewDragFriction: CGFloat = 1
    @objc public static let defaultDragDismissDistanceInViewHeightRatio: CGFloat = 0.5
    @objc public static let defaultDragDismissDistanceInDp: Int = 96
    /// px/s.
    @objc public static let maxFlingVelocity: CGFloat = 8000
    /// px/s.
    @objc public static let minFlingVelocity: CGFloat = 1500
    @objc public static let defaultDoubleTapZoomScale: CGFloat = 0.5

    // MARK: - State

    private weak var imageView: UIImageView?
    private weak var container: UIView?
    private weak var translateListener: OnViewTranslateListener?
    private weak var scaleListener: OnScaleChangedListener?
    private let gestures = ImageViewerGestures.uiKit

    /// Relative to fit: Kotlin's `scale ÷ minScale`.
    package private(set) var scale: CGFloat = 1
    package let minScale: CGFloat = 1
    package var maxScale: CGFloat { minScale * Self.defaultMaxZoom }
    /// The zoomed image's offset from centre, points.
    package private(set) var translation: CGPoint = .zero
    /// The dismiss drag, points. Kotlin `imageView.y − initialY`.
    package private(set) var dragOffsetY: CGFloat = 0
    private(set) var isAnimating = false
    package private(set) var isViewTranslateAnimating = false
    private var recognizers: [UIGestureRecognizer] = []
    /// Kotlin's `lastDistY`: `processDrag` swallows its **first** call in the handler's
    /// lifetime and never resets it (KIP:914-917) — the first drag's first step does
    /// not move the image.
    private var hasSwallowedFirstDrag = false
    /// Pixels per point for the fling threshold; the container's display scale unless a
    /// test pins it.
    package var displayScaleOverride: CGFloat?

    /// The viewer's pager listens: at minimum scale the pager takes horizontal drags,
    /// zoomed in the image does (`requestDisallowInterceptTouchEvent`, KIP:462).
    package var onScaleStateChange: ((_ atMinimum: Bool) -> Void)?

    /// Android `create(imageView, container)` (KIP:71-73).
    @objc public static func create(imageView: UIImageView, container: UIView) -> CometChatImagePreview {
        CometChatImagePreview(imageView: imageView, container: container)
    }

    @objc public init(imageView: UIImageView, container: UIView) {
        self.imageView = imageView
        self.container = container
        super.init()
        imageView.transform = .identity
        imageView.contentMode = .scaleAspectFit
        container.isUserInteractionEnabled = true

        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.maximumNumberOfTouches = 1
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        for r in [pinch, pan, doubleTap] as [UIGestureRecognizer] {
            r.delegate = self
            container.addGestureRecognizer(r)
        }
        recognizers = [pinch, pan, doubleTap]
    }

    @objc public func setOnViewTranslateListener(_ listener: OnViewTranslateListener?) {
        translateListener = listener
    }

    @objc public func setOnScaleChangedListener(_ listener: OnScaleChangedListener?) {
        scaleListener = listener
    }

    /// Animates the image down off-screen, then reports dismiss (KIP:938-941).
    @objc public func dismiss() {
        startDismissAnimation(direction: 1)
    }

    /// Detaches from the views (KIP:698-707).
    @objc public func cleanup() {
        for r in recognizers { r.view?.removeGestureRecognizer(r) }
        recognizers = []
        imageView = nil
        container = nil
    }

    package var isAtMinimumScale: Bool { scale == minScale }

    // MARK: - Gesture entry points (driven directly by tests)

    /// A pinch step of `factor` about `focus` (container coordinates). Capped at max,
    /// not floored (KIP:151-167, 934-936).
    package func pinch(by factor: CGFloat, focus: CGPoint) {
        guard dragOffsetY == 0, !isAnimating, factor != 1 else { return }
        let target = CGFloat(gestures.pinchedScale(current: Double(scale), factor: Double(factor),
                                                   range: Double(minScale)...Double(maxScale)))
        zoom(to: target, focus: focus)
    }

    /// A one-finger move of `delta` points. Zoomed: pans where the image overflows, with
    /// overscroll (KIP:832-838). At exactly min: moves the image vertically (KIP:911-932).
    package func move(by delta: CGPoint) {
        guard !isViewTranslateAnimating else { return }
        if scale > minScale {
            let bounds = panBounds(at: scale)
            translation.x += bounds.x > 0 ? delta.x : 0
            translation.y += bounds.y > 0 ? delta.y : 0
            applyTransform()
        } else if gestures.dragStarts(scale: Double(scale), minScale: Double(minScale), totalDx: 0, totalDy: 0) {
            guard let imageView else { return }
            guard hasSwallowedFirstDrag else { hasSwallowedFirstDrag = true; return }
            if dragOffsetY == 0 { translateListener?.onStart(imageView) }
            dragOffsetY += delta.y * Self.defaultViewDragFriction
            applyTransform()
            translateListener?.onViewTranslate(imageView, amount: translationAmount)
        }
    }

    /// The finger lifted with `velocity` points/s (Kotlin's `onFling` then `ACTION_UP`).
    ///
    /// At minimum scale a fling of at least 1500 px/s dismisses whether or not the image
    /// was dragged (`processFlingToDismiss`, KIP:626-633); otherwise a drag is dismissed
    /// past half the image view's height or restored (KIP:502-507, 577-579).
    package func release(velocity: CGPoint) {
        guard !isViewTranslateAnimating else { return }
        if scale <= minScale,
           gestures.shouldFlingDismiss(velocityPixels: Double(velocity.y * pixelsPerPoint)) {
            startDismissAnimation(direction: velocity.y > 0 ? 1 : -1)
            return
        }
        if scale == minScale {
            guard dragOffsetY != 0 else { return }
            if gestures.shouldDismiss(dragOffsetY: Double(dragOffsetY),
                                      referenceHeight: Double(imageView?.bounds.height ?? 0)) {
                startDismissAnimation(direction: dragOffsetY > 0 ? 1 : -1)
            } else {
                restore()
            }
        } else if scale > minScale {
            flingOrSettle(velocity: velocity)
        } else {
            zoomOutToMinimum(duration: Self.defaultAnimDurationLong)
        }
    }

    /// Double tap at `point` (container coordinates): zoomed → min; else → 2.5 × min at the
    /// tap, 375 ms (KIP:215-226, 844-884).
    package func doubleTap(at point: CGPoint) {
        guard !isAnimating else { return }
        let target = CGFloat(gestures.doubleTapTargetScale(current: Double(scale),
                                                           range: Double(minScale)...Double(maxScale)))
        if target <= minScale {
            zoomOutToMinimum(duration: Self.defaultAnimDurationLong)
        } else {
            isAnimating = true
            UIView.animate(withDuration: Self.defaultAnimDurationLong, delay: 0,
                           options: [.curveEaseInOut]) {
                self.zoom(to: target, focus: point)
            } completion: { _ in self.isAnimating = false }
        }
    }

    // MARK: - Maths

    private var pixelsPerPoint: CGFloat {
        if let displayScaleOverride { return displayScaleOverride }
        let scale = container?.traitCollection.displayScale ?? 1
        return scale > 0 ? scale : 1
    }

    private var containerCenter: CGPoint {
        guard let container else { return .zero }
        return CGPoint(x: container.bounds.midX, y: container.bounds.midY)
    }

    /// The fitted image's size, points.
    private var fittedSize: CGSize {
        guard let imageView, let image = imageView.image, image.size.width > 0, image.size.height > 0 else {
            return imageView?.bounds.size ?? .zero
        }
        let bounds = imageView.bounds.size
        let ratio = min(bounds.width / image.size.width, bounds.height / image.size.height)
        return CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
    }

    /// How far the image may sit from centre on each axis at `scale` (KIP:351-389).
    private func panBounds(at scale: CGFloat) -> CGPoint {
        let size = fittedSize, box = container?.bounds.size ?? .zero
        return CGPoint(x: max(0, (size.width * scale - box.width) / 2),
                       y: max(0, (size.height * scale - box.height) / 2))
    }

    private func clamped(_ t: CGPoint, at scale: CGFloat) -> CGPoint {
        let b = panBounds(at: scale)
        return CGPoint(x: min(max(t.x, -b.x), b.x), y: min(max(t.y, -b.y), b.y))
    }

    /// Keeps the focal point under the fingers (KIP:886-902).
    private func zoom(to target: CGFloat, focus: CGPoint) {
        let c = containerCenter
        let f = CGPoint(x: focus.x - c.x, y: focus.y - c.y)
        let ratio = scale > 0 ? target / scale : 1
        translation = CGPoint(x: f.x - (f.x - translation.x) * ratio, y: f.y - (f.y - translation.y) * ratio)
        let wasMin = isAtMinimumScale
        scale = target
        if target <= minScale { translation = .zero }
        applyTransform()
        scaleListener?.onScaleChange(target, focusX: focus.x, focusY: focus.y)
        if wasMin != isAtMinimumScale { onScaleStateChange?(isAtMinimumScale) }
    }

    private var translationAmount: CGFloat {
        let h = imageView?.bounds.height ?? 0
        return h > 0 ? min(max(abs(dragOffsetY) / h, 0), 1) : 0
    }

    private func applyTransform() {
        imageView?.transform = CGAffineTransform(translationX: translation.x, y: translation.y + dragOffsetY)
            .scaledBy(x: scale, y: scale)
    }

    // MARK: - Animations

    /// Released below min: back to min over 375 ms (KIP:509-560).
    private func zoomOutToMinimum(duration: TimeInterval) {
        isAnimating = true
        UIView.animate(withDuration: duration, delay: 0, options: [.curveEaseInOut]) {
            self.scale = self.minScale
            self.translation = .zero
            self.applyTransform()
        } completion: { _ in
            self.isAnimating = false
            self.onScaleStateChange?(true)
        }
    }

    /// Zoomed release: momentum (velocity ÷ scale, KIP:759-830) within the bounds, or
    /// the overscroll snapping back over 250 ms (KIP:391-451).
    private func flingOrSettle(velocity: CGPoint) {
        let projected = CGPoint(x: translation.x + velocity.x / scale * CGFloat(Self.defaultAnimDuration),
                                y: translation.y + velocity.y / scale * CGFloat(Self.defaultAnimDuration))
        let target = clamped(projected, at: scale)
        guard target != translation else { return }
        UIView.animate(withDuration: Self.defaultAnimDuration, delay: 0, options: [.curveEaseOut]) {
            self.translation = target
            self.applyTransform()
        }
    }

    /// 250 ms off-screen, then `onDismiss` (KIP:581-676). No background fade (L66).
    private func startDismissAnimation(direction: CGFloat) {
        guard let imageView else { return }
        isViewTranslateAnimating = true
        let distance = (container?.bounds.height ?? imageView.bounds.height) + abs(dragOffsetY)
        UIView.animate(withDuration: Self.defaultAnimDuration, delay: 0, options: [.curveEaseOut]) {
            self.dragOffsetY = direction * distance
            self.applyTransform()
        } completion: { _ in
            self.isViewTranslateAnimating = false
            self.translateListener?.onDismiss(imageView)
            self.cleanup()
        }
    }

    /// 250 ms back, then `onRestore` (KIP:728-757).
    private func restore() {
        guard let imageView else { return }
        UIView.animate(withDuration: Self.defaultAnimDuration, delay: 0, options: [.curveEaseOut]) {
            self.dragOffsetY = 0
            self.applyTransform()
        } completion: { _ in
            self.translateListener?.onViewTranslate(imageView, amount: 0)
            self.translateListener?.onRestore(imageView)
        }
    }

    // MARK: - Recognizers

    @objc private func handlePinch(_ r: UIPinchGestureRecognizer) {
        switch r.state {
        case .changed:
            pinch(by: r.scale, focus: r.location(in: container))
            r.scale = 1
        case .ended, .cancelled:
            release(velocity: .zero)
        default: break
        }
    }

    @objc private func handlePan(_ r: UIPanGestureRecognizer) {
        switch r.state {
        case .changed:
            let delta = r.translation(in: container)
            r.setTranslation(.zero, in: container)
            move(by: delta)
        case .ended, .cancelled:
            release(velocity: r.velocity(in: container))
        default: break
        }
    }

    @objc private func handleDoubleTap(_ r: UITapGestureRecognizer) {
        doubleTap(at: r.location(in: container))
    }
}

extension CometChatImagePreview: UIGestureRecognizerDelegate {

    /// At minimum scale a horizontal drag belongs to the pager; only a vertical one
    /// starts a dismiss drag (the pager intercepts horizontal moves, KIP:461-462).
    public func gestureRecognizerShouldBegin(_ r: UIGestureRecognizer) -> Bool {
        guard let pan = r as? UIPanGestureRecognizer, isAtMinimumScale else { return true }
        let v = pan.velocity(in: container)
        return abs(v.y) > abs(v.x)
    }

    public func gestureRecognizer(_ r: UIGestureRecognizer,
                                  shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        recognizers.contains(other) && !(r is UITapGestureRecognizer)
    }

    /// The pager's pan waits for this one to fail, so a vertical drag at minimum scale
    /// is always a dismiss drag and a horizontal one always pages — Android's pager
    /// intercepting only what the image does not claim.
    public func gestureRecognizer(_ r: UIGestureRecognizer,
                                  shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
        r is UIPanGestureRecognizer && other.view is UIScrollView && !recognizers.contains(other)
    }
}

/// Android's `CometChatImagePreviewUtils` (KIP utils): static wrappers and two listener
/// interfaces of its own.
public enum CometChatImagePreviewUtils {

    @MainActor
    public protocol OnScaleChangedListener: AnyObject {
        func onScaleChange(_ scaleFactor: CGFloat, focusX: CGFloat, focusY: CGFloat)
    }

    @MainActor
    public protocol OnViewTranslateListener: AnyObject {
        func onStart(_ view: UIImageView)
        func onViewTranslate(_ view: UIImageView, amount: CGFloat)
        func onRestore(_ view: UIImageView)
        func onDismiss(_ view: UIImageView)
    }

    /// `createImagePreview(imageView, container)`.
    @MainActor
    public static func createImagePreview(imageView: UIImageView, container: UIView) -> CometChatImagePreview {
        CometChatImagePreview.create(imageView: imageView, container: container)
    }

    @MainActor
    public static func setOnScaleChangedListener(_ preview: CometChatImagePreview,
                                                 _ listener: OnScaleChangedListener) {
        let bridge = ScaleBridge(listener)
        objc_setAssociatedObject(preview, &ScaleBridge.key, bridge, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        preview.setOnScaleChangedListener(bridge)
    }

    @MainActor
    public static func setOnViewTranslateListener(_ preview: CometChatImagePreview,
                                                  _ listener: OnViewTranslateListener) {
        let bridge = TranslateBridge(listener)
        objc_setAssociatedObject(preview, &TranslateBridge.key, bridge, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        preview.setOnViewTranslateListener(bridge)
    }

    /// Kotlin wraps the utils' listener in the preview's; the bridge is held by the preview.
    private final class ScaleBridge: NSObject, CometChatImagePreview.OnScaleChangedListener {
        nonisolated(unsafe) static var key: UInt8 = 0
        weak var target: OnScaleChangedListener?
        init(_ target: OnScaleChangedListener) { self.target = target }
        func onScaleChange(_ scaleFactor: CGFloat, focusX: CGFloat, focusY: CGFloat) {
            target?.onScaleChange(scaleFactor, focusX: focusX, focusY: focusY)
        }
    }

    private final class TranslateBridge: NSObject, CometChatImagePreview.OnViewTranslateListener {
        nonisolated(unsafe) static var key: UInt8 = 0
        weak var target: OnViewTranslateListener?
        init(_ target: OnViewTranslateListener) { self.target = target }
        func onStart(_ view: UIImageView) { target?.onStart(view) }
        func onViewTranslate(_ view: UIImageView, amount: CGFloat) { target?.onViewTranslate(view, amount: amount) }
        func onDismiss(_ view: UIImageView) { target?.onDismiss(view) }
        func onRestore(_ view: UIImageView) { target?.onRestore(view) }
    }
}
