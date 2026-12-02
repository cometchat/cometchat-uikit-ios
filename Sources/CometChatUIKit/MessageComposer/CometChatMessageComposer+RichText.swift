import UIKit
import CometChatSDK
import CometChatCore

// The View toolkit's rich text (KT:1304-2569): format toggling, block formats on Enter,
// markdown shortcuts while typing, pasted links, the link dialogs and the selection menu.
// Ported function by function; offsets are UTF-16.

extension CometChatMessageComposer {

    // MARK: - Setup

    /// `initRichTextFormatter` (KT:4499-4508).
    func initRichTextFormatter() {
        if richTextConfiguration.hasAnyEnabled() {
            formatSpanWatcher = FormatSpanWatcher()
            formatSpanWatcher?.attachTo(textView.model)
        }
    }

    /// `setupTextSelectionMenu` (KT:1334-1368): the four items join the selection menu while
    /// rich text is on and the items are shown; a pick toggles the format — inert until a
    /// format is configured (KT:1380).
    func setupTextSelectionMenu() {
        if !enableRichTextFormatting || !showTextSelectionMenuItems {
            textView.selectionMenuHandler = nil
            return
        }
        textView.selectionMenuHandler = { [weak self] format in self?.toggleFormat(format) }
    }

    // MARK: - toggleFormat (KT:1379-1485)

    func toggleFormat(_ format: RichTextFormat) {
        guard richTextConfiguration.hasAnyEnabled() else { return }
        if disabledFormats.contains(format) { return }
        activeFormats = RichTextFormat.toggleFormat(activeFormats, format)
        disabledFormats = RichTextFormat.computeDisabledFormats(activeFormats)
        updateToolbarButtonStates()

        let e = textView.model
        let selStart = e.selectionStart
        let selEnd = e.selectionEnd
        let isCodeFormat = format == .codeBlock || format == .inlineCode
        let isListFormat = format == .bulletList || format == .orderedList
        let isBlockFormat = isListFormat || format == .blockquote
        let isNowActive = activeFormats.contains(format)

        if selStart != selEnd {
            EditableSpanManager.toggleFormat(e, format, selStart, selEnd)
            if isCodeFormat && isNowActive {
                let conflicting: RichTextFormat = format == .codeBlock ? .inlineCode : .codeBlock
                EditableSpanManager.removeFormat(e, selStart, selEnd, conflicting)
            }
            if isCodeFormat {
                if isNowActive {
                    MentionCodeBlockHandler.consumeMentionsInRange(e, selStart, selEnd)
                } else {
                    MentionCodeBlockHandler.restoreMentionsInRange(e, selStart, selEnd)
                }
            }
        } else if isNowActive {
            if isListFormat {
                let conflicting: RichTextFormat = format == .bulletList ? .orderedList : .bulletList
                formatSpanWatcher?.disableFormat(conflicting)
                removeConflictingListSpansOnCurrentLine(e, selStart, conflicting)
            }
            if isCodeFormat {
                let conflicting: RichTextFormat = format == .codeBlock ? .inlineCode : .codeBlock
                formatSpanWatcher?.disableFormat(conflicting)
                let lineStart = findLineStart(e, selStart)
                let lineEnd = findLineEnd(e, selStart)
                if lineStart < lineEnd {
                    EditableSpanManager.removeFormat(e, lineStart, lineEnd, conflicting)
                    EditableSpanManager.applyFormat(e, lineStart, lineEnd, format)
                }
                if format == .codeBlock {
                    formatSpanWatcher?.disableFormat(.bulletList)
                    formatSpanWatcher?.disableFormat(.orderedList)
                    formatSpanWatcher?.disableFormat(.blockquote)
                    if lineStart < lineEnd {
                        EditableSpanManager.removeFormat(e, lineStart, lineEnd, .bulletList)
                        EditableSpanManager.removeFormat(e, lineStart, lineEnd, .orderedList)
                        EditableSpanManager.removeFormat(e, lineStart, lineEnd, .blockquote)
                    }
                }
            }
            formatSpanWatcher?.enableFormatWithSpanUpdate(e, format, selStart)
            if isBlockFormat { insertBlockFormatOnCurrentLine(e, selStart, format) }
        } else {
            formatSpanWatcher?.disableFormatWithSpanUpdate(e, format, selStart)
            if isBlockFormat { removeBlockFormatFromCurrentLine(e, selStart, format) }
            if format == .codeBlock { removeBlockFormatFromCurrentLine(e, selStart, format) }
        }
        textView.render()
    }

