import Foundation
import CoreGraphics

// The image viewer's gesture maths — one type, a preset per toolkit
// (imageviewer.md §3.2).
//
// `.swiftUI` is Compose's `ImageViewerUtils` (CIU = `imageviewer/ui/ImageViewerUtils.kt`:19-111)
// and `CometChatImagePreview` (CIP = the Compose one); `.uiKit` is the Kotlin gesture
// handler (KIP = `shared/mediaviewer/CometChatImagePreview.kt`). Same shape as
// `CometChatMentionsFormatter.Behavior`: one flag per difference.
//
// Where Compose and the View toolkit disagree, the View toolkit wins on both iOS
// toolkits (Ashfaq, 2026-11-18) — so `.swiftUI` takes Kotlin's fit minimum (L65,
// ENG-57504) and keeps Compose's rules elsewhere.
//
// Units. Android thinks in pixels, so the rules take pixels: a container or image
// size is points × display scale, and the 8 px drag slop and the 1500 px/s fling
// are Android's numbers, not points. `points(fromPixels:displayScale:)` converts.

/// The gesture rules of the full-screen image viewer, per toolkit.
public struct ImageViewerGestures: Hashable, Sendable {

    /// Every behavioural difference between Compose's and Kotlin's image viewer.
    public struct Behavior: Hashable, Sendable {

        /// How the minimum (fit) scale is computed.
        public enum MinimumScale: Hashable, Sendable {
            /// Compose: the fit ratio of the **decoded** image, applied over an image
            /// already laid out to fit (CIP:115-127, 137-142). The decoder does not
            /// upscale, so a small image opens magnified — L65. No preset uses it: the
            /// View toolkit's `.fit` wins (ENG-57504).
            case decodedSizeOverFit
            /// Kotlin: the fit ratio of the displayed bitmap (KIP:343-349) — the image
            /// opens exactly fitted. Both presets.
            case fit
        }

        /// Where a double tap at rest zooms to.
        public enum DoubleTapTarget: Hashable, Sendable {
            /// `min + (max − min) × 0.5` — 3 × min (CIU:92-102).
            case midpointOfRange
            /// `min × maxZoom × 0.5` — 2.5 × min (KIP:848).
            case halfOfMaximum
        }

        public var minimumScale: MinimumScale
        public var doubleTapTarget: DoubleTapTarget
        /// Compose clamps a pinch to `[min, max]` (CIP:158); Kotlin caps it at `max`
        /// only and springs back from below `min` on release (KIP:934-936, 489-493).
        public var pinchClampsToMinimum: Bool
        /// Compose dismisses on a fling strictly faster than 1500 px/s (CIU:84-86);
        /// Kotlin on one at least that fast (KIP:626-633).
        public var flingThresholdIsInclusive: Bool
        /// Compose starts a dismiss drag after 8 px of mostly-vertical movement
        /// (CIP:323); Kotlin on the first scroll at exactly minimum scale (KIP:187-191).
        public var dragStartSlopPixels: Double?
        /// Compose fades the background by `1 − |drag| ÷ screen height` (CIS:99-102);
        /// Kotlin's fade never shows — L66.
        public var fadesBackgroundWhileDragging: Bool
        /// Compose measures the dismiss distance against the screen height (CIU:74-77);
        /// Kotlin against the image view's height (KIP:285-288, 317-320).
        public var dismissDistanceIsScreenRelative: Bool
        /// Kotlin lets a zoomed image overscroll and flings it with momentum
        /// (KIP:759-838); Compose clamps every move and has no momentum.
        public var pansWithMomentum: Bool

        /// Compose's image viewer — what the SwiftUI toolkit uses — with the View
        /// toolkit's fit minimum (L65, ENG-57504).
        public static let swiftUI = Behavior(
            minimumScale: .fit, doubleTapTarget: .midpointOfRange,
            pinchClampsToMinimum: true, flingThresholdIsInclusive: false,
            dragStartSlopPixels: 8, fadesBackgroundWhileDragging: true,
            dismissDistanceIsScreenRelative: true, pansWithMomentum: false)

        /// The View toolkit's image viewer — what the UIKit toolkit uses.
        public static let uiKit = Behavior(
            minimumScale: .fit, doubleTapTarget: .halfOfMaximum,
            pinchClampsToMinimum: false, flingThresholdIsInclusive: true,
            dragStartSlopPixels: nil, fadesBackgroundWhileDragging: false,
            dismissDistanceIsScreenRelative: false, pansWithMomentum: true)
    }

    public let behavior: Behavior

    public init(behavior: Behavior) { self.behavior = behavior }

