import Foundation

/// The composer's input as an ordered list of ``ComposerSegment``s — rich-text segments
/// and code blocks — Android's `SegmentComposerController`
/// (`chatuikit-core/…/core/formatter/SegmentComposerController.kt`), ported line for line.
///
/// Rich-text segments are edited through their ``RichTextEditorController``; code
/// segments hold plain text. Every code segment has a rich-text segment before and after
/// it. ``toMarkdown()`` serialises the lot into the wire format (SCC:660-677); Android has
/// no `fromMarkdown` here. Offsets are UTF-16. A reference type, as on Android.
public final class SegmentComposerController {

    /// Android's `SegmentComposerController.Listener`.
    public protocol Listener: AnyObject {
        /// Called when segments are added, removed or converted, or focus is requested.
        func onSegmentsChanged()
    }

    // Held strongly, as Android holds it; clear with `setListener(nil)`.
    private var listener: (any Listener)?
    private var nextId = 0
    private var _segments: [ComposerSegment] = []

    /// The segments, in order.
    public var segments: [ComposerSegment] { _segments }

    /// The focused segment's id, kept by the toolkit.
    public private(set) var focusedSegmentId: String?

    /// The segment to focus after the next rebuild — for example, after leaving a code
    /// block, when the target may need a rebuild to become visible.
    public private(set) var pendingFocusSegmentId: String?

    /// Creates a controller with one empty rich-text segment.
    public init() {
        _segments.append(ComposerSegment.Normal(id: genId()))
    }

    /// Sets the listener told of segment changes; `nil` removes it. Held strongly.
    public func setListener(_ listener: (any Listener)?) { self.listener = listener }
    private func genId() -> String { defer { nextId += 1 }; return "seg\(nextId)" }
    private func notifyChanged() { listener?.onSegmentsChanged() }

    // MARK: - Focus

    /// Records `segmentId` as focused, for the toolkit to call when a segment gains focus.
    /// Does not notify the listener or request focus — see ``focusSegment(_:)``.
    public func setFocusedSegment(_ segmentId: String) { focusedSegmentId = segmentId }

    /// Focuses a segment: sets ``focusedSegmentId`` and ``pendingFocusSegmentId``, which the
    /// toolkit consumes to move keyboard focus.
    public func focusSegment(_ segmentId: String) {
        focusedSegmentId = segmentId
        pendingFocusSegmentId = segmentId
        notifyChanged()
    }

    /// Returns and clears the pending focus, once the toolkit has applied it.
    public func consumePendingFocus() -> String? {
        let id = pendingFocusSegmentId
        pendingFocusSegmentId = nil
        return id
    }

    /// The segment with ``focusedSegmentId``, or `nil`.
    public var focusedSegment: ComposerSegment? {
        _segments.first { $0.id == focusedSegmentId }
    }

    /// True when the focused segment is a code block.
    public var isTypingInCode: Bool { focusedSegment is ComposerSegment.Code }

    // MARK: - Code block operations

    /// If the focused rich-text segment has ```` ``` ```` alone on the caret's line, removes
    /// it and inserts a code block. Call after text changes. Returns true if inserted.
    public func detectAndInsertCodeBlockShortcut() -> Bool {
        guard let focused = focusedSegment as? ComposerSegment.Normal else { return false }
        if focused.controller.detectTripleBacktickShortcut() {
            insertCodeBlock()
            return true
        }
        return false
    }