    /// KT:1492-1528: an empty line gets a space so the marker shows.
    func insertBlockFormatOnCurrentLine(_ e: ComposerEditable, _ cursorPos: Int, _ format: RichTextFormat) {
        let lineStart = findLineStart(e, cursorPos)
        var lineEnd = findLineEnd(e, cursorPos)
        let searchEnd = min(max(lineEnd, lineStart + 1), e.length)
        if e.spans(lineStart, searchEnd, RichTextFormatSpan.self).contains(where: { $0.formatType == format }) { return }
        isApplyingRichTextStyling = true
        defer { isApplyingRichTextStyling = false }
        if lineStart >= lineEnd {
            e.insert(lineStart, " ")
            lineEnd = lineStart + 1
        }
        let span: RichTextFormatSpan
        switch format {
        case .bulletList: span = BulletListFormatSpan()
        case .orderedList: span = NumberedListFormatSpan(calculateListNumber(e, lineStart))
        case .blockquote: span = BlockquoteFormatSpan()
        default: return
        }
        e.setSpan(span, lineStart, max(lineEnd, lineStart + 1), .inclusiveInclusive)
        e.setSelection(max(lineEnd, lineStart + 1))
    }

    /// KT:1534-1538.
    func removeBlockFormatFromCurrentLine(_ e: ComposerEditable, _ cursorPos: Int, _ format: RichTextFormat) {
        let lineStart = findLineStart(e, cursorPos)
        let lineEnd = findLineEnd(e, cursorPos)
        EditableSpanManager.removeFormat(e, lineStart, max(lineEnd, lineStart + 1), format)
    }

    /// KT:1544-1553.
    func removeConflictingListSpansOnCurrentLine(_ e: ComposerEditable, _ cursorPos: Int, _ conflicting: RichTextFormat) {
        let lineStart = findLineStart(e, cursorPos)
        let lineEnd = findLineEnd(e, cursorPos)
        for span in e.spans(lineStart, max(lineEnd, lineStart + 1), RichTextFormatSpan.self)
            where span.formatType == conflicting {
            e.removeSpan(span)
        }
    }

    func findLineStart(_ e: ComposerEditable, _ position: Int) -> Int { FormatSpanWatcher.findLineStart(e, position) }
    func findLineEnd(_ e: ComposerEditable, _ position: Int) -> Int { FormatSpanWatcher.findLineEnd(e, position) }

    /// KT:1576-1592 — the last numbered line above, whatever lies between.
    func calculateListNumber(_ e: ComposerEditable, _ lineStart: Int) -> Int {
        if lineStart <= 0 { return 1 }
        var scanPos = lineStart - 1
        while scanPos >= 0 {
            var scanLineStart = scanPos
            while scanLineStart > 0 && !e.isChar(scanLineStart - 1, "\n") { scanLineStart -= 1 }
            let spans = e.spans(scanLineStart, scanPos + 1, NumberedListFormatSpan.self)
            if let maxNumber = spans.map(\.number).max() { return maxNumber + 1 }
            scanPos = scanLineStart - 1
            if scanPos < 0 { break }
        }
        return 1
    }

    // MARK: - Enter (KT:1602-1753)

