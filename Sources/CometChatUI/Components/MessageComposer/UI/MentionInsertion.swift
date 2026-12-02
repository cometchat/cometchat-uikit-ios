import Foundation

// Compose's own mention machinery for its composer — `shared/mentions/MentionInsertion.kt`
// and `shared/mentions/MentionDetection.kt` (chatuikit-compose at ff3d94b42). It lives in
// the toolkit, not in Core, because Android keeps it in the Compose toolkit (plan §3.2).
// Offsets are UTF-16 throughout, as Kotlin's `String` indices are.

// MARK: - TextFieldValue

/// A text and its selection — the part of Compose's `TextFieldValue` the mention code reads
/// and returns. Offsets are UTF-16.
public struct TextFieldValue: Hashable, Sendable {
    /// The text.
    public var text: String
    /// Compose's `TextRange.start` — the anchor, which may be after `selectionEnd`.
    public var selectionStart: Int
    /// Compose's `TextRange.end` — where the caret is, which may be before `selectionStart`.
    public var selectionEnd: Int

    /// Creates a value with the given selection, UTF-16 offsets.
    public init(text: String, selectionStart: Int, selectionEnd: Int) {
        self.text = text
        self.selectionStart = selectionStart
        self.selectionEnd = selectionEnd
    }

    /// A collapsed selection at `cursor` — Compose's `TextRange(cursor)`.
    public init(text: String, cursor: Int) {
        self.init(text: text, selectionStart: cursor, selectionEnd: cursor)
    }

    /// The selection's lower offset — Compose's `TextRange.min`.
    public var selectionMin: Int { min(selectionStart, selectionEnd) }
    /// The selection's upper offset — Compose's `TextRange.max`.
    public var selectionMax: Int { max(selectionStart, selectionEnd) }
    /// True when the selection is a caret.
    public var isSelectionCollapsed: Bool { selectionStart == selectionEnd }
}

// MARK: - Detection

/// The mention being typed, and the formatter whose tracking character started it —
/// Compose's `ComposeMentionState` (`MentionDetection.kt:24-34`).
///
/// Equality is Kotlin's data-class equality: the fields, with the formatter compared by
/// identity (a formatter class does not override `equals`). The composer's debounced search
/// is keyed on it, as Compose's `LaunchedEffect(mentionDetectionState)` is (MC:630).
public struct ComposeMentionState: Equatable {
    /// Whether a mention is being typed.
    public var isActive: Bool
    /// The text between the tracking character and the caret.
    public var query: String
    /// The tracking character's UTF-16 offset; -1 when inactive.
    public var triggerIndex: Int
    /// The caret's UTF-16 offset; -1 when inactive.
    public var cursorPosition: Int
    /// The formatter whose tracking character started the mention; `nil` when inactive.
    public var activeFormatter: (any CometChatTextFormatter)?

    /// Creates a state; the defaults are ``inactive``.
    public init(isActive: Bool = false, query: String = "", triggerIndex: Int = -1,
                cursorPosition: Int = -1, activeFormatter: (any CometChatTextFormatter)? = nil) {
        self.isActive = isActive
        self.query = query
        self.triggerIndex = triggerIndex
        self.cursorPosition = cursorPosition
        self.activeFormatter = activeFormatter
    }

    /// Compose `ComposeMentionState.INACTIVE` — no formatter.
    public static var inactive: ComposeMentionState { ComposeMentionState() }

    /// Field equality, with the query compared by UTF-16 units and the formatter by identity.
    public static func == (lhs: ComposeMentionState, rhs: ComposeMentionState) -> Bool {
        lhs.isActive == rhs.isActive && lhs.query.utf16.elementsEqual(rhs.query.utf16)
            && lhs.triggerIndex == rhs.triggerIndex && lhs.cursorPosition == rhs.cursorPosition
            && lhs.activeFormatter === rhs.activeFormatter
    }
}

/// The first formatter, in order, whose suggestions are not disabled and whose tracking
/// character starts a mention at the caret. Compose's `detectMention(text, cursorPosition,
/// textFormatters)` (`MentionDetection.kt:96-119`).
///
/// A formatter reports `disableSuggestions` itself; the mentions formatter turns it on at
/// its mention limit (CMF:414-421), so at the limit no mention is ever detected.
@MainActor
public func detectMention(text: String, cursorPosition: Int,
                          textFormatters: [any CometChatTextFormatter]) -> ComposeMentionState {
    for formatter in textFormatters {
        if formatter.disableSuggestions { continue }
        let detector = MentionDetector(trackingCharacter: formatter.trackingCharacter)
        let result = detector.detectMention(text, cursorPosition)
        if result.isActive {
            return ComposeMentionState(isActive: true, query: result.query,
                                       triggerIndex: result.triggerIndex,
                                       cursorPosition: result.cursorPosition,
                                       activeFormatter: formatter)
        }
    }
    return .inactive
}