    /// Converts a pasted fenced block in the focused rich-text segment into a code segment,
    /// with the text before and after it in new rich-text segments. Call before
    /// ``detectAndInsertCodeBlockShortcut()``. Returns true if converted.
    public func detectAndConvertPastedCodeBlocks() -> Bool {
        guard let focused = focusedSegment as? ComposerSegment.Normal,
              let idx = indexOf(focused) else { return false }

        let fullText = focused.controller.state.text
        if !KotlinText.contains(fullText, "```") { return false }

        // The first and last ``` must be different, and not overlapping
        let firstBacktick = KotlinText.indexOf(fullText, "```")
        let lastBacktick = KotlinText.lastIndexOf(fullText, "```")
        if firstBacktick == lastBacktick { return false }
        if lastBacktick < firstBacktick + 3 { return false }

        // Extract code content between the fences, skipping a language and one newline
        let afterOpening = firstBacktick + 3
        var contentStart = afterOpening
        while contentStart < lastBacktick && KotlinText.isLetterOrDigit(KotlinText.char(fullText, contentStart)) {
            contentStart += 1
        }
        if contentStart < lastBacktick && KotlinText.char(fullText, contentStart) == 0x0A { contentStart += 1 }

        let codeContent = KotlinText.trimEnd(KotlinText.substring(fullText, contentStart, lastBacktick), "\n")

        // Text before and after the fences
        let textBefore = KotlinText.trim(KotlinText.substring(fullText, 0, firstBacktick))
        let textAfter = KotlinText.trim(KotlinText.substring(fullText, lastBacktick + 3))

        var newSegments = Array(_segments[0..<idx])

        let beforeNormal = ComposerSegment.Normal(id: genId())
        if !textBefore.isEmpty {
            let n = KotlinText.length(textBefore)
            beforeNormal.controller.onTextChanged(textBefore, n, n)
        }
        newSegments.append(beforeNormal)

        let codeSegment = ComposerSegment.Code(id: genId(), text: codeContent)
        newSegments.append(codeSegment)

        let afterNormal = ComposerSegment.Normal(id: genId())
        if !textAfter.isEmpty {
            let n = KotlinText.length(textAfter)
            afterNormal.controller.onTextChanged(textAfter, n, n)
        }
        newSegments.append(afterNormal)

        newSegments.append(contentsOf: _segments[(idx + 1)...])
        _segments = newSegments

        // Focus the code segment so the user sees their pasted code
        focusedSegmentId = codeSegment.id
        pendingFocusSegmentId = codeSegment.id
        notifyChanged()
        return true
    }

    /// In a code block, removes it; otherwise inserts one.
    public func toggleCodeBlock() {
        switch focusedSegment {
        case let code as ComposerSegment.Code: removeCodeSegment(code)
        default: insertCodeBlock()
        }
    }

    /// Moves all the focused rich-text segment's text into a code block, stripping line
    /// prefixes; the rich-text segment is left empty. With no text, inserts an empty block.
    public func convertAllToCodeBlock() {
        let focusedIdx = _segments.firstIndex { $0.id == focusedSegmentId } ?? -1
        let idx = focusedIdx >= 0 ? focusedIdx : _segments.count - 1
        guard idx >= 0, idx < _segments.count, let current = _segments[idx] as? ComposerSegment.Normal else { return }

        let fullText = current.controller.state.text
        CometChatLog.emit(.debug, .state, "convertAllToCodeBlock",
                          [.state("focusedIdx=\(focusedIdx) idx=\(idx) segments=\(_segments.count)")])

        if fullText.isEmpty {
            CometChatLog.emit(.debug, .state, "convertAllToCodeBlock: empty text, inserting a code block")
            insertCodeBlock()
            return
        }

        let stripped = stripLineFormatPrefixes(fullText)

        // Fresh rich-text segments, not the old one, so no text view keeps stale text
        var newSegments = Array(_segments[0..<idx])
        newSegments.append(ComposerSegment.Normal(id: genId()))
        let codeSegment = ComposerSegment.Code(id: genId(), text: stripped)
        newSegments.append(codeSegment)
        newSegments.append(ComposerSegment.Normal(id: genId()))
        newSegments.append(contentsOf: _segments[(idx + 1)...])

        _segments = newSegments
        focusedSegmentId = codeSegment.id
        pendingFocusSegmentId = codeSegment.id
        notifyChanged()
    }

