import Foundation

/// The rich-text editor both toolkits drive — Android's `RichTextEditorController`
/// (`chatuikit-core/…/core/formatter/RichTextEditorController.kt`), ported line for line.
///
/// It sits between a toolkit's text view and ``RichTextSpanManager``, through
/// ``RichTextEditorState``:
///
/// 1. **Typing inside a formatted span** — new characters inherit its formats (the span
///    manager extends a span whose end is the insertion point).
/// 2. **Pending formats** — with a collapsed caret, tapping Bold marks bold pending; the
///    next typed character gets it.
/// 3. **Disabled formats** — inside a bold span, tapping Bold off stops new text
///    inheriting bold.
/// 4. **Selection toggle** — with a selection, the format is added or removed across it.
/// 5. **Line formats** — bullet list, ordered list and blockquote are text prefixes
///    (`- `, `1. `, `> `); toggling adds or removes them.
///
/// Typing `**x**`, `_x_`, `~~x~~`, `<u>x</u>`, `` `x` `` or `[x](url)` converts to the
/// format; Return continues a list or quote and leaves it on an empty item.
///
/// Offsets are UTF-16 code units. A reference type, as on Android.
public final class RichTextEditorController {

    /// Android's `RichTextEditorController.Listener`.
    public protocol Listener: AnyObject {
        /// Called after every change to ``RichTextEditorController/state`` — text, selection,
        /// spans or formats.
        func onStateChanged()
    }

    /// The state this controller edits; toolkits render from it.
    public let state: RichTextEditorState

    // Held strongly, as Android holds them; clear with `setListener(nil)`.
    private var listener: (any Listener)?
    private var mentionSpanProvider: (any MentionSpanProvider)?

    /// Creates a controller over `state`, a fresh one by default.
    public init(state: RichTextEditorState = RichTextEditorState()) {
        self.state = state
    }

    /// Sets the listener told of every state change; `nil` removes it. Held strongly.
    public func setListener(_ listener: (any Listener)?) {
        self.listener = listener
    }

    /// Sets the provider the controller uses to consume mentions when code formatting is
    /// applied, and to restore them when it is removed.
    public func setMentionSpanProvider(_ provider: (any MentionSpanProvider)?) {
        self.mentionSpanProvider = provider
    }

    private func notifyChanged() {
        listener?.onStateChanged()
    }

    // MARK: - Text change handling

    /// Called by the toolkit whenever the text view's value changes. Diffs the old and new
    /// text, moves spans, applies pending formats, continues lists and converts markdown
    /// shortcuts.
    public func onTextChanged(_ newText: String, _ newSelectionStart: Int, _ newSelectionEnd: Int) {
        let oldText = state.text
        let manager = state.spanManager

        if newText == oldText && Array(newText.utf16) == Array(oldText.utf16) {
            // Only selection changed — update selection and clear pending/disabled
            state.setSelection(newSelectionStart, newSelectionEnd)
            notifyChanged()
            return
        }

        // Diff: find common prefix and suffix
        let prefixLen = commonPrefixLength(oldText, newText)
        let suffixLen = commonSuffixLength(oldText, newText, prefixLen)

        let oldEnd = KotlinText.length(oldText) - suffixLen
        let newEnd = KotlinText.length(newText) - suffixLen

        // Save pending/disabled before any state mutation
        let hadPendingFormats = state.pendingFormats
        let hadDisabledFormats = state.disabledFormats

        // Process deletion
        if oldEnd > prefixLen {
            manager.onTextDeleted(prefixLen, oldEnd)
        }

        // Process insertion
        if newEnd > prefixLen {
            let insertLen = newEnd - prefixLen
            manager.onTextInserted(prefixLen, insertLen)

            // Which formats the inserted text gets: pending formats first, else those
            // inherited from the span (minus disabled).
            let formatsToApply: Set<RichTextFormat>
            if !hadPendingFormats.isEmpty {
                formatsToApply = hadPendingFormats
            } else {
                let inherited = manager.getFormatsAt(prefixLen)
                formatsToApply = inherited.subtracting(hadDisabledFormats).filter(Self.isInlineFormat)
            }

            if !formatsToApply.isEmpty {
                // Add only the formats not already on the (extended) span.
                let existingFormats = manager.getFormatsAt(prefixLen)
                let newFormats = formatsToApply.subtracting(existingFormats)
                for format in newFormats {
                    manager.addFormat(prefixLen, prefixLen + insertLen, format)
                }

                // Remove formats the user explicitly disabled from the inserted range.
                for format in hadDisabledFormats where existingFormats.contains(format) {
                    manager.removeFormat(prefixLen, prefixLen + insertLen, format)
                }
            } else if !hadDisabledFormats.isEmpty {
                // No formats to apply, but some were disabled — remove them from inserted range
                let existingFormats = manager.getFormatsAt(prefixLen)
                for format in hadDisabledFormats where existingFormats.contains(format) {
                    manager.removeFormat(prefixLen, prefixLen + insertLen, format)
                }
            }
        }

        // Update state — use internal setter that does NOT clear pending/disabled
        state.setText(newText)
        state.setSelectionInternal(newSelectionStart, newSelectionEnd)

        // Clear pending formats after they've been consumed by an insertion
        if newEnd > prefixLen && !hadPendingFormats.isEmpty {
            state.pendingFormats.removeAll()
        }
        // Clear disabled formats after they've been consumed
        if newEnd > prefixLen && !hadDisabledFormats.isEmpty {
            state.disabledFormats.removeAll()
        }

        // Auto-continue list/blockquote when a newline is inserted
        if newEnd > prefixLen {
            let insertedText = KotlinText.substring(newText, prefixLen, newEnd)
            if insertedText == "\n" {
                // Check if inline code was active at the newline position before splitting
                let hadInlineCode = manager.getFormatsAt(prefixLen).contains(.inlineCode)
                // Inline code does not span newlines — end the span at the newline
                manager.splitInlineCodeAtNewline(prefixLen)
                // Re-add inline code as pending so it continues on the new line
                if hadInlineCode {
                    state.pendingFormats.insert(.inlineCode)
                }
                handleNewlineAutoContinuation(newSelectionStart)
            }
        }

        // Detect and convert markdown shortcuts (e.g., **bold**, _italic_, etc.)
        detectAndConvertInlineMarkdownShortcuts()
        detectAndConvertLinePrefixMarkdownShortcuts()
        detectAndConvertLinkMarkdownShortcut()

        // When text is fully cleared, reset all format state so toolbar deselects everything
        if state.text.isEmpty {
            state.pendingFormats.removeAll()
            state.disabledFormats.removeAll()
            state.spanManager.clear()
        }

        notifyChanged()
    }

