import SwiftUI

// Mentions in the pure composer (states 20, 21, 35) — Compose's mention handling in
// `CometChatMessageComposer` (MC, ff3d94b42), line for line:
//
//   · the formatters: `textFormatters`, or one mentions formatter when `nil`; none at all
//     when `disableMentions` (MC:575-581; android-bugs #5);
//   · detection on every value change of a rich-text segment — text edits and caret moves
//     — then a 300 ms debounce, then the active formatter's `search` (MC:630-640, 2507-2519);
//   · the list above the box, shown only while a mention is detected, mentions are not
//     disabled and the formatter has rows — no loading or empty state (MC:1118-1202);
//   · a pick inserts into the focused rich-text segment, updates the formatter's selection,
//     then calls `onMentionClick`, then `onTextChanged` (MC:1135-1194); scrolling to the
//     end pages the formatter (MC:1196-1199);
//   · backspace inside a mention deletes it whole (MC:2418-2440);
//   · the mention-limit info row (MC:1204-1227), which copies the formatter's info only
//     while a mention is being typed (MC:603-625; android-bugs #7, #79);
//   · mentions drawn in the draft only when `enabledFormats` is non-empty (MC:2355-2375,
//     2575).
//
// The connected layer does what needs SDK types: pushing the SDK user and group into
// `effectiveTextFormatters` (MC:595-601), `handlePreMessageSend` on the message it builds
// from `textToSend` (MC:2094-2138), and the edit prefill's mentions (MC:928-956).

// MARK: - The input state's mention half

extension MessageComposerInputState {

    /// What Compose's `remember(textFormatters, disableMentions)` keys on (MC:575).
    struct FormatterMemo {
        let formatterIDs: [ObjectIdentifier]?
        let disableMentions: Bool
        let formatters: [any CometChatTextFormatter]
    }

    /// The active formatter's observable values the composer copies (MC:613-624).
    struct FormatterSnapshot: Equatable {
        let suggestions: [SuggestionItem]
        let isLoading: Bool
        let infoMessage: String
        let infoVisible: Bool
    }

    /// The composer's formatters: `textFormatters`, or one mentions formatter (Compose's
    /// formatter, `.swiftUI`) when `nil`, or none when `disableMentions` — remembered on the
    /// formatters' identities and `disableMentions`, so the default formatter lives as long as
    /// they do not change. Compose `effectiveTextFormatters` (MC:575-581).
    func resolveTextFormatters(_ textFormatters: [any CometChatTextFormatter]?,
                               disableMentions: Bool) -> [any CometChatTextFormatter] {
        let ids = textFormatters?.map { ObjectIdentifier($0) }
        if let memo = formatterMemo, memo.formatterIDs == ids, memo.disableMentions == disableMentions {
            return memo.formatters
        }
        let formatters: [any CometChatTextFormatter] = disableMentions
            ? [] : (textFormatters ?? [CometChatMentionsFormatter()])
        formatterMemo = FormatterMemo(formatterIDs: ids, disableMentions: disableMentions, formatters: formatters)
        return formatters
    }

    /// The formatters the composer last rendered with — the list whose selections ``clear()``
    /// empties, and the one the connected layer gives the SDK user and group and runs
    /// `handlePreMessageSend` on (MC:596-600, 2121, 2135). Empty until the composer renders.
    public var effectiveTextFormatters: [any CometChatTextFormatter] {
        formatterMemo?.formatters ?? []
    }

    /// The text a send hands off: the segments' markdown with each mention replaced by its
    /// wire text — unless mentions are disabled, when the markdown goes as is (MC:2094-2102).
    /// A mention whose stored position no longer holds its prompt in the markdown goes out
    /// as plain `@Name` (android-bugs #6, #78).
    public var textToSend: String {
        let markdown = segmentController.toMarkdown()
        if formatterMemo?.disableMentions == true { return markdown }
        return mentionInsertionState.getProcessedText(markdown)
    }

