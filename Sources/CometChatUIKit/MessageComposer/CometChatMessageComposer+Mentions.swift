import UIKit
import CometChatSDK
import CometChatCore

// Mentions and the text formatters — KT:510-854, 6121-6226. The formatter itself takes
// Compose's behaviour (the default `.swiftUI`), as in the SwiftUI toolkit: Ashfaq's decision
// of 2026-09-25 that both toolkits render mentions the Compose way.

extension CometChatMessageComposer: ComposerMentionInput {

    // MARK: - ComposerMentionInput

    var editable: ComposerEditable { textView.model }

    /// `View.post { … }`.
    func post(_ action: @escaping @MainActor () -> Void) {
        DispatchQueue.main.async { MainActor.assumeIsolated { action() } }
    }

    /// The style a picked item's slot names, from ``mentionStyle`` — the View toolkit's
    /// `tagStyle` / `selfTagStyle` from `setMessageComposerMentionTextStyle` (KMF:199-205).
    func promptTextStyle(for item: SuggestionItem) -> PromptTextStyle? {
        promptTextStyle(slot: item.promptTextStyleSlot)
    }

    /// v5's mentions in the input (MENT:26-35; spec 15.8, 15.9): `primary` for someone else,
    /// `warning` for the logged-in user and mention-all, with no background unless the style
    /// sets one.
    func promptTextStyle(slot: MentionStyleSlot?) -> PromptTextStyle? {
        guard let slot else { return nil }
        let m = mentionStyle
        let tag = PromptTextStyle(color: m.textColor ?? theme.primary, font: m.textFont,
                                  backgroundColor: m.textBackgroundColor ?? .clear)
        let selfTag = PromptTextStyle(color: m.loggedInUserTextColor ?? theme.warning, font: m.loggedInUserTextFont,
                                      backgroundColor: m.loggedInUserTextBackgroundColor ?? .clear)
        return MentionStyles<PromptTextStyle>(tag: tag, selfTag: selfTag)[slot]
    }

    // MARK: - Setup (KT:514-595)

    /// `processMentionsFormatter` (KT:514-534): the default mentions formatter, then the helper.
    func processMentionsFormatter() {
        let formatter = CometChatMentionsFormatter()
        formatter.isLayoutRightToLeft = { [weak self] in
            self?.effectiveUserInterfaceLayoutDirection == .rightToLeft
        }
        cometchatMentionsFormatter = formatter
        textFormattersList.append(formatter)
        initMentionHelper()
    }

    /// `initSuggestionList` (KT:540-567): capped at 200, the style, taps and paging.
    func initSuggestionList() {
        suggestionListView.maxHeight = 200
        suggestionListView.style = suggestionsStyle
        suggestionListView.applyStyle()
        suggestionListView.onItemClick = { [weak self] item in self?.handleSuggestionItemClick(item) }
        suggestionListView.onScrollToBottom = { [weak self] in
            self?.currentMentionDetectionResult?.formatter?.onScrollToBottom()
        }
    }

    /// `initMentionHelper` (KT:573-595).
    func initMentionHelper() {
        if textFormattersList.isEmpty { return }
        mentionHelper?.cleanup()
        let helper = MessageComposerMentionHelper(input: self, textFormatters: textFormattersList)
        mentionHelper = helper
        helper.initialize { [weak self] result in
            self?.currentMentionDetectionResult = result
            self?.handleMentionDetection(result)
        }
        setupFormatterObservers()
    }

    // MARK: - Formatter observers (KT:605-694)

    /// Each formatter's four values, observed — `observeForever` on its LiveData.
    func setupFormatterObservers() {
        removeFormatterObservers()
        formatterObservationActive = true
        let generation = formatterObservationGeneration
        for formatter in textFormattersList {
            observeFormatter(formatter, generation: generation, last: nil)
        }
    }

    /// `removeFormatterObservers` (KT:673-694).
    func removeFormatterObservers() {
        formatterObservationActive = false
        formatterObservationGeneration += 1
    }

    private struct FormatterValues: Equatable {
        let items: [SuggestionItem]
        let loading: Bool
        let info: String
        let infoVisible: Bool
    }

