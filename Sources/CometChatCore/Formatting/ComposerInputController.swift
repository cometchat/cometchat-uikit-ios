import Foundation

/// The handle the composer gives a custom toolbar button to read and change its input —
/// Android's `ComposerInputController`
/// (`chatuikit-core/…/core/formatter/ComposerInputController.kt`).
///
/// Toolkit-agnostic: plain text, ranges and ``RichTextFormat``. Each toolkit implements
/// it — the SwiftUI toolkit over ``RichTextEditorController``, the UIKit toolkit over its
/// text view — and supplies a live one while the composer is on screen; do not keep it
/// past the button's lifetime. Offsets are UTF-16 code units.
public protocol ComposerInputController: AnyObject {

    /// The input's plain text, without markdown markers.
    var text: String { get }

    /// The selection as `start...end` — Kotlin's `start..end`; `start == end` is a caret.
    var selection: ClosedRange<Int> { get }

    /// True when nothing is selected.
    var isCursorCollapsed: Bool { get }

    /// Inserts `textToInsert` at the caret, replacing any selection; the caret moves to
    /// its end.
    func insertAtCursor(_ textToInsert: String)

    /// Replaces the selection with `replacement`; with a caret, inserts it.
    func replaceSelection(_ replacement: String)

    /// Toggles a built-in format over the selection or at the caret.
    func toggleFormat(_ format: RichTextFormat)

    /// The ranges (`start...end`) the mentions occupy, so a custom style can skip them.
    func mentionRanges() -> [ClosedRange<Int>]
}