    func handleNewlineForBlockFormats(_ e: ComposerEditable, _ newlinePosition: Int) {
        if newlinePosition <= 0 { return }
        var isDoubleEnter = false
        if e.isChar(newlinePosition - 1, "\n") {
            isDoubleEnter = true
        } else {
            var lineStart = newlinePosition - 1
            while lineStart > 0 && !e.isChar(lineStart - 1, "\n") { lineStart -= 1 }
            var lineIsEmpty = true
            for i in lineStart..<newlinePosition {
                let c = e.unit(at: i)
                if c != 0x20 && c != 0x200B && c != 0x09 { lineIsEmpty = false; break }
            }
            if lineIsEmpty {
                let w = formatSpanWatcher
                isDoubleEnter = w?.isPendingFormat(.bulletList) == true || w?.isPendingFormat(.orderedList) == true
                    || w?.isPendingFormat(.codeBlock) == true || w?.isPendingFormat(.blockquote) == true
            }
        }

        if isDoubleEnter {
            let emptyLineStart: Int
            if newlinePosition > 0 && e.isChar(newlinePosition - 1, "\n") {
                emptyLineStart = newlinePosition
            } else {
                var start = newlinePosition - 1
                while start > 0 && !e.isChar(start, "\n") { start -= 1 }
                if start > 0 && e.isChar(start, "\n") {
                    emptyLineStart = start + 1
                } else if start == 0 && !e.isChar(0, "\n") {
                    emptyLineStart = 0
                } else {
                    emptyLineStart = start
                }
            }
            let emptyLineEnd = newlinePosition
            guard let watcher = formatSpanWatcher else { return }
            if watcher.isPendingFormat(.bulletList) {
                exitBlockOnEmptyLine(e, emptyLineStart, emptyLineEnd, BulletListFormatSpan.self)
                watcher.disableFormat(.bulletList)
                return
            }
            if watcher.isPendingFormat(.orderedList) {
                exitBlockOnEmptyLine(e, emptyLineStart, emptyLineEnd, NumberedListFormatSpan.self)
                watcher.disableFormat(.orderedList)
                return
            }
            if watcher.isPendingFormat(.codeBlock) {
                truncateBlockSpan(e, newlinePosition, CodeBlockFormatSpan.self)
                watcher.disableFormatWithSpanUpdate(e, .codeBlock, newlinePosition)
                return
            }
            if watcher.isPendingFormat(.blockquote) {
                truncateBlockSpan(e, newlinePosition, BlockquoteFormatSpan.self)
                watcher.disableFormatWithSpanUpdate(e, .blockquote, newlinePosition)
                return
            }
            return
        }

        let prevLineEnd = newlinePosition
        let prevLineStart = findLineStart(e, prevLineEnd > 0 ? prevLineEnd - 1 : 0)

        let bulletSpans = e.spans(prevLineStart, prevLineEnd, BulletListFormatSpan.self)
        if !bulletSpans.isEmpty {
            trimAtNewline(e, bulletSpans, newlinePosition)
            let newLineStart = newlinePosition + 1
            e.insert(newLineStart, " ")
            e.setSpan(BulletListFormatSpan(), newLineStart, newLineStart + 1, .inclusiveInclusive)
            formatSpanWatcher?.enableFormat(.bulletList)
            e.setSelection(newLineStart + 1)
            return
        }

        let numberedSpans = e.spans(prevLineStart, prevLineEnd, NumberedListFormatSpan.self)
        if !numberedSpans.isEmpty {
            trimAtNewline(e, numberedSpans, newlinePosition)
            let nextNumber = (numberedSpans.map(\.number).max() ?? 0) + 1
            let newLineStart = newlinePosition + 1
            e.insert(newLineStart, " ")
            e.setSpan(NumberedListFormatSpan(nextNumber), newLineStart, newLineStart + 1, .inclusiveInclusive)
            formatSpanWatcher?.enableFormat(.orderedList)
            e.setSelection(newLineStart + 1)
            return
        }

        if !e.spans(prevLineStart, prevLineEnd, CodeBlockFormatSpan.self).isEmpty {
            formatSpanWatcher?.enableFormat(.codeBlock)
        }
        if !e.spans(prevLineStart, prevLineEnd, BlockquoteFormatSpan.self).isEmpty {
            formatSpanWatcher?.enableFormat(.blockquote)
        }
    }

    private func trimAtNewline(_ e: ComposerEditable, _ spans: [RichTextFormatSpan], _ newlinePosition: Int) {
        for span in spans where e.spanEnd(span) > newlinePosition {
            let spanStart = e.spanStart(span)
            e.removeSpan(span)
            if spanStart < newlinePosition {
                e.setSpan(span, spanStart, newlinePosition, .exclusiveExclusive)
            }
        }
    }

    func exitBlockOnEmptyLine<T: AnyObject>(_ e: ComposerEditable, _ start: Int, _ end: Int, _ kind: T.Type) {
        if start < end {
            for s in e.spans(start, end, kind) { e.removeSpan(s) }
            e.delete(start, end)
        }
    }

    func truncateBlockSpan<T: RichTextFormatSpan>(_ e: ComposerEditable, _ pos: Int, _ kind: T.Type) {
        for span in e.spans(0, e.length, kind) {
            let ss = e.spanStart(span), se = e.spanEnd(span)
            if se > pos && ss < pos, let flags = e.spanFlags(span) {
                e.removeSpan(span)
                e.setSpan(span, ss, pos, flags)
            }
        }
    }

    // MARK: - Toolbar state (KT:1760-1874)