    // MARK: - List / blockquote auto-continuation

    /// After a newline, continues the previous line's list or quote prefix on the new line
    /// (`1. a` → `2. `, `- a` → `- `, `> a` → `> `), or, when the previous line was an
    /// empty prefix, removes it instead (leaving the list or quote).
    private func handleNewlineAutoContinuation(_ cursorPos: Int) {
        let text = state.text
        if cursorPos <= 0 || cursorPos > KotlinText.length(text) { return }

        // The newline is at cursorPos - 1
        if KotlinText.charOrNull(text, cursorPos - 1) != 0x0A { return }

        // Find the previous line
        let textBeforeNewline = KotlinText.substring(text, 0, cursorPos - 1)
        let lastLineStart = KotlinText.lastIndexOf(textBeforeNewline, "\n") + 1
        let previousLine = KotlinText.substring(textBeforeNewline, lastLineStart)

        // Check ordered list: "1. content"
        if let orderedMatch = Self.orderedLineRegex.find(previousLine) {
            let currentNumber = KotlinText.toIntOrNull(orderedMatch.groups[1]) ?? 0
            let content = orderedMatch.groups[2]
            if !KotlinText.isBlank(content) {
                // Add next numbered item (Kotlin's Int wraps)
                let nextPrefix = "\(currentNumber &+ 1). "
                insertAutoContinuationPrefix(cursorPos, nextPrefix)
            } else {
                // Empty numbered line — remove prefix (exit list mode)
                removeEmptyLinePrefix(lastLineStart, cursorPos)
            }
            return
        }

        // Check bullet list: "- content" or "• content"
        if let bulletMatch = Self.bulletLineRegex.find(previousLine) {
            let marker = bulletMatch.groups[1]
            let content = bulletMatch.groups[2]
            if !KotlinText.isBlank(content) {
                insertAutoContinuationPrefix(cursorPos, "\(marker) ")
            } else {
                removeEmptyLinePrefix(lastLineStart, cursorPos)
            }
            return
        }

        // Check blockquote: "> content"
        if KotlinText.startsWith(previousLine, "> ") {
            let content = KotlinText.substring(previousLine, 2)
            if !KotlinText.isBlank(content) {
                insertAutoContinuationPrefix(cursorPos, "> ")
            } else {
                removeEmptyLinePrefix(lastLineStart, cursorPos)
            }
            return
        }
    }