    /// Call after changing ``mentionInsertionState`` from outside — the connected layer's
    /// edit prefill registers mentions this way (MC:955) — so the draft redraws them.
    public func noteMentionsChanged() {
        mentionVersion &+= 1
        noteChanged()
    }

    // MARK: Detection and search

    /// Mention detection after a value change (MC:2507-2519): with mentions on and a
    /// formatter, detect at the caret, show the list if a mention is being typed, and drop
    /// tracked mentions whose prompt is gone from the text.
    func mentionValueChanged(text: String, cursor: Int, textFormatters: [any CometChatTextFormatter],
                             disableMentions: Bool) {
        guard !disableMentions, !textFormatters.isEmpty else { return }
        let detected = detectMention(text: text, cursorPosition: cursor, textFormatters: textFormatters)
        mentionDetectionState = detected
        showSuggestionList = detected.isActive
        mentionInsertionState.syncWithText(text)
    }

    /// Compose's `LaunchedEffect(mentionDetectionState)` (MC:630-640): while a mention is
    /// detected, wait 300 ms, then search the formatter; a newer detection cancels the wait.
    /// The `else` branch asks the detection's formatter to forget its rows — and an inactive
    /// detection never has a formatter, so the rows are never cleared (android-bugs #75).
    func runMentionSearch(debounce: Duration = .milliseconds(300)) async {
        let detection = mentionDetectionState
        if detection.isActive, let formatter = detection.activeFormatter {
            do { try await Task.sleep(for: debounce) } catch { return }
            formatter.search(detection.query)
        } else {
            detection.activeFormatter?.search(nil)
        }
    }

    /// The active formatter's rows, loading flag and info — `nil` unless a mention is being
    /// typed, which is when Compose reads them (MC:605-617).
    var activeFormatterSnapshot: FormatterSnapshot? {
        guard mentionDetectionState.isActive, let formatter = mentionDetectionState.activeFormatter else { return nil }
        return FormatterSnapshot(suggestions: formatter.suggestionItemList,
                                 isLoading: formatter.showLoadingIndicator,
                                 infoMessage: formatter.tagInfoMessage,
                                 infoVisible: formatter.tagInfoVisibility)
    }

    /// Copy the formatter's values (MC:619-624).
    func applyFormatterSnapshot(_ snapshot: FormatterSnapshot) {
        suggestionItems = snapshot.suggestions
        isLoadingSuggestions = snapshot.isLoading
        mentionInfoMessage = snapshot.infoMessage
        showMentionInfo = snapshot.infoVisible
    }

    // MARK: Picking and deleting

    /// A suggestion was picked (MC:1135-1194). With a mention detected and a rich-text
    /// segment focused: insert it there, redraw, give the formatter the insertion state's
    /// selection, then `onMentionClick`, then `onTextChanged` with the segment's text. Always:
    /// hide the list and forget the detection.
    ///
    /// `mentionStyle` is what the insertion state stores for the mention. Compose stores the
    /// mentions formatter's style for the item; iOS formatters hold no styles, so the
    /// composer's own mention style is stored for every mention (D-35). Nothing the composer
    /// draws reads it.
    func pickSuggestion(_ item: SuggestionItem, mentionStyle: AttributeContainer?,
                        onMentionClick: ((SuggestionItem) -> Void)?, onTextChanged: ((String) -> Void)?) {
        let detection = mentionDetectionState
        if let formatter = detection.activeFormatter, detection.isActive,
           let focused = segmentController.focusedSegment as? ComposerSegment.Normal {
            let controller = focused.controller
            let current = TextFieldValue(text: controller.state.text,
                                         selectionStart: controller.state.selectionStart,
                                         selectionEnd: controller.state.selectionEnd)
            let updated = mentionInsertionState.insertMention(currentValue: current, mentionState: detection,
                                                              suggestionItem: item, formatter: formatter,
                                                              mentionStyle: mentionStyle)
            mentionVersion &+= 1
            controller.onTextChanged(updated.text, updated.selectionMin, updated.selectionMax)
            noteChanged()
            formatter.setSelectedList(mentionInsertionState.getSelectedSuggestionItems())
            onMentionClick?(item)
            onTextChanged?(updated.text)
        }
        showSuggestionList = false
        suggestionItems = []
        mentionDetectionState = .inactive
    }

