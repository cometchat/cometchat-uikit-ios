import Foundation

/// Compose's implementation of Core's ``ComposerInputController`` — Android's
/// `ComposeComposerInputController` (`chatuikit-compose …/messagecomposer/ui/
/// ComposeComposerInputController.kt`), which the composer hands a custom
/// `trailingToolbarContent`.
///
/// The composer has no single input — each rich-text ``ComposerSegment/Normal`` owns
/// its own ``RichTextEditorController``. This facade resolves the **focused** segment's
/// controller on every call, so a custom toolbar button always acts on the segment
/// being edited. With no rich-text segment focused (the caret in a code block, or
/// nothing focused yet) mutations do nothing and reads return empty or collapsed values.
///
/// `onMutated` runs after every mutation, so the composer re-renders and the text view
/// picks up the change — the same `formatVersion` bump Compose's toolbar buttons use.
public final class ComposeComposerInputController: ComposerInputController {

    private let segmentController: SegmentComposerController
    private let mentionRangesProvider: () -> [ClosedRange<Int>]
    private let onMutated: () -> Void

    /// Creates a facade over the composer's segments.
    ///
    /// - Parameters:
    ///   - segmentController: the composer's segments.
    ///   - mentionRanges: the focused segment's mention ranges — the composer passes
    ///     ``mentionRanges(of:)`` over its mention insertion state; empty by default, as
    ///     Compose's is with no mention state (`ComposeComposerInputController.kt:64-68`).
    ///   - onMutated: called after every mutation.
    public init(segmentController: SegmentComposerController,
                mentionRanges: @escaping () -> [ClosedRange<Int>] = { [] },
                onMutated: @escaping () -> Void) {
        self.segmentController = segmentController
        self.mentionRangesProvider = mentionRanges
        self.onMutated = onMutated
    }

    private var activeController: RichTextEditorController? {
        (segmentController.focusedSegment as? ComposerSegment.Normal)?.controller
    }

    /// The focused segment's plain text; empty with no rich-text segment focused.
    public var text: String {
        activeController?.state.text ?? ""
    }

    /// Kotlin's `IntRange.EMPTY` (`1..0`) has no `ClosedRange` form; with nothing
    /// focused this is `0...0`, a collapsed caret at the start.
    public var selection: ClosedRange<Int> {
        guard let c = activeController else { return 0...0 }
        return c.state.selectionStart...max(c.state.selectionStart, c.state.selectionEnd)
    }

    /// True when the focused segment has no selection, or no rich-text segment is focused.
    public var isCursorCollapsed: Bool {
        activeController?.state.isCursorCollapsed ?? true
    }

    /// Inserts `textToInsert` at the focused segment's caret, then calls `onMutated`.
    public func insertAtCursor(_ textToInsert: String) {
        guard let controller = activeController else { return }
        controller.insertAtCursor(textToInsert)
        onMutated()
    }

    /// Replaces the focused segment's selection, then calls `onMutated`.
    public func replaceSelection(_ replacement: String) {
        guard let controller = activeController else { return }
        controller.replaceSelection(replacement)
        onMutated()
    }

    /// Toggles `format` in the focused segment, then calls `onMutated`.
    public func toggleFormat(_ format: RichTextFormat) {
        guard let controller = activeController else { return }
        controller.toggleFormat(format)
        onMutated()
    }

    /// The ranges the initialiser's `mentionRanges` closure returns.
    public func mentionRanges() -> [ClosedRange<Int>] {
        mentionRangesProvider()
    }

    /// Every tracked mention with a non-empty span, as `spanStart...spanEnd - 1` — Kotlin's
    /// `spanStart until spanEnd` (`ComposeComposerInputController.kt:64-68`). Positions are
    /// the stored ones; nothing checks them against the text.
    public static func mentionRanges(of insertionState: ComposeMentionInsertionState) -> [ClosedRange<Int>] {
        insertionState.getMentionsManager().getMentions()
            .filter { $0.spanEnd > $0.spanStart }
            .map { $0.spanStart...($0.spanEnd - 1) }
    }
}
