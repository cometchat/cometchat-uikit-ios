import Foundation
import CometChatCore

// The View toolkit's three mention helpers (`chatuikit-kotlin/…/shared/mentions/`, ff3d94b42):
// `MentionTextWatcher` ("MTW") detects a mention being typed, `MentionInsertionHelper`
// ("MIH") inserts a picked one as a `NonEditableSpan` and turns them back into wire tokens
// on send, and `MessageComposerMentionHelper` ("MCMH") wires the two to the composer.
// They run on the composer's `ComposerEditable`, which `input` hands out.

/// What the helpers need of the text field — Android's `EditText`.
@MainActor
protocol ComposerMentionInput: AnyObject {
    var editable: ComposerEditable { get }
    /// `editText.post { … }` — after the current change has been handled.
    func post(_ action: @escaping @MainActor () -> Void)
    /// How a picked item looks — the style its `promptTextStyle` names.
    func promptTextStyle(for item: SuggestionItem) -> PromptTextStyle?
}

// MARK: - MentionTextWatcher

/// `MentionTextWatcher.MentionDetectionResult` (MTW:37-56).
struct MentionDetectionResult {
    let isActive: Bool
    let query: String
    let triggerIndex: Int
    let cursorPosition: Int
    let formatter: (any CometChatTextFormatter)?

    static var inactive: MentionDetectionResult { MentionDetectionResult(isActive: false, query: "", triggerIndex: -1,
                                                 cursorPosition: -1, formatter: nil) }
}

/// `MentionTextWatcher` (MTW): after every text change, finds the formatter whose tracking
/// character starts a mention at the caret — skipping formatters with suggestions off and
/// triggers or carets inside a mention — and reports it.
@MainActor
final class MentionTextWatcher: ComposerTextWatcher {
    private weak var input: ComposerMentionInput?
    private let textFormatters: [any CometChatTextFormatter]
    private let onMentionDetected: (MentionDetectionResult) -> Void
    private var detectorMap: [Character: MentionDetector] = [:]
    private(set) var currentFormatter: (any CometChatTextFormatter)?
    private var isProcessing = false
    private(set) var detectionEnabled = true

    init(input: ComposerMentionInput, textFormatters: [any CometChatTextFormatter],
         onMentionDetected: @escaping (MentionDetectionResult) -> Void) {
        self.input = input
        self.textFormatters = textFormatters
        self.onMentionDetected = onMentionDetected
        for formatter in textFormatters where detectorMap[formatter.trackingCharacter] == nil {
            detectorMap[formatter.trackingCharacter] = MentionDetector(trackingCharacter: formatter.trackingCharacter)
        }
    }

    func beforeTextChanged(_ s: ComposerEditable, start: Int, count: Int, after: Int) {}
    func onTextChanged(_ s: ComposerEditable, start: Int, before: Int, count: Int) {}

    /// MTW:83-155.
    func afterTextChanged(_ s: ComposerEditable) {
        guard !isProcessing, detectionEnabled else { return }
        isProcessing = true
        defer { isProcessing = false }
        detect()
    }

    /// `setDetectionEnabled` (MTW:175-178).
    func setDetectionEnabled(_ enabled: Bool) { detectionEnabled = enabled }

    /// `checkMention` (MTW:184-229) — the same detection, on demand.
    func checkMention() {
        guard detectionEnabled else { return }
        detect()
    }

