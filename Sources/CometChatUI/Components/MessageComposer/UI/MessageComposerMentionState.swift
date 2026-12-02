import SwiftUI
import Observation

/// A self-contained mention state for a composer — Compose's public
/// `MessageComposerMentionState` (`messagecomposer/state/MessageComposerMentionState.kt` at
/// ff3d94b42): detection, the suggestion list's visibility and loading, the mention limit and
/// its info message, and the text processed for sending.
///
/// **Compose's own composer does not use it** — `CometChatMessageComposer` keeps the same
/// state in local variables (MC:563-572) — and neither does this module's composer, which
/// keeps it in ``MessageComposerInputState``. It is carried because Compose makes it public
/// (surface.md §2.1). Its behaviour differs from the composer's in the ways Compose's does:
/// it counts the mention limit itself, shows its info message whenever the limit is reached
/// and a mention is being typed, can call the formatter's `onItemClick`, and has no search
/// debounce.
///
/// The info message is hard-coded English in Compose ("users at a time", where the mentions
/// formatter says "times at a time") — copied, as MessageList's L58 does for the formatter.
///
/// Compose also has a second, older class of the same name in `shared/mentions/` with a
/// subset of these members; one Swift module cannot hold both, and this one is the
/// composer package's.
@MainActor
@Observable
public final class MessageComposerMentionState {

    /// Compose `DEFAULT_MENTION_LIMIT`.
    public static let defaultMentionLimit = 10

    @ObservationIgnored private let textFormatters: [any CometChatTextFormatter]
    @ObservationIgnored private let mentionLimit: Int
    @ObservationIgnored private let insertionState = ComposeMentionInsertionState()

    /// The mention being typed, if any, and its formatter.
    public private(set) var mentionDetectionState: ComposeMentionState = .inactive
    /// A search is under way or its rows are shown; off when the mention ends or at the limit.
    public private(set) var isShowingSuggestions = false
    /// The rows last given to ``updateSuggestions(_:)``.
    public private(set) var suggestions: [SuggestionItem] = []
    /// On from a search's start until ``updateSuggestions(_:)``.
    public private(set) var isLoadingSuggestions = false
    /// The text after the tracking character.
    public private(set) var currentQuery = ""
    /// The mention-limit message — hard-coded English; empty until the limit is hit.
    public private(set) var infoMessage = ""
    /// Whether ``infoMessage`` should show.
    public private(set) var isInfoMessageVisible = false
    private var selectedMentionCount = 0

    /// Creates a state over `textFormatters`, which it searches, allowing `mentionLimit`
    /// mentions.
    public init(textFormatters: [any CometChatTextFormatter], mentionLimit: Int = MessageComposerMentionState.defaultMentionLimit) {
        self.textFormatters = textFormatters
        self.mentionLimit = mentionLimit
    }

    // MARK: Derived

    /// True once `mentionLimit` mentions are inserted.
    public var isMentionLimitReached: Bool { selectedMentionCount >= mentionLimit }

    /// Whether to show the list: a mention is being typed, the limit is not reached, and
    /// there are rows or a search is loading.
    public var shouldShowSuggestions: Bool {
        isShowingSuggestions && mentionDetectionState.isActive && !isMentionLimitReached
            && (!suggestions.isEmpty || isLoadingSuggestions)
    }

    /// How many more mentions fit under the limit.
    public var remainingMentions: Int { max(mentionLimit - selectedMentionCount, 0) }

    /// True when at least one mention is inserted.
    public var hasMentions: Bool { selectedMentionCount > 0 }

    // MARK: Methods

    /// Detect, then search the active formatter at once, or hide — showing the limit
    /// message instead when the limit is reached while a mention is being typed. Compose
    /// `onTextFieldValueChange` (`:146-176`), without its `Context`.
    public func onTextFieldValueChange(_ textFieldValue: TextFieldValue) {
        mentionDetectionState = detectMention(text: textFieldValue.text,
                                              cursorPosition: textFieldValue.selectionStart,
                                              textFormatters: textFormatters)
        currentQuery = mentionDetectionState.query
        if mentionDetectionState.isActive && !isMentionLimitReached {
            if let formatter = mentionDetectionState.activeFormatter {
                isShowingSuggestions = true
                isLoadingSuggestions = true
                formatter.search(mentionDetectionState.query)
            }
        } else if isMentionLimitReached && mentionDetectionState.isActive {
            showMentionLimitInfo()
        } else {
            hideSuggestions()
        }
        insertionState.syncWithText(textFieldValue.text)
        updateSelectedMentionCount()
    }

    /// Compose `updateSuggestions`.
    public func updateSuggestions(_ newSuggestions: [SuggestionItem]) {
        suggestions = newSuggestions
        isLoadingSuggestions = false
    }