    /// Backspace inside a mention deletes the whole mention (MC:2418-2440): when one unit
    /// was removed and the caret now sits inside a tracked mention's span — end excluded —
    /// cut the span out of the previous text, forget the mention, put the caret where it
    /// began, tell `onTextChanged`, and stop detecting. Returns `false` when no mention was
    /// hit, so the edit goes ahead.
    ///
    /// The formatter's selection is left as it was, so the deleted mention's user is still
    /// sent in `mentionedUsers` (android-bugs #76). No typing event: Compose returns before
    /// its typing call.
    func deleteWholeMention(previousText: String, cursor: Int, segment: ComposerSegment.Normal,
                            onTextChanged: ((String) -> Void)?) -> Bool {
        let manager = mentionInsertionState.getMentionsManager()
        guard let mention = manager.getMentions().first(where: { cursor >= $0.spanStart && cursor < $0.spanEnd })
        else { return false }
        let units = Array(previousText.utf16)
        let before = utf16String(units[0..<mention.spanStart])
        let after = mention.spanEnd < units.count ? utf16String(units[mention.spanEnd...]) : ""
        let cleaned = before + after
        manager.removeMention(mention.id)
        mentionInsertionState.syncWithText(cleaned)
        let newCursor = min(max(mention.spanStart, 0), cleaned.utf16.count)
        segment.controller.onTextChanged(cleaned, newCursor, newCursor)
        noteChanged()
        onTextChanged?(cleaned)
        mentionDetectionState = .inactive
        showSuggestionList = false
        return true
    }
}

/// Kotlin `substring` over UTF-16 units.
private func utf16String(_ units: ArraySlice<UInt16>) -> String {
    String(utf16CodeUnits: Array(units), count: units.count)
}

// MARK: - Seeding, for the storybook and its harness

extension MessageComposerInputState {

    /// Types `text` at the first segment's caret and runs mention detection as the text view
    /// does — then, if a mention is detected, searches **at once** (no debounce) and copies
    /// the formatter's rows, so a static render shows the open list. Storybook fixtures only.
    @_spi(ComposerStorybook)
    public func seedTyping(_ text: String, textFormatters: [any CometChatTextFormatter]?,
                           disableMentions: Bool = false) {
        let formatters = resolveTextFormatters(textFormatters, disableMentions: disableMentions)
        guard let first = segmentController.segments.first as? ComposerSegment.Normal else { return }
        segmentController.setFocusedSegment(first.id)
        let state = first.controller.state
        let caret = max(state.selectionStart, state.selectionEnd)
        let ns = state.text as NSString
        let newText = ns.replacingCharacters(in: NSRange(location: caret, length: 0), with: text)
        let newCaret = caret + (text as NSString).length
        first.controller.onTextChanged(newText, newCaret, newCaret)
        noteChanged()
        mentionValueChanged(text: newText, cursor: newCaret, textFormatters: formatters,
                            disableMentions: disableMentions)
        if mentionDetectionState.isActive, let formatter = mentionDetectionState.activeFormatter {
            formatter.search(mentionDetectionState.query)
        }
        if let snapshot = activeFormatterSnapshot { applyFormatterSnapshot(snapshot) }
    }

    /// Picks `item` from the open list, as a tap does. Storybook fixtures only.
    @_spi(ComposerStorybook)
    public func seedPick(_ item: SuggestionItem) {
        pickSuggestion(item, mentionStyle: nil, onMentionClick: nil, onTextChanged: nil)
    }
}