    /// Compose's rules.
    public static let swiftUI = ImageViewerGestures(behavior: .swiftUI)
    /// Kotlin's rules.
    public static let uiKit = ImageViewerGestures(behavior: .uiKit)

    // MARK: - Constants (Android's, in pixels)

    /// `maxScale = minScale × 5` (CIU:35; KIP:60 `DEFAULT_MAX_ZOOM`).
    package static let maxZoom: Double = 5
    /// The fling threshold, px/s (CIU:85; KIP:67 `MIN_FLING_VELOCITY`).
    package static let flingVelocityPixels: Double = 1500
    /// The dismiss threshold as a fraction of the reference height (CIU:76; KIP:64).
    package static let dismissFraction: Double = 0.5

    /// Android's pixel thresholds in points.
    package static func points(fromPixels pixels: Double, displayScale: Double) -> Double {
        displayScale > 0 ? pixels / displayScale : pixels
    }

    // MARK: - Scale

    /// `calcScaleRange` — both toolkits' formula (CIU:19-37; KIP:343-349). The fit
    /// ratio, and five times it. Compose falls back to `(1, 5)` for any zero or
    /// negative size; the viewer measures before the image resolves, so that is the
    /// ordinary first call.
    package static func scaleRange(container: CGSize, image: CGSize) -> ClosedRange<Double> {
        guard container.width > 0, container.height > 0, image.width > 0, image.height > 0 else {
            return 1...5
        }
        let containerRatio = container.height / container.width
        let imageRatio = image.height / image.width
        let minScale = Double(containerRatio > imageRatio
                              ? container.width / image.width
                              : container.height / image.height)
        return minScale...(minScale * maxZoom)
    }

    /// Coil 2.7's decode of an image into a container: downsampled to fit when larger,
    /// **never upscaled** (`DecodeUtils.computeSizeMultiplier` with an inexact
    /// precision). The size Compose's painter reports as intrinsic.
    package static func decodedSize(image: CGSize, container: CGSize) -> CGSize {
        guard image.width > 0, image.height > 0, container.width > 0, container.height > 0 else {
            return image
        }
        let multiplier = min(1, min(container.width / image.width, container.height / image.height))
        return CGSize(width: image.width * multiplier, height: image.height * multiplier)
    }

    /// The size the viewer's scale multiplies — what a pan is clamped against. Pixels.
    ///
    /// - `.fit`: the image laid out to fit its container, up or down — the frame the
    ///   viewer draws, so a zoomed small image pans across all of its overflow.
    /// - `.decodedSizeOverFit`: the decoded size, which Compose clamps against
    ///   (CIP:154) — a small image is never upscaled, so it cannot pan (L65).
    package func contentSize(image: CGSize, container: CGSize) -> CGSize {
        switch behavior.minimumScale {
        case .decodedSizeOverFit:
            return Self.decodedSize(image: image, container: container)
        case .fit:
            guard image.width > 0, image.height > 0, container.width > 0, container.height > 0 else {
                return image
            }
            let ratio = min(container.width / image.width, container.height / image.height)
            return CGSize(width: image.width * ratio, height: image.height * ratio)
        }
    }

    /// The scale range the viewer opens with, **relative to an image laid out to fit**
    /// its container — the frame both toolkits draw into.
    ///
    /// - `.fit` (both presets): the displayed bitmap's fit ratio, which is fit —
    ///   `1…5`, whatever the image's size. SwiftUI follows the View toolkit here
    ///   (ENG-57504).
    /// - `.decodedSizeOverFit` (Compose, no preset): the fit ratio of the decoded size
    ///   on top of `ContentScale.Fit`. A large image decodes to the fitted size, so this
    ///   is 1; a small one is not upscaled by the decoder, so it opens at container ÷
    ///   image — a 400 px square in a 1170 px-wide viewer opens at 2.925 × fit, and
    ///   since the minimum is the floor it cannot be zoomed out (L65).
    ///
    /// Sizes in pixels.
    package func initialScaleRange(container: CGSize, image: CGSize) -> ClosedRange<Double> {
        switch behavior.minimumScale {
        case .decodedSizeOverFit:
            return Self.scaleRange(container: container,
                                   image: Self.decodedSize(image: image, container: container))
        case .fit:
            return 1...Self.maxZoom
        }
    }

    /// The scale after a pinch step of `factor`.
    ///
    /// Compose clamps to `[min, max]` (CIP:158); Kotlin caps at `max` and may go
    /// below `min` (KIP:934-936).
    package func pinchedScale(current: Double, factor: Double, range: ClosedRange<Double>) -> Double {
        let proposed = current * factor
        if behavior.pinchClampsToMinimum {
            return min(max(proposed, range.lowerBound), range.upperBound)
        }
        return min(range.upperBound, proposed)
    }

