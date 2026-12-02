import UIKit
import ImageIO

/// Decodes image data, keeping every frame of an animated GIF — the one GIF decoder both toolkits
/// share (ENG-57503).
///
/// `UIImage(data:)` keeps a GIF's first frame only, so a GIF sent as an image message drew as a
/// still picture. Here a GIF with more than one frame becomes `UIImage.animatedImage(with:duration:)`,
/// which a `UIImageView` plays, looping. Everything else — JPEG, PNG, HEIC, a one-frame GIF, a GIF
/// over the budget — is `UIImage(data:)`, the decode the Kit always used.
///
/// Frame timing is the GIF's own: each frame's delay (the unclamped one when the file has it), in
/// the format's own unit, a hundredth of a second. A delay under 11 ms reads as 100 ms, as every
/// browser does — such files are made for that rule. `animatedImage(with:duration:)` spaces its
/// frames evenly, so a frame held for several units appears that many times in a row; the copies
/// share one decoded bitmap.
package enum AnimatedImageDecoder {

    /// A delay under this is a "play as fast as you can" GIF, shown at ``defaultFrameDelay``.
    package static let minimumFrameDelay: TimeInterval = 0.011
    /// What a frame with no usable delay is shown for.
    package static let defaultFrameDelay: TimeInterval = 0.1
    /// More frames than this decode to the first frame: the decode itself would stall the load.
    package static let maximumFrameCount = 500
    /// More than this many entries in the evenly spaced frame list (a GIF whose delays share no
    /// common unit) and every frame is shown once, the whole loop keeping its length.
    package static let maximumTimelineLength = 2_000

    /// `data` decoded: animated when it is a GIF of more than one frame whose decoded frames fit
    /// in `budget` bytes, else `UIImage(data:)`.
    package static func image(from data: Data, budget: Int) -> UIImage? {
        guard isGIF(data), let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return UIImage(data: data)
        }
        let count = CGImageSourceGetCount(source)
        guard count > 1, count <= maximumFrameCount, decodedBytes(source, count: count) <= budget else {
            return UIImage(data: data)
        }
        var frames: [UIImage] = []
        var delays: [Int] = []
        // Decoded now, off the main thread, rather than on first draw while the list scrolls.
        let options = [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
        for index in 0..<count {
            guard let frame = CGImageSourceCreateImageAtIndex(source, index, options) else { continue }
            frames.append(UIImage(cgImage: frame))
            delays.append(centiseconds(delay(source, at: index)))
        }
        guard frames.count > 1 else { return UIImage(data: data) }
        return animatedImage(frames, delays: delays)
    }

    /// A GIF's signature, `GIF87a` or `GIF89a`.
    package static func isGIF(_ data: Data) -> Bool {
        data.starts(with: [0x47, 0x49, 0x46, 0x38])   // "GIF8"
    }

    /// Bytes the image holds decoded — every distinct frame, so an animated image's cache cost
    /// is not one frame's.
    package static func cost(of image: UIImage) -> Int {
        guard let frames = image.images, !frames.isEmpty else {
            return image.cgImage.map { $0.bytesPerRow * $0.height } ?? 0
        }
        var seen = Set<ObjectIdentifier>()
        var bytes = 0
        for frame in frames {
            guard let cg = frame.cgImage, seen.insert(ObjectIdentifier(cg)).inserted else { continue }
            bytes += cg.bytesPerRow * cg.height
        }
        return bytes
    }

    /// The frames on an even timeline of the delays' common unit, so each keeps its own length.
    static func animatedImage(_ frames: [UIImage], delays: [Int]) -> UIImage? {
        let total = delays.reduce(0, +)
        let unit = delays.reduce(0, gcd)
        let duration = TimeInterval(total) / 100
        guard total / unit <= maximumTimelineLength else {
            return UIImage.animatedImage(with: frames, duration: duration)
        }
        var timeline: [UIImage] = []
        timeline.reserveCapacity(total / unit)
        for (frame, delay) in zip(frames, delays) {
            timeline.append(contentsOf: repeatElement(frame, count: delay / unit))
        }
        return UIImage.animatedImage(with: timeline, duration: duration)
    }

    /// The frame's delay in seconds, with the browsers' minimum applied.
    static func delay(_ source: CGImageSource, at index: Int) -> TimeInterval {
        let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
        let gif = properties?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
        let delay = (gif?[kCGImagePropertyGIFUnclampedDelayTime] as? TimeInterval)
            ?? (gif?[kCGImagePropertyGIFDelayTime] as? TimeInterval) ?? 0
        return delay < minimumFrameDelay ? defaultFrameDelay : delay
    }

    /// Seconds to the GIF's unit, at least one.
    static func centiseconds(_ seconds: TimeInterval) -> Int {
        max(Int((seconds * 100).rounded()), 1)
    }

    /// What decoding every frame would hold, read from the header before decoding any.
    static func decodedBytes(_ source: CGImageSource, count: Int) -> Int {
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let width = properties?[kCGImagePropertyPixelWidth] as? Int ?? 0
        let height = properties?[kCGImagePropertyPixelHeight] as? Int ?? 0
        return width * height * 4 * count
    }

    private static func gcd(_ a: Int, _ b: Int) -> Int {
        b == 0 ? a : gcd(b, a % b)
    }
}

extension UIImage {
    /// The image to show: its first frame when Reduce Motion is on and it animates, else itself.
    package func respectingReduceMotion(_ reduceMotion: Bool) -> UIImage {
        reduceMotion ? (images?.first ?? self) : self
    }

    /// The still picture of this image — the first frame of an animated one.
    package var stillFrame: UIImage { images?.first ?? self }
}

extension ChatAttachment {
    /// A GIF by its MIME type, extension or file name — `ConversationMapper.isGIF`'s question, asked
    /// of the mapped attachment. A GIF's bubble loads the file before the thumbnail: the Thumbnail
    /// Generation extension's thumbnails are still PNGs.
    package var isGIF: Bool {
        mimeType.lowercased() == "image/gif" || fileExtension.lowercased() == "gif"
            || fileName.lowercased().hasSuffix(".gif") || url?.pathExtension.lowercased() == "gif"
    }
}
