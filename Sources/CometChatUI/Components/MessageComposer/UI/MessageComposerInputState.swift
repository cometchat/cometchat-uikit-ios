import Foundation
import Observation

/// The composer's input — what Compose's composable `remember`s for itself: the
/// ``SegmentComposerController`` (MC:658), the version counters that make SwiftUI
/// re-read it (MC:660-662), and the ``ComposeComposerInputController`` handed to a
/// custom toolbar button (MC:666-668).
///
/// The pure composer owns one unless it is given one. The connected layer gives it
/// one, because the send lives there: it reads ``textToSend`` — the markdown with its
/// mentions replaced (MC:2094-2102) — runs ``effectiveTextFormatters``'
/// `handlePreMessageSend` on the message, and calls ``clear()`` after handing it off
/// (MC:2083-2148, plan D10).
///
/// It also holds what Compose remembers for mentions (MC:563-572): the inserted mentions,
/// the mention being typed, the suggestion list's rows and the mention-limit info row.
///
/// The segment and editor controllers are Core's plain reference types, as on
/// Android; this object is what SwiftUI observes. Anything that changes them from
/// outside the text view — a clear, `ComposeMessage` text, a toolbar button — goes
/// through here or ends with ``noteChanged()``, so the text view re-reads them.
@MainActor
@Observable
public final class MessageComposerInputState {

    /// The composer's segments: rich-text segments and code blocks (plan §3.2).
    public let segmentController: SegmentComposerController

    /// Bumped whenever the segments or an editor changed. Reading it subscribes a view.
    public private(set) var version = 0

    @ObservationIgnored private var listenerProxy: SegmentsListenerProxy?
    @ObservationIgnored private var _inputController: ComposeComposerInputController?

    // MARK: Mentions — Compose's remembered mention state (MC:563-572)

    /// The mentions inserted so far (MC:564). Its positions are the focused segment's.
    public let mentionInsertionState = ComposeMentionInsertionState()
    /// The mention being typed, if any, and its formatter (MC:565).
    public internal(set) var mentionDetectionState: ComposeMentionState = .inactive
    /// Compose's `showSuggestionList` (MC:566): on while a mention is detected.
    public internal(set) var showSuggestionList = false
    /// The rows the list shows — copied from the active formatter while a mention is being
    /// typed (MC:567, 603-625).
    public internal(set) var suggestionItems: [SuggestionItem] = []
    /// The active formatter's loading flag, copied as the rows are (MC:568).
    public internal(set) var isLoadingSuggestions = false
    /// The active formatter's info text — the mention-limit message (MC:569).
    public internal(set) var mentionInfoMessage = ""
    /// The active formatter's info visibility (MC:570). Copied only while a mention is
    /// being typed, and not reset by ``clear()`` (android-bugs #7, #79).
    public internal(set) var showMentionInfo = false
    /// Bumped when mentions are inserted, so the text view restyles them (MC:572).
    public internal(set) var mentionVersion = 0

    /// Compose's `effectiveTextFormatters` (MC:575-581), remembered on the formatters'
    /// identities and `disableMentions`; set by the composer as it renders.
    @ObservationIgnored var formatterMemo: FormatterMemo?
    /// The text and caret of the value change being handled, for mention detection once the
    /// composer knows no fence converted it (MC:2492-2519).
    @ObservationIgnored var stagedMentionInput: (text: String, cursor: Int)?

    /// Creates the state over `segmentController` — by default a new one with one empty
    /// segment — and listens to it.
    public init(segmentController: SegmentComposerController = SegmentComposerController()) {
        self.segmentController = segmentController
        let proxy = SegmentsListenerProxy()
        proxy.state = self
        listenerProxy = proxy
        segmentController.setListener(proxy)
    }

    /// A state whose first segment holds `text`, typed through the editor itself — how
    /// the storybook and tests build a draft, so it cannot hold a state the editor would
    /// not produce.
    public convenience init(text: String) {
        self.init()
        setComposeText(text)
    }

    /// The facade a custom `trailingToolbarContent` receives.
    public var inputController: ComposeComposerInputController {
        if let c = _inputController { return c }
        let insertion = mentionInsertionState
        let c = ComposeComposerInputController(
            segmentController: segmentController,
            // Compose hands the facade the mention state whatever `disableMentions` says (MC:666-668).
            mentionRanges: { ComposeComposerInputController.mentionRanges(of: insertion) }
        ) { [weak self] in
            self?.noteChanged()
        }
        _inputController = c
        return c
    }

    /// True if any rich-text segment has non-blank text, or any code block exists
    /// (`SegmentComposerController.hasContent`). Observed through ``version``.
    public var hasContent: Bool {
        _ = version
        return segmentController.hasContent
    }

    /// Compose's `onClear` after a send (MC:1710-1720): one empty segment, marked for focus;
    /// no mentions; the list hidden and no mention being typed; every formatter's selection
    /// emptied. The info row is **not** reset — Compose's clear leaves `showMentionInfo`
    /// alone (android-bugs #7).
    public func clear() {
        segmentController.clear()
        mentionInsertionState.clear()
        mentionVersion = 0
        showSuggestionList = false
        suggestionItems = []
        mentionDetectionState = .inactive
        for formatter in effectiveTextFormatters { formatter.setSelectedList([]) }
        noteChanged()
    }

    /// Resets the segments alone — Compose's edit-preview close, which calls
    /// `segmentController.clear()` and nothing else (MC:1254-1256). Unlike ``clear()``,
    /// the post-send clear, this must never grow the mention reset: Android leaves the
    /// mention state of an abandoned edit in place (android-bugs #60).
    public func clearSegments() {
        segmentController.clear()
        noteChanged()
    }

    /// Writes `text` into the first segment — Compose's handling of the store's compose
    /// text (`ComposeMessage`, MC:685-693): `onTextChanged(text, length, length)` on
    /// the first segment, if it is a rich-text one. Empty text does nothing, as there.
    public func setComposeText(_ text: String) {
        guard !text.isEmpty,
              let first = segmentController.segments.first as? ComposerSegment.Normal else { return }
        let length = (text as NSString).length
        first.controller.onTextChanged(text, length, length)
        noteChanged()
    }

    /// Call after changing a controller from outside the text view.
    public func noteChanged() {
        version &+= 1
    }
}

/// Android holds the segment listener strongly; a proxy with a weak back-reference
/// keeps that from becoming a retain cycle.
private final class SegmentsListenerProxy: SegmentComposerController.Listener {
    weak var state: MessageComposerInputState?
    func onSegmentsChanged() {
        let target = state          // a main-actor class: Sendable, unlike this proxy
        MainActor.assumeIsolated { target?.noteChanged() }
    }
}
