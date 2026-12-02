import SwiftUI
import UIKit

// Rich-text formatting in the composer — states 9, 10, 11 and 39 — Compose's, line
// for line (MC). Every edit goes through Core's formatter package
// (`SegmentComposerController`, `RichTextEditorController`, E4); the text views only
// report events (D6). What lives here is what Compose's composable does between those
// two: the toolbar's active and disabled formats (MC:1745-1800), its button handling
// (MC:1808-1891), the link dialog and popup (MC:1971-2021), a tap inside a link
// (MC:2445-2464), the fence shortcut (MC:2492-2505), and the code-segment and backspace
// rules (MC:2161-2273, 2543-2572).
//
// Two gates, as Compose has them:
//   · the TOOLBAR needs `enableRichTextFormatting` and a format, and is off in agent
//     chat (MC:542, 722);
//   · everything in the input — the selection menu, the fence shortcut, a link tap,
//     span and formatter styling — needs only a non-empty `enabledFormats`
//     (MC:2398, 2447, 2478, 2575; android-bugs #44).

// MARK: - The link editor's state

/// What Compose `remember`s for the link dialog and popup (MC:551-561).
struct ComposerLinkEditorState: Equatable, Sendable {
    var showLinkDialog = false
    var showLinkPopup = false
    var initialText = ""
    var initialUrl = ""
    var isEditMode = false
    var spanStart = -1
    var spanEnd = -1

    init() {}

    /// The toolbar's link button (MC:1853-1891). With no rich-text segment focused it
    /// does nothing. With the caret in or just after a link it opens the popup; with a
    /// selection, the Add dialog prefilled with the selected text; otherwise the empty
    /// Add dialog.
    mutating func linkButtonTapped(_ segments: SegmentComposerController) {
        guard let focused = segments.focusedSegment as? ComposerSegment.Normal else { return }
        let state = focused.controller.state
        let manager = state.spanManager
        let selStart = state.selectionStart
        let selEnd = state.selectionEnd
        let text = state.text
        let checkPos = selStart > 0 ? selStart - 1 : selStart
        if let link = manager.findLinkSpanAt(checkPos) ?? manager.findLinkSpanAt(selStart) {
            initialText = ComposerUTF16.substring(text, link.start, link.end)
            initialUrl = manager.getLinkUrlAt(link.start) ?? ""
            spanStart = link.start
            spanEnd = link.end
            showLinkPopup = true
        } else if selStart != selEnd {
            isEditMode = false
            initialText = ComposerUTF16.substring(text, selStart, selEnd)
            initialUrl = ""
            spanStart = -1
            spanEnd = -1
            showLinkDialog = true
        } else {
            isEditMode = false
            initialText = ""
            initialUrl = ""
            spanStart = -1
            spanEnd = -1
            showLinkDialog = true
        }
    }

    /// A caret move with the text unchanged, collapsed, after position 0, landing in or
    /// just after a link opens the popup (MC:2447-2464). `isEditMode` is left as it was,
    /// as Compose leaves it.
    mutating func caretMoved(in controller: RichTextEditorController) {
        let state = controller.state
        let cursor = state.selectionStart
        guard state.selectionStart == state.selectionEnd, cursor > 0 else { return }
        let manager = state.spanManager
        guard let link = manager.findLinkSpanAt(cursor - 1) ?? manager.findLinkSpanAt(cursor) else { return }
        let text = state.text
        let length = ComposerUTF16.length(text)
        let safeStart = min(max(link.start, 0), length)
        let safeEnd = min(max(link.end, safeStart), length)
        guard safeStart < safeEnd else { return }
        initialText = ComposerUTF16.substring(text, safeStart, safeEnd)
        initialUrl = manager.getLinkUrlAt(link.start) ?? ""
        spanStart = safeStart
        spanEnd = safeEnd
        showLinkPopup = true
    }

    /// The dialog's Save (MC:1978-1992): in edit mode with a span, replace that link;
    /// otherwise add one at the caret or over the selection — in the focused rich-text
    /// segment, if there is one.
    mutating func apply(text: String, url: String, in segments: SegmentComposerController) {
        if let focused = segments.focusedSegment as? ComposerSegment.Normal {
            if isEditMode && spanStart >= 0 && spanEnd >= 0 {
                focused.controller.editLink(spanStart, spanEnd, text, url)
            } else {
                focused.controller.applyLink(text, url)
            }
        }
        showLinkDialog = false
    }