    /// `updateActiveFormatsFromCursor` (KT:1760-1777).
    func updateActiveFormatsFromCursor() {
        let e = textView.model
        let selStart = e.selectionStart
        let selEnd = e.selectionEnd
        let formats: Set<RichTextFormat>
        if selStart == selEnd {
            let spanFormats = EditableSpanManager.formatsAt(e, selStart)
            let pending = formatSpanWatcher?.getPendingFormats() ?? []
            let disabled = formatSpanWatcher?.getExplicitlyDisabledFormats() ?? []
            formats = spanFormats.union(pending).subtracting(disabled)
        } else {
            formats = EditableSpanManager.formatsInRange(e, selStart, selEnd)
        }
        activeFormats = formats
        disabledFormats = RichTextFormat.computeDisabledFormats(activeFormats)
        updateToolbarButtonStates()
    }

    /// KT:1784-1787.
    func isInsideCodeFormat(_ e: ComposerEditable, _ position: Int) -> Bool {
        let formats = EditableSpanManager.formatsAt(e, position)
        return formats.contains(.codeBlock) || formats.contains(.inlineCode)
    }

    /// `updateToolbarButtonStates` (KT:1793-1819) — both toolbars.
    func updateToolbarButtonStates() {
        richTextToolbar.update(active: activeFormats, disabled: disabledFormats)
        multilineToolbar.update(active: activeFormats, disabled: disabledFormats)
    }

    // MARK: - Pasted markdown (KT:1890-1922, widened — ENG-40695)

    /// A paste's inline markdown becomes formatting: `**hello** world` lands as "hello world" with
    /// "hello" bold, so a copied message pastes back the way it was written. Copy puts the
    /// message's markdown on the clipboard (VM `copyMessage`, `:1044-1066`), and the SwiftUI
    /// composer converts it as it arrives (Compose's `RichTextEditorController` markdown
    /// shortcuts, `:357-503`).
    ///
    /// The View toolkit's paste converts `[text](url)` only (KT:1890-1922) and leaves every
    /// other marker in the composer — the defect ENG-40695 reported; widened here, a recorded
    /// deviation (composer android-bugs.md D-82). The markdown is parsed by Core's
    /// `MarkdownRenderer`, as the edit prefill's is (``MarkdownConverter/fromInlineMarkdown(_:)``).
    func convertPastedMarkdown(_ e: ComposerEditable, _ start: Int, _ end: Int) {
        guard start >= 0, start < end, end <= e.length else { return }
        let pasted = e.substring(start, end)
        let converted = MarkdownConverter.fromInlineMarkdown(pasted)
        guard converted.string != pasted else { return }
        isApplyingRichTextStyling = true
        e.replace(start, end, converted)
        isApplyingRichTextStyling = false
        messageComposerStore.setComposeText(e.string)
    }

    // MARK: - Markdown shortcuts (KT:1933-2331)

    /// KT:1933-2027: ```` ``` ```` at a line start makes a code block; `` `x` `` inline code.
    func handleBacktickAutoTrigger(_ e: ComposerEditable, _ backtickPosition: Int) {
        guard formatSpanWatcher != nil else { return }
        if backtickPosition >= 2 && e.isChar(backtickPosition - 2, "`") && e.isChar(backtickPosition - 1, "`")
            && e.isChar(backtickPosition, "`") {
            let isValidStart = backtickPosition == 2
                || (backtickPosition >= 3 && (e.isChar(backtickPosition - 3, "\n") || e.isChar(backtickPosition - 3, " ")))
            if isValidStart {
                let markerStart = backtickPosition - 2
                e.delete(markerStart, backtickPosition + 1)
                let lineStart = findLineStart(e, markerStart)
                let lineEnd = findLineEnd(e, markerStart)
                let spanCheckEnd = max(lineEnd, lineStart + 1)
                EditableSpanManager.removeFormat(e, lineStart, spanCheckEnd, .bulletList)
                EditableSpanManager.removeFormat(e, lineStart, spanCheckEnd, .orderedList)
                formatSpanWatcher?.disableFormat(.bulletList)
                formatSpanWatcher?.disableFormat(.orderedList)
                for fmt: RichTextFormat in [.bold, .italic, .underline, .strikethrough, .inlineCode, .link] {
                    formatSpanWatcher?.disableFormatWithSpanUpdate(e, fmt, markerStart)
                    EditableSpanManager.removeFormat(e, lineStart, spanCheckEnd, fmt)
                }
                let placeholder = "\u{200B}"
                e.insert(markerStart, placeholder)
                e.setSpan(CodeBlockFormatSpan(), markerStart, markerStart + 1, .inclusiveInclusive)
                e.setSpan(MonospaceSpan(), markerStart, markerStart + 1, .inclusiveInclusive)
                formatSpanWatcher?.enableFormat(.codeBlock)
                e.setSelection(markerStart + 1)
                messageComposerStore.setComposeText(e.string)
                updateActiveFormatsFromCursor()
                return
            }
        }
        if backtickPosition >= 2 {
            var openingBacktickPos = -1
            var i = backtickPosition - 1
            while i >= 0 {
                if e.isChar(i, "`") {
                    if i < backtickPosition - 1 { openingBacktickPos = i }
                    break
                }
                if e.isChar(i, "\n") { break }
                i -= 1
            }
            if openingBacktickPos >= 0 {
                let content = e.substring(openingBacktickPos + 1, backtickPosition)
                if KotlinString.isNotBlank(content) {
                    e.delete(backtickPosition, backtickPosition + 1)
                    e.delete(openingBacktickPos, openingBacktickPos + 1)
                    let spanEnd = openingBacktickPos + (content as NSString).length
                    e.setSpan(InlineCodeFormatSpan(), openingBacktickPos, spanEnd, .exclusiveExclusive)
                    e.setSelection(spanEnd)
                    messageComposerStore.setComposeText(e.string)
                    updateActiveFormatsFromCursor()
                }
            }
        }
    }

