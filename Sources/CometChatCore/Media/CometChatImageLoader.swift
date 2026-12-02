import UIKit

/// The shared image cache — used by **both** toolkits (master §5.7).
///
/// Lives in Core rather than either UI layer so a user moving between a SwiftUI
/// screen and a UIKit screen reuses one cache instead of downloading every
/// avatar twice.
///
/// Tradeoff recorded: Core imports `UIKit` for `UIImage`. Acceptable for an
/// iOS-only package and it avoids duplicating the cache; it does mean Core is not
/// portable to macOS/watchOS unchanged.
///
/// Originally L2's half of the media subsystem (master plan §4.2).
///
/// L1 declares `ImageSource` and renders none/loading/loaded/failed; it never
/// fetches. This is the concrete loader, and without it the Kit's default is
/// `NoImageSource` — which returns `nil` for every URL, so **every avatar in a
/// real app falls back to initials**. That is what shipped until now.
///
/// ## Why not `AsyncImage`
///
/// `AsyncImage` has no cache. In a conversation list the same avatar appears in
/// a row that is scrolled off and back on constantly, and each reappearance is a
/// fresh request — visible flicker plus real bandwidth.
///
/// Two caches, doing different jobs: `URLCache` (via `URLSession`) honours HTTP
/// caching headers and avoids the network; `NSCache` holds *decoded* images and
/// avoids re-decoding, which is the expensive part at scroll time. `NSCache`
/// also evicts under memory pressure on its own.
/// `@unchecked` covers `NSCache` only: Apple documents it as thread-safe — you
/// can read and write from any thread without external locking — but it carries
/// no `Sendable` annotation. Every other stored property here is immutable, and
/// the in-flight table is an `actor`.
public final class CometChatImageLoader: @unchecked Sendable {

    /// Shared by default so the cache is actually shared — a per-component
    /// loader would re-download the same avatar for each screen.
    public static let shared = CometChatImageLoader()

    /// Decoded images, one entry per URL. ``image(for:)`` caches what `UIImage(data:)` decodes — one
    /// frame, even of a GIF — and ``animatedImage(for:)`` upgrades a GIF's entry to every frame
    /// (``AnimatedImageDecoder``). An upgraded entry serves stills too, as its first frame.
    private let cache = NSCache<NSURL, CacheEntry>()
    private let session: URLSession
    private let coalescer = RequestCoalescer()
    /// The most one animated GIF's frames may hold decoded — half the cache, so one GIF can never
    /// empty it. A GIF over it decodes to its first frame, as every GIF did before ENG-57503.
    private let animationBudget: Int

    public init(memoryLimitBytes: Int = 64 * 1024 * 1024,
                session: URLSession = .shared) {
        self.session = session
        cache.totalCostLimit = memoryLimitBytes
        animationBudget = memoryLimitBytes / 2
    }

    /// The image at `url`, still, decoded and cached as before ENG-57503: `UIImage(data:)`, one
    /// frame of a GIF at one frame's cost — an avatar, a thumbnail, a link preview never decode
    /// the frames they would not show.
    public func image(for url: URL) async -> UIImage? {
        // A `file://` URL — the composer's staged copy — is read from disk and decoded
        // off the main thread, with no HTTP status to check and no caching: the file is
        // local, may be replaced, and is shown once (imageviewer.md §3.4; v5 read it
        // with `UIImage(contentsOfFile:)`, V5M:564-570).
        if url.isFileURL { return await Self.decodeFile(at: url, budget: nil) }
        if let hit = cache.object(forKey: url as NSURL) { return hit.image.stillFrame }
        return await load(url, animated: false)?.image.stillFrame
    }

