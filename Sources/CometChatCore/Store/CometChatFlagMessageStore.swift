import Foundation
import Observation

/// The flag-message dialog's state, shared by both toolkits (report/CometChatCore.md §3).
///
/// **Android has no view model for the dialog.** The Kotlin dialog owns its chips and its text;
/// the submit belongs to the list's view model, which the Kit's ``MessageListStore`` already
/// carries (`flagState`, `flagMessage`, `resetFlagState`). So this store always owns the reasons,
/// the selection and the remark, and owns the submit only when no list hosts the dialog
/// (RP-D9) — the stand-alone case, the Storybook and the docs' preview recipe.
///
/// `open`, as every Android view model is.
///
/// ## Android's behaviour, bugs included
///
/// - **No cache, no loading state** (B-1, B-4): ``start()`` fetches once per store; a failed
///   fetch leaves no reasons and Report never enables.
/// - **Report is accepted while a submit is in flight** (B-2): a second ``report()`` sends a
///   second flag.
/// - **No realtime layer**: no SDK listener, nothing on the event bus.
@MainActor
@Observable
open class CometChatFlagMessageStore {

    // MARK: - Published state

    /// The message being reported — the Kotlin dialog's constructor argument (KD `:39`).
    public let messageID: Int
    /// The reasons fetch: `loading` until `getFlagReasons` answers.
    public private(set) var reasonsState: FlagMessageReasonsState = .loading
    /// The reasons, in the server's order; `[]` until they land and after a failure.
    public private(set) var reasons: [FlagReasonItem] = []
    /// The selected reason's id — single-select (KD `:337-350`).
    public private(set) var selectedReasonID: String?
    /// The remark, verbatim — no limit, no trimming (B-8).
    public var remark: String = ""
    /// The stand-alone submit's state — the list's `MessageFlagState` (VM `:348`).
    public private(set) var flagState: MessageFlagState = .idle
    /// Report is enabled exactly when a reason is selected (CD `:153`; KD `:349`).
    public var isReportEnabled: Bool { selectedReasonID != nil }

    // MARK: - Internals

    @ObservationIgnored private let repository: any FlagMessageRepository
    @ObservationIgnored private var isFetching = false
    @ObservationIgnored private var isSeeded = false
    /// The fetch in flight, so a test can await it.
    @ObservationIgnored private(set) var fetchTask: Task<Void, Never>?
    /// The last submit in flight, so a test can await it.
    @ObservationIgnored private(set) var reportTask: Task<Void, Never>?

    /// Creates a store for `messageID`.
    ///
    /// - Parameters:
    ///   - reasons: non-`nil` preloads the store — `reasonsState` is `.loaded` and ``start()``
    ///     fetches nothing (Compose's `flagReasons`, CD `:102`).
    ///   - repository: the data seam; the SDK by default.
    public init(messageID: Int, reasons: [FlagReasonItem]? = nil,
                repository: any FlagMessageRepository = SDKFlagMessageRepository()) {
        self.messageID = messageID
        self.repository = repository
        if let reasons {
            self.reasons = reasons
            self.reasonsState = .loaded
        }
    }

    /// A store pinned to a fixed state, with no session and no network.
    ///
    /// ``start()`` and ``report()`` do nothing on it: left able to fetch, it would fail with no
    /// session and replace the fixture a frame after rendering it; left able to submit, the
    /// "Submitting" state would turn into "Error" on its own. ``select(reasonID:)`` and
    /// ``remark`` still work — they touch no data source.
    public convenience init(seeded reasonsState: FlagMessageReasonsState,
                            reasons: [FlagReasonItem] = [],
                            selectedReasonID: String? = nil,
                            remark: String = "",
                            flagState: MessageFlagState = .idle) {
        self.init(messageID: 0, repository: SeededFlagMessageRepository())
        self.isSeeded = true
        self.reasonsState = reasonsState
        self.reasons = reasons
        self.selectedReasonID = selectedReasonID
        self.remark = remark
        self.flagState = flagState
    }

    // MARK: - Lifecycle

    /// Fetches the reasons once. A second call while the fetch is in flight is dropped, and a
    /// call after it answered is a no-op — safe from `.task`, which re-runs. There is no
    /// cache: a new store fetches again (B-4).
    public func start() {
        guard !isSeeded, !isFetching, reasonsState == .loading else { return }
        isFetching = true
        fetchTask = Task { [weak self, repository] in
            do {
                let reasons = try await repository.fetchReasons()
                guard let self else { return }
                self.reasons = reasons
                self.reasonsState = .loaded
                CometChatLog.emit(.info, .data, "flag reasons loaded", [.count(reasons.count)])
            } catch {
                guard let self else { return }
                let failure = MessageListStore.error(error)
                self.reasons = []
                self.reasonsState = .failed(failure)
                CometChatLog.emit(.error, .data, "flag reasons failed", [.errorCode(failure.code)])
            }
            self?.isFetching = false
        }
    }

    // MARK: - Actions

    /// Selects `reasonID`. Single-select: selecting the selected reason keeps it, and an id
    /// that is not one of ``reasons`` is ignored (KD `:337-350`).
    public func select(reasonID: String) {
        guard reasons.contains(where: { $0.id == reasonID }) else { return }
        if selectedReasonID != reasonID { selectedReasonID = reasonID }
    }

    /// Submits the selected reason and the remark. Does nothing without a selection (KD `:245`);
    /// otherwise `flagState` goes `inProgress`, then `success` or `error`. **Accepted while in
    /// flight** — a second call sends a second flag (B-2, copied).
    public func report() {
        guard !isSeeded, let reasonID = selectedReasonID else { return }
        flagState = .inProgress
        let messageID = messageID, remark = remark
        reportTask = Task { [weak self, repository] in
            do {
                try await repository.flagMessage(messageID, reasonID: reasonID, remark: remark)
                self?.flagState = .success
            } catch {
                self?.flagState = .error(MessageListStore.error(error))
            }
        }
    }

    /// Back to `idle` — after a success or an error has been handled (VM `:3085`).
    public func resetFlagState() {
        flagState = .idle
    }
}

/// The seeded store's repository. Never called: a seeded store neither fetches nor submits.
private struct SeededFlagMessageRepository: FlagMessageRepository {
    func fetchReasons() async throws -> [FlagReasonItem] { [] }
    func flagMessage(_ messageID: Int, reasonID: String, remark: String) async throws {}
}