    /// KT:2037-2121: `- `, `N. ` and `> ` at a line start.
    func handleListSyntaxAutoTrigger(_ e: ComposerEditable, _ spacePosition: Int) {
        guard formatSpanWatcher != nil else { return }
        let lineStart = findLineStart(e, spacePosition)
        let prefix = e.substring(lineStart, spacePosition)

        func makeLine() -> Int {
            e.delete(lineStart, spacePosition + 1)
            var lineEnd = findLineEnd(e, lineStart)
            if lineEnd == lineStart {
                e.insert(lineStart, "\u{200B}")
                lineEnd = lineStart + 1
            }
            return lineEnd
        }

        if prefix == "-" {
            if !e.spans(lineStart, spacePosition + 1, BulletListFormatSpan.self).isEmpty { return }
            let lineEnd = makeLine()
            e.setSpan(BulletListFormatSpan(), lineStart, max(lineEnd, lineStart + 1), .inclusiveInclusive)
            formatSpanWatcher?.clearExplicitlyDisabled(.bulletList)
            formatSpanWatcher?.enableFormat(.bulletList)
            e.setSelection(max(lineEnd, lineStart + 1))
            messageComposerStore.setComposeText(e.string)
            updateActiveFormatsFromCursor()
            return
        }
        if Self.isDigitsDot(prefix) {
            if !e.spans(lineStart, spacePosition + 1, NumberedListFormatSpan.self).isEmpty { return }
            let number = Self.parseDigits(String(prefix.dropLast())) ?? 1
            let lineEnd = makeLine()
            e.setSpan(NumberedListFormatSpan(number), lineStart, max(lineEnd, lineStart + 1), .inclusiveInclusive)
            formatSpanWatcher?.clearExplicitlyDisabled(.orderedList)
            formatSpanWatcher?.enableFormat(.orderedList)
            e.setSelection(max(lineEnd, lineStart + 1))
            messageComposerStore.setComposeText(e.string)
            updateActiveFormatsFromCursor()
            return
        }
        if prefix == ">" {
            if !e.spans(lineStart, spacePosition + 1, BlockquoteFormatSpan.self).isEmpty { return }
            let lineEnd = makeLine()
            e.setSpan(BlockquoteFormatSpan(), lineStart, max(lineEnd, lineStart + 1), .inclusiveInclusive)
            formatSpanWatcher?.enableFormat(.blockquote)
            e.setSelection(max(lineEnd, lineStart + 1))
            messageComposerStore.setComposeText(e.string)
            updateActiveFormatsFromCursor()
        }
    }

    /// Java's `\d+\.` matched against the whole prefix — `\d` is any Unicode digit there.
    static func isDigitsDot(_ s: String) -> Bool {
        guard s.hasSuffix("."), s.count >= 2 else { return false }
        return s.dropLast().allSatisfy { $0.isNumber && $0.unicodeScalars.allSatisfy { $0.properties.numericType == .decimal } }
    }

    /// Kotlin's `toInt()` on decimal digits of any script; `nil` on overflow
    /// (`NumberFormatException`).
    static func parseDigits(_ s: String) -> Int? {
        var value = 0
        for scalar in s.unicodeScalars {
            guard let d = scalar.properties.numericValue, scalar.properties.numericType == .decimal else { return nil }
            let (m, o1) = value.multipliedReportingOverflow(by: 10)
            let (a, o2) = m.addingReportingOverflow(Int(d))
            if o1 || o2 || a > Int(Int32.max) { return nil }
            value = a
        }
        return value
    }

