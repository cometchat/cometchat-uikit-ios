import Foundation
import Observation

/// The sticker keyboard's state — Android's `CometChatStickerKeyboardViewModel`
/// (`chatuikit-core/…/viewmodel/CometChatStickerKeyboardViewModel.kt:25-156`),
/// shared by both toolkits. `open`, as the view model is.
///
/// Android's `StateFlow`s are `@Observable` properties: ``uiState``,
/// ``stickerSets``, ``selectedSetIndex`` and ``currentStickers``.
///
/// ## Where it differs from the view model
///
/// The view model fetches in its `init` (`:65-67`); the store fetches on
/// ``start()``, so that a ``init(seeded:stickerSets:selectedSetIndex:)`` store can
/// exist with no session and stay as it was built (android-bugs.md D-4). Nothing is
/// cached beyond these properties (`:42-43`).
@MainActor
@Observable
open class CometChatStickerKeyboardStore {

    // MARK: - Published state

    /// `loading` until the first fetch finishes (`:36`).
    public private(set) var uiState: StickerKeyboardUIState = .loading
    /// Every set, in the order the fetch produced them (`:42`).
    public private(set) var stickerSets: [StickerSet] = []
    /// The index of the selected set in ``stickerSets`` (`:46`).
    public private(set) var selectedSetIndex = 0
    /// The selected set's stickers (`:50`).
    public private(set) var currentStickers: [Sticker] = []

    /// Called by ``onStickerClicked(_:)`` (`:56`).
    @ObservationIgnored
    public var onStickerClick: ((Sticker) -> Void)?

    // MARK: - Internals

    @ObservationIgnored private let getStickersUseCase: GetStickersUseCase
    /// Drops a fetch requested while one is in flight (`:61`, `:81`).
    @ObservationIgnored private var isFetching = false
    @ObservationIgnored private var hasStarted = false
    @ObservationIgnored private var isSeeded = false
    /// The fetch in flight, so a test can await it.
    @ObservationIgnored private(set) var fetchTask: Task<Void, Never>?

    /// Creates a store that fetches through `getStickersUseCase` — Android's view
    /// model constructor (`:25-27`).
    public init(getStickersUseCase: GetStickersUseCase) {
        self.getStickersUseCase = getStickersUseCase
    }

    /// The Kit's own chain — the stickers extension through the SDK — which
    /// Android's `CometChatStickerKeyboardViewModelFactory` builds by default.
    public convenience init() {
        self.init(getStickersUseCase: GetStickersUseCase(
            repository: StickerRepositoryImpl(dataSource: SDKStickerDataSource())))
    }

    /// A store pinned to a fixed state, with no session and no network.
    ///
    /// ``start()``, ``fetchStickers()`` and ``retry()`` do nothing on it; left able
    /// to fetch, it would fail with no session and replace the fixture with an
    /// error a frame after rendering it. ``selectStickerSet(_:)`` and
    /// ``onStickerClicked(_:)`` still work — they touch no data source.
    ///
    /// - Parameter selectedSetIndex: selected when in range of `stickerSets`;
    ///   ``currentStickers`` is that set's stickers.
    public convenience init(seeded uiState: StickerKeyboardUIState,
                            stickerSets: [StickerSet] = [],
                            selectedSetIndex: Int = 0) {
        self.init(getStickersUseCase: GetStickersUseCase(repository: SeededStickerRepository()))
        self.isSeeded = true
        self.uiState = uiState
        self.stickerSets = stickerSets
        if stickerSets.indices.contains(selectedSetIndex) {
            self.selectedSetIndex = selectedSetIndex
            self.currentStickers = stickerSets[selectedSetIndex].stickers
        }
    }

    // MARK: - Lifecycle

    /// Starts the first fetch. Idempotent: safe from `.task`, which re-runs.
    public func start() {
        guard !isSeeded, !hasStarted else { return }
        hasStarted = true
        fetchStickers()
    }

    // MARK: - Public API

    /// Fetches the sticker sets (`:79-97`). Shows `loading`, then `content`,
    /// `empty` or `error`. Ignored while a fetch is in flight.
    public func fetchStickers() {
        guard !isSeeded else { return }
        if isFetching { return }

        isFetching = true
        uiState = .loading

        fetchTask = Task { [weak self, getStickersUseCase] in
            let result = await getStickersUseCase()
            guard let self else { return }
            switch result {
            case .success(let sets): self.handleFetchSuccess(sets)
            case .failure(let error): self.handleFetchError(error)
            }
            self.isFetching = false
        }
    }

    /// Selects the set at `index` (`:105-111`). Out of range is ignored.
    public func selectStickerSet(_ index: Int) {
        let sets = stickerSets
        if index < 0 || index >= sets.count { return }

        selectedSetIndex = index
        currentStickers = sets[index].stickers
    }

    /// Fetches again after an error (`:117-119`).
    public func retry() {
        fetchStickers()
    }

    /// Reports a tapped sticker to ``onStickerClick`` (`:127-129`).
    public func onStickerClicked(_ sticker: Sticker) {
        onStickerClick?(sticker)
    }

    // MARK: - Results

    /// `:136-148`. An empty result leaves ``selectedSetIndex`` where it was, as on
    /// Android.
    private func handleFetchSuccess(_ sets: [StickerSet]) {
        stickerSets = sets

        if sets.isEmpty {
            uiState = .empty
            currentStickers = []
        } else {
            uiState = .content
            selectedSetIndex = 0
            currentStickers = sets[0].stickers
        }
        CometChatLog.emit(.info, .data, "sticker sets loaded", [.count(sets.count)])
    }

    /// `:153-155`.
    private func handleFetchError(_ error: CometChatError) {
        uiState = .error(error)
        CometChatLog.emit(.error, .data, "sticker fetch failed", [.errorCode(error.code)])
    }
}

/// The seeded store's repository. Never called: a seeded store does not fetch.
private struct SeededStickerRepository: StickerRepository {
    func getStickers() async -> Result<[StickerSet], CometChatError> { .success([]) }
}
