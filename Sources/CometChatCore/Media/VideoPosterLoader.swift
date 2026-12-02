import UIKit
import AVFoundation

/// Video posters — the first frame a video bubble shows — shared by both toolkits, like
/// ``CometChatImageLoader``.
///
/// Android keeps 50 decoded frames in an LRU (`MultiAttachmentBubbleUtils.kt:559`, `:567`);
/// this keeps 50 in an `NSCache`, and collapses concurrent requests for one URL into one
/// decode. `@unchecked` covers `NSCache` only, which Apple documents as thread-safe.
package final class VideoPosterLoader: @unchecked Sendable {

    public static let shared = VideoPosterLoader()

    /// Android's cache size.
    public static let cacheLimit = 50

    private let cache = NSCache<NSURL, UIImage>()
    private let generate: @Sendable (URL) async -> UIImage?
    private let coalescer = PosterCoalescer()
    /// Lengths, beside the frames — Android keeps both in one entry (`VideoTileMeta`).
    private let durations = NSCache<NSURL, NSNumber>()
    private let measure: @Sendable (URL) async -> TimeInterval?

    /// - Parameters:
    ///   - generate: decodes one frame; the default reads the first frame with
    ///     `AVAssetImageGenerator`, honouring the track's orientation. Tests inject their own.
    ///   - measure: reads the length; the default loads the asset's `duration`.
    public init(generate: @escaping @Sendable (URL) async -> UIImage? = { await VideoPosterLoader.firstFrame(of: $0) },
                measure: @escaping @Sendable (URL) async -> TimeInterval? = { await VideoPosterLoader.length(of: $0) }) {
        self.generate = generate
        self.measure = measure
        cache.countLimit = Self.cacheLimit
        durations.countLimit = Self.cacheLimit
    }

    /// The video's length in seconds, cached like the frames; `nil` when it cannot be read.
    public func duration(for url: URL) async -> TimeInterval? {
        if let hit = durations.object(forKey: url as NSURL) { return hit.doubleValue }
        guard let seconds = await measure(url) else { return nil }
        durations.setObject(NSNumber(value: seconds), forKey: url as NSURL)
        return seconds
    }

    /// The asset's duration, when finite and positive.
    public static func length(of url: URL) async -> TimeInterval? {
        guard let time = try? await AVURLAsset(url: url).load(.duration) else { return nil }
        let seconds = time.seconds
        return seconds.isFinite && seconds > 0 ? seconds : nil
    }

    public func poster(for url: URL) async -> UIImage? {
        if let hit = cache.object(forKey: url as NSURL) { return hit }
        guard let image = await coalescer.poster(for: url, load: { [generate] in await generate(url) })
        else { return nil }
        cache.setObject(image, forKey: url as NSURL)
        return image
    }

    /// The first frame, oriented as the track plays.
    public static func firstFrame(of url: URL) async -> UIImage? {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        guard let (cgImage, _) = try? await generator.image(at: .zero) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

/// Collapses concurrent requests for the same URL into one decode.
private actor PosterCoalescer {
    private var inFlight: [URL: Task<UIImage?, Never>] = [:]

    func poster(for url: URL, load: @escaping @Sendable () async -> UIImage?) async -> UIImage? {
        if let existing = inFlight[url] { return await existing.value }
        let task = Task { await load() }
        inFlight[url] = task
        let image = await task.value
        inFlight[url] = nil
        return image
    }
}