    /// The popup's Edit: the dialog, in edit mode, prefilled (MC:2003-2008).
    mutating func editFromPopup() {
        showLinkPopup = false
        isEditMode = true
        showLinkDialog = true
    }

    /// The popup's Remove: the link format goes, the text stays (MC:2009-2018).
    mutating func removeFromPopup(in segments: SegmentComposerController) {
        if spanStart >= 0 && spanEnd >= 0 {
            (segments.focusedSegment as? ComposerSegment.Normal)?.controller.removeLink(spanStart, spanEnd)
        }
        showLinkPopup = false
    }
}

// MARK: - UTF-16 helpers (the controllers' offsets)

enum ComposerUTF16 {
    static func length(_ s: String) -> Int { s.utf16.count }

    static func substring(_ s: String, _ start: Int, _ end: Int) -> String {
        let ns = s as NSString
        let lo = min(max(0, start), ns.length)
        let hi = min(max(lo, end), ns.length)
        return ns.substring(with: NSRange(location: lo, length: hi - lo))
    }
}

// MARK: - The composer's formatting behaviour

extension CometChatMessageComposer {

    /// The toolbar's active formats: the segment controller's, plus the caret line's list
    /// or quote, which live in the text as prefixes (MC:1749-1774).
    static func effectiveActiveFormats(_ segments: SegmentComposerController) -> Set<RichTextFormat> {
        let base = segments.activeFormats
        guard let focused = segments.focusedSegment as? ComposerSegment.Normal else { return base }
        let text = focused.controller.state.text
        let cursorPos = focused.controller.state.selectionStart
        let ns = text as NSString
        guard ns.length > 0, cursorPos <= ns.length else { return base }
        // Kotlin `lastIndexOf('\n', (cursorPos - 1).coerceAtLeast(0)) + 1`.
        let from = min(max(cursorPos - 1, 0), ns.length - 1)
        let nl = ns.range(of: "\n", options: .backwards, range: NSRange(location: 0, length: from + 1))
        let lineStart = nl.location == NSNotFound ? 0 : nl.location + 1
        let next = cursorPos <= ns.length
            ? ns.range(of: "\n", options: [], range: NSRange(location: cursorPos, length: ns.length - cursorPos))
            : NSRange(location: NSNotFound, length: 0)
        let lineEnd = next.location == NSNotFound ? ns.length : next.location
        guard lineStart <= lineEnd, lineEnd <= ns.length else { return base }
        let line = ns.substring(with: NSRange(location: lineStart, length: lineEnd - lineStart))
        var formats = base
        if line.hasPrefix("- ") || line.hasPrefix("• ") {
            formats.insert(.bulletList)
        } else if ComposerLines.orderedPrefixLength(line) != nil {
            formats.insert(.orderedList)
        } else if line.hasPrefix("> ") {
            formats.insert(.blockquote)
        }
        return formats
    }

    /// The toolbar's disabled formats: the segment controller's, plus the inline formats
    /// while the caret is in or just after a link — links take no inline format
    /// (MC:1778-1800).
    static func effectiveDisabledFormats(_ segments: SegmentComposerController) -> Set<RichTextFormat> {
        let base = segments.toolbarDisabledFormats
        guard let focused = segments.focusedSegment as? ComposerSegment.Normal else { return base }
        let cursorPos = focused.controller.state.selectionStart
        let manager = focused.controller.state.spanManager
        let link = manager.findLinkSpanAt(cursorPos) ?? (cursorPos > 0 ? manager.findLinkSpanAt(cursorPos - 1) : nil)
        guard link != nil else { return base }
        return base.union([.bold, .italic, .underline, .strikethrough, .inlineCode])
    }

    /// A toolbar button other than Link (MC:1808-1852). With nothing focused, the first
    /// rich-text segment is focused first; then Code block in a code block leaves it at
    /// the caret's paragraph, a list or quote in a code block moves the paragraph out
    /// with that format, Code block in rich text converts the caret's paragraph, and
    /// anything else toggles in the focused segment.
    static func formatClicked(_ format: RichTextFormat, _ segments: SegmentComposerController) {
        if segments.focusedSegment == nil {
            if let firstNormal = segments.segments.first(where: { $0 is ComposerSegment.Normal }) {
                segments.focusSegment(firstNormal.id)
            }
        } else if let id = segments.focusedSegmentId {
            // Compose asks the focused field for keyboard focus; here, the pending focus
            // the segment's text view consumes.
            segments.focusSegment(id)
        }
        switch segments.focusedSegment {
        case let code as ComposerSegment.Code where format == .codeBlock:
            segments.extractParagraphFromCodeBlock(code.cursorPosition, nil)
        case let code as ComposerSegment.Code where [.bulletList, .orderedList, .blockquote].contains(format):
            segments.extractParagraphFromCodeBlock(code.cursorPosition, format)
        case is ComposerSegment.Normal where format == .codeBlock:
            segments.convertCursorParagraphToCodeBlock()
        case let normal as ComposerSegment.Normal:
            normal.controller.toggleFormat(format)
        default:
            break
        }
    }