// MARK: - The composer's regions and hooks

extension CometChatMessageComposer {

    /// The formatters this composer renders with (MC:575-581), remembered in the input state.
    var effectiveTextFormatters: [any CometChatTextFormatter] {
        input.resolveTextFormatters(textFormatters, disableMentions: disableMentions)
    }

    /// The style stored with each inserted mention (D-35): the draft's mention colour.
    func composerMentionStyle() -> AttributeContainer {
        var container = AttributeContainer()
        container[AttributeScopes.SwiftUIAttributes.ForegroundColorAttribute.self] = theme.colors(for: colorScheme).primary
        return container
    }

    /// The text view's value-change hook: it reports the raw text and caret, and
    /// `valueChanged` detects once no fence converted the text (MC:2492-2519).
    func mentionInput(_ text: String, _ cursor: Int, _ state: MessageComposerInputState) {
        state.stagedMentionInput = (text, cursor)
    }

    /// Mention detection for the staged value change (MC:2507-2519).
    func detectStagedMention(_ state: MessageComposerInputState) {
        guard let input = state.stagedMentionInput else { return }
        state.stagedMentionInput = nil
        state.mentionValueChanged(text: input.text, cursor: input.cursor, textFormatters: effectiveTextFormatters,
                                  disableMentions: disableMentions)
    }

    /// The text view's single-deletion hook (MC:2419): only with mentions on.
    func mentionBackspace(_ previousText: String, _ cursor: Int, _ segment: ComposerSegment.Normal,
                          _ state: MessageComposerInputState) -> Bool {
        guard !disableMentions else { return false }
        return state.deleteWholeMention(previousText: previousText, cursor: cursor, segment: segment,
                                        onTextChanged: onTextChanged)
    }

    /// Whether the list shows (MC:1120): a mention is being typed, mentions are on, and there
    /// are rows — no loading or empty state of its own.
    static func suggestionListIsVisible(_ state: MessageComposerInputState, disableMentions: Bool) -> Bool {
        state.showSuggestionList && !disableMentions && !state.suggestionItems.isEmpty
    }

    /// Whether the info row shows (MC:1206).
    static func mentionInfoIsVisible(_ state: MessageComposerInputState) -> Bool {
        state.showMentionInfo && !state.mentionInfoMessage.isEmpty
    }