    /// Inserts a continuation prefix (`2. `, `- `, `> `) at the caret after a newline.
    private func insertAutoContinuationPrefix(_ cursorPos: Int, _ prefix: String) {
        let text = state.text
        let newText = KotlinText.substring(text, 0, cursorPos) + prefix + KotlinText.substring(text, cursorPos)
        let prefixLength = KotlinText.length(prefix)
        // Adjust spans for the inserted prefix
        state.spanManager.onTextInserted(cursorPos, prefixLength)
        state.setText(newText)
        state.setSelectionInternal(cursorPos + prefixLength, cursorPos + prefixLength)
    }

    /// Removes an empty prefix line (`2. ` with nothing after it) and the newline just
    /// typed, leaving the list or quote: `- hello\n- \n` → `- hello\n`, caret on the empty
    /// line.
    private func removeEmptyLinePrefix(_ lineStart: Int, _ cursorPos: Int) {
        let text = state.text
        let afterCursor = KotlinText.substring(text, cursorPos)

        let removeFrom = lineStart
        let removeTo = cursorPos

        let newText = KotlinText.substring(text, 0, removeFrom) + afterCursor
        let deleteLen = removeTo - removeFrom
        if deleteLen > 0 {
            state.spanManager.onTextDeleted(removeFrom, removeTo)
        }
        state.setText(newText)
        let caret = min(max(removeFrom, 0), KotlinText.length(newText))
        state.setSelectionInternal(caret, caret)
    }

    /// Prefixes each pasted line when multi-line text is pasted into a list or quote line.
    ///
    /// Private and never called on Android either (`RichTextEditorController.kt:294`);
    /// ported so the file matches.
    private func handleMultiLinePasteContinuation(_ insertStart: Int, _ insertEnd: Int) {
        let text = state.text

        // Find the line that contains the insertion point
        let lineStart = KotlinText.lastIndexOf(text, "\n", max(insertStart - 1, 0)) + 1
        let lineEndIndex = KotlinText.indexOf(text, "\n", lineStart)
        let lineText = KotlinText.substring(text, lineStart, lineEndIndex < 0 ? KotlinText.length(text) : lineEndIndex)

        // Determine the prefix of the current line
        let prefix: String?
        if KotlinText.startsWith(lineText, "- ") {
            prefix = "- "
        } else if KotlinText.startsWith(lineText, "> ") {
            prefix = "> "
        } else if Self.orderedLineMatch.matches(lineText) {
            prefix = nil // Ordered list needs special handling
        } else {
            return // No prefix on current line, nothing to do
        }

        // For ordered lists, we need to increment the number for each line
        let isOrderedList = prefix == nil && Self.orderedLineMatch.matches(lineText)
        let baseNumber: Int32 = isOrderedList
            ? (Self.orderedNumberRegex.find(lineText).flatMap { KotlinText.toIntOrNull($0.groups[1]) } ?? 1)
            : 0

        // Find newlines within the inserted range and add prefixes
        let insertedText = KotlinText.substring(text, insertStart, insertEnd)
        if !KotlinText.contains(insertedText, "\n") { return }

        var sb = ""
        let lines = KotlinText.split(insertedText, "\n")
        var lineNumber = baseNumber &+ 1

        for (i, line) in lines.enumerated() {
            if i > 0 {
                sb += "\n"
                // Add prefix to each new line
                if isOrderedList {
                    sb += "\(lineNumber). "
                    lineNumber = lineNumber &+ 1
                } else if let prefix {
                    sb += prefix
                }
            }
            sb += line
        }

        let newInsertedText = sb
        if newInsertedText == insertedText { return } // No change needed

        // Replace the inserted range with the prefixed version
        let newText = KotlinText.substring(text, 0, insertStart) + newInsertedText + KotlinText.substring(text, insertEnd)
        let lengthDiff = KotlinText.length(newInsertedText) - KotlinText.length(insertedText)

        // Adjust spans for the extra characters
        if lengthDiff > 0 {
            state.spanManager.onTextDeleted(insertStart, insertEnd)
            state.spanManager.onTextInserted(insertStart, KotlinText.length(newInsertedText))
        }

        state.setText(newText)
        let newCursorPos = min(max(state.selectionStart + lengthDiff, 0), KotlinText.length(newText))
        state.setSelectionInternal(newCursorPos, newCursorPos)
    }

    // MARK: - Markdown shortcut detection

