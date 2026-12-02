import Foundation

/// One segment of the composer's input: rich text, or a code block — Android's
/// `ComposerSegment` (`chatuikit-core/…/core/formatter/ComposerSegment.kt`), a sealed class
/// with the two subclasses ``Normal`` and ``Code``.
///
/// The composer's editing model, driven by ``SegmentComposerController``; what leaves it
/// is the markdown ``SegmentComposerController/toMarkdown()`` produces. Reference types,
/// as on Android: a code segment's text is changed in place, and a rich-text segment owns
/// its ``RichTextEditorController``. Equality is Android's data-class equality — the
/// fields, with the controller compared by identity.
public class ComposerSegment: Identifiable, Equatable {

    /// The segment's identifier, stable while the segment exists.
    public let id: String

    fileprivate init(id: String) {
        self.id = id
    }

    /// A rich-text segment, edited through its ``RichTextEditorController``.
    public final class Normal: ComposerSegment {
        /// The editor that owns this segment's text, spans and selection.
        public let controller: RichTextEditorController

        /// Creates a rich-text segment, with a fresh editor unless one is given.
        public init(id: String, controller: RichTextEditorController = RichTextEditorController()) {
            self.controller = controller
            super.init(id: id)
        }
    }

    /// A code block: plain monospace text, with an optional language, and no formatting.
    public final class Code: ComposerSegment {
        /// The code block's text, without the fence markers.
        public var text: String
        /// The language written after the opening fence; empty when none.
        public var language: String
        /// The caret offset within ``text``.
        public var cursorPosition: Int

        /// Creates a code segment.
        public init(id: String, text: String = "", language: String = "", cursorPosition: Int = 0) {
            self.text = text
            self.language = language
            self.cursorPosition = cursorPosition
            super.init(id: id)
        }
    }

    /// Android's data-class equality: same subclass and equal fields, with a rich-text
    /// segment's controller compared by identity.
    public static func == (lhs: ComposerSegment, rhs: ComposerSegment) -> Bool {
        switch (lhs, rhs) {
        case let (l as Normal, r as Normal):
            l.id == r.id && l.controller === r.controller
        case let (l as Code, r as Code):
            l.id == r.id && l.text == r.text && l.language == r.language && l.cursorPosition == r.cursorPosition
        default:
            false
        }
    }
}