    /// The image at `url` with every frame when it is an animated GIF (``AnimatedImageDecoder``),
    /// else the same still as ``image(for:)`` — for the surfaces that play it: the image and sticker
    /// bubbles and the full-screen viewers. A GIF ``image(for:)`` cached as a still is fetched and
    /// decoded again, with its frames (`URLSession`'s cache usually answers the fetch).
    package func animatedImage(for url: URL) async -> UIImage? {
        if url.isFileURL { return await Self.decodeFile(at: url, budget: animationBudget) }
        if let hit = cache.object(forKey: url as NSURL), !hit.mayAnimate { return hit.image }
        return await load(url, animated: true)?.image
    }

    /// The cache cost of `url`'s entry, `nil` when there is none — for the tests.
    package func cacheCost(for url: URL) -> Int? {
        cache.object(forKey: url as NSURL)?.cost
    }

    /// Fetches and decodes `url` once per kind of load — still or animated — and caches the result.
    private func load(_ url: URL, animated: Bool) async -> CacheEntry? {
        // A group avatar can be requested by several visible rows in the same
        // frame. Without coalescing that is N identical downloads.
        guard let entry = await coalescer.entry(for: LoadKey(url: url, animated: animated), load: { [session, animationBudget] in
            guard let (data, response) = try? await session.data(from: url) else { return nil }
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode)
            else { return nil }
            if animated {
                return AnimatedImageDecoder.image(from: data, budget: animationBudget).map { CacheEntry($0, mayAnimate: false) }
            }
            return UIImage(data: data).map { CacheEntry($0, mayAnimate: AnimatedImageDecoder.isGIF(data)) }
        }) else { return nil }

        // A still decode that finishes after the frames' never replaces them.
        if !animated, let existing = cache.object(forKey: url as NSURL), !existing.mayAnimate { return existing }
        // Cost in bytes so the limit means something; `count` would treat a
        // thumbnail and a full-size photo as equal — nor one GIF frame as the whole GIF.
        cache.setObject(entry, forKey: url as NSURL, cost: entry.cost)
        return entry
    }

    /// Reads and decodes a local file on a background executor: with every frame of an animated
    /// GIF within `budget`, or — `nil` — exactly as before, `UIImage(data:)`.
    private static func decodeFile(at url: URL, budget: Int?) async -> UIImage? {
        await Task.detached(priority: .userInitiated) {
            guard let data = try? Data(contentsOf: url) else { return nil }
            guard let budget else { return UIImage(data: data) }
            return AnimatedImageDecoder.image(from: data, budget: budget)
        }.value
    }
}

/// One cached decode.
private final class CacheEntry: Sendable {
    let image: UIImage
    /// A still decoded from GIF data: ``CometChatImageLoader/animatedImage(for:)`` decodes it
    /// again with its frames.
    let mayAnimate: Bool
    /// Bytes held decoded — every distinct frame (``AnimatedImageDecoder/cost(of:)``).
    let cost: Int

    init(_ image: UIImage, mayAnimate: Bool) {
        self.image = image
        self.mayAnimate = mayAnimate
        cost = AnimatedImageDecoder.cost(of: image)
    }
}

/// What one load fetches: a URL, decoded still or with its frames.
private struct LoadKey: Hashable {
    let url: URL
    let animated: Bool
}

/// A loader that can also answer every frame of an animated image. The UIKit viewer takes any
/// image loader (a test's stub too) and asks for the frames only of one that has them.
package protocol AnimatedImageLoading: Sendable {
    func animatedImage(for url: URL) async -> UIImage?
}

extension CometChatImageLoader: AnimatedImageLoading {}

/// Collapses concurrent loads of the same URL, of the same kind, into one download.
private actor RequestCoalescer {
    private var inFlight: [LoadKey: Task<CacheEntry?, Never>] = [:]

    func entry(for key: LoadKey, load: @escaping @Sendable () async -> CacheEntry?) async -> CacheEntry? {
        if let existing = inFlight[key] { return await existing.value }

        let task = Task { await load() }
        inFlight[key] = task
        let result = await task.value
        inFlight[key] = nil
        return result
    }
}