    /// Converts the **first** completed inline markdown pattern anywhere in the text —
    /// wherever the caret is. Checked in order: bold, italic, strikethrough, underline,
    /// inline code; text already carrying the format is not converted again.
    private func detectAndConvertInlineMarkdownShortcuts() {
        let text = state.text
        if KotlinText.length(text) < 3 { return }

        // Try each pattern — first match wins
        if tryConvertPattern(text, Self.boldShortcut, openLen: 2, .bold) { return }
        if tryConvertPattern(text, Self.italicShortcut, openLen: 1, .italic) { return }
        if tryConvertPattern(text, Self.strikethroughShortcut, openLen: 2, .strikethrough) { return }
        if tryConvertPattern(text, Self.underlineShortcut, openLen: 3, .underline) { return }
        if tryConvertPattern(text, Self.inlineCodeShortcut, openLen: 1, .inlineCode) { return }
    }

    /// Android's five `tryConvertPattern…` functions, which differ only in these arguments.
    private func tryConvertPattern(_ text: String, _ regex: KotlinRegex, openLen: Int,
                                   _ format: RichTextFormat) -> Bool {
        guard let match = regex.find(text) else { return false }
        let content = match.groups[1]
        if content.isEmpty { return false }
        // Don't convert if the content already has the format (avoid re-triggering)
        let contentStartInText = match.start + openLen
        if state.spanManager.getFormatsAt(contentStartInText).contains(format) { return false }

        applyInlineShortcut(match.start, contentStartInText,
                            contentStartInText + KotlinText.length(content), match.end,
                            content, format)
        return true
    }

    /// Removes the markers of a converted shortcut and applies the format to its content.
    private func applyInlineShortcut(_ openMarkerStart: Int, _ contentStart: Int, _ contentEnd: Int,
                                     _ closeMarkerEnd: Int, _ content: String, _ format: RichTextFormat) {
        let manager = state.spanManager
        let contentLength = KotlinText.length(content)

        // Build new text without markers
        let text = state.text
        let newText = KotlinText.substring(text, 0, openMarkerStart) + content + KotlinText.substring(text, closeMarkerEnd)

        // Adjust spans: delete the entire marked range, then re-insert just the content
        manager.onTextDeleted(openMarkerStart, closeMarkerEnd)
        manager.onTextInserted(openMarkerStart, contentLength)

        // Apply the format to the content range
        manager.addFormat(openMarkerStart, openMarkerStart + contentLength, format)

        // Update state
        state.setText(newText)
        let newCursor = openMarkerStart + contentLength
        state.setSelectionInternal(newCursor, newCursor)

        // Pending, so the toolbar shows it active and the next character continues it
        state.pendingFormats.insert(format)
    }

    /// Line-prefix shortcuts (`- `, `> `, `1. ` at a line start). On Android every branch
    /// is empty — the prefix already is the format — so this has no effect; ported so the
    /// call sequence matches.
    private func detectAndConvertLinePrefixMarkdownShortcuts() {
        let text = state.text
        let cursor = state.selectionStart
        if !state.isCursorCollapsed || cursor < 2 { return }

        // Find the start of the current line
        let lineStart = KotlinText.lastIndexOf(text, "\n", cursor - 1) + 1
        let lineContent = KotlinText.substring(text, lineStart, cursor)

        if lineContent == "- " || lineContent == "> " || Self.orderedPrefixOnly.matches(lineContent) {
            // Nothing to do — the auto-continuation system handles this.
        }
    }

    /// Converts `[text](url)` ending at the caret into a link over `text`.
    private func detectAndConvertLinkMarkdownShortcut() {
        let text = state.text
        let cursor = state.selectionStart
        if !state.isCursorCollapsed || cursor < 5 { return } // minimum: [x](y) = 6 chars

        // Check if cursor is right after a closing )
        if KotlinText.char(text, cursor - 1) != 0x29 { return }

        // Find the matching ( for the URL part
        let urlEnd = cursor - 1
        let urlOpenParen = KotlinText.lastIndexOf(text, "](", urlEnd - 1)
        if urlOpenParen < 0 { return }

        let urlStart = urlOpenParen + 2
        if urlStart >= urlEnd { return } // empty URL
        let url = KotlinText.substring(text, urlStart, urlEnd)
        if url.isEmpty { return }

        // Find the opening [ for the display text
        let displayTextEnd = urlOpenParen
        let bracketOpen = KotlinText.lastIndexOf(text, "[", displayTextEnd - 1)
        if bracketOpen < 0 { return }

        let displayTextStart = bracketOpen + 1
        if displayTextStart >= displayTextEnd { return } // empty display text
        let displayText = KotlinText.substring(text, displayTextStart, displayTextEnd)
        if displayText.isEmpty { return }

        // No brackets inside the display text, no parentheses inside the URL
        if KotlinText.contains(displayText, "[") || KotlinText.contains(displayText, "]") { return }
        if KotlinText.contains(url, "(") || KotlinText.contains(url, ")") { return }

        let manager = state.spanManager
        let displayLength = KotlinText.length(displayText)

        // Build new text: replace [text](url) with just text
        let fullMatchStart = bracketOpen
        let fullMatchEnd = cursor
        let newText = KotlinText.substring(text, 0, fullMatchStart) + displayText + KotlinText.substring(text, fullMatchEnd)

        // Adjust spans
        manager.onTextDeleted(fullMatchStart, fullMatchEnd)
        manager.onTextInserted(fullMatchStart, displayLength)

        // Apply LINK format and store URL
        let linkStart = fullMatchStart
        let linkEnd = fullMatchStart + displayLength
        manager.addFormat(linkStart, linkEnd, .link)
        manager.setLinkUrl(linkStart, url)

        // Update state
        state.setText(newText)
        state.setSelectionInternal(linkEnd, linkEnd)
    }

