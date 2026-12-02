import Foundation
import Observation

/// The create-poll form's state and its extension call — a port of Android's
/// `CometChatCreatePollViewModel` (`chatuikit-core/…/viewmodel/CometChatCreatePollViewModel.kt`).
///
/// **Used by nothing in the Kit, as on Android.** Neither toolkit's create-poll
/// form has a store: each keeps its rows itself and hands them to the composer,
/// whose store makes the call. Android's view model is public and unused
/// (android-bugs.md #41); it is ported so an integrator building their own form
/// has it (createpoll.md §2.2). Behaviour is Android's line for line, including:
///
/// * `addOption()` has **no cap** — the forms' 12-row limit is theirs, not this.
/// * `isFormValid()` accepts **any** two non-blank options, where the Compose
///   form demands rows 0 and 1 (android-bugs.md #36).
/// * The payload is **untrimmed** — question and options as typed; only blank
///   options are dropped.
/// * **No reset after success** — the form keeps its values until `reset()`.
///
/// Android's `CometChatCreatePollViewModelFactory` is not carried: ``init()`` is
/// its default wiring, ``init(createPollUseCase:)`` its injection point.
///
/// `open`, as the view model is (`open public class`, VM:24); its members are
/// not, as Kotlin's are final by default.
@MainActor
@Observable
open class CometChatCreatePollStore {

    // MARK: - Published state

    /// Where the submission is — idle, submitting, succeeded or failed
    /// (`uiState`, VM:35-36).
    public private(set) var uiState: CreatePollUIState = .idle
    /// The poll question, as typed (`question`, VM:41-42).
    public private(set) var question: String = ""
    /// The answer rows, as typed, blanks included (`options`, VM:45-46) —
    /// starts with two empty rows.
    public private(set) var options: [String] = ["", ""]

    // MARK: - Callbacks

    /// Fired after the poll is created (VM:51).
    public var onPollCreated: (() -> Void)?
    /// Fired when creation fails (VM:54).
    public var onError: ((CometChatError) -> Void)?

    // MARK: - Internals

    @ObservationIgnored private let createPollUseCase: CreatePollUseCase
    @ObservationIgnored private var isSeeded = false
    /// The in-flight call — Android's `viewModelScope.launch`. Kept so tests can
    /// await it; nothing else reads it.
    @ObservationIgnored private(set) var creation: Task<Void, Never>?

    /// Creates a store that makes its call through `createPollUseCase`.
    ///
    /// - Parameter createPollUseCase: the use case the call goes through
    ///   (Android's constructor, VM:24-26).
    public init(createPollUseCase: CreatePollUseCase) {
        self.createPollUseCase = createPollUseCase
    }

    /// Android's factory wiring (`CometChatCreatePollViewModelFactory.kt:18-35`):
    /// the SDK data source behind ``PollRepositoryImpl``.
    public convenience init() {
        self.init(createPollUseCase: CreatePollUseCase(
            repository: PollRepositoryImpl(dataSource: PollDataSourceImpl())))
    }

    /// A store pinned to fixed values, with no network: ``createPoll(receiverId:receiverType:quotedMessageId:)``
    /// is a no-op (the repo's store rule — a seeded store is inert). The form
    /// mutators still work, as they touch nothing but local values.
    public convenience init(seeded uiState: CreatePollUIState,
                            question: String = "",
                            options: [String] = ["", ""]) {
        self.init()
        self.uiState = uiState
        self.question = question
        self.options = options
        self.isSeeded = true
    }

    // MARK: - Form

    /// Sets the question, as typed — not trimmed (VM:63-65).
    public func setQuestion(_ question: String) {
        self.question = question
    }

    /// Replaces the option at `index`; an index out of range is ignored (VM:73-79).
    public func updateOption(at index: Int, value: String) {
        guard options.indices.contains(index) else { return }
        options[index] = value
    }

    /// Appends an empty option. **No cap** (VM:84-88).
    public func addOption() {
        options.append("")
    }

    /// Removes the option at `index`, only while there are more than two and
    /// `index` is in range (VM:96-102).
    public func removeOption(at index: Int) {
        guard options.count > 2, options.indices.contains(index) else { return }
        options.remove(at: index)
    }

    /// A non-blank question and **any** two non-blank options (VM:110-114).
    public func isFormValid() -> Bool {
        !Self.isBlank(question) && options.filter { !Self.isBlank($0) }.count >= 2
    }

    // MARK: - Submit

    /// Creates the poll from the current values (VM:123-154).
    ///
    /// Does nothing when the form is invalid or a call is already in flight.
    /// Otherwise moves to `.submitting` at once and makes the call with the
    /// question as typed and the non-blank options as typed. Success → `.success`
    /// and ``onPollCreated``; failure → `.error` and ``onError`` — an error that
    /// is not a ``CometChatError`` becomes `ERR_POLL_CREATION`. The form is not
    /// reset either way.
    ///
    /// - Parameters:
    ///   - receiverId: a user's uid or a group's guid.
    ///   - receiverType: `"user"` or `"group"`.
    ///   - quotedMessageId: the message being replied to; the SDK data source
    ///     sends it only when > -1.
    public func createPoll(receiverId: String,
                           receiverType: String,
                           quotedMessageId: Int? = nil) {
        guard !isSeeded else { return }
        guard isFormValid() else { return }
        guard uiState != .submitting else { return }

        uiState = .submitting

        let question = question
        let options = options.filter { !Self.isBlank($0) }
        let useCase = createPollUseCase
        creation = Task { [weak self] in
            do {
                try await useCase(question: question,
                                  options: options,
                                  receiverId: receiverId,
                                  receiverType: receiverType,
                                  quotedMessageId: quotedMessageId)
                guard let self else { return }
                self.uiState = .success
                CometChatLog.emit(.info, .data, "poll created", [.count(options.count)])
                self.onPollCreated?()
            } catch {
                guard let self else { return }
                let mapped = error as? CometChatError
                    ?? CometChatError(code: "ERR_POLL_CREATION",
                                      message: (error as? LocalizedError)?.errorDescription
                                        ?? "Unknown error")
                self.uiState = .error(mapped)
                CometChatLog.emit(.error, .data, "poll creation failed", [.errorCode(mapped.code)])
                self.onError?(mapped)
            }
        }
    }

    // MARK: - Reset

    /// Empties the form and returns to `.idle` (VM:159-163).
    public func reset() {
        question = ""
        options = ["", ""]
        uiState = .idle
    }

    /// `.error` → `.idle`; any other state is left alone (VM:168-172).
    public func dismissError() {
        if case .error = uiState {
            uiState = .idle
        }
    }

    // MARK: - Helpers

    /// Kotlin's `isBlank()`: empty, or whitespace only.
    nonisolated static func isBlank(_ text: String) -> Bool {
        text.allSatisfy(\.isWhitespace)
    }
}