    /// After a rich-text segment's value changed, with a format enabled: a pasted fenced
    /// block becomes a code segment, else a line that is just ```` ``` ```` does
    /// (MC:2492-2505). `true` when one converted — Compose then returns before typing and
    /// `onTextChanged`.
    static func convertFences(_ segments: SegmentComposerController) -> Bool {
        if segments.detectAndConvertPastedCodeBlocks() { return true }
        return segments.detectAndInsertCodeBlockShortcut()
    }

    /// Backspace in a rich-text segment (MC:2543-2572). At position 0 after a code block:
    /// an empty segment is removed and the block focused; otherwise the caret moves to
    /// the block and nothing is deleted. `true` consumes the key.
    static func normalSegmentBackspace(_ segment: ComposerSegment.Normal,
                                       _ segments: SegmentComposerController) -> Bool {
        guard segment.controller.state.selectionStart == 0,
              let idx = segments.segments.firstIndex(where: { $0 === segment }), idx > 0,
              let prevCode = segments.segments[idx - 1] as? ComposerSegment.Code else { return false }
        if segment.controller.state.text.isEmpty {
            _ = segments.handleBackspaceOnEmptyNormalSegment(segment)
        } else {
            segments.focusSegment(prevCode.id)
        }
        return true
    }

    /// A code segment's value changed (MC:2199-2235). Returns the text to report as a text
    /// change, or `nil` when Compose returns early — the block was removed, or a
    /// double Return left it.
    static func codeValueChanged(_ segment: ComposerSegment.Code, previous: String, new: String,
                                 selectionStart: Int, _ segments: SegmentComposerController) -> String? {
        if previous.isEmpty && new.isEmpty {
            _ = segments.handleBackspaceOnEmptyCodeBlock(segment)
            return nil
        }
        if !previous.isEmpty && new.isEmpty {
            segment.text = ""
            return ""
        }
        segment.cursorPosition = selectionStart
        if segments.handleCodeTextChanged(segment, new) { return nil }
        return new
    }

    // MARK: Region