    /// Detects a line that is exactly ```` ``` ```` before the caret and removes it. Returns
    /// true when found, so ``SegmentComposerController`` inserts a code block; not called
    /// by ``onTextChanged(_:_:_:)``.
    public func detectTripleBacktickShortcut() -> Bool {
        let text = state.text
        let cursor = state.selectionStart
        if !state.isCursorCollapsed || cursor < 3 { return false }

        // Find the start of the current line
        let lineStart = KotlinText.lastIndexOf(text, "\n", cursor - 1) + 1
        let lineContent = KotlinText.substring(text, lineStart, cursor)

        // Check if the line contains exactly ```
        if lineContent == "```" {
            // Remove the ``` from the text
            let newText = KotlinText.substring(text, 0, lineStart) + KotlinText.substring(text, cursor)
            let manager = state.spanManager
            manager.onTextDeleted(lineStart, cursor)
            state.setText(newText)
            let caret = min(lineStart, KotlinText.length(newText))
            state.setSelectionInternal(caret, caret)
            return true
        }
        return false
    }

    // MARK: - Programmatic text edits

    /// Inserts `textToInsert` at the caret, replacing any selection, and moves the caret to
    /// its end. Goes through ``onTextChanged(_:_:_:)`` so spans and pending formats stay
    /// consistent. The entry point for custom toolbar buttons, via ``ComposerInputController``.
    public func insertAtCursor(_ textToInsert: String) {
        let start = min(state.selectionStart, state.selectionEnd)
        let end = max(state.selectionStart, state.selectionEnd)
        let newText = KotlinText.substring(state.text, 0, start) + textToInsert + KotlinText.substring(state.text, end)
        let caret = start + KotlinText.length(textToInsert)
        onTextChanged(newText, caret, caret)
    }

    /// Replaces the selection with `replacement`; with a collapsed caret, inserts it.
    public func replaceSelection(_ replacement: String) {
        insertAtCursor(replacement)
    }

    // MARK: - Format toggle

    /// Toggles `format` — at the caret (pending/disabled) or across the selection. Does
    /// nothing when the format is incompatible with the other active formats.
    public func toggleFormat(_ format: RichTextFormat) {
        // Check compatibility
        if !FormatCompatibility.isCompatible(format, state.activeFormats.subtracting([format])) {
            return
        }

        if state.isCursorCollapsed {
            toggleFormatAtCursor(format)
        } else {
            toggleFormatOnSelection(format)
        }
        notifyChanged()
    }

    private func toggleFormatAtCursor(_ format: RichTextFormat) {
        if !Self.isInlineFormat(format) {
            toggleLineFormat(format)
            return
        }

        // Links are immune to inline formatting — reject if cursor is inside a LINK span
        if format != .link {
            let linkSpan = state.spanManager.findLinkSpanAt(state.selectionStart)
                ?? (state.selectionStart > 0 ? state.spanManager.findLinkSpanAt(state.selectionStart - 1) : nil)
            if linkSpan != nil { return }
        }

        // Check formats at cursor AND at cursor-1 to handle span boundary
        let formatsAtCursor = state.spanManager.getFormatsAt(state.selectionStart)
        let formatsBeforeCursor: Set<RichTextFormat> = state.selectionStart > 0
            ? state.spanManager.getFormatsAt(state.selectionStart - 1) : []
        let currentSpanFormats = formatsAtCursor.union(formatsBeforeCursor)

        let isActiveInSpan = currentSpanFormats.contains(format)
        let isPending = state.pendingFormats.contains(format)
        let isDisabled = state.disabledFormats.contains(format)

        if isActiveInSpan && !isDisabled {
            // Format is active from span — disable it so new text won't inherit
            state.pendingFormats.remove(format)
            state.disabledFormats.insert(format)
        } else if isPending {
            // Format was pending — remove it (toggle off)
            state.pendingFormats.remove(format)
        } else {
            // Format is not active — add as pending
            state.disabledFormats.remove(format)
            state.pendingFormats.insert(format)
        }
    }