    /// Moves only the caret's paragraph into a code block when the text has line formats
    /// and several paragraphs; otherwise converts all of it.
    public func convertCursorParagraphToCodeBlock() {
        guard let focused = focusedSegment as? ComposerSegment.Normal,
              let idx = indexOf(focused) else { return }

        let fullText = focused.controller.state.text
        let cursorPos = focused.controller.state.selectionStart

        CometChatLog.emit(.debug, .state, "convertCursorParagraph",
                          [.state("cursorPos=\(cursorPos) textLen=\(KotlinText.length(fullText))")])

        // Check if text has any line format prefixes (blockquote/list)
        let hasLineFormats = KotlinText.lines(fullText).contains { line in
            KotlinText.startsWith(line, "> ") || KotlinText.startsWith(line, "- ") ||
                KotlinText.startsWith(line, "• ") || RichTextEditorController.orderedLineMatch.matches(line)
        }

        // If no line formats or single paragraph, convert ALL text to code block
        if !hasLineFormats || !KotlinText.contains(fullText, "\n") {
            CometChatLog.emit(.debug, .state, "convertCursorParagraph: converting all")
            convertAllToCodeBlock()
            return
        }

        // Has line formats + multiple paragraphs → only convert cursor paragraph
        let length = KotlinText.length(fullText)
        let safeCursor = min(max(cursorPos, 0), length)
        let paraStart: Int
        if safeCursor > 0 {
            let nl = KotlinText.lastIndexOf(fullText, "\n", max(safeCursor - 1, 0))
            paraStart = nl < 0 ? 0 : nl + 1
        } else {
            paraStart = 0
        }
        let paraEndIndex = KotlinText.indexOf(fullText, "\n", safeCursor)
        let paraEnd = paraEndIndex < 0 ? length : paraEndIndex

        var textBefore = paraStart > 0 ? KotlinText.substring(fullText, 0, paraStart - 1) : ""
        let paragraph = KotlinText.substring(fullText, paraStart, paraEnd)
        let textAfter = paraEnd < length ? KotlinText.substring(fullText, paraEnd + 1) : ""

        // Trim trailing empty format-only lines from textBefore (a lone "> " or "- ")
        while !textBefore.isEmpty {
            let lastLineStart = KotlinText.lastIndexOf(textBefore, "\n") + 1
            let lastLine = KotlinText.substring(textBefore, lastLineStart)
            let strippedLine = RichTextEditorController.orderedPrefixRegex.replaceAll(
                KotlinText.removePrefix(KotlinText.removePrefix(KotlinText.removePrefix(lastLine, "> "), "- "), "• "),
                with: "")
            if KotlinText.isBlank(strippedLine) {
                textBefore = lastLineStart > 0 ? KotlinText.substring(textBefore, 0, lastLineStart - 1) : ""
            } else {
                break
            }
        }

        let strippedParagraph = stripLineFormatPrefixes(paragraph)

        var newSegments = Array(_segments[0..<idx])

        if !textBefore.isEmpty {
            let beforeNormal = ComposerSegment.Normal(id: genId())
            let n = KotlinText.length(textBefore)
            beforeNormal.controller.onTextChanged(textBefore, n, n)
            newSegments.append(beforeNormal)
        } else {
            newSegments.append(ComposerSegment.Normal(id: genId()))
        }

        let codeSegment = ComposerSegment.Code(id: genId(), text: strippedParagraph)
        newSegments.append(codeSegment)

        if !textAfter.isEmpty {
            let afterNormal = ComposerSegment.Normal(id: genId())
            let n = KotlinText.length(textAfter)
            afterNormal.controller.onTextChanged(textAfter, n, n)
            newSegments.append(afterNormal)
        } else {
            newSegments.append(ComposerSegment.Normal(id: genId()))
        }

        newSegments.append(contentsOf: _segments[(idx + 1)...])

        _segments = newSegments
        focusedSegmentId = codeSegment.id
        pendingFocusSegmentId = codeSegment.id
        notifyChanged()
    }

