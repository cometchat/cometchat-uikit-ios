import Foundation

/// The rich-text editor's state — Android's `RichTextEditorState`
/// (`chatuikit-core/…/core/formatter/RichTextEditorState.kt`).
///
/// Plain text (no markdown markers), the selection, the formatting spans, the formats
/// pending for the next typed character, the formats switched off at the caret, and the
/// mentions code formatting has consumed. Shared by both toolkits; each renders from it.
/// Offsets are UTF-16 code units. A reference type, as on Android: a
/// ``RichTextEditorController`` mutates it in place.
public final class RichTextEditorState {

    private let _spanManager = RichTextSpanManager()

    /// The plain text, without markdown markers.
    public private(set) var text: String = ""

    /// Selection start, inclusive.
    public private(set) var selectionStart: Int = 0

    /// Selection end, exclusive — equal to ``selectionStart`` for a caret.
    public private(set) var selectionEnd: Int = 0

    /// Formats applied to the next typed character while the caret is collapsed. Cleared
    /// when the user moves the caret, not during text changes.
    public var pendingFormats: Set<RichTextFormat> = []

    /// Formats switched off at the caret: inside a bold span, tapping Bold off adds `.bold`
    /// here so new text does not inherit it. Cleared when the user moves the caret.
    public var disabledFormats: Set<RichTextFormat> = []

    /// Mentions turned into plain text by inline code or a code block, keyed by their start
    /// in the plain text, kept so they can be restored.
    ///
    /// Android's map keeps insertion order; a Swift dictionary does not, so everything that
    /// iterates it here goes in ascending start order — the order in which the controller
    /// inserts entries.
    public var consumedMentionSpans: [Int: ConsumedMentionSpan] = [:]

    /// Creates an empty state.
    public init() {}

    /// A snapshot of the spans.
    public var spans: [RichTextSpan] { _spanManager.spans }

    /// The span manager, for direct operations.
    public var spanManager: RichTextSpanManager { _spanManager }

    /// True when the caret is collapsed.
    public var isCursorCollapsed: Bool { selectionStart == selectionEnd }

    /// The formats active now: from the spans at the caret — at the caret and just before
    /// it, so a caret at a span's end is still inside it — or across the selection; plus
    /// the pending formats; minus the disabled ones.
    public var activeFormats: Set<RichTextFormat> {
        let spanFormats: Set<RichTextFormat>
        if isCursorCollapsed {
            let atPos = _spanManager.getFormatsAt(selectionStart)
            let beforePos: Set<RichTextFormat> = selectionStart > 0 ? _spanManager.getFormatsAt(selectionStart - 1) : []
            spanFormats = atPos.union(beforePos)
        } else {
            spanFormats = _spanManager.getFormatsInRange(selectionStart, selectionEnd)
        }
        return spanFormats.union(pendingFormats).subtracting(disabledFormats)
    }

    /// The formats the toolbar greys out, from ``activeFormats`` and
    /// ``FormatCompatibility``.
    public var toolbarDisabledFormats: Set<RichTextFormat> {
        FormatCompatibility.getDisabledFormats(activeFormats)
    }

    // MARK: - Mutations

    /// Sets the text. Does not move spans — edit through ``RichTextEditorController``.
    public func setText(_ newText: String) {
        text = newText
    }

    /// Sets the selection; if it changed, clears the pending and disabled formats. For the
    /// user moving the caret.
    public func setSelection(_ start: Int, _ end: Int) {
        let changed = start != selectionStart || end != selectionEnd
        selectionStart = start
        selectionEnd = end
        if changed {
            pendingFormats.removeAll()
            disabledFormats.removeAll()
        }
    }

    /// Sets the selection without clearing the pending or disabled formats. For the
    /// controller, while it processes a text change. Public as on Android
    /// (`chatuikit-core.api:2773`); not for integrators — use ``setSelection(_:_:)``.
    public func setSelectionInternal(_ start: Int, _ end: Int) {
        selectionStart = start
        selectionEnd = end
    }

    /// Resets everything to empty.
    public func clear() {
        text = ""
        selectionStart = 0
        selectionEnd = 0
        pendingFormats.removeAll()
        disabledFormats.removeAll()
        consumedMentionSpans.removeAll()
        _spanManager.clear()
    }
}