    private func toggleFormatOnSelection(_ format: RichTextFormat) {
        let start = state.selectionStart
        let end = state.selectionEnd

        if !Self.isInlineFormat(format) {
            toggleLineFormat(format)
            return
        }

        // Links are immune to inline formatting — reject when the whole selection is in one link
        if format != .link {
            if let linkSpan = state.spanManager.findLinkSpanAt(start),
               linkSpan.start <= start && linkSpan.end >= end { return }
        }

        let manager = state.spanManager
        let isActive = manager.getFormatsInRange(start, end).contains(format)

        if isActive {
            manager.removeFormat(start, end, format)
            // When removing INLINE_CODE, restore any consumed mentions in the range
            if format == .inlineCode {
                restoreMentionsInRange(start, end)
            }
        } else {
            // When applying INLINE_CODE, convert any mentions in the range to plain text
            if format == .inlineCode {
                consumeMentionsInRange(start, end)
            }
            manager.addFormat(start, end, format)
        }
    }

    /// Toggles a line format (bullet list, ordered list, blockquote) on every line the
    /// selection touches.
    private func toggleLineFormat(_ format: RichTextFormat) {
        let text = state.text
        let selStart = state.selectionStart
        let selEnd = state.selectionEnd

        let lineStart = KotlinText.lastIndexOf(text, "\n", max(selStart - 1, 0)) + 1
        let lineEndIndex = KotlinText.indexOf(text, "\n", selEnd)
        let lineEnd = lineEndIndex == -1 ? KotlinText.length(text) : lineEndIndex
        let affectedText = KotlinText.substring(text, lineStart, lineEnd)
        let lines = KotlinText.split(affectedText, "\n")

        let allHaveFormat = lines.allSatisfy { line in
            switch format {
            case .bulletList: KotlinText.startsWith(line, "- ") || KotlinText.startsWith(line, "• ")
            case .orderedList: Self.orderedLineMatch.matches(line)
            case .blockquote: KotlinText.startsWith(line, "> ")
            default: false
            }
        }

        let newLines: [String]
        if allHaveFormat {
            newLines = lines.map { line in
                switch format {
                case .bulletList: KotlinText.removePrefix(KotlinText.removePrefix(line, "- "), "• ")
                case .orderedList: Self.orderedPrefixRegex.replaceAll(line, with: "")
                case .blockquote: KotlinText.removePrefix(line, "> ")
                default: line
                }
            }
        } else {
            // Determine starting number for ordered list by counting preceding numbered lines
            let startNumber: Int32
            if format == .orderedList && lineStart > 0 {
                let textBefore = KotlinText.substring(text, 0, lineStart)
                let precedingLines = KotlinText.split(textBefore, "\n")
                let lastNumberedLine = precedingLines.last { Self.orderedLineMatch.matches($0) }
                let lastNumber = lastNumberedLine
                    .flatMap { Self.orderedNumberRegex.find($0) }
                    .flatMap { KotlinText.toIntOrNull($0.groups[1]) } ?? 0
                startNumber = lastNumber &+ 1
            } else {
                startNumber = 1
            }
            newLines = lines.enumerated().map { index, line in
                var cleanLine = KotlinText.removePrefix(KotlinText.removePrefix(line, "- "), "• ")
                cleanLine = Self.orderedPrefixRegex.replaceAll(cleanLine, with: "")
                cleanLine = KotlinText.removePrefix(cleanLine, "> ")
                switch format {
                case .bulletList: return "- \(cleanLine)"
                case .orderedList: return "\(startNumber &+ Int32(truncatingIfNeeded: index)). \(cleanLine)"
                case .blockquote: return "> \(cleanLine)"
                default: return cleanLine
                }
            }
        }

        let newAffectedText = newLines.joined(separator: "\n")
        let newText = KotlinText.substring(text, 0, lineStart) + newAffectedText + KotlinText.substring(text, lineEnd)
        let lengthDiff = KotlinText.length(newAffectedText) - KotlinText.length(affectedText)
        let newLength = KotlinText.length(newText)

        state.setText(newText)
        // Both ends are within the affected lines, so both shift by the full difference.
        state.setSelectionInternal(min(max(selStart + lengthDiff, 0), newLength),
                                   min(max(selEnd + lengthDiff, 0), newLength))
    }