    /// KT:2129-2192: `**x**` and `~~x~~` when the closing marker is typed.
    func handleInlineFormatAutoTrigger(_ e: ComposerEditable, _ position: Int) {
        guard formatSpanWatcher != nil else { return }
        let typed = e.unit(at: position)
        for (marker, format) in [(UInt16(0x2A), RichTextFormat.bold), (UInt16(0x7E), RichTextFormat.strikethrough)] {
            guard typed == marker, position >= 4, e.unit(at: position - 1) == marker else { continue }
            let contentEnd = position - 1
            var openingEnd = -1
            var i = contentEnd - 1
            while i >= 1 {
                if e.unit(at: i) == marker && e.unit(at: i - 1) == marker { openingEnd = i; break }
                if e.isChar(i, "\n") { break }
                i -= 1
            }
            if openingEnd >= 1 {
                let openingStart = openingEnd - 1
                let content = e.substring(openingEnd + 1, contentEnd)
                if KotlinString.isNotBlank(content) {
                    e.delete(position - 1, position + 1)
                    e.delete(openingStart, openingStart + 2)
                    let spanEnd = openingStart + (content as NSString).length
                    EditableSpanManager.applyFormat(e, openingStart, spanEnd, format)
                    e.setSelection(spanEnd)
                    messageComposerStore.setComposeText(e.string)
                    updateActiveFormatsFromCursor()
                    return
                }
            }
        }
    }

    /// KT:2202-2231: `_x_` when the closing `_` is typed.
    ///
    /// **Deviation (android-bugs.md L306):** Kotlin opens the run at the nearest `_` before the
    /// caret, so typing `my_var and other_` italicised "var and other" and dropped both
    /// underscores. The run is Core's shared underscore rule instead
    /// (`MarkdownRenderer.underscoreItalicOpener`): delimiters on a word boundary, never inside a
    /// bare URL. A run still stays on one line, as Kotlin's scan does.
    func handleItalicAutoTrigger(_ e: ComposerEditable, _ position: Int) {
        guard formatSpanWatcher != nil, position >= 2 else { return }
        let contentEnd = position
        let openingPos = MarkdownRenderer.underscoreItalicOpener(closingAt: position, in: e.string) ?? -1
        if openingPos >= 0 && openingPos < contentEnd {
            let content = e.substring(openingPos + 1, contentEnd)
            if KotlinString.isNotBlank(content) && !content.contains("\n") {
                e.delete(contentEnd, contentEnd + 1)
                e.delete(openingPos, openingPos + 1)
                let spanEnd = openingPos + (content as NSString).length
                EditableSpanManager.applyFormat(e, openingPos, spanEnd, .italic)
                e.setSelection(spanEnd)
                messageComposerStore.setComposeText(e.string)
                updateActiveFormatsFromCursor()
            }
        }
    }

    /// KT:2239-2277: `<u>x</u>` when its `>` is typed.
    func handleUnderlineAutoTrigger(_ e: ComposerEditable, _ position: Int) {
        guard formatSpanWatcher != nil, position >= 3 else { return }
        let text = e.string
        let closingStart = position - 3
        if closingStart < 0 { return }
        guard e.substring(closingStart, position + 1) == "</u>" else { return }
        let openingTag = "<u>"
        let openingPos = KotlinString.lastIndexOf(text, openingTag, closingStart - 1)
        if openingPos < 0 { return }
        if e.substring(openingPos, closingStart).contains("\n") { return }
        let contentStart = openingPos + 3
        let contentEnd = closingStart
        guard contentStart <= contentEnd else { return }
        let content = e.substring(contentStart, contentEnd)
        if KotlinString.isBlank(content) { return }
        e.delete(closingStart, position + 1)
        e.delete(openingPos, openingPos + 3)
        let spanEnd = openingPos + (content as NSString).length
        EditableSpanManager.applyFormat(e, openingPos, spanEnd, .underline)
        e.setSelection(spanEnd)
        messageComposerStore.setComposeText(e.string)
        updateActiveFormatsFromCursor()
    }