// MARK: - Insertion

/// The mentions inserted in the composer — Compose's `ComposeMentionInsertionState`
/// (`MentionInsertion.kt:27-267`): their positions, the suggestion items they came from,
/// and the text that replaces them on send.
///
/// Positions are the focused segment's UTF-16 offsets **at insertion time**; nothing shifts
/// them as the text changes around them — `updatePositions` exists and the composer never
/// calls it (android-bugs #78). ``syncWithText(_:)`` only forgets a mention whose prompt is
/// no longer anywhere in the text.
///
/// A style is kept per mention for ``buildAnnotatedText(_:defaultMentionStyle:)``, which
/// the composer never calls; the composer draws every mention in its own default style
/// (`ComposerMentionVisualTransformation`).
public final class ComposeMentionInsertionState {

    private let mentionsManager = SelectedMentionsManager()
    /// Kotlin's `mutableMapOf` is a `LinkedHashMap`: insertion-ordered, and re-putting a key
    /// keeps its first position.
    private var selectedSuggestionItems: [String: SuggestionItem] = [:]
    private var selectedOrder: [String] = []
    private var mentionStyles: [String: AttributeContainer] = [:]

    /// Creates an empty state — no mentions tracked.
    public init() {}

    /// Replace the tracking character and the query with the item's prompt and a space;
    /// track the mention; store its style. Returns the value unchanged when the detection is
    /// not active. Compose `insertMention` (`:48-88`).
    public func insertMention(currentValue: TextFieldValue, mentionState: ComposeMentionState,
                              suggestionItem: SuggestionItem, formatter: any CometChatTextFormatter,
                              mentionStyle: AttributeContainer? = nil) -> TextFieldValue {
        guard mentionState.isActive else { return currentValue }
        let result = MentionInserter.calculateInsertion(
            currentText: currentValue.text,
            triggerIndex: mentionState.triggerIndex,
            cursorPosition: mentionState.cursorPosition,
            promptText: suggestionItem.promptText,
            underlyingText: suggestionItem.underlyingText)
        mentionsManager.addMention(SelectedMention(
            id: suggestionItem.id, name: suggestionItem.name,
            promptText: suggestionItem.promptText, underlyingText: suggestionItem.underlyingText,
            spanStart: result.spanStart, spanEnd: result.spanEnd))
        putSelected(suggestionItem)
        if let mentionStyle { mentionStyles[suggestionItem.id] = mentionStyle }
        return TextFieldValue(text: result.newText, cursor: result.newCursorPosition)
    }

    /// The text to send: each tracked mention replaced by its underlying text — **only** where
    /// the text at its stored position still equals its prompt; otherwise it goes out as the
    /// plain prompt. Replaced from the last position back. Compose `getProcessedText`
    /// (`:94-135`). The composer passes the serialised markdown, measured against positions
    /// taken in the segment's plain text (android-bugs #6).
    public func getProcessedText(_ text: String) -> String {
        let mentions = mentionsManager.getMentions()
        if mentions.isEmpty { return text }
        // Kotlin's `sortedByDescending` is stable.
        let sorted = mentions.enumerated()
            .sorted { $0.element.spanStart != $1.element.spanStart
                ? $0.element.spanStart > $1.element.spanStart : $0.offset < $1.offset }
            .map(\.element)
        var result = Array(text.utf16)
        for mention in sorted {
            let start = mention.spanStart, end = mention.spanEnd
            guard start >= 0, end <= result.count, start < end else { continue }
            let atPosition = result[start..<end]
            let expected = Array(mention.promptText.utf16.prefix(end - start))
            if atPosition.elementsEqual(expected) {
                result.replaceSubrange(start..<end, with: Array(mention.underlyingText.utf16))
            }
        }
        return String(utf16CodeUnits: result, count: result.count)
    }

    /// Compose `getSelectedSuggestionItems()` — one per id, in first-insertion order.
    public func getSelectedSuggestionItems() -> [SuggestionItem] {
        selectedOrder.compactMap { selectedSuggestionItems[$0] }
    }

    /// Compose `getMentionsManager()`.
    public func getMentionsManager() -> SelectedMentionsManager { mentionsManager }

    /// Forget every mention. Compose `clear()`.
    public func clear() {
        mentionsManager.clear()
        selectedSuggestionItems.removeAll()
        selectedOrder.removeAll()
        mentionStyles.removeAll()
    }