    private func observeFormatter(_ formatter: any CometChatTextFormatter, generation: Int, last: FormatterValues?) {
        guard formatterObservationActive, generation == formatterObservationGeneration else { return }
        let state = formatter.formatterState
        let current = FormatterValues(items: state.suggestionItemList, loading: state.showLoadingIndicator,
                                      info: state.tagInfoMessage, infoVisible: state.tagInfoVisibility)
        if let last {
            if last.items != current.items { suggestionItemsChanged(formatter, current.items) }
            if last.loading != current.loading { loadingChanged(formatter, current.loading) }
            if last.info != current.info { infoPanel.text = current.info }
            if last.infoVisible != current.infoVisible {
                infoPanel.isHidden = !current.infoVisible
                invalidateIntrinsicContentSize()
            }
        }
        withObservationTracking {
            _ = state.suggestionItemList
            _ = state.showLoadingIndicator
            _ = state.tagInfoMessage
            _ = state.tagInfoVisibility
        } onChange: { [weak self, id = ObjectIdentifier(formatter)] in
            Task { @MainActor in
                guard let self, let formatter = self.textFormattersList.first(where: { ObjectIdentifier($0) == id })
                else { return }
                self.observeFormatter(formatter, generation: generation, last: current)
            }
        }
    }

    /// The suggestion-list observer (KT:611-632): shown only in a mention context, for the
    /// current formatter, with rows; hidden otherwise.
    private func suggestionItemsChanged(_ formatter: any CometChatTextFormatter, _ items: [SuggestionItem]) {
        let isInMentionContext = currentMentionDetectionResult?.isActive == true
        let isCurrentFormatter = currentMentionDetectionResult?.formatter === formatter
        if isInMentionContext && isCurrentFormatter && !items.isEmpty {
            suggestionListContainer.isHidden = false
            suggestionListView.setList(items)
        } else {
            suggestionListContainer.isHidden = true
        }
        invalidateIntrinsicContentSize()
    }

    /// The loading observer (KT:637-650).
    private func loadingChanged(_ formatter: any CometChatTextFormatter, _ show: Bool) {
        let isCurrentFormatter = currentMentionDetectionResult?.formatter === formatter
        if show && isCurrentFormatter {
            suggestionListContainer.isHidden = false
            suggestionListView.showShimmer(true)
        } else if !show {
            suggestionListView.showShimmer(false)
        }
        invalidateIntrinsicContentSize()
    }

    // MARK: - Detection (KT:702-773)

    /// `handleMentionDetection` (KT:702-749). Ending a query calls `search(nil)` on the
    /// **new** result's formatter, which an inactive result has none of — so the formatter is
    /// never reset (android-bugs #116).
    func handleMentionDetection(_ result: MentionDetectionResult) {
        let e = textView.model
        let cursorPos = e.selectionStart
        suppressMentionDetection = cursorPos >= 0 ? isInsideCodeFormat(e, cursorPos) : false
        if suppressMentionDetection && result.isActive {
            suggestionListContainer.isHidden = true
            suggestionListView.setList([])
            invalidateIntrinsicContentSize()
            return
        }
        if result.isActive, let formatter = result.formatter {
            isWaitingForFreshResults = true
            sendSearchQueryWithInterval(formatter, result.query)
        } else {
            searchQueryTask?.cancel()
            searchQueryTask = nil
            isWaitingForFreshResults = false
            suggestionListContainer.isHidden = true
            suggestionListView.setList([])
            invalidateIntrinsicContentSize()
            currentMentionDetectionResult?.formatter?.search(nil)
        }
    }

    /// `sendSearchQueryWithInterval` (KT:755-773) — 300 ms, the last query wins.
    func sendSearchQueryWithInterval(_ formatter: any CometChatTextFormatter, _ query: String) {
        searchQueryTask?.cancel()
        let interval = searchQueryInterval
        searchQueryTask = Task { @MainActor [weak self, weak formatter] in
            try? await Task.sleep(for: interval)
            guard !Task.isCancelled, let self, let formatter else { return }
            self.isWaitingForFreshResults = false
            formatter.search(query)
        }
    }