    // MARK: - Mention consumption

    /// Turns every mention in `start..<end` into plain text, keeping each as a
    /// ``ConsumedMentionSpan`` for later restoration. Called when inline code or a code
    /// block is applied; the other formats leave mentions intact.
    public func consumeMentionsInRange(_ start: Int, _ end: Int) {
        guard let provider = mentionSpanProvider else { return }
        let mentions = provider.getMentionsInRange(start, end)
        if mentions.isEmpty { return }

        for mention in mentions {
            let consumed = ConsumedMentionSpan(id: mention.id, text: mention.displayText,
                                               suggestionItem: mention.suggestionItem,
                                               textAppearance: mention.textAppearance)
            // Keyed by start position so it can be found for restoration
            state.consumedMentionSpans[mention.start] = consumed
            // Remove the mention span (converts to plain text visually)
            provider.removeMentionSpan(mention.start, mention.end)
        }
    }

    // MARK: - Mention restoration

    /// Restores every consumed mention whose start is in `start..<end`. Called when inline
    /// code or a code block is removed.
    public func restoreMentionsInRange(_ start: Int, _ end: Int) {
        guard let provider = mentionSpanProvider else { return }
        let consumedEntries = state.consumedMentionSpans
            .filter { $0.key >= start && $0.key < end }
            .sorted { $0.key < $1.key }
        if consumedEntries.isEmpty { return }

        for (pos, consumed) in consumedEntries {
            if !consumed.canRestore() { continue }
            let mentionEnd = pos + KotlinText.length(consumed.text ?? "")
            provider.restoreMentionSpan(pos, mentionEnd, consumed)
            state.consumedMentionSpans.removeValue(forKey: pos)
        }
    }

    // MARK: - Link

    /// Inserts `displayText` as a link to `url` at the caret, or over the selection. The
    /// link sheds any inline format it inherits, and the pending and disabled formats are
    /// cleared so they do not bleed into text typed after it.
    public func applyLink(_ displayText: String, _ url: String) {
        let text = state.text
        let selStart = state.selectionStart
        let selEnd = state.selectionEnd
        let displayLength = KotlinText.length(displayText)

        let linkStart = selStart
        let linkEnd = selStart + displayLength

        if selStart != selEnd {
            let newText = KotlinText.substring(text, 0, selStart) + displayText + KotlinText.substring(text, selEnd)
            state.spanManager.onTextDeleted(selStart, selEnd)
            state.spanManager.onTextInserted(selStart, displayLength)
            state.spanManager.addFormat(linkStart, linkEnd, .link)
            state.spanManager.setLinkUrl(linkStart, url)
            state.setText(newText)
            state.setSelectionInternal(linkEnd, linkEnd)
        } else {
            let newText = KotlinText.substring(text, 0, selStart) + displayText + KotlinText.substring(text, selStart)
            state.spanManager.onTextInserted(selStart, displayLength)
            state.spanManager.addFormat(linkStart, linkEnd, .link)
            state.spanManager.setLinkUrl(linkStart, url)
            state.setText(newText)
            state.setSelectionInternal(linkEnd, linkEnd)
        }

        // Links are immune to inline formatting — strip any inherited inline formats
        for fmt in Self.inlineFormatsToStrip {
            state.spanManager.removeFormat(linkStart, linkEnd, fmt)
        }

        // Clear any pending formats so they don't bleed into text typed after the link
        state.pendingFormats.removeAll()
        state.disabledFormats.removeAll()

        notifyChanged()
    }

    /// Removes the link format from `spanStart..<spanEnd`, keeping the text.
    public func removeLink(_ spanStart: Int, _ spanEnd: Int) {
        state.spanManager.removeFormat(spanStart, spanEnd, .link)
        state.spanManager.removeLinkUrl(spanStart)
        notifyChanged()
    }