    /// State 20 — the list, inset 8 at the sides and 4 above and below: Compose's padding
    /// and v5's `suggestionContainerView` margins alike. It also runs the debounced search
    /// and copies the active formatter's values, as Compose's effects do.
    @ViewBuilder
    func mentionSuggestionList(_ s: ResolvedComposerStyle) -> some View {
        let state = input
        let visible = Self.suggestionListIsVisible(state, disableMentions: disableMentions)
        let detection = state.mentionDetectionState
        let _ = effectiveTextFormatters
        VStack(spacing: 0) {
            // Keeps the region in the tree while empty, so its effects run.
            Color.clear.frame(height: 0).accessibilityHidden(true)
            if visible {
                CometChatSuggestionList(
                    suggestions: state.suggestionItems,
                    isLoading: state.isLoadingSuggestions,
                    style: suggestionListStyle,
                    showAvatar: true,
                    onItemClick: { item in
                        state.pickSuggestion(item, mentionStyle: composerMentionStyle(),
                                             onMentionClick: onMentionClick, onTextChanged: onTextChanged)
                    },
                    onScrollToBottom: { state.mentionDetectionState.activeFormatter?.onScrollToBottom() })
                    // Glass: the card is inside the container, so it drops its fill and the
                    // container's one material shows through it (spec §4.25). Border, r16 and
                    // v5's shadow stay; `nil` off the glass path leaves v5's `background1`.
                    // `.singleLine` has no container behind it, so the card keeps its fill (ENG-57383).
                    .cardFill(Self.suggestionCardFill(s, layoutMode: layoutMode))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: visible)
        // Keyed on the detection, as Compose's `LaunchedEffect(mentionDetectionState)` is:
        // a new detection cancels the wait and starts another.
        .task(id: detection) { await state.runMentionSearch() }
        .onChange(of: state.activeFormatterSnapshot, initial: true) { _, snapshot in
            if let snapshot { state.applyFormatterSnapshot(snapshot) }
        }
    }

    /// The mention suggestion card's fill. Inside the `.multiLine` container it is the style's
    /// (cleared on the glass path, spec §4.25); `.singleLine` floats over the conversation with no
    /// container behind it, so the card keeps the list's own opaque fill on every path, as the
    /// recorder does and as UIKit's `regionsOnGlass` does (ENG-57383).
    static func suggestionCardFill(_ s: ResolvedComposerStyle, layoutMode: ComposerLayoutMode) -> Color? {
        layoutMode == .multiLine ? s.suggestionCardFill : nil
    }

    /// The mention-limit info row's fill — see ``suggestionCardFill(_:layoutMode:)``: the style's
    /// in `.multiLine`, the opaque `infoBackgroundColor` in `.singleLine` (ENG-57383).
    static func mentionInfoFill(_ s: ResolvedComposerStyle, layoutMode: ComposerLayoutMode) -> Color {
        layoutMode == .multiLine ? s.mentionInfoFill : s.infoBackgroundColor
    }

    /// State 35 — the mention-limit info row, Compose's content (MC:1210-1226) with v5's
    /// look (`LimitedFormatterView.swift:30-62`; appearance spec §4.17): `info.circle` at
    /// 20 pt, 10 pt before the message, 15 pt in from each side, at least 40 pt tall, on the
    /// info background under a 0.2 pt `neutral900` divider — 8 by 4 from the edges, the
    /// suggestions' container margins (CCMC+TF:2674-2690).
    @ViewBuilder
    func mentionInfoRow(_ s: ResolvedComposerStyle) -> some View {
        let state = input
        let visible = Self.mentionInfoIsVisible(state)
        VStack(spacing: 0) {
            if visible {
                let shape = RoundedRectangle(cornerRadius: s.infoCornerRadius)
                HStack(spacing: Self.infoRowIconSpacing) {
                    // The symbol at its own size in the 20-pt box, as v5's image view draws it
                    // (LFV:44-47): scaled to the box, it inked 19.5 pt where v5 inks 16.5.
                    ComposerGlyph(image: s.infoIcon, tint: s.infoIconTint, box: Self.infoRowIconSize)
                        .accessibilityHidden(true)
                    Text(verbatim: state.mentionInfoMessage)
                        .font(s.infoTextStyle)
                        .foregroundStyle(s.infoTextColor)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("cometchat.composer.mentionInfo")
                }
                .padding(.horizontal, Self.infoRowHorizontalPadding)
                .frame(minHeight: Self.infoRowHeight)
                .background(shape.fill(Self.mentionInfoFill(s, layoutMode: layoutMode)))
                .overlay(alignment: .top) {
                    Rectangle().fill(s.infoDividerColor).frame(height: Self.infoRowDividerHeight)
                        .accessibilityHidden(true)
                }
                .clipShape(shape)
                .overlay {
                    if s.infoStrokeWidth > 0 { shape.strokeBorder(s.infoStrokeColor, lineWidth: s.infoStrokeWidth) }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: visible)
    }

    /// v5's `LimitedFormatterView` geometry (LFV:30-62).
    static let infoRowHeight: CGFloat = 40
    static let infoRowHorizontalPadding: CGFloat = 15
    static let infoRowIconSize: CGFloat = 20
    static let infoRowIconSpacing: CGFloat = 10
    static let infoRowDividerHeight: CGFloat = 0.2
}