    /// Moves the paragraph at `cursorPosition` out of the focused code block into a
    /// rich-text segment, optionally with a line format; the rest stays in code blocks.
    public func extractParagraphFromCodeBlock(_ cursorPosition: Int, _ applyFormat: RichTextFormat? = nil) {
        guard let focused = focusedSegment as? ComposerSegment.Code,
              let idx = indexOf(focused) else { return }

        let fullText = focused.text
        CometChatLog.emit(.debug, .state, "extractParagraph",
                          [.state("cursorPos=\(cursorPosition) textLen=\(KotlinText.length(fullText)) applyFormat=\(applyFormat.map { "\($0)" } ?? "null")")])

        // Find the paragraph boundaries at cursor position
        let length = KotlinText.length(fullText)
        let safeCursor = min(max(cursorPosition, 0), length)
        let paraStart: Int
        if safeCursor > 0 {
            let nl = KotlinText.lastIndexOf(fullText, "\n", max(safeCursor - 1, 0))
            paraStart = nl < 0 ? 0 : nl + 1
        } else {
            paraStart = 0
        }
        let paraEndIndex = KotlinText.indexOf(fullText, "\n", safeCursor)
        let paraEnd = paraEndIndex < 0 ? length : paraEndIndex

        let textBefore = paraStart > 0 ? KotlinText.substring(fullText, 0, paraStart - 1) : ""
        let paragraph = KotlinText.substring(fullText, paraStart, paraEnd)
        let textAfter = paraEnd < length ? KotlinText.substring(fullText, paraEnd + 1) : ""

        // Apply line format prefix if requested
        let formattedParagraph: String
        switch applyFormat {
        case .blockquote: formattedParagraph = "> \(paragraph)"
        case .bulletList: formattedParagraph = "- \(paragraph)"
        case .orderedList: formattedParagraph = "1. \(paragraph)"
        default: formattedParagraph = paragraph
        }

        var newSegments = Array(_segments[0..<idx])

        // Code block for text before the paragraph, with a rich-text segment before it
        if !textBefore.isEmpty {
            if newSegments.isEmpty || !(newSegments.last is ComposerSegment.Normal) {
                newSegments.append(ComposerSegment.Normal(id: genId()))
            }
            newSegments.append(ComposerSegment.Code(id: genId(), text: textBefore))
        }

        // Rich-text segment for the extracted paragraph
        let extractedNormal = ComposerSegment.Normal(id: genId())
        if !formattedParagraph.isEmpty {
            let n = KotlinText.length(formattedParagraph)
            extractedNormal.controller.onTextChanged(formattedParagraph, n, n)
        }
        newSegments.append(extractedNormal)

        // Code block for text after the paragraph
        if !textAfter.isEmpty {
            newSegments.append(ComposerSegment.Code(id: genId(), text: textAfter))
            newSegments.append(ComposerSegment.Normal(id: genId()))
        }

        newSegments.append(contentsOf: _segments[(idx + 1)...])

        CometChatLog.emit(.debug, .state, "extractParagraph: result", [.count(newSegments.count)])

        _segments = newSegments
        focusedSegmentId = extractedNormal.id
        pendingFocusSegmentId = extractedNormal.id
        // Merge any adjacent rich-text segments the extraction produced
        mergeAdjacentNormals()
        notifyChanged()
    }

    /// Inserts a code block at the focused rich-text segment:
    /// a selection becomes the code; a caret at the end keeps the text and adds an empty
    /// block below; a caret inside moves its line into the block; an empty segment gets an
    /// empty block. Line prefixes are stripped from all three parts.
    public func insertCodeBlock() {
        let focusedIdx = _segments.firstIndex { $0.id == focusedSegmentId } ?? -1
        let idx = focusedIdx >= 0 ? focusedIdx : _segments.count - 1
        let current: ComposerSegment? = idx >= 0 && idx < _segments.count ? _segments[idx] : nil

        var textBefore = ""
        var codeContent = ""
        var textAfter = ""

        if let current = current as? ComposerSegment.Normal {
            let state = current.controller.state
            let fullText = state.text
            let length = KotlinText.length(fullText)
            let selStart = state.selectionStart
            let selEnd = state.selectionEnd

            if selStart != selEnd {
                // A selection becomes the code
                textBefore = KotlinText.substring(fullText, 0, selStart)
                codeContent = KotlinText.substring(fullText, selStart, selEnd)
                textAfter = KotlinText.substring(fullText, selEnd)
            } else if !fullText.isEmpty && selStart >= length {
                // Caret at the end: keep all text, empty code block below
                textBefore = fullText
                codeContent = ""
                textAfter = ""
            } else if !fullText.isEmpty {
                // Caret inside: the current line becomes the code
                let nl = KotlinText.lastIndexOf(fullText, "\n", max(selStart - 1, 0))
                let lineStart = nl < 0 ? 0 : nl + 1
                let lineEndIndex = KotlinText.indexOf(fullText, "\n", selStart)
                let lineEnd = lineEndIndex < 0 ? length : lineEndIndex
                codeContent = KotlinText.substring(fullText, lineStart, lineEnd)
                textBefore = lineStart > 0 ? KotlinText.substring(fullText, 0, lineStart - 1) : ""
                textAfter = lineEnd < length ? KotlinText.substring(fullText, lineEnd + 1) : ""
            }
            // Empty text: codeContent stays ""

            // Code blocks don't use line formatting
            codeContent = stripLineFormatPrefixes(codeContent)
            textBefore = stripLineFormatPrefixes(textBefore)
            textAfter = stripLineFormatPrefixes(textAfter)
        }

        var newSegments = Array(_segments[0..<max(idx, 0)])

        // The rich-text segment before, reused
        if let current = current as? ComposerSegment.Normal {
            current.controller.clear()
            if !textBefore.isEmpty {
                let n = KotlinText.length(textBefore)
                current.controller.onTextChanged(textBefore, n, n)
            }
            newSegments.append(current)
        }

        let codeSegment = ComposerSegment.Code(id: genId(), text: codeContent)
        newSegments.append(codeSegment)

        let afterSegment = ComposerSegment.Normal(id: genId())
        if !textAfter.isEmpty {
            let n = KotlinText.length(textAfter)
            afterSegment.controller.onTextChanged(textAfter, n, n)
        }
        newSegments.append(afterSegment)

        if idx + 1 < _segments.count { newSegments.append(contentsOf: _segments[(idx + 1)...]) }

        _segments = newSegments
        focusedSegmentId = codeSegment.id
        pendingFocusSegmentId = codeSegment.id
        notifyChanged()
    }