    /// Replaces the link at `oldStart..<oldEnd` with `newDisplayText` linking to `newUrl`.
    public func editLink(_ oldStart: Int, _ oldEnd: Int, _ newDisplayText: String, _ newUrl: String) {
        let text = state.text

        // Remove old link format and URL
        state.spanManager.removeFormat(oldStart, oldEnd, .link)
        state.spanManager.removeLinkUrl(oldStart)

        // Replace the text in the range
        let newText = KotlinText.substring(text, 0, oldStart) + newDisplayText + KotlinText.substring(text, oldEnd)
        state.spanManager.onTextDeleted(oldStart, oldEnd)
        state.spanManager.onTextInserted(oldStart, KotlinText.length(newDisplayText))

        // Apply new link format and URL
        let linkEnd = oldStart + KotlinText.length(newDisplayText)
        state.spanManager.addFormat(oldStart, linkEnd, .link)
        state.spanManager.setLinkUrl(oldStart, newUrl)

        // Strip inherited inline formats from the link range
        for fmt in Self.inlineFormatsToStrip {
            state.spanManager.removeFormat(oldStart, linkEnd, fmt)
        }

        state.setText(newText)
        state.setSelectionInternal(linkEnd, linkEnd)
        notifyChanged()
    }

    // MARK: - Serialisation

    /// The markdown for the current text and spans.
    public func toMarkdown() -> String { state.spanManager.toMarkdown(state.text) }

    /// Replaces the content with `markdown` parsed into text and spans, caret at the end.
    public func fromMarkdown(_ markdown: String) {
        let (plainText, spans) = state.spanManager.fromMarkdown(markdown)
        // Save link URLs that were parsed during fromMarkdown before clearing
        let parsedLinkUrls = state.spanManager.linkUrlMap
        state.spanManager.clear()
        for span in spans {
            for format in span.formats {
                state.spanManager.addFormat(span.start, span.end, format)
            }
        }
        // Restore link URLs after re-adding formats
        for (start, url) in parsedLinkUrls {
            state.spanManager.setLinkUrl(start, url)
        }
        state.setText(plainText)
        let length = KotlinText.length(plainText)
        state.setSelectionInternal(length, length)
        notifyChanged()
    }

    /// Resets the state to empty and notifies the listener.
    public func clear() {
        state.clear()
        notifyChanged()
    }

    // MARK: - Helpers

    static func isInlineFormat(_ format: RichTextFormat) -> Bool {
        RichTextSpanManager.isInlineFormat(format)
    }

    private static let inlineFormatsToStrip: [RichTextFormat] = [.bold, .italic, .underline, .strikethrough, .inlineCode]

    private func commonPrefixLength(_ a: String, _ b: String) -> Int {
        let ua = Array(a.utf16), ub = Array(b.utf16)
        let limit = min(ua.count, ub.count)
        for i in 0..<limit where ua[i] != ub[i] { return i }
        return limit
    }

    private func commonSuffixLength(_ a: String, _ b: String, _ prefixLen: Int) -> Int {
        let ua = Array(a.utf16), ub = Array(b.utf16)
        let maxSuffix = min(ua.count - prefixLen, ub.count - prefixLen)
        var i = 0
        while i < maxSuffix {
            if ua[ua.count - 1 - i] != ub[ub.count - 1 - i] { return i }
            i += 1
        }
        return max(maxSuffix, 0)
    }

    // Kotlin's `\d` is ASCII; `.` stops at Java's line terminators (see `KotlinRegex`).
    private static let d = "[0-9]"
    static let orderedLineRegex = KotlinRegex("^(\(d)+)\\. (\(KotlinRegex.dot)*)$")
    private static let bulletLineRegex = KotlinRegex("^([•\\-]) (\(KotlinRegex.dot)*)$")
    /// `^\d+\. .*`, for `matches`.
    static let orderedLineMatch = KotlinRegex("^\(d)+\\. \(KotlinRegex.dot)*")
    private static let orderedNumberRegex = KotlinRegex("^(\(d)+)\\. ")
    /// `^\d+\. `, for removing the prefix.
    static let orderedPrefixRegex = KotlinRegex("^\(d)+\\. ")
    private static let orderedPrefixOnly = KotlinRegex("^\(d)+\\. $")
    private static let boldShortcut = KotlinRegex("\\*\\*(\(KotlinRegex.dot)+?)\\*\\*")
    /// Not Android's `(?<!_)_([^_]+)_(?!_)`: typing `snake_case and more_` must not italicise
    /// "case and more" — the shared word-boundary rule (L306).
    private static let italicShortcut = KotlinRegex.underscoreItalic
    private static let strikethroughShortcut = KotlinRegex("~~(\(KotlinRegex.dot)+?)~~")
    private static let underlineShortcut = KotlinRegex("<u>(\(KotlinRegex.dot)+?)</u>")
    private static let inlineCodeShortcut = KotlinRegex("(?<!`)`([^`]+)`(?!`)")
}