    /// KT:2284-2331: `[text](url)` when its `)` is typed.
    func handleLinkAutoTrigger(_ e: ComposerEditable, _ position: Int) {
        guard formatSpanWatcher != nil, position >= 4 else { return }
        var urlOpenParen = -1
        var i = position - 1
        while i >= 0 {
            if e.isChar(i, "(") { urlOpenParen = i; break }
            if e.isChar(i, "\n") { return }
            i -= 1
        }
        if urlOpenParen < 0 { return }
        if urlOpenParen < 1 || !e.isChar(urlOpenParen - 1, "]") { return }
        let closeBracket = urlOpenParen - 1
        var openBracket = -1
        i = closeBracket - 1
        while i >= 0 {
            if e.isChar(i, "[") { openBracket = i; break }
            if e.isChar(i, "\n") { return }
            i -= 1
        }
        if openBracket < 0 { return }
        let linkText = e.substring(openBracket + 1, closeBracket)
        let url = e.substring(urlOpenParen + 1, position)
        if KotlinString.isBlank(linkText) || KotlinString.isBlank(url) { return }
        e.delete(openBracket, position + 1)
        e.insert(openBracket, linkText)
        let spanEnd = openBracket + (linkText as NSString).length
        EditableSpanManager.applyLinkFormat(e, openBracket, spanEnd, url)
        e.setSelection(spanEnd)
        messageComposerStore.setComposeText(e.string)
        updateActiveFormatsFromCursor()
    }

    // MARK: - Links (KT:2349-2569)

    /// `showLinkDialog` (KT:2349-2372).
    func showLinkDialog() {
        if disabledFormats.contains(.link) { return }
        let e = textView.model
        let selStart = e.selectionStart
        let selEnd = e.selectionEnd
        if selStart != selEnd {
            let selected = e.substring(min(selStart, selEnd), max(selStart, selEnd))
            if let url = EditableSpanManager.linkUrl(e, selStart, selEnd) {
                showEditLinkDialog(selected, url, selStart, selEnd)
            } else {
                showAddLinkDialog(selected, "", selStart, selEnd, isEditMode: false)
            }
        } else {
            showAddLinkDialog("", "", selStart, selEnd, isEditMode: false)
        }
    }

    /// The Add / Edit Link dialog (KT:2410-2467), drawn as v5's alert: text and URL trimmed;
    /// with a URL, the selection is replaced and linked, or the text inserted and linked, or
    /// the selection linked as it is.
    func showAddLinkDialog(_ initialText: String, _ initialUrl: String, _ selStart: Int, _ selEnd: Int,
                           isEditMode: Bool) {
        // From the link popup's Edit, the editor is still marked as presenting: nothing to show
        // it in, so it has gone.
        guard let host = presentingController else {
            linkEditorDismissed()
            return
        }
        isLinkEditorPresenting = true
        host.present(makeAddLinkDialog(initialText, initialUrl, selStart, selEnd, isEditMode: isEditMode), animated: true)
    }

    /// A link alert the toolbar opened has gone, whichever way: the toolbar no longer stays up for
    /// it, so it follows the text's focus again — even when the focus doesn't come back (ENG-57383).
    func linkEditorDismissed() {
        guard isLinkEditorPresenting else { return }
        isLinkEditorPresenting = false
        updateToolbarVisibility(animated: true)
    }

    func makeAddLinkDialog(_ initialText: String, _ initialUrl: String, _ selStart: Int, _ selEnd: Int,
                           isEditMode: Bool) -> ComposerLinkDialog {
        ComposerLinkAlerts.addLink(title: isEditMode ? CometChatStrings.composerEditLink : CometChatStrings.composerAddLink,
                                   text: initialText, url: initialUrl) { [weak self] text, url in
            self?.applyLink(text, url, selStart, selEnd)
        } onDismiss: { [weak self] in
            self?.linkEditorDismissed()
        }
    }

    /// Save's work (KT:2442-2463): a blank URL changes nothing.
    func applyLink(_ text: String, _ url: String, _ selStart: Int, _ selEnd: Int) {
        let text = KotlinString.trim(text)
        let url = KotlinString.trim(url)
        guard !url.isEmpty else { return }
        let e = textView.model
        if !text.isEmpty && selStart != selEnd {
            e.replace(selStart, selEnd, text)
            EditableSpanManager.applyLinkFormat(e, selStart, selStart + (text as NSString).length, url)
        } else if !text.isEmpty {
            e.insert(selStart, text)
            EditableSpanManager.applyLinkFormat(e, selStart, selStart + (text as NSString).length, url)
        } else if selStart != selEnd {
            EditableSpanManager.applyLinkFormat(e, selStart, selEnd, url)
        }
        updateActiveFormatsFromCursor()
        textView.render()
    }