    /// Removes a code segment and merges it with its neighbours: newlines only between
    /// non-empty parts, caret after the code. Restores mentions consumed in the neighbours.
    public func removeCodeSegment(_ segment: ComposerSegment.Code) {
        guard let idx = indexOf(segment) else { return }

        let prevNormal = idx - 1 >= 0 ? _segments[idx - 1] as? ComposerSegment.Normal : nil
        let nextNormal = idx + 1 < _segments.count ? _segments[idx + 1] as? ComposerSegment.Normal : nil
        let codeText = segment.text
        let prevText = prevNormal?.controller.state.text ?? ""
        let nextText = nextNormal?.controller.state.text ?? ""

        let sep1 = !prevText.isEmpty && !codeText.isEmpty ? "\n" : ""
        let sep2 = (!prevText.isEmpty || !codeText.isEmpty) && !nextText.isEmpty ? "\n" : ""
        let merged = prevText + sep1 + codeText + sep2 + nextText
        let cursorPos = KotlinText.length(prevText) + KotlinText.length(sep1) + KotlinText.length(codeText)

        // Consumed mentions from the neighbours, moved by their offset in the merged text
        var consumedMentions: [Int: ConsumedMentionSpan] = [:]
        if let prevNormal {
            let offset = KotlinText.length(prevText) + KotlinText.length(sep1)
            for (pos, consumed) in prevNormal.controller.state.consumedMentionSpans {
                consumedMentions[pos + offset] = consumed
            }
        }
        if let nextNormal {
            let offset = KotlinText.length(prevText) + KotlinText.length(sep1) +
                KotlinText.length(codeText) + KotlinText.length(sep2)
            for (pos, consumed) in nextNormal.controller.state.consumedMentionSpans {
                consumedMentions[pos + offset] = consumed
            }
        }

        if let nextNormal { remove(nextNormal) }
        remove(segment)

        let mergedLength = KotlinText.length(merged)
        if let prevNormal {
            prevNormal.controller.clear()
            if !merged.isEmpty {
                prevNormal.controller.onTextChanged(merged, cursorPos, cursorPos)
            }
            // Move the consumed mentions to the merged segment and restore them
            if !consumedMentions.isEmpty {
                prevNormal.controller.state.consumedMentionSpans.merge(consumedMentions) { _, new in new }
                prevNormal.controller.restoreMentionsInRange(0, mergedLength)
            }
            focusedSegmentId = prevNormal.id
            pendingFocusSegmentId = prevNormal.id
        } else {
            let newNormal = ComposerSegment.Normal(id: genId())
            if !merged.isEmpty {
                newNormal.controller.onTextChanged(merged, cursorPos, cursorPos)
            }
            if !consumedMentions.isEmpty {
                newNormal.controller.state.consumedMentionSpans.merge(consumedMentions) { _, new in new }
                newNormal.controller.restoreMentionsInRange(0, mergedLength)
            }
            _segments.insert(newNormal, at: 0)
            focusedSegmentId = newNormal.id
            pendingFocusSegmentId = newNormal.id
        }

        if _segments.isEmpty {
            let fresh = ComposerSegment.Normal(id: genId())
            _segments.append(fresh)
            focusedSegmentId = fresh.id
            pendingFocusSegmentId = fresh.id
        }
        notifyChanged()
    }