    /// States 9–11, 39 — the formatting toolbar below the input (MC:1735-1897) with
    /// `trailingToolbarContent` at its end, and the link alerts, which open from the
    /// toolbar or from a tap inside a link even while the toolbar is hidden.
    ///
    /// ENG-57383: a full-width capsule 8 pt below the input row, shown only while the text
    /// input has focus (`showsFocusedToolbar`). It slides up from the bottom with a fade as the
    /// keyboard rises, and back down as it falls, on the keyboard's own duration and curve
    /// (`keyboardAnimation`); with Reduce Motion it only fades.
    @ViewBuilder
    func formattingToolbar(_ s: ResolvedComposerStyle, _ state: MessageComposerInputState) -> some View {
        let segments = state.segmentController
        let _ = state.version                        // Compose's `formatVersion` read (MC:1743)
        VStack(spacing: 0) {
            if showsFocusedToolbar {
                ToolbarCapsule(style: s) {
                    CometChatRichTextToolbar(
                        style: s,
                        activeFormats: Self.effectiveActiveFormats(segments),
                        disabledFormats: Self.effectiveDisabledFormats(segments),
                        enabledFormats: enabledFormats,
                        onFormatClick: { format in
                            Self.formatClicked(format, segments)
                            state.noteChanged()
                        },
                        onLinkClick: { presentLinkEditor { $0.linkButtonTapped(segments) } },
                        trailingToolbarContent: resolvedTrailingToolbarContent.map { content in
                            { content(state.inputController) }
                        })
                }
                .padding(.horizontal, ComposerMetrics.sideMargin)
                .padding(.bottom, ComposerMetrics.shapeSpacing)
                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .background { linkAlertPresenter(s, state).accessibilityHidden(true) }
    }

    /// The link alerts (spec §4.16): the dialog — Add or Edit Link — and the popup, each the
    /// system alert presented from the host, driven by the link editor's state as Compose's
    /// dialogs are (MC:1971-2021).
    func linkAlertPresenter(_ s: ResolvedComposerStyle, _ state: MessageComposerInputState) -> some View {
        let segments = state.segmentController
        return ComposerLinkAlertPresenter(
            request: ComposerLinkAlertRequest(linkEditor),
            linkColor: UIColor(s.draftLinkColor),
            onSave: { text, url in
                presentLinkEditor { $0.apply(text: text, url: url, in: segments) }
                state.noteChanged()
            },
            onEdit: { presentLinkEditor { $0.editFromPopup() } },
            onRemove: {
                presentLinkEditor { $0.removeFromPopup(in: segments) }
                state.noteChanged()
            },
            // Cancel, or a tap outside: whichever is up goes (MC:1993, 2019).
            onCancel: { presentLinkEditor { $0.showLinkDialog = false; $0.showLinkPopup = false } },
            // Compose opens the stored link and swallows one it cannot open
            // (`CometChatLinkPopupDialog.kt:78-86`).
            onOpenURL: { url in if let target = URL(string: url) { openURL(target) } })
    }

    /// Applies a change to the link editor; the presenter puts up or takes down the alert.
    func presentLinkEditor(_ change: (inout ComposerLinkEditorState) -> Void) {
        var editor = linkEditor
        change(&editor)
        guard editor != linkEditor else { return }
        linkEditor = editor
    }

    // MARK: Text view hooks

    /// A caret move in a rich-text segment — the link popup when it lands in a link,
    /// only with a format enabled (MC:2447).
    func caretMoved(in segment: ComposerSegment.Normal) {
        presentLinkEditor { $0.caretMoved(in: segment.controller) }
    }

    /// The selection menu's formatting item: toggle in that segment (MC:2388-2393).
    func selectionMenuFormat(_ format: RichTextFormat, in segment: ComposerSegment.Normal,
                             _ state: MessageComposerInputState) {
        segment.controller.toggleFormat(format)
        state.noteChanged()
    }

    /// Custom formatters' composer styling: every text formatter unless mentions are
    /// disabled, which drops them all (MC:575-577; android-bugs #5). With no formatters
    /// given, Compose adds its mentions formatter, which styles nothing here
    /// (`composerVisualTransformation()` is `null`); `composer/mentions` supplies it.
    var composerTextFormatters: [any CometChatTextFormatter] {
        disableMentions ? [] : (textFormatters ?? [])
    }
}

/// What the storybook starts a link alert with (states 11, 39). Not API.
package enum ComposerLinkAlertSeed: Sendable {
    /// Add Link, the text prefilled — a selection.
    case add(text: String)
    /// Edit Link, both fields prefilled.
    case edit(text: String, url: String)
    /// The existing-link popup.
    case popup(url: String)
}

extension CometChatMessageComposer {
    /// The storybook's states 11 and 39: the composer starts with a link alert up, which it
    /// presents once it is on screen. (A layer snapshot does not capture a system
    /// presentation — traps.md.)
    package func showingLinkAlert(_ seed: ComposerLinkAlertSeed) -> CometChatMessageComposer {
        var editor = ComposerLinkEditorState()
        switch seed {
        case .add(let text):
            editor.initialText = text
            editor.showLinkDialog = true
        case let .edit(text, url):
            editor.initialText = text
            editor.initialUrl = url
            editor.isEditMode = true
            editor.showLinkDialog = true
        case .popup(let url):
            editor.initialUrl = url
            editor.showLinkPopup = true
        }
        var copy = self
        copy.linkEditorState = State(initialValue: editor)
        return copy
    }
}

/// The `.singleLine` toolbar's capsule: 40 pt high, the toolbar's surface, the toolbar inside
/// drawing none of its own.
private struct ToolbarCapsule<Content: View>: View {
    let style: ResolvedComposerStyle
    @ViewBuilder let content: () -> Content
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let surface = style.surface(.toolbar, displayScale: displayScale)
        content()
            .environment(\.composerShapeChrome, true)
            .padding(.horizontal, ComposerMetrics.shapeSpacing)
            .frame(height: ComposerMetrics.toolbarHeight)
            .clipShape(ComposerSurfaceShape(cornerRadius: surface.cornerRadius))
            .composerSurface(surface)
    }
}