    /// `handleSuggestionItemClick` (KT:778-801).
    func handleSuggestionItemClick(_ item: SuggestionItem) {
        guard let result = currentMentionDetectionResult else { return }
        isApplyingRichTextStyling = true
        mentionHelper?.onSuggestionSelected(item, result)
        isApplyingRichTextStyling = false
        updateSuggestionListVisibility(false)
        mentionHelper?.syncMentions()
        processTextToSetUniqueSuggestions()
        textView.push()
    }

    /// `updateSuggestionListVisibility` (KT:808-825).
    func updateSuggestionListVisibility(_ visible: Bool) {
        let isInMentionContext = currentMentionDetectionResult?.isActive == true
        let shouldShow = visible && isInMentionContext
        if shouldShow && suggestionListContainer.isHidden {
            suggestionListContainer.isHidden = false
        } else if !shouldShow && !suggestionListContainer.isHidden {
            suggestionListContainer.isHidden = true
            suggestionListView.setList([])
        }
        invalidateIntrinsicContentSize()
    }

    /// `processTextToSetUniqueSuggestions` (KT:831-854): each formatter told its mentions,
    /// grouped by the first tracking character the prompt starts with.
    func processTextToSetUniqueSuggestions() {
        mentionHelper?.syncMentions()
        let selected = mentionHelper?.getSelectedSuggestionItems() ?? []
        var byCharacter: [Character: [SuggestionItem]] = [:]
        for item in selected {
            for formatter in textFormattersList where item.promptText.first == formatter.trackingCharacter {
                byCharacter[formatter.trackingCharacter, default: []].append(item)
                break
            }
        }
        for formatter in textFormattersList {
            formatter.setSelectedList(byCharacter[formatter.trackingCharacter] ?? [])
        }
    }

    // MARK: - Formatters (KT:6121-6170)

    /// `setTextFormatters` (KT:6121-6136): **appended** to the list; `nil` re-processes it.
    func addTextFormatters(_ formatters: [any CometChatTextFormatter]?) {
        if let formatters { textFormattersList.append(contentsOf: formatters) }
        processFormatters()
    }

    /// `processFormatters` (KT:6142-6165).
    func processFormatters() {
        for formatter in textFormattersList {
            if let user { formatter.setUser(user) }
            if let group { formatter.setGroup(group) }
        }
        initMentionHelper()
    }

    // MARK: - The formatter pipeline on the composer's text

    /// Runs every formatter's composer span over `source` — the View toolkit's
    /// `prepareMessageString(…, RIGHT, MESSAGE_COMPOSER)` loop (KT:4598-4606, 4880-4888).
    ///
    /// Core's formatters work on `AttributedString`, so the text crosses over with each format
    /// span's identity carried as an attribute, and comes back with those spans restored —
    /// unless a formatter rebuilt the text from plain text (the mentions formatter does when
    /// it finds a mention, dropping the formats, KMF:855-858). Each mention run comes back as
    /// a `NonEditableSpan` with its item and its colour spans (KMF:925-997).
    func applyComposerFormatters(_ message: BaseMessage, to source: ComposerEditable) -> ComposerEditable {
        var text = ComposerSpanBridge.attributedString(from: source)
        for formatter in textFormattersList {
            let before = text
            text = formatter.prepareMessageString(message, text, messageBubbleAlignment: .right,
                                                  formattingType: .messageComposer)
            // D-79: the mentions formatter takes Compose's behaviour (2026-09-25), which
            // rebuilds from plain text even when nothing matched (CMF:545). The View
            // toolkit's composer relies on KMF:855 returning its input then, so an edit of a
            // formatted message keeps its formats. Unchanged text means no mention matched
            // (a match always rewrites its token): put the format spans back.
            if text.characters.elementsEqual(before.characters) {
                ComposerSpanBridge.restoreSpanIDs(from: before, into: &text)
            }
        }
        return ComposerSpanBridge.editable(from: text, source: source, tracking: cometchatMentionsFormatter?.trackingCharacter ?? "@",
                                           style: { [weak self] slot in self?.promptTextStyle(slot: slot) })
    }
}