    private func detect() {
        guard let e = input?.editable else { return }
        let text = e.string
        let cursorPosition = e.selectionStart
        if cursorPosition >= 0 && !e.spans(cursorPosition, cursorPosition, NonEditableSpan.self).isEmpty {
            onMentionDetected(.inactive)
            return
        }
        var detection = MentionDetectionResult.inactive
        for formatter in textFormatters {
            if formatter.disableSuggestions { continue }
            guard let detector = detectorMap[formatter.trackingCharacter] else { continue }
            let result = detector.detectMention(text, cursorPosition)
            if result.isActive
                && !e.spans(result.triggerIndex, result.triggerIndex + 1, NonEditableSpan.self).isEmpty {
                continue
            }
            if result.isActive {
                currentFormatter = formatter
                detection = MentionDetectionResult(isActive: true, query: result.query, triggerIndex: result.triggerIndex,
                                                   cursorPosition: result.cursorPosition, formatter: formatter)
                break
            }
        }
        if !detection.isActive { currentFormatter = nil }
        onMentionDetected(detection)
    }
}

// MARK: - MentionInsertionHelper

/// `MentionInsertionHelper` (MIH).
@MainActor
final class MentionInsertionHelper {
    private weak var input: ComposerMentionInput?
    let mentionsManager = SelectedMentionsManager()
    /// Kotlin's `mutableMapOf` — a `LinkedHashMap`: insertion order, a re-put keeps its place.
    private(set) var selectedSuggestionItemKeys: [String] = []
    private var selectedSuggestionItemValues: [String: SuggestionItem] = [:]

    init(input: ComposerMentionInput) { self.input = input }

    private func putSelected(_ item: SuggestionItem) {
        if selectedSuggestionItemValues[item.id] == nil { selectedSuggestionItemKeys.append(item.id) }
        selectedSuggestionItemValues[item.id] = item
    }

    /// `insertMention` (MIH:40-123): replaces the trigger-to-caret text with the prompt and a
    /// space (unless the prompt ends in one), marks the prompt with a `NonEditableSpan` and
    /// the style's colour spans, moves the caret after the space and tracks the mention.
    func insertMention(_ item: SuggestionItem, formatter: any CometChatTextFormatter,
                       triggerIndex: Int, cursorPosition: Int) {
        guard let input else { return }
        let e = input.editable
        let promptText = item.promptText
        let style = input.promptTextStyle(for: item)
        let span = NonEditableSpan(formatter.trackingCharacter, promptText, suggestionItem: item, textAppearance: style)
        let mentionWithSpace = promptText.hasSuffix(" ") ? promptText : promptText + " "
        e.replace(triggerIndex, cursorPosition, mentionWithSpace)
        let spanStart = triggerIndex
        let spanEnd = triggerIndex + (promptText as NSString).length
        e.setSpan(span, spanStart, spanEnd, .exclusiveExclusive)
        if let style {
            if let color = style.color {
                e.setSpan(ForegroundColorSpan(color), spanStart, spanEnd, .exclusiveExclusive)
            }
            if let background = style.backgroundColor {
                e.setSpan(BackgroundColorSpan(background.withAlphaComponent(NonEditableSpan.backgroundAlpha)),
                          spanStart, spanEnd, .exclusiveExclusive)
            }
        }
        e.setSelection(triggerIndex + (mentionWithSpace as NSString).length)
        mentionsManager.addMention(SelectedMention(id: item.id, name: item.name, promptText: promptText,
                                                   underlyingText: item.underlyingText,
                                                   spanStart: spanStart, spanEnd: spanEnd))
        putSelected(item)
        formatter.setSelectedList(getSelectedSuggestionItems())
    }

    /// `getProcessedText` (MIH:130-167): each mention's span replaced by its underlying text,
    /// last first. A span that shrank is replaced whole all the same.
    func getProcessedText() -> String {
        guard let e = input?.editable else { return "" }
        let text = e.string
        let spans = e.allSpans(NonEditableSpan.self)
        if spans.isEmpty { return text }
        let sorted = spans.sorted { e.spanStart($0) > e.spanStart($1) }
        let result = NSMutableString(string: text)
        for span in sorted {
            let start = e.spanStart(span), end = e.spanEnd(span)
            if let item = span.suggestionItem, start >= 0, end <= result.length {
                result.replaceCharacters(in: NSRange(location: start, length: end - start), with: item.underlyingText)
            }
        }
        return result as String
    }