    /// The text with each valid mention styled — its stored style, else the default. Compose
    /// `buildAnnotatedText` (`:166-217`). The composer never calls it.
    public func buildAnnotatedText(_ text: String, defaultMentionStyle: AttributeContainer) -> AttributedString {
        let mentions = mentionsManager.getMentions()
        if mentions.isEmpty { return AttributedString(text) }
        let ns = text as NSString
        var out = AttributedString()
        var lastEnd = 0
        let sorted = mentions.enumerated()
            .sorted { $0.element.spanStart != $1.element.spanStart
                ? $0.element.spanStart < $1.element.spanStart : $0.offset < $1.offset }
            .map(\.element)
        for mention in sorted {
            if mention.spanStart < lastEnd || mention.spanEnd > ns.length { continue }
            if mention.spanStart > lastEnd {
                out += AttributedString(ns.substring(with: NSRange(location: lastEnd,
                                                                    length: mention.spanStart - lastEnd)))
            }
            let style = mentionStyles[mention.id] ?? defaultMentionStyle
            let length = max(0, mention.spanEnd - mention.spanStart)
            var run = AttributedString(ns.substring(with: NSRange(location: mention.spanStart, length: length)))
            run.mergeAttributes(style)
            out += run
            lastEnd = mention.spanEnd
        }
        if lastEnd < ns.length { out += AttributedString(ns.substring(from: lastEnd)) }
        return out
    }

    /// Compose `updatePositions` — the composer never calls it.
    public func updatePositions(_ changeStart: Int, _ changeLength: Int) {
        mentionsManager.updatePositions(changeStart, changeLength)
    }

    /// Forget a mention that runs past the end of the text, or whose prompt is neither at its
    /// position nor anywhere else in the text. A mention whose prompt moved is kept — at its
    /// old position. Compose `syncWithText` (`:231-266`).
    public func syncWithText(_ text: String) {
        let units = Array(text.utf16)
        for mention in mentionsManager.getMentions() {
            if mention.spanEnd > units.count {
                forget(mention.id)
            } else if mention.spanStart >= 0 && mention.spanEnd <= units.count && mention.spanStart < mention.spanEnd {
                let atPosition = units[mention.spanStart..<mention.spanEnd]
                let expected = mention.promptText.utf16.prefix(mention.spanEnd - mention.spanStart)
                if !atPosition.elementsEqual(expected) {
                    let containsPrompt = (text as NSString).range(of: mention.promptText, options: .literal)
                        .location != NSNotFound
                    if !containsPrompt { forget(mention.id) }
                }
            }
        }
    }

    /// The mentions the composer draws: tracked ones whose prompt is still at their position
    /// in `text` — Compose's `ComposerMentionVisualTransformation.filter`
    /// (`ComposerMentionVisualTransformation.kt:24-61`), which the composer applies to every
    /// rich-text segment when `enabledFormats` is non-empty (MC:2355-2375, 2575).
    func drawableRanges(in text: String) -> [NSRange] {
        let units = Array(text.utf16)
        return mentionsManager.getMentions()
            .sorted { $0.spanStart < $1.spanStart }
            .compactMap { m in
                guard m.spanStart >= 0, m.spanEnd <= units.count, m.spanStart < m.spanEnd else { return nil }
                let expected = m.promptText.utf16.prefix(m.spanEnd - m.spanStart)
                guard units[m.spanStart..<m.spanEnd].elementsEqual(expected) else { return nil }
                return NSRange(location: m.spanStart, length: m.spanEnd - m.spanStart)
            }
    }

    /// The drawable mentions (``drawableRanges(in:)``) of the logged-in user or of everyone —
    /// the items whose prompt style is a self tag. v5 draws those in `warning`
    /// (`CometChatMentionsFormatter.swift:26-35`, origin/master-v5); Compose draws every
    /// mention alike, so this is appearance only.
    func drawableSelfRanges(in text: String) -> [NSRange] {
        let selfIds = Set(selectedSuggestionItems.values.filter { item in
            switch item.promptTextStyleSlot {
            case .selfTag?, .selfTagOrTag?: true
            default: false
            }
        }.map(\.id))
        guard !selfIds.isEmpty else { return [] }
        let units = Array(text.utf16)
        return mentionsManager.getMentions()
            .filter { selfIds.contains($0.id) }
            .sorted { $0.spanStart < $1.spanStart }
            .compactMap { m in
                guard m.spanStart >= 0, m.spanEnd <= units.count, m.spanStart < m.spanEnd else { return nil }
                let expected = m.promptText.utf16.prefix(m.spanEnd - m.spanStart)
                guard units[m.spanStart..<m.spanEnd].elementsEqual(expected) else { return nil }
                return NSRange(location: m.spanStart, length: m.spanEnd - m.spanStart)
            }
    }

    private func putSelected(_ item: SuggestionItem) {
        if selectedSuggestionItems[item.id] == nil { selectedOrder.append(item.id) }
        selectedSuggestionItems[item.id] = item
    }

    private func forget(_ id: String) {
        mentionsManager.removeMention(id)
        selectedSuggestionItems[id] = nil
        selectedOrder.removeAll { $0 == id }
        mentionStyles[id] = nil
    }
}