    /// The link popup (KT:2478-2532), as v5's alert: the URL (tap opens it), Edit, Remove.
    func showEditLinkDialog(_ text: String, _ url: String, _ selStart: Int, _ selEnd: Int) {
        guard let host = presentingController else { return }
        let alert = makeEditLinkPopup(text, url, selStart, selEnd)
        isLinkEditorPresenting = true
        host.present(alert, animated: true) { [weak self, weak alert] in
            guard let alert else { return }
            ComposerLinkAlerts.installTaps(on: alert, url: url,
                                           onDismiss: { self?.linkEditorDismissed() }, openURL: { self?.openLink(url) })
        }
    }

    func makeEditLinkPopup(_ text: String, _ url: String, _ selStart: Int, _ selEnd: Int) -> UIAlertController {
        ComposerLinkAlerts.linkOptions(
            url: url, linkColor: theme.composerConstant(.composerDraftLink),
            onEdit: { [weak self] in self?.showAddLinkDialog(text, url, selStart, selEnd, isEditMode: true) },
            onRemove: { [weak self] in self?.removeLink(selStart, selEnd) },
            onDismiss: { [weak self] in self?.linkEditorDismissed() })
    }

    /// Remove's work (KT:2518-2524): the link goes, the text stays.
    func removeLink(_ selStart: Int, _ selEnd: Int) {
        EditableSpanManager.removeFormat(textView.model, selStart, selEnd, .link)
        updateActiveFormatsFromCursor()
        textView.render()
    }

    /// A tap on the URL (KT:2496-2507): opened, `https://` added when it has no scheme.
    func openLink(_ url: String) {
        var urlToOpen = url
        if !urlToOpen.hasPrefix("http://") && !urlToOpen.hasPrefix("https://") { urlToOpen = "https://" + urlToOpen }
        if let link = URL(string: urlToOpen) { window?.windowScene.map { _ in UIApplication.shared.open(link) } }
    }

    /// `setupLinkClickDetection` (KT:2539-2569): a tap closes the sticker keyboard, and a
    /// tap on a link opens its popup instead of placing the caret.
    func setupLinkClickDetection() {
        textView.onTap = { [weak self] offset in
            guard let self else { return false }
            if self.isStickerKeyboardVisible { self.hideStickerKeyboard() }
            let e = self.textView.model
            guard let offset, offset >= 0, offset < e.length else { return false }
            guard let span = e.spans(offset, offset, LinkFormatSpan.self).first else { return false }
            let start = e.spanStart(span), end = e.spanEnd(span)
            self.showEditLinkDialog(e.substring(start, end), span.url, start, end)
            return true
        }
    }

    // MARK: - Trailing toolbar view (KT:5687-5724)

    func applyRichTextToolbarTrailingView() {
        guard let listener = richTextToolbarTrailingViewListener else { return }
        let input = ClassicComposerInputController(composer: self)
        richTextToolbar.setTrailingView(listener(user, group, input))
    }
}

// MARK: - ComposerInputController

/// The View toolkit's `ClassicComposerInputController` (`ClassicComposerInputController.kt`):
/// Core's input handle over this composer's text. Edits go through the text, so the
/// composer's watchers see them; format toggles go through the composer's own handling.
@MainActor
final class ClassicComposerInputController: @preconcurrency ComposerInputController {
    private weak var composer: CometChatMessageComposer?

    init(composer: CometChatMessageComposer) { self.composer = composer }

    private var editable: ComposerEditable? { composer?.textView.model }

    var text: String { editable?.string ?? "" }

    var selection: ClosedRange<Int> {
        guard let e = editable else { return 0...0 }
        let s = max(0, e.selectionStart), t = max(0, e.selectionEnd)
        return min(s, t)...max(s, t)
    }

    var isCursorCollapsed: Bool { editable.map { $0.selectionStart == $0.selectionEnd } ?? true }

    func insertAtCursor(_ textToInsert: String) {
        guard let e = editable else { return }
        let start = min(max(min(e.selectionStart, e.selectionEnd), 0), e.length)
        let end = min(max(max(e.selectionStart, e.selectionEnd), start), e.length)
        e.replace(start, end, textToInsert)
        e.setSelection(min(start + (textToInsert as NSString).length, e.length))
        composer?.textView.push()
    }

    func replaceSelection(_ replacement: String) { insertAtCursor(replacement) }

    func toggleFormat(_ format: RichTextFormat) { composer?.toggleFormat(format) }

    func mentionRanges() -> [ClosedRange<Int>] {
        guard let e = editable else { return [] }
        return e.allSpans(NonEditableSpan.self).map { e.spanStart($0)...e.spanEnd($0) }
    }
}
