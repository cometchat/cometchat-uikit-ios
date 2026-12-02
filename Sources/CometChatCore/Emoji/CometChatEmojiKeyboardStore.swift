import Foundation
import Observation

/// The emoji keyboard's state, shared by both toolkits.
///
/// Android has **no view model** for the keyboard: the parsed file lives in the
/// `EmojiRepository` cache and the selected tab in each toolkit's view
/// (`EmojiKeyBoardView.kt:106-130`; Compose `CometChatEmojiKeyboard.kt:83-102`). The store holds
/// both, so a seeded keyboard can be rendered with no file and both toolkits read one source.
/// `open` and `@Observable`, as ``CometChatStickerKeyboardStore`` is.
///
/// - No SDK calls, no listeners, no events: the keyboard never reacts to a message itself —
///   the host adds the reaction (`store.addReaction`) and dismisses the keyboard.
/// - A failed parse leaves ``categories`` empty and ``uiState`` `.content`: a blank keyboard,
///   no error state (android-bugs.md EK16, copied).
@MainActor
@Observable
open class CometChatEmojiKeyboardStore {

    // MARK: - Published state

    /// `.loading` until the parse finishes.
    public private(set) var uiState: EmojiKeyboardUIState = .loading
    /// Every category, in file order.
    public private(set) var categories: [ChatEmojiCategory] = []
    /// The highlighted tab — Kotlin's selected tab, Compose's `selectedTabIndex`. Starts at 0.
    public private(set) var selectedCategoryIndex = 0

    /// Called by ``onEmojiClicked(_:)`` — Kotlin's `OnClick.onClick`.
    @ObservationIgnored public var onClick: ((ChatEmoji) -> Void)?
    /// Called by ``onEmojiLongClicked(_:)`` — Kotlin's `OnClick.onLongClick`. Every Kit host
    /// leaves it `nil` (EK12).
    @ObservationIgnored public var onLongClick: ((ChatEmoji) -> Void)?

    // MARK: - Internals

    @ObservationIgnored private let repository: any EmojiRepository
    @ObservationIgnored private var hasStarted = false
    @ObservationIgnored private var isSeeded = false
    /// The parse in flight, so a test can await it.
    @ObservationIgnored private(set) var loadTask: Task<Void, Never>?

    /// A store over `repository` — by default the bundled `emoji.json`, parsed once per process.
    public init(repository: any EmojiRepository = BundledEmojiRepository.shared) {
        self.repository = repository
    }

    /// A store pinned to a fixed state, with no file.
    ///
    /// ``start()`` does nothing on it. ``selectCategory(_:)``,
    /// ``categoryScrolledIntoView(lastVisible:)`` and the two click reporters still work —
    /// they touch no data.
    ///
    /// - Parameter selectedCategoryIndex: selected when in range of `categories`.
    public convenience init(seeded uiState: EmojiKeyboardUIState,
                            categories: [ChatEmojiCategory] = [],
                            selectedCategoryIndex: Int = 0) {
        self.init(repository: SeededEmojiRepository())
        self.isSeeded = true
        self.uiState = uiState
        self.categories = categories
        if categories.indices.contains(selectedCategoryIndex) {
            self.selectedCategoryIndex = selectedCategoryIndex
        }
    }

    // MARK: - Lifecycle

    /// Starts the parse — Android's `loadAndSaveEmojis` on show. Idempotent: safe from `.task`,
    /// which re-runs. A warm cache answers at once, so the keyboard opens full.
    public func start() {
        guard !isSeeded, !hasStarted else { return }
        hasStarted = true
        loadTask = Task { [weak self, repository] in
            let result: [ChatEmojiCategory]
            do {
                result = try await repository.loadCategories()
            } catch {
                CometChatLog.emit(.warning, .data, "emoji parse failed")
                result = []
            }
            guard let self else { return }
            self.categories = result
            self.uiState = .content
            CometChatLog.emit(.info, .data, "emoji categories loaded", [.count(result.count)])
        }
    }

    // MARK: - Tabs

    /// A tab was tapped — Kotlin's `onTabSelected` (`EmojiKeyBoardView.kt:121-126`). Out of
    /// range is ignored. Scrolling the grid is the view's — and the view does not scroll while
    /// the list is flinging (EK14).
    public func selectCategory(_ index: Int) {
        guard categories.indices.contains(index) else { return }
        if selectedCategoryIndex != index { selectedCategoryIndex = index }
    }

    /// The grid scrolled: `index` is the **last** visible category, and its tab is selected —
    /// Kotlin's `findLastVisibleItemPosition` (`EmojiKeyBoardView.kt:112-117`; EK13, copied).
    ///
    /// Reads sensibly because every Android category is taller than the 350 pt grid it scrolls
    /// in (emojikeyboard/CometChatCore.md §8.1). Writes only on change: `@Observable` notifies
    /// on every set, and this runs per scroll frame.
    public func categoryScrolledIntoView(lastVisible index: Int) {
        guard categories.indices.contains(index), selectedCategoryIndex != index else { return }
        selectedCategoryIndex = index
    }

    // MARK: - Clicks

    /// A cell was tapped: reports it to ``onClick``. Nothing else — the keyboard neither closes
    /// nor reacts; the host does both.
    public func onEmojiClicked(_ emoji: ChatEmoji) {
        onClick?(emoji)
    }

    /// A cell was long-pressed: reports it to ``onLongClick``.
    public func onEmojiLongClicked(_ emoji: ChatEmoji) {
        onLongClick?(emoji)
    }
}

/// The seeded store's repository. Never called: a seeded store does not load.
private struct SeededEmojiRepository: EmojiRepository {
    func loadCategories() async throws -> [ChatEmojiCategory] { [] }
}