// MARK: - The bridge

/// Carries the composer's spans through an `AttributedString` and back.
enum ComposerSpanIDsAttribute: AttributedStringKey {
    typealias Value = Set<Int>
    static let name = "CometChatComposerSpanIDs"
}

@MainActor
enum ComposerSpanBridge {

    /// Copies the span identities of `source` onto `text`, which has the same characters.
    static func restoreSpanIDs(from source: AttributedString, into text: inout AttributedString) {
        for run in source.runs {
            guard let ids = run[ComposerSpanIDsAttribute.self] else { continue }
            let lower = source.characters.distance(from: source.startIndex, to: run.range.lowerBound)
            let upper = source.characters.distance(from: source.startIndex, to: run.range.upperBound)
            let start = text.characters.index(text.startIndex, offsetBy: lower)
            let end = text.characters.index(text.startIndex, offsetBy: upper)
            text[start..<end][ComposerSpanIDsAttribute.self] = ids
        }
    }

    static func attributedString(from e: ComposerEditable) -> AttributedString {
        let ns = NSMutableAttributedString(string: e.string)
        for (index, entry) in e.entries.enumerated() where entry.end > entry.start {
            let range = NSRange(location: entry.start, length: entry.end - entry.start)
            ns.enumerateAttribute(NSAttributedString.Key(ComposerSpanIDsAttribute.name), in: range) { value, sub, _ in
                var ids = (value as? Set<Int>) ?? []
                ids.insert(index)
                ns.addAttribute(NSAttributedString.Key(ComposerSpanIDsAttribute.name), value: ids, range: sub)
            }
        }
        var out = AttributedString(e.string)
        ns.enumerateAttribute(NSAttributedString.Key(ComposerSpanIDsAttribute.name),
                              in: NSRange(location: 0, length: ns.length)) { value, range, _ in
            guard let ids = value as? Set<Int>, let r = Range(range, in: out) else { return }
            out[r][ComposerSpanIDsAttribute.self] = ids
        }
        return out
    }

    static func editable(from text: AttributedString, source: ComposerEditable, tracking: Character,
                         style: (MentionStyleSlot?) -> PromptTextStyle?) -> ComposerEditable {
        let plain = String(text.characters)
        let result = ComposerEditable(plain)
        // Where each carried span landed.
        var bounds: [Int: (Int, Int)] = [:]
        var offset = 0
        for run in text.runs {
            let length = String(text[run.range].characters).utf16.count
            if let ids = run[ComposerSpanIDsAttribute.self] {
                for id in ids {
                    if let b = bounds[id] { bounds[id] = (min(b.0, offset), max(b.1, offset + length)) }
                    else { bounds[id] = (offset, offset + length) }
                }
            }
            if let mention = run[CometChatMentionAttribute.self] {
                let prompt = String(text[run.range].characters)
                let slot = run[CometChatMentionStyleSlotAttribute.self]
                let id: String
                switch mention.target {
                case .user(let uid): id = uid
                case .all(let allId): id = allId
                }
                let item = SuggestionItem(id: id, name: prompt, promptText: prompt,
                                          underlyingText: mention.underlyingText, data: mention.data,
                                          promptTextStyleSlot: slot)
                let appearance = style(slot)
                result.setSpan(NonEditableSpan(tracking, prompt, suggestionItem: item, textAppearance: appearance),
                               offset, offset + length, .exclusiveExclusive)
                if let color = appearance?.color {
                    result.setSpan(ForegroundColorSpan(color), offset, offset + length, .exclusiveExclusive)
                }
                if let background = appearance?.backgroundColor {
                    result.setSpan(BackgroundColorSpan(background.withAlphaComponent(NonEditableSpan.backgroundAlpha)),
                                   offset, offset + length, .exclusiveExclusive)
                }
            }
            offset += length
        }
        for (id, b) in bounds.sorted(by: { $0.key < $1.key }) where id < source.entries.count {
            let entry = source.entries[id]
            result.setSpan(entry.span, b.0, b.1, entry.flags)
        }
        return result
    }
}