    /// Backspace in an empty code block removes it. Returns true if handled.
    public func handleBackspaceOnEmptyCodeBlock(_ segment: ComposerSegment.Code) -> Bool {
        if !segment.text.isEmpty { return false }
        removeCodeSegment(segment)
        return true
    }

    /// Backspace in an empty rich-text segment removes it and focuses the code block before
    /// it, when one precedes with only empty rich text between. Returns true if handled.
    public func handleBackspaceOnEmptyNormalSegment(_ segment: ComposerSegment.Normal) -> Bool {
        if !segment.controller.state.text.isEmpty { return false }
        guard let idx = indexOf(segment) else { return false }

        let normalCount = _segments.filter { $0 is ComposerSegment.Normal }.count
        if normalCount <= 1 { return false }

        // Search backwards for a preceding code segment
        var prevCodeIdx = -1
        var i = idx - 1
        while i >= 0 {
            let seg = _segments[i]
            if seg is ComposerSegment.Code { prevCodeIdx = i; break }
            if let normal = seg as? ComposerSegment.Normal, !normal.controller.state.text.isEmpty { break }
            i -= 1
        }
        if prevCodeIdx < 0 { return false }

        remove(segment)
        let prevCode = _segments[min(prevCodeIdx, _segments.count - 1)]
        focusedSegmentId = prevCode.id
        pendingFocusSegmentId = prevCode.id
        notifyChanged()
        return true
    }

    /// Stores a code segment's new text; when it ends with two newlines (Return pressed
    /// three times), drops them and moves focus to the next rich-text segment, creating one
    /// if needed. Returns true when it left the block.
    public func handleCodeTextChanged(_ segment: ComposerSegment.Code, _ newText: String) -> Bool {
        segment.text = newText
        if !KotlinText.endsWith(newText, "\n\n") { return false }

        // Trim the 2 trailing newlines
        segment.text = KotlinText.substring(newText, 0, KotlinText.length(newText) - 2)

        // Find or create the next rich-text segment to focus
        let idx = indexOf(segment) ?? -1
        let nextNormal = idx + 1 >= 0 && idx + 1 < _segments.count ? _segments[idx + 1] as? ComposerSegment.Normal : nil
        let targetId: String
        if let nextNormal {
            targetId = nextNormal.id
        } else {
            let newNormal = ComposerSegment.Normal(id: genId())
            _segments.insert(newNormal, at: idx + 1)
            targetId = newNormal.id
        }
        focusedSegmentId = targetId
        pendingFocusSegmentId = targetId
        notifyChanged()
        return true
    }

    // MARK: - Formatting

    /// The active formats: the focused rich-text segment's, or `[.codeBlock]` in a code
    /// block, so the toolbar highlights it.
    public var activeFormats: Set<RichTextFormat> {
        switch focusedSegment {
        case let normal as ComposerSegment.Normal: normal.controller.state.activeFormats
        case is ComposerSegment.Code: [.codeBlock]
        default: []
        }
    }

    /// The formats the toolbar greys out. In a code block, the inline formats — code block
    /// stays enabled to leave it, and the line formats to switch to one.
    public var toolbarDisabledFormats: Set<RichTextFormat> {
        if isTypingInCode {
            return [.bold, .italic, .underline, .strikethrough, .inlineCode, .link]
        }
        if let normal = focusedSegment as? ComposerSegment.Normal {
            return normal.controller.state.toolbarDisabledFormats
        }
        return []
    }

    // MARK: - Content queries

    /// True if any rich-text segment has non-blank text, or any code block exists — an
    /// empty code block counts as content.
    public var hasContent: Bool {
        _segments.contains { segment in
            if let normal = segment as? ComposerSegment.Normal {
                return !KotlinText.isBlank(normal.controller.state.text)
            }
            return true
        }
    }

