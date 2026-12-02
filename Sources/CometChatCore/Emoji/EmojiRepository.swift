import Foundation

/// The emoji keyboard's data contract — Android's `EmojiRepository.loadAndSaveEmojis` +
/// `getEmojiCategories` (`chatuikit-kotlin/…/emojikeyboard/model/EmojiRepository.kt:43-65`)
/// as one async call. Implement it to supply another set of emojis.
public protocol EmojiRepository: Sendable {
    /// Every category, in order. Throws when the data cannot be read; the store treats that
    /// as "no categories" and shows a blank keyboard (EK16).
    func loadCategories() async throws -> [ChatEmojiCategory]
}

/// The bundled `emoji.json` — Android's file, byte-for-byte (8 categories, 1 570 emojis) —
/// parsed once per process.
///
/// The first caller starts the parse off the main thread; every later caller, including one
/// that arrives while the parse is in flight, awaits the same task. Android's cache has no
/// in-flight guard, so two cold calls parse twice; coalescing changes nothing observable
/// (android-bugs.md EK15, not reproducible).
public final class BundledEmojiRepository: EmojiRepository, @unchecked Sendable {

    /// The process-wide instance every keyboard uses by default.
    public static let shared = BundledEmojiRepository()

    private let lock = NSLock()
    private var task: Task<[ChatEmojiCategory], Error>?
    private let url: URL?

    /// A repository with its own cache over the bundled file — for tests; the Kit uses
    /// ``shared``.
    public convenience init() {
        self.init(url: CometChatAsset.bundle.url(forResource: "emoji", withExtension: "json"))
    }

    /// A repository over the file at `url` — internal, for the decode and failure tests.
    init(url: URL?) {
        self.url = url
    }

    /// The categories, parsed on first call and cached for the life of the process.
    public func loadCategories() async throws -> [ChatEmojiCategory] {
        let task = lock.withLock { () -> Task<[ChatEmojiCategory], Error> in
            if let task = self.task { return task }
            let url = self.url
            let task = Task.detached(priority: .utility) { try Self.decode(url) }
            self.task = task
            return task
        }
        return try await task.value
    }

    /// The parse itself: `{"emojiCategory": [...]}`, the root Android reads.
    static func decode(_ url: URL?) throws -> [ChatEmojiCategory] {
        guard let url else { throw CocoaError(.fileNoSuchFile) }
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(Root.self, from: data).emojiCategory
    }

    private struct Root: Decodable {
        let emojiCategory: [ChatEmojiCategory]
    }
}