    /// Insert the pick and reset; at the limit, show the info message and return the value
    /// unchanged. Compose `onSuggestionSelected` (`:198-234`), which calls the formatter's
    /// `onItemClick` (with no user or group) only when given a `Context` — here, only with
    /// `notifyFormatter`, which is off by default as Compose's `context` is `null`.
    public func onSuggestionSelected(_ currentValue: TextFieldValue, _ suggestionItem: SuggestionItem,
                                     mentionStyle: AttributeContainer? = nil,
                                     notifyFormatter: Bool = false) -> TextFieldValue {
        guard let formatter = mentionDetectionState.activeFormatter else { return currentValue }
        if isMentionLimitReached {
            showMentionLimitInfo()
            return currentValue
        }
        let newValue = insertionState.insertMention(currentValue: currentValue,
                                                    mentionState: mentionDetectionState,
                                                    suggestionItem: suggestionItem, formatter: formatter,
                                                    mentionStyle: mentionStyle)
        updateSelectedMentionCount()
        if notifyFormatter { formatter.onItemClick(suggestionItem, user: nil, group: nil) }
        hideSuggestions()
        mentionDetectionState = .inactive
        currentQuery = ""
        return newValue
    }

    /// The processed text for `text`. Compose's `processBeforeSend` also writes it into a
    /// `TextMessage` and runs every formatter's `handlePreMessageSend`; the message is an SDK
    /// type this module cannot name, so the connected layer does that part.
    public func getProcessedText(_ text: String) -> String {
        insertionState.getProcessedText(text)
    }

    /// The suggestion items of the inserted mentions, in insertion order.
    public func getSelectedSuggestionItems() -> [SuggestionItem] {
        insertionState.getSelectedSuggestionItems()
    }

    /// The inserted mentions' positions and items.
    public func getInsertionState() -> ComposeMentionInsertionState { insertionState }

    /// Page the active formatter.
    public func onScrollToBottom() {
        mentionDetectionState.activeFormatter?.onScrollToBottom()
    }

    /// Hides the list and drops its rows; the mention being typed stays detected.
    public func dismissSuggestions() {
        isShowingSuggestions = false
        suggestions = []
        isLoadingSuggestions = false
    }

    /// Forget everything; with `clearFormatterSelections`, also empty every formatter's
    /// selected list — Compose does that only when given a `Context` (`:317-334`).
    public func clear(clearFormatterSelections: Bool = false) {
        insertionState.clear()
        mentionDetectionState = .inactive
        isShowingSuggestions = false
        suggestions = []
        isLoadingSuggestions = false
        currentQuery = ""
        infoMessage = ""
        isInfoMessageVisible = false
        selectedMentionCount = 0
        if clearFormatterSelections {
            for formatter in textFormatters { formatter.setSelectedList([]) }
        }
    }

    /// Hides and empties the mention-limit message.
    public func hideInfoMessage() {
        isInfoMessageVisible = false
        infoMessage = ""
    }

    private func hideSuggestions() {
        isShowingSuggestions = false
        suggestions = []
        isLoadingSuggestions = false
    }

    private func showMentionLimitInfo() {
        infoMessage = "You can mention up to \(mentionLimit) users at a time"
        isInfoMessageVisible = true
        hideSuggestions()
    }

    private func updateSelectedMentionCount() {
        selectedMentionCount = insertionState.getSelectedSuggestionItems().count
    }
}

/// Compose's `rememberMessageComposerMentionState(textFormatters, mentionLimit)` and its
/// `key1` overload (`MessageComposerMentionState.kt:389-426`): one state for the view's life,
/// recreated when the formatters (compared by identity), the limit or the key change.
/// SwiftUI has no `remember`, so this is a property wrapper:
///
/// ```swift
/// @RememberMessageComposerMentionState(textFormatters: formatters) var mentions
/// ```
@MainActor
@propertyWrapper
public struct RememberMessageComposerMentionState: DynamicProperty {

    @State private var holder = Holder()
    private let textFormatters: [any CometChatTextFormatter]
    private let mentionLimit: Int
    private let key: AnyHashable?

    /// Remembers a state for these formatters and limit.
    ///
    /// - Parameter key: Any extra value whose change recreates the state — Compose's `key1`.
    public init(key: AnyHashable? = nil, textFormatters: [any CometChatTextFormatter],
                mentionLimit: Int = MessageComposerMentionState.defaultMentionLimit) {
        self.key = key
        self.textFormatters = textFormatters
        self.mentionLimit = mentionLimit
    }

    /// The remembered state — a new one when the formatters, the limit or the key changed.
    public var wrappedValue: MessageComposerMentionState {
        holder.state(textFormatters: textFormatters, mentionLimit: mentionLimit, key: key)
    }

    @MainActor
    final class Holder {
        private var keys: (formatters: [ObjectIdentifier], limit: Int, key: AnyHashable?)?
        private var current: MessageComposerMentionState?

        func state(textFormatters: [any CometChatTextFormatter], mentionLimit: Int,
                   key: AnyHashable?) -> MessageComposerMentionState {
            let ids = textFormatters.map { ObjectIdentifier($0) }
            if let current, let keys, keys.formatters == ids, keys.limit == mentionLimit, keys.key == key {
                return current
            }
            let state = MessageComposerMentionState(textFormatters: textFormatters, mentionLimit: mentionLimit)
            current = state
            keys = (ids, mentionLimit, key)
            return state
        }
    }
}