    /// True if any code segment exists.
    public var hasCodeBlocks: Bool {
        _segments.contains { $0 is ComposerSegment.Code }
    }

    // MARK: - Serialisation

    /// The wire format: each rich-text segment's markdown, trimmed; each code block fenced
    /// as ```` ```lang\ncode\n``` ```` with its code trimmed; empty parts skipped; joined
    /// with newlines. SCC:660-677.
    public func toMarkdown() -> String {
        var parts: [String] = []
        for segment in _segments {
            if let normal = segment as? ComposerSegment.Normal {
                let md = KotlinText.trim(normal.controller.toMarkdown())
                if !md.isEmpty { parts.append(md) }
            } else if let code = segment as? ComposerSegment.Code {
                let trimmed = KotlinText.trim(code.text)
                if !trimmed.isEmpty {
                    parts.append("```\(code.language)\n\(trimmed)\n```")
                }
            }
        }
        return parts.joined(separator: "\n")
    }

    /// Every segment's plain text, empty ones skipped, joined with newlines.
    public func toPlainText() -> String {
        _segments.compactMap { segment -> String? in
            let text: String
            if let normal = segment as? ComposerSegment.Normal {
                text = normal.controller.state.text
            } else if let code = segment as? ComposerSegment.Code {
                text = code.text
            } else {
                return nil
            }
            return text.isEmpty ? nil : text
        }.joined(separator: "\n")
    }

    // MARK: - Lifecycle

    /// Resets to one empty rich-text segment. The id counter is not reset.
    public func clear() {
        let newNormal = ComposerSegment.Normal(id: genId())
        _segments = [newNormal]
        focusedSegmentId = newNormal.id
        pendingFocusSegmentId = newNormal.id
        notifyChanged()
    }

    // MARK: - Helpers

    /// Kotlin's `indexOf`, by data-class equality.
    private func indexOf(_ segment: ComposerSegment) -> Int? {
        _segments.firstIndex { $0 == segment }
    }

    /// Kotlin's `remove`: the first equal element.
    private func remove(_ segment: ComposerSegment) {
        if let i = indexOf(segment) { _segments.remove(at: i) }
    }

    /// Removes `> `, `- `, `• ` and `N. ` from the start of each line.
    private func stripLineFormatPrefixes(_ text: String) -> String {
        if text.isEmpty { return text }
        return KotlinText.lines(text).map { line in
            RichTextEditorController.orderedPrefixRegex.replaceAll(
                KotlinText.removePrefix(KotlinText.removePrefix(KotlinText.removePrefix(line, "> "), "- "), "• "),
                with: "")
        }.joined(separator: "\n")
    }

    /// Merges runs of consecutive rich-text segments into one, joining their non-empty
    /// texts with newlines; focus follows into the merged segment.
    private func mergeAdjacentNormals() {
        if _segments.count <= 1 { return }

        var merged: [ComposerSegment] = []
        var focusInMergedId: String?

        var i = 0
        while i < _segments.count {
            let seg = _segments[i]
            if let normal = seg as? ComposerSegment.Normal {
                // Collect consecutive rich-text segments
                var normals = [normal]
                var j = i + 1
                while j < _segments.count, let next = _segments[j] as? ComposerSegment.Normal {
                    normals.append(next)
                    j += 1
                }
                if normals.count > 1 {
                    let combinedText = normals.map(\.controller.state.text).filter { !$0.isEmpty }.joined(separator: "\n")
                    let newNormal = ComposerSegment.Normal(id: genId())
                    if !combinedText.isEmpty {
                        let n = KotlinText.length(combinedText)
                        newNormal.controller.onTextChanged(combinedText, n, n)
                    }
                    merged.append(newNormal)
                    if normals.contains(where: { $0.id == focusedSegmentId }) {
                        focusInMergedId = newNormal.id
                    }
                    i = j
                } else {
                    merged.append(seg)
                    i += 1
                }
            } else {
                merged.append(seg)
                i += 1
            }
        }

        if merged.count != _segments.count {
            _segments = merged
            if let focusInMergedId {
                focusedSegmentId = focusInMergedId
                pendingFocusSegmentId = focusInMergedId
            }
            notifyChanged()
        }
    }
}