    /// `getSelectedSuggestionItems` (MIH:172-174).
    func getSelectedSuggestionItems() -> [SuggestionItem] {
        selectedSuggestionItemKeys.compactMap { selectedSuggestionItemValues[$0] }
    }

    func getMentionsManager() -> SelectedMentionsManager { mentionsManager }

    /// `clear` (MIH:186-190).
    func clear() {
        mentionsManager.clear()
        selectedSuggestionItemKeys.removeAll()
        selectedSuggestionItemValues.removeAll()
    }

    /// `syncWithEditText` (MIH:196-226): rebuilt from the text's mention spans.
    func syncWithEditText() {
        guard let e = input?.editable else { return }
        mentionsManager.clear()
        selectedSuggestionItemKeys.removeAll()
        selectedSuggestionItemValues.removeAll()
        for span in e.allSpans(NonEditableSpan.self) {
            guard let item = span.suggestionItem else { continue }
            mentionsManager.addMention(SelectedMention(id: item.id, name: item.name, promptText: item.promptText,
                                                       underlyingText: item.underlyingText,
                                                       spanStart: e.spanStart(span), spanEnd: e.spanEnd(span)))
            putSelected(item)
        }
    }
}

// MARK: - MessageComposerMentionHelper

/// `MessageComposerMentionHelper` (MCMH): the watcher and the insertion helper, for the
/// composer.
@MainActor
final class MessageComposerMentionHelper {
    private weak var input: ComposerMentionInput?
    private let textFormatters: [any CometChatTextFormatter]
    let mentionInsertionHelper: MentionInsertionHelper
    private(set) var mentionTextWatcher: MentionTextWatcher?
    private var onMentionDetectedCallback: ((MentionDetectionResult) -> Void)?

    init(input: ComposerMentionInput, textFormatters: [any CometChatTextFormatter]) {
        self.input = input
        self.textFormatters = textFormatters
        self.mentionInsertionHelper = MentionInsertionHelper(input: input)
    }

    /// `initialize` (MCMH:48-65): the watcher goes on the text, after the composer's own.
    func initialize(_ onMentionDetected: @escaping (MentionDetectionResult) -> Void) {
        guard let input else { return }
        onMentionDetectedCallback = onMentionDetected
        let watcher = MentionTextWatcher(input: input, textFormatters: textFormatters) { [weak self] result in
            self?.onMentionDetectedCallback?(result)
        }
        mentionTextWatcher = watcher
        input.editable.addTextChangedListener(watcher)
    }

    /// `onSuggestionSelected` (MCMH:76-104): detection off while the mention goes in, the
    /// formatter told of the click, detection back on once the change has settled.
    func onSuggestionSelected(_ item: SuggestionItem, _ detection: MentionDetectionResult) {
        guard let formatter = detection.formatter else { return }
        mentionTextWatcher?.setDetectionEnabled(false)
        mentionInsertionHelper.insertMention(item, formatter: formatter, triggerIndex: detection.triggerIndex,
                                             cursorPosition: detection.cursorPosition)
        formatter.onItemClick(item, user: formatter.user, group: formatter.group)
        input?.post { [weak self] in self?.mentionTextWatcher?.setDetectionEnabled(true) }
    }

    func getProcessedText() -> String { mentionInsertionHelper.getProcessedText() }

    func getSelectedSuggestionItems() -> [SuggestionItem] { mentionInsertionHelper.getSelectedSuggestionItems() }

    func clear() { mentionInsertionHelper.clear() }

    /// `cleanup` (MCMH:156-160): the watcher comes off the text.
    func cleanup() {
        if let watcher = mentionTextWatcher { input?.editable.removeTextChangedListener(watcher) }
        mentionTextWatcher = nil
        clear()
    }

    func checkMention() { mentionTextWatcher?.checkMention() }

    func syncMentions() { mentionInsertionHelper.syncWithEditText() }
}