    /// The scale a double tap animates to.
    ///
    /// Compose: at or below min → `min + (max − min) × 0.5`, else → min (CIU:92-102 —
    /// `<=`, so a tap at exactly min zooms in). Kotlin: above min → min, else →
    /// `min × 5 × 0.5` (KIP:215-226, 848).
    package func doubleTapTargetScale(current: Double, range: ClosedRange<Double>) -> Double {
        switch behavior.doubleTapTarget {
        case .midpointOfRange:
            return current <= range.lowerBound
                ? range.lowerBound + (range.upperBound - range.lowerBound) * 0.5
                : range.lowerBound
        case .halfOfMaximum:
            return current > range.lowerBound
                ? range.lowerBound
                : range.lowerBound * Self.maxZoom * 0.5
        }
    }

    // MARK: - Offset

    /// `constrainOffset` — clamps a pan so the scaled image never leaves the container
    /// (CIU:42-56). Each axis independently; an image smaller than the container on
    /// an axis cannot move on it. Pixels.
    package static func constrainOffset(_ offset: CGPoint, scale: Double,
                                       image: CGSize, container: CGSize) -> CGPoint {
        let scaledWidth = image.width * scale
        let scaledHeight = image.height * scale
        let maxX = max((scaledWidth - container.width) / 2, 0)
        let maxY = max((scaledHeight - container.height) / 2, 0)
        return CGPoint(x: min(max(offset.x, -maxX), maxX), y: min(max(offset.y, -maxY), maxY))
    }

    /// The offset that keeps a double tap's point under the finger as the scale goes
    /// from `scale` to `target` (CIP:191-202), clamped. `tap` is relative to the
    /// container's top-left; pixels.
    package static func zoomOffset(tap: CGPoint, scale: Double, target: Double,
                                  image: CGSize, container: CGSize) -> CGPoint {
        let centroidX = tap.x - container.width / 2
        let centroidY = tap.y - container.height / 2
        let factor = scale > 0 ? target / scale : 1
        return constrainOffset(CGPoint(x: centroidX * (1 - factor), y: centroidY * (1 - factor)),
                               scale: target, image: image, container: container)
    }

    // MARK: - Drag to dismiss

    /// Whether a one-finger movement has become a dismiss drag.
    ///
    /// Compose: at min scale, once the vertical travel exceeds 8 px and the horizontal
    /// (CIP:246, 323). Kotlin: at exactly min scale, on the first scroll (KIP:187-191).
    package func dragStarts(scale: Double, minScale: Double,
                           totalDx: Double, totalDy: Double) -> Bool {
        if let slop = behavior.dragStartSlopPixels {
            return scale <= minScale && abs(totalDy) > slop && abs(totalDy) > abs(totalDx)
        }
        return scale == minScale
    }

    /// `calcBackgroundAlpha` — `1 − |drag| ÷ screen height`, clamped; opaque for an
    /// unmeasured screen (CIU:64-67). Kotlin never fades (L66).
    package func backgroundAlpha(dragOffsetY: Double, screenHeight: Double) -> Double {
        guard behavior.fadesBackgroundWhileDragging, screenHeight > 0 else { return 1 }
        return 1 - min(max(abs(dragOffsetY) / screenHeight, 0), 1)
    }

    /// `shouldDismiss` — strictly past half the reference height (CIU:74-77;
    /// KIP:577-579). The reference is the screen (Compose) or the image view (Kotlin);
    /// never for an unmeasured one.
    package func shouldDismiss(dragOffsetY: Double, referenceHeight: Double) -> Bool {
        guard referenceHeight > 0 else { return false }
        return abs(dragOffsetY) > referenceHeight * Self.dismissFraction
    }

    /// `shouldFlingDismiss` — Compose `> 1500` (CIU:84-86), Kotlin `>= 1500`
    /// (KIP:628). px/s.
    package func shouldFlingDismiss(velocityPixels: Double) -> Bool {
        behavior.flingThresholdIsInclusive
            ? abs(velocityPixels) >= Self.flingVelocityPixels
            : abs(velocityPixels) > Self.flingVelocityPixels
    }

    /// `isShareValid` — Compose shares only with a non-empty URL, name and MIME
    /// (CIU:109-111). L69: an image with an empty MIME cannot be shared.
    package static func isShareValid(url: String, fileName: String, mimeType: String) -> Bool {
        !url.isEmpty && !fileName.isEmpty && !mimeType.isEmpty
    }
}
